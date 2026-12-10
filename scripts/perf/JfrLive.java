import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.Instant;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.LongAdder;
import java.util.stream.Stream;
import jdk.jfr.consumer.EventStream;
import jdk.jfr.consumer.RecordedFrame;
import jdk.jfr.consumer.RecordedMethod;
import jdk.jfr.consumer.RecordedStackTrace;

/**
 * Live JFR stream watcher for {@code scripts/dev-loader.sh --perf-live}.
 *
 * <p>Tails the JFR disk repository configured on the RuneLite dev client JVM
 * and prints one compact line per interval (default 60 s) with per-plugin CPU
 * sample share. Requires JDK 14+ (JEP 349).
 */
public final class JfrLive
{
	private static final String OTHER_BUCKET = "other";
	private static final DateTimeFormatter CLOCK = DateTimeFormatter.ofPattern("HH:mm:ss");

	public static void main(String[] args) throws Exception
	{
		String repoArg = null;
		int intervalSec = 60;
		String packagePrefix = "com.vinnyvangogh";

		for (int i = 0; i < args.length; i++)
		{
			String a = args[i];
			switch (a)
			{
				case "--interval":
					if (++i >= args.length)
					{
						die("--interval requires seconds");
					}
					intervalSec = Integer.parseInt(args[i]);
					if (intervalSec < 1)
					{
						die("--interval must be >= 1");
					}
					break;
				case "--package-prefix":
					if (++i >= args.length)
					{
						die("--package-prefix requires a value");
					}
					packagePrefix = args[i];
					break;
				default:
					if (a.startsWith("-"))
					{
						die("unknown option: " + a);
					}
					repoArg = a;
					break;
			}
		}

		if (repoArg == null)
		{
			die("usage: JfrLive <jfr-repository-dir> [--interval 60] [--package-prefix com.vinnyvangogh]");
		}

		while (packagePrefix.endsWith("."))
		{
			packagePrefix = packagePrefix.substring(0, packagePrefix.length() - 1);
		}
		final String prefixDot = packagePrefix + ".";

		Path baseDir = Paths.get(repoArg);
		Path sessionRepo = waitForSessionSubdir(baseDir);
		if (sessionRepo == null)
		{
			return;
		}

		ConcurrentHashMap<String, LongAdder> counts = new ConcurrentHashMap<>();
		final int interval = intervalSec;

		ScheduledExecutorService timer = Executors.newSingleThreadScheduledExecutor(r -> {
			Thread t = new Thread(r, "dev-loader-perf-live");
			t.setDaemon(true);
			return t;
		});

		timer.scheduleAtFixedRate(() -> printInterval(counts, interval),
			interval, interval, TimeUnit.SECONDS);

		try (EventStream stream = EventStream.openRepository(sessionRepo))
		{
			stream.setStartTime(Instant.EPOCH);
			stream.onEvent("jdk.ExecutionSample", ev -> {
				String bucket = bucketFor(ev.getStackTrace(), prefixDot);
				counts.computeIfAbsent(bucket, k -> new LongAdder()).increment();
			});
			stream.start();
		}
		catch (IOException ignored)
		{
			// The client JVM exited and removed its repository directory.
		}
		finally
		{
			timer.shutdownNow();
		}
	}

	private static Path waitForSessionSubdir(Path baseDir) throws InterruptedException
	{
		while (!Thread.currentThread().isInterrupted())
		{
			if (Files.isDirectory(baseDir))
			{
				try (Stream<Path> entries = Files.list(baseDir))
				{
					Path found = entries.filter(Files::isDirectory).findFirst().orElse(null);
					if (found != null)
					{
						return found;
					}
				}
				catch (IOException ignored)
				{
					// Directory may be disappearing during teardown.
				}
			}
			Thread.sleep(200);
		}
		return null;
	}

	private static void printInterval(ConcurrentHashMap<String, LongAdder> counts, int intervalSec)
	{
		List<Map.Entry<String, Long>> snapshot = new ArrayList<>();
		long total = 0;
		for (Map.Entry<String, LongAdder> e : counts.entrySet())
		{
			long v = e.getValue().sumThenReset();
			if (v > 0)
			{
				total += v;
				snapshot.add(Map.entry(e.getKey(), v));
			}
		}

		String now = LocalTime.now().format(CLOCK);
		if (total == 0)
		{
			System.out.printf(Locale.ROOT, "[%s] perf live (%ds): no CPU samples%n", now, intervalSec);
			System.out.flush();
			return;
		}

		snapshot.sort((a, b) -> {
			boolean aOther = OTHER_BUCKET.equals(a.getKey());
			boolean bOther = OTHER_BUCKET.equals(b.getKey());
			if (aOther != bOther)
			{
				return aOther ? 1 : -1;
			}
			int cmp = Long.compare(b.getValue(), a.getValue());
			return cmp != 0 ? cmp : a.getKey().compareTo(b.getKey());
		});

		StringBuilder line = new StringBuilder();
		line.append(String.format(Locale.ROOT, "[%s] perf live (%ds, %,d samples):", now, intervalSec, total));
		for (int i = 0; i < snapshot.size(); i++)
		{
			Map.Entry<String, Long> e = snapshot.get(i);
			double pct = 100.0 * e.getValue() / total;
			line.append(i == 0 ? " " : " | ");
			line.append(String.format(Locale.ROOT, "%s %.1f%%", e.getKey(), pct));
		}
		System.out.println(line);
		System.out.flush();
	}

	private static String bucketFor(RecordedStackTrace stack, String prefixDot)
	{
		if (stack == null)
		{
			return OTHER_BUCKET;
		}
		for (RecordedFrame frame : stack.getFrames())
		{
			RecordedMethod m = frame.getMethod();
			if (m == null || m.getType() == null)
			{
				continue;
			}
			String cls = m.getType().getName().replace('/', '.');
			if (cls.startsWith(prefixDot))
			{
				String rest = cls.substring(prefixDot.length());
				int dot = rest.indexOf('.');
				return dot > 0 ? rest.substring(0, dot) : rest;
			}
		}
		return OTHER_BUCKET;
	}

	private static void die(String msg)
	{
		System.err.println("perf-live: " + msg);
		System.exit(1);
	}
}
