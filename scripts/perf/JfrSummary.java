import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import jdk.jfr.consumer.RecordedClass;
import jdk.jfr.consumer.RecordedEvent;
import jdk.jfr.consumer.RecordedFrame;
import jdk.jfr.consumer.RecordedMethod;
import jdk.jfr.consumer.RecordedStackTrace;
import jdk.jfr.consumer.RecordedThread;
import jdk.jfr.consumer.RecordingFile;

/**
 * Summarizes a Java Flight Recorder (.jfr) recording from scripts/dev-loader.sh
 * by plugin package (default com.vinnyvangogh.<plugin>) plus all other code.
 *
 * <p>Uses only the standard JDK 11+ jdk.jfr.consumer API so it runs directly
 * via {@code java scripts/perf/JfrSummary.java <recording.jfr>} with no build
 * step or external dependencies.
 */
public final class JfrSummary
{
	private static final String OTHER_BUCKET = "other";
	private static final double DEFAULT_CLIENT_AVG_MS = 1.0;
	private static final double DEFAULT_CLIENT_MAX_MS = 5.0;
	private static final double DEFAULT_OVERLAY_P95_MS = 0.5;
	private static final double DEFAULT_EDT_STALL_MS = 100.0;
	private static final double TICK_SECONDS = 0.6;
	private static final int DEFAULT_TOP_METHODS = 5;
	private static final int MAX_STALLS_PRINTED = 20;
	private static final int STALL_STACK_LINES = 5;

	private static final class BucketStats
	{
		final String name;
		final boolean owned;
		long cpuSamples;
		long clientSamples;
		long edtSamples;
		long sampleAllocBytes;
		long tlabAllocBytes;
		long edtStalls;
		final Map<String, Long> methodSamples = new HashMap<>();

		BucketStats(String name, boolean owned)
		{
			this.name = name;
			this.owned = owned;
		}

		long allocBytes(boolean useSampleAlloc)
		{
			return useSampleAlloc ? sampleAllocBytes : tlabAllocBytes;
		}
	}

	private static final class Attribution
	{
		final String bucket;
		final boolean owned;
		final String method;
		final String topFrame;
		final String otherArea;

		Attribution(String bucket, boolean owned, String method, String topFrame, String otherArea)
		{
			this.bucket = bucket;
			this.owned = owned;
			this.method = method;
			this.topFrame = topFrame;
			this.otherArea = otherArea;
		}
	}

	private static final class EdtSample
	{
		final long startNanos;
		final Instant startTime;
		final Attribution attr;
		final List<String> stackLines;

		EdtSample(long startNanos, Instant startTime, Attribution attr, List<String> stackLines)
		{
			this.startNanos = startNanos;
			this.startTime = startTime;
			this.attr = attr;
			this.stackLines = stackLines;
		}
	}

	private static final class EdtStall
	{
		final Instant startTime;
		final double durationMs;
		final String cause;
		final String owner;
		final boolean owned;
		final String topFrame;
		final List<String> stackLines;

		EdtStall(Instant startTime, double durationMs, String cause, String owner, boolean owned,
			String topFrame, List<String> stackLines)
		{
			this.startTime = startTime;
			this.durationMs = durationMs;
			this.cause = cause;
			this.owner = owner;
			this.owned = owned;
			this.topFrame = topFrame;
			this.stackLines = stackLines;
		}
	}

	public static void main(String[] args)
	{
		String fileArg = null;
		String packagePrefix = "com.vinnyvangogh";
		double edtStallMs = DEFAULT_EDT_STALL_MS;
		double clientAvgMs = DEFAULT_CLIENT_AVG_MS;
		double clientMaxMs = DEFAULT_CLIENT_MAX_MS;
		double overlayP95Ms = DEFAULT_OVERLAY_P95_MS;
		int topN = DEFAULT_TOP_METHODS;

		for (int i = 0; i < args.length; i++)
		{
			String a = args[i];
			switch (a)
			{
				case "--package-prefix":
					packagePrefix = requireArg(args, ++i, a);
					break;
				case "--edt-stall-ms":
					edtStallMs = parsePositiveDouble(requireArg(args, ++i, a), a);
					break;
				case "--client-avg-ms":
					clientAvgMs = parsePositiveDouble(requireArg(args, ++i, a), a);
					break;
				case "--overlay-p95-ms":
					overlayP95Ms = parsePositiveDouble(requireArg(args, ++i, a), a);
					break;
				case "--top":
					topN = (int) parsePositiveDouble(requireArg(args, ++i, a), a);
					break;
				case "-h":
				case "--help":
					printUsage();
					return;
				default:
					if (a.startsWith("-"))
					{
						die("unknown option: " + a);
					}
					if (fileArg != null)
					{
						die("unexpected extra argument: " + a);
					}
					fileArg = a;
					break;
			}
		}

		if (fileArg == null)
		{
			printUsage();
			System.exit(1);
		}

		Path path = Paths.get(fileArg);
		if (!Files.isRegularFile(path))
		{
			die("recording not found: " + path);
		}

		// Strip trailing dot if passed.
		while (packagePrefix.endsWith("."))
		{
			packagePrefix = packagePrefix.substring(0, packagePrefix.length() - 1);
		}

		try
		{
			summarize(path, packagePrefix, edtStallMs, clientAvgMs, clientMaxMs, overlayP95Ms, topN);
		}
		catch (IOException e)
		{
			die("failed to read JFR recording " + path + ": " + e.getMessage());
		}
	}

	private static void summarize(Path path, String packagePrefix, double edtStallMs,
		double clientAvgMs, double clientMaxMs, double overlayP95Ms, int topN) throws IOException
	{
		String prefixDot = packagePrefix + ".";
		Map<String, BucketStats> buckets = new HashMap<>();
		Map<String, Long> otherAreaSamples = new HashMap<>();
		List<EdtSample> edtSamples = new ArrayList<>();
		List<EdtStall> stalls = new ArrayList<>();
		Map<Long, Double> periodByTypeId = new HashMap<>();

		long execSampleTypeId = -1;
		long totalCpuSamples = 0;
		long totalClientSamples = 0;
		long totalSampleAllocEvents = 0;
		long totalSampleAllocBytes = 0;
		long totalTlabAllocBytes = 0;
		long gcPauseCount = 0;
		double gcPauseTotalMs = 0.0;
		double gcPauseMaxMs = 0.0;

		Instant minTime = null;
		Instant maxTime = null;
		long eventCount = 0;

		try (RecordingFile rf = new RecordingFile(path))
		{
			while (rf.hasMoreEvents())
			{
				RecordedEvent ev = rf.readEvent();
				eventCount++;

				Instant st = ev.getStartTime();
				Instant et = ev.getEndTime();
				if (st != null && (minTime == null || st.isBefore(minTime)))
				{
					minTime = st;
				}
				if (et != null && (maxTime == null || et.isAfter(maxTime)))
				{
					maxTime = et;
				}

				String typeName = ev.getEventType().getName();

				if ("jdk.ActiveSetting".equals(typeName))
				{
					String settingName = safeString(ev, "name");
					if ("period".equals(settingName))
					{
						double ms = parsePeriodMs(safeString(ev, "value"));
						if (ms > 0)
						{
							periodByTypeId.put(safeLong(ev, "id"), ms);
						}
					}
					continue;
				}

				if ("jdk.ExecutionSample".equals(typeName))
				{
					execSampleTypeId = ev.getEventType().getId();
					totalCpuSamples++;
					RecordedStackTrace stack = ev.getStackTrace();
					Attribution attr = attribute(stack, packagePrefix, prefixDot);
					BucketStats b = buckets.computeIfAbsent(attr.bucket, k -> new BucketStats(k, attr.owned));
					b.cpuSamples++;
					b.methodSamples.merge(attr.method, 1L, Long::sum);
					if (!attr.owned && attr.otherArea != null)
					{
						otherAreaSamples.merge(attr.otherArea, 1L, Long::sum);
					}

					RecordedThread thread = safeThread(ev, "sampledThread");
					String tName = thread != null ? thread.getJavaName() : null;
					if (isClientThread(tName))
					{
						b.clientSamples++;
						totalClientSamples++;
					}
					if (isEdt(tName) && st != null)
					{
						b.edtSamples++;
						long nanos = st.getEpochSecond() * 1_000_000_000L + st.getNano();
						edtSamples.add(new EdtSample(nanos, st, attr, previewStack(stack, attr.owned ? prefixDot : null)));
					}
					continue;
				}

				if ("jdk.ObjectAllocationSample".equals(typeName))
				{
					long bytes = safeLong(ev, "weight");
					if (bytes > 0)
					{
						totalSampleAllocEvents++;
						totalSampleAllocBytes += bytes;
						Attribution attr = attribute(ev.getStackTrace(), packagePrefix, prefixDot);
						BucketStats b = buckets.computeIfAbsent(attr.bucket, k -> new BucketStats(k, attr.owned));
						b.sampleAllocBytes += bytes;
					}
					continue;
				}

				if ("jdk.ObjectAllocationInNewTLAB".equals(typeName))
				{
					long tlab = safeLong(ev, "tlabSize");
					long bytes = tlab > 0 ? tlab : safeLong(ev, "allocationSize");
					if (bytes > 0)
					{
						totalTlabAllocBytes += bytes;
						Attribution attr = attribute(ev.getStackTrace(), packagePrefix, prefixDot);
						BucketStats b = buckets.computeIfAbsent(attr.bucket, k -> new BucketStats(k, attr.owned));
						b.tlabAllocBytes += bytes;
					}
					continue;
				}

				if ("jdk.ObjectAllocationOutsideTLAB".equals(typeName))
				{
					long bytes = safeLong(ev, "allocationSize");
					if (bytes > 0)
					{
						totalTlabAllocBytes += bytes;
						Attribution attr = attribute(ev.getStackTrace(), packagePrefix, prefixDot);
						BucketStats b = buckets.computeIfAbsent(attr.bucket, k -> new BucketStats(k, attr.owned));
						b.tlabAllocBytes += bytes;
					}
					continue;
				}

				if ("jdk.GCPhasePause".equals(typeName))
				{
					double ms = ev.getDuration().toNanos() / 1_000_000.0;
					gcPauseCount++;
					gcPauseTotalMs += ms;
					if (ms > gcPauseMaxMs)
					{
						gcPauseMaxMs = ms;
					}
					continue;
				}

				String blockCause = blockingCause(typeName);
				if (blockCause != null)
				{
					RecordedThread thread = ev.getThread();
					String tName = thread != null ? thread.getJavaName() : null;
					if (isEdt(tName))
					{
						double durMs = ev.getDuration().toNanos() / 1_000_000.0;
						if (durMs >= edtStallMs)
						{
							RecordedStackTrace stack = ev.getStackTrace();
							Attribution attr = attribute(stack, packagePrefix, prefixDot);
							boolean maybeIdleWait = "park".equals(blockCause) || "monitor-wait".equals(blockCause);
							if (maybeIdleWait && !attr.owned && isIdleEdtStack(stack))
							{
								continue;
							}
							BucketStats b = buckets.computeIfAbsent(attr.bucket, k -> new BucketStats(k, attr.owned));
							b.edtStalls++;
							stalls.add(new EdtStall(
								st != null ? st : Instant.EPOCH,
								durMs,
								blockCause,
								attr.bucket,
								attr.owned,
								attr.topFrame,
								previewStack(stack, attr.owned ? prefixDot : null)));
						}
					}
				}
			}
		}

		double samplePeriodMs = periodByTypeId.getOrDefault(execSampleTypeId, 10.0);
		detectEdtCpuBursts(edtSamples, samplePeriodMs, edtStallMs, buckets, stalls);

		double durationSec = 0.0;
		if (minTime != null && maxTime != null)
		{
			durationSec = Math.max(0.0,
				(maxTime.getEpochSecond() - minTime.getEpochSecond())
					+ (maxTime.getNano() - minTime.getNano()) / 1_000_000_000.0);
		}
		double rateDenomSec = durationSec > 0.001 ? durationSec : 0.0;
		boolean useSampleAlloc = totalSampleAllocEvents > 0;
		long totalAllocBytes = useSampleAlloc ? totalSampleAllocBytes : totalTlabAllocBytes;

		// Ensure "other" appears in the table even if 0 owned plugins or 0 other samples.
		if (!buckets.isEmpty())
		{
			buckets.computeIfAbsent(OTHER_BUCKET, k -> new BucketStats(k, false));
		}

		// Sort buckets: owned plugins first by CPU samples desc (then alloc desc, name asc), "other" last.
		List<BucketStats> ordered = new ArrayList<>(buckets.values());
		ordered.sort((a, b) -> {
			if (a.owned != b.owned)
			{
				return a.owned ? -1 : 1;
			}
			int cmp = Long.compare(b.cpuSamples, a.cpuSamples);
			if (cmp != 0)
			{
				return cmp;
			}
			cmp = Long.compare(b.allocBytes(useSampleAlloc), a.allocBytes(useSampleAlloc));
			if (cmp != 0)
			{
				return cmp;
			}
			return a.name.compareTo(b.name);
		});

		stalls.sort(Comparator.comparingDouble((EdtStall s) -> s.durationMs).reversed());

		// ----- Print report -----
		System.out.println("=== Dev Loader Perf Summary ===");
		System.out.printf(Locale.ROOT, "Recording : %s (%s, %,d CPU samples, %s allocated, %,d events)%n",
			path.getFileName(),
			formatDuration(durationSec),
			totalCpuSamples,
			formatBytes(totalAllocBytes),
			eventCount);
		System.out.printf(Locale.ROOT,
			"Budgets   : client thread <%.1f ms avg / <%.1f ms max per tick | overlay <%.1f ms p95 | EDT stall >%.0f ms%n",
			clientAvgMs, clientMaxMs, overlayP95Ms, edtStallMs);
		if (gcPauseCount > 0)
		{
			System.out.printf(Locale.ROOT, "GC pauses : %,d pauses, %.1f ms total, %.1f ms max%n",
				gcPauseCount, gcPauseTotalMs, gcPauseMaxMs);
		}
		else
		{
			System.out.println("GC pauses : none recorded");
		}
		System.out.println();

		if (ordered.isEmpty())
		{
			System.out.println("No CPU samples, allocations, or EDT stalls were recorded.");
			return;
		}

		int nameWidth = 30;
		for (BucketStats b : ordered)
		{
			String label = displayBucketName(b);
			if (label.length() > nameWidth)
			{
				nameWidth = label.length();
			}
		}

		double ticks = durationSec > 0 ? Math.max(durationSec / TICK_SECONDS, 1.0) : 0.0;
		List<String> clientOverBudget = new ArrayList<>();

		System.out.printf(Locale.ROOT, "Per-plugin breakdown (prefix: %s.*):%n", packagePrefix);
		String headerFmt = "  %-" + nameWidth + "s  %9s  %8s  %12s  %12s  %11s  %10s%n";
		System.out.printf(Locale.ROOT, headerFmt,
			"Plugin", "CPU Share", "Samples", "Client Est", "Alloc Rate", "Alloc Share", "EDT Stalls");
		System.out.printf(Locale.ROOT, headerFmt,
			repeat('-', nameWidth), "---------", "--------", "------------", "------------", "-----------", "----------");

		for (BucketStats b : ordered)
		{
			String cpuShare = totalCpuSamples > 0
				? String.format(Locale.ROOT, "%.1f%%", 100.0 * b.cpuSamples / totalCpuSamples)
				: "0.0%";
			long alloc = b.allocBytes(useSampleAlloc);
			String allocRate = rateDenomSec > 0 ? formatRate(alloc / rateDenomSec) : formatBytes(alloc);
			String allocShare = totalAllocBytes > 0
				? String.format(Locale.ROOT, "%.1f%%", 100.0 * alloc / totalAllocBytes)
				: "0.0%";

			String clientEst = "-";
			if (totalClientSamples > 0 && ticks > 0)
			{
				double estMs = (b.clientSamples * samplePeriodMs) / ticks;
				boolean over = b.owned && b.clientSamples >= 5 && estMs > clientAvgMs;
				if (over)
				{
					clientOverBudget.add(b.name + String.format(Locale.ROOT, " (~%.1f ms/tk)", estMs));
					clientEst = String.format(Locale.ROOT, "~%.1fms OVER", estMs);
				}
				else
				{
					clientEst = String.format(Locale.ROOT, "~%.2f ms/tk", estMs);
				}
			}

			String stallCol = b.edtStalls > 0 ? (b.edtStalls + " OVER") : "0";
			System.out.printf(Locale.ROOT, "  %-" + nameWidth + "s  %9s  %8d  %12s  %12s  %11s  %10s%n",
				displayBucketName(b), cpuShare, b.cpuSamples, clientEst, allocRate, allocShare, stallCol);
		}
		System.out.println();

		System.out.printf(Locale.ROOT, "Top %d hot methods per plugin:%n", topN);
		boolean anyMethods = false;
		for (BucketStats b : ordered)
		{
			if (b.methodSamples.isEmpty())
			{
				continue;
			}
			anyMethods = true;
			String cpuShare = totalCpuSamples > 0
				? String.format(Locale.ROOT, "%.1f%%", 100.0 * b.cpuSamples / totalCpuSamples)
				: "0.0%";
			long alloc = b.allocBytes(useSampleAlloc);
			String allocRate = rateDenomSec > 0 ? formatRate(alloc / rateDenomSec) : formatBytes(alloc);
			System.out.printf(Locale.ROOT, "  %s (%s CPU, %s):%n", displayBucketName(b), cpuShare, allocRate);

			List<Map.Entry<String, Long>> methods = new ArrayList<>(b.methodSamples.entrySet());
			methods.sort((x, y) -> {
				int c = Long.compare(y.getValue(), x.getValue());
				return c != 0 ? c : x.getKey().compareTo(y.getKey());
			});
			int limit = Math.min(topN, methods.size());
			for (int i = 0; i < limit; i++)
			{
				Map.Entry<String, Long> m = methods.get(i);
				double pct = totalCpuSamples > 0 ? 100.0 * m.getValue() / totalCpuSamples : 0.0;
				System.out.printf(Locale.ROOT, "    %d. %-52s %5.1f%%  (%,d samples)%n",
					i + 1, truncateMiddle(m.getKey(), 52), pct, m.getValue());
			}
		}
		if (!anyMethods)
		{
			System.out.println("  (no CPU samples recorded)");
		}

		if (!otherAreaSamples.isEmpty())
		{
			System.out.println();
			System.out.println("Other code breakdown (non-owned plugins / RuneLite / game):");
			List<Map.Entry<String, Long>> areas = new ArrayList<>(otherAreaSamples.entrySet());
			areas.sort((x, y) -> {
				int c = Long.compare(y.getValue(), x.getValue());
				return c != 0 ? c : x.getKey().compareTo(y.getKey());
			});
			int limit = Math.min(topN, areas.size());
			for (int i = 0; i < limit; i++)
			{
				Map.Entry<String, Long> a = areas.get(i);
				double pct = totalCpuSamples > 0 ? 100.0 * a.getValue() / totalCpuSamples : 0.0;
				System.out.printf(Locale.ROOT, "    %-55s %5.1f%%  (%,d samples)%n",
					truncateMiddle(a.getKey(), 55), pct, a.getValue());
			}
		}

		System.out.println();
		System.out.printf(Locale.ROOT, "EDT stalls (>%.0f ms):%n", edtStallMs);
		if (stalls.isEmpty())
		{
			System.out.println("  none");
		}
		else
		{
			int limit = Math.min(MAX_STALLS_PRINTED, stalls.size());
			for (int i = 0; i < limit; i++)
			{
				EdtStall s = stalls.get(i);
				System.out.printf(Locale.ROOT, "  %2d. %6.0f ms  [%-13s]  %s%n",
					i + 1, s.durationMs, s.cause, s.owned ? s.owner : "other (RuneLite/game/3p)");
				if (s.stackLines.isEmpty())
				{
					System.out.printf(Locale.ROOT, "      at %s%n", s.topFrame);
				}
				else
				{
					for (String frameLine : s.stackLines)
					{
						System.out.printf(Locale.ROOT, "      at %s%n", frameLine);
					}
				}
			}
			if (stalls.size() > limit)
			{
				System.out.printf(Locale.ROOT, "  ... and %d more stall(s)%n", stalls.size() - limit);
			}
		}

		System.out.println();
		if (stalls.isEmpty() && clientOverBudget.isEmpty())
		{
			System.out.printf(Locale.ROOT, "Budget verdict: PASS (no EDT stalls >%.0f ms; no plugin est >%.1f ms/tick on Client thread).%n",
				edtStallMs, clientAvgMs);
		}
		else
		{
			List<String> issues = new ArrayList<>();
			if (!stalls.isEmpty())
			{
				long ownedStalls = 0;
				for (EdtStall s : stalls)
				{
					if (s.owned)
					{
						ownedStalls++;
					}
				}
				issues.add(String.format(Locale.ROOT, "%d EDT stall(s) >%.0f ms (%d in owned plugins)",
					stalls.size(), edtStallMs, ownedStalls));
			}
			if (!clientOverBudget.isEmpty())
			{
				issues.add(String.format(Locale.ROOT, "Client thread est >%.1f ms/tick: %s",
					clientAvgMs, String.join(", ", clientOverBudget)));
			}
			System.out.println("Budget verdict: OVER BUDGET - " + String.join("; ", issues) + ".");
		}
	}

	private static void detectEdtCpuBursts(List<EdtSample> samples, double samplePeriodMs, double edtStallMs,
		Map<String, BucketStats> buckets, List<EdtStall> stalls)
	{
		if (samples.size() < 2)
		{
			return;
		}
		samples.sort(Comparator.comparingLong(s -> s.startNanos));
		long maxGapNanos = (long) (Math.max(samplePeriodMs * 4.0, 50.0) * 1_000_000.0);

		int start = 0;
		for (int i = 1; i <= samples.size(); i++)
		{
			boolean breakRun = (i == samples.size())
				|| (samples.get(i).startNanos - samples.get(i - 1).startNanos > maxGapNanos);
			if (!breakRun)
			{
				continue;
			}
			int runLen = i - start;
			if (runLen >= 2)
			{
				EdtSample first = samples.get(start);
				EdtSample last = samples.get(i - 1);
				double spanMs = (last.startNanos - first.startNanos) / 1_000_000.0 + samplePeriodMs;
				if (spanMs >= edtStallMs)
				{
					// Pick the dominant bucket in this burst (prefer owned on ties).
					Map<String, Integer> counts = new LinkedHashMap<>();
					Map<String, Boolean> isOwned = new HashMap<>();
					for (int j = start; j < i; j++)
					{
						Attribution a = samples.get(j).attr;
						counts.merge(a.bucket, 1, Integer::sum);
						isOwned.put(a.bucket, a.owned);
					}
					String winner = null;
					int bestCount = -1;
					boolean winnerOwned = false;
					for (Map.Entry<String, Integer> e : counts.entrySet())
					{
						boolean owned = Boolean.TRUE.equals(isOwned.get(e.getKey()));
						int c = e.getValue();
						if (c > bestCount || (c == bestCount && owned && !winnerOwned))
						{
							winner = e.getKey();
							bestCount = c;
							winnerOwned = owned;
						}
					}

					// Pick the most frequent stack representative for the winner.
					Map<String, Integer> frameCounts = new HashMap<>();
					Map<String, EdtSample> repByFrame = new HashMap<>();
					for (int j = start; j < i; j++)
					{
						EdtSample s = samples.get(j);
						if (winner.equals(s.attr.bucket))
						{
							frameCounts.merge(s.attr.topFrame, 1, Integer::sum);
							repByFrame.putIfAbsent(s.attr.topFrame, s);
						}
					}
					EdtSample rep = first;
					int bestFrame = -1;
					for (Map.Entry<String, Integer> e : frameCounts.entrySet())
					{
						if (e.getValue() > bestFrame)
						{
							bestFrame = e.getValue();
							rep = repByFrame.get(e.getKey());
						}
					}

					final boolean isWinnerOwned = winnerOwned;
					BucketStats b = buckets.computeIfAbsent(winner, k -> new BucketStats(k, isWinnerOwned));
					b.edtStalls++;
					stalls.add(new EdtStall(
						first.startTime,
						spanMs,
						"cpu-burst",
						winner,
						winnerOwned,
						rep.attr.topFrame,
						rep.stackLines));
				}
			}
			start = i;
		}
	}

	private static Attribution attribute(RecordedStackTrace stack, String packagePrefix, String prefixDot)
	{
		if (stack == null || stack.getFrames().isEmpty())
		{
			return new Attribution(OTHER_BUCKET, false, "<no stack>", "<no stack>", "unknown");
		}
		List<RecordedFrame> frames = stack.getFrames();
		for (RecordedFrame frame : frames)
		{
			RecordedMethod m = frame.getMethod();
			if (m == null || m.getType() == null)
			{
				continue;
			}
			String cls = normalizeClassName(m.getType().getName());
			if (cls.startsWith(prefixDot))
			{
				String rest = cls.substring(prefixDot.length());
				int dot = rest.indexOf('.');
				String bucket;
				String relMethod;
				if (dot > 0)
				{
					bucket = prefixDot + rest.substring(0, dot);
					relMethod = rest.substring(dot + 1) + "." + m.getName();
				}
				else
				{
					bucket = packagePrefix;
					relMethod = rest + "." + m.getName();
				}
				return new Attribution(bucket, true, relMethod, formatFrame(frame), null);
			}
		}

		RecordedFrame top = frames.get(0);
		String method = formatClassMethod(top);
		String area = classifyOtherArea(frames);
		return new Attribution(OTHER_BUCKET, false, method, formatFrame(top), area);
	}

	private static String classifyOtherArea(List<RecordedFrame> frames)
	{
		for (RecordedFrame frame : frames)
		{
			RecordedMethod m = frame.getMethod();
			if (m == null || m.getType() == null)
			{
				continue;
			}
			String cls = normalizeClassName(m.getType().getName());
			if (isJdkClass(cls))
			{
				continue;
			}
			if (cls.startsWith("net.runelite.client.plugins."))
			{
				String rest = cls.substring("net.runelite.client.plugins.".length());
				int dot = rest.indexOf('.');
				return dot > 0
					? "net.runelite.client.plugins." + rest.substring(0, dot)
					: "net.runelite.client.plugins";
			}
			if (cls.startsWith("net.runelite.client."))
			{
				String rest = cls.substring("net.runelite.client.".length());
				int dot = rest.indexOf('.');
				return dot > 0
					? "net.runelite.client." + rest.substring(0, dot)
					: "net.runelite.client";
			}
			if (cls.startsWith("net.runelite."))
			{
				String rest = cls.substring("net.runelite.".length());
				int dot = rest.indexOf('.');
				return dot > 0 ? "net.runelite." + rest.substring(0, dot) : "net.runelite";
			}
			if (cls.indexOf('.') < 0)
			{
				return "osrs-client (default package)";
			}
			return packagePrefixSegments(cls, 3);
		}
		return "jdk / swing / jvm";
	}

	private static boolean isJdkClass(String cls)
	{
		return cls.startsWith("java.")
			|| cls.startsWith("javax.")
			|| cls.startsWith("jdk.")
			|| cls.startsWith("sun.")
			|| cls.startsWith("com.sun.")
			|| cls.startsWith("apple.");
	}

	private static String packagePrefixSegments(String cls, int maxSegments)
	{
		int lastDot = cls.lastIndexOf('.');
		if (lastDot <= 0)
		{
			return cls;
		}
		String pkg = cls.substring(0, lastDot);
		int pos = -1;
		int count = 0;
		while (count < maxSegments)
		{
			int next = pkg.indexOf('.', pos + 1);
			if (next < 0)
			{
				return pkg;
			}
			pos = next;
			count++;
		}
		return pkg.substring(0, pos);
	}

	private static boolean isIdleEdtStack(RecordedStackTrace stack)
	{
		if (stack == null)
		{
			return false;
		}
		for (RecordedFrame frame : stack.getFrames())
		{
			RecordedMethod m = frame.getMethod();
			if (m == null || m.getType() == null)
			{
				continue;
			}
			String cls = normalizeClassName(m.getType().getName());
			String name = m.getName();
			if ("java.awt.EventQueue".equals(cls) && name != null && name.startsWith("getNextEvent"))
			{
				return true;
			}
		}
		return false;
	}

	private static List<String> previewStack(RecordedStackTrace stack, String ownedPrefixDot)
	{
		if (stack == null || stack.getFrames().isEmpty())
		{
			return Collections.emptyList();
		}
		List<RecordedFrame> frames = stack.getFrames();
		int startIdx = 0;
		if (ownedPrefixDot != null)
		{
			for (int i = 0; i < frames.size(); i++)
			{
				RecordedMethod m = frames.get(i).getMethod();
				if (m != null && m.getType() != null
					&& normalizeClassName(m.getType().getName()).startsWith(ownedPrefixDot))
				{
					startIdx = i;
					break;
				}
			}
		}
		List<String> lines = new ArrayList<>(STALL_STACK_LINES);
		// Always show the leaf frame first if the owned plugin frame is below JDK code.
		if (startIdx > 0)
		{
			lines.add(formatFrame(frames.get(startIdx)) + "  [plugin entry]");
		}
		int end = Math.min(frames.size(), STALL_STACK_LINES);
		for (int i = 0; i < end && lines.size() < STALL_STACK_LINES; i++)
		{
			if (i == startIdx && startIdx > 0)
			{
				continue;
			}
			lines.add(formatFrame(frames.get(i)));
		}
		return lines;
	}

	private static String blockingCause(String typeName)
	{
		switch (typeName)
		{
			case "jdk.JavaMonitorEnter":
				return "monitor-block";
			case "jdk.JavaMonitorWait":
				return "monitor-wait";
			case "jdk.ThreadSleep":
				return "sleep";
			case "jdk.ThreadPark":
				return "park";
			case "jdk.SocketRead":
			case "jdk.SocketWrite":
				return "socket-io";
			case "jdk.FileRead":
			case "jdk.FileWrite":
				return "file-io";
			default:
				return null;
		}
	}

	private static boolean isEdt(String threadName)
	{
		return threadName != null && threadName.startsWith("AWT-EventQueue");
	}

	private static boolean isClientThread(String threadName)
	{
		return "Client".equals(threadName);
	}

	private static String displayBucketName(BucketStats b)
	{
		return b.owned ? b.name : "other (RuneLite/game/3p)";
	}

	private static String normalizeClassName(String raw)
	{
		return raw == null ? "<unknown>" : raw.replace('/', '.');
	}

	private static String formatClassMethod(RecordedFrame frame)
	{
		RecordedMethod m = frame.getMethod();
		if (m == null)
		{
			return "<unknown>";
		}
		RecordedClass type = m.getType();
		String cls = type != null ? normalizeClassName(type.getName()) : "<unknown>";
		return cls + "." + m.getName();
	}

	private static String formatFrame(RecordedFrame frame)
	{
		String cm = formatClassMethod(frame);
		int line = frame.getLineNumber();
		if (line > 0)
		{
			return cm + "(line " + line + ")";
		}
		return cm + "()";
	}

	private static RecordedThread safeThread(RecordedEvent ev, String field)
	{
		try
		{
			return ev.hasField(field) ? ev.getThread(field) : null;
		}
		catch (RuntimeException e)
		{
			return null;
		}
	}

	private static String safeString(RecordedEvent ev, String field)
	{
		try
		{
			return ev.hasField(field) ? ev.getString(field) : null;
		}
		catch (RuntimeException e)
		{
			return null;
		}
	}

	private static long safeLong(RecordedEvent ev, String field)
	{
		try
		{
			return ev.hasField(field) ? ev.getLong(field) : 0L;
		}
		catch (RuntimeException e)
		{
			return 0L;
		}
	}

	private static double parsePeriodMs(String raw)
	{
		if (raw == null)
		{
			return -1;
		}
		String s = raw.trim().toLowerCase(Locale.ROOT);
		try
		{
			if (s.endsWith("ms"))
			{
				return Double.parseDouble(s.substring(0, s.length() - 2).trim());
			}
			if (s.endsWith("us"))
			{
				return Double.parseDouble(s.substring(0, s.length() - 2).trim()) / 1000.0;
			}
			if (s.endsWith("ns"))
			{
				return Double.parseDouble(s.substring(0, s.length() - 2).trim()) / 1_000_000.0;
			}
			if (s.endsWith("s"))
			{
				return Double.parseDouble(s.substring(0, s.length() - 1).trim()) * 1000.0;
			}
		}
		catch (NumberFormatException ignored)
		{
			return -1;
		}
		return -1;
	}

	private static String formatDuration(double seconds)
	{
		if (seconds < 1.0)
		{
			return String.format(Locale.ROOT, "%.0f ms", seconds * 1000.0);
		}
		long total = Math.round(seconds);
		long h = total / 3600;
		long m = (total % 3600) / 60;
		long s = total % 60;
		if (h > 0)
		{
			return String.format(Locale.ROOT, "%dh %02dm %02ds", h, m, s);
		}
		if (m > 0)
		{
			return String.format(Locale.ROOT, "%dm %02ds", m, s);
		}
		return String.format(Locale.ROOT, "%.1fs", seconds);
	}

	private static String formatBytes(long bytes)
	{
		if (bytes < 1024)
		{
			return bytes + " B";
		}
		double kb = bytes / 1024.0;
		if (kb < 1024.0)
		{
			return String.format(Locale.ROOT, "%.1f KB", kb);
		}
		double mb = kb / 1024.0;
		if (mb < 1024.0)
		{
			return String.format(Locale.ROOT, "%.2f MB", mb);
		}
		return String.format(Locale.ROOT, "%.2f GB", mb / 1024.0);
	}

	private static String formatRate(double bytesPerSec)
	{
		if (bytesPerSec < 1024.0)
		{
			return String.format(Locale.ROOT, "%.0f B/s", bytesPerSec);
		}
		double kb = bytesPerSec / 1024.0;
		if (kb < 1024.0)
		{
			return String.format(Locale.ROOT, "%.1f KB/s", kb);
		}
		double mb = kb / 1024.0;
		if (mb < 1024.0)
		{
			return String.format(Locale.ROOT, "%.2f MB/s", mb);
		}
		return String.format(Locale.ROOT, "%.2f GB/s", mb / 1024.0);
	}

	private static String truncateMiddle(String s, int max)
	{
		if (s.length() <= max)
		{
			return s;
		}
		int keep = (max - 3) / 2;
		return s.substring(0, keep) + "..." + s.substring(s.length() - (max - 3 - keep));
	}

	private static String repeat(char c, int count)
	{
		StringBuilder sb = new StringBuilder(count);
		for (int i = 0; i < count; i++)
		{
			sb.append(c);
		}
		return sb.toString();
	}

	private static String requireArg(String[] args, int idx, String flag)
	{
		if (idx >= args.length)
		{
			die(flag + " requires a value");
		}
		return args[idx];
	}

	private static double parsePositiveDouble(String raw, String flag)
	{
		try
		{
			double v = Double.parseDouble(raw);
			if (v <= 0)
			{
				die(flag + " must be > 0: " + raw);
			}
			return v;
		}
		catch (NumberFormatException e)
		{
			die(flag + " is not a number: " + raw);
			return 0;
		}
	}

	private static void printUsage()
	{
		System.out.println("Usage: JfrSummary <recording.jfr> [--package-prefix com.vinnyvangogh] [--edt-stall-ms 100] [--top 5]");
	}

	private static void die(String msg)
	{
		System.err.println("perf-summary: " + msg);
		System.exit(1);
	}
}
