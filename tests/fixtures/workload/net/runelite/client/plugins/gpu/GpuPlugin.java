package net.runelite.client.plugins.gpu;

import com.vinnyvangogh.combatvitals.CombatVitalsOverlay;
import com.vinnyvangogh.combatvitals.ui.VitalsPanel;
import com.vinnyvangogh.gim.GroupPanel;
import java.nio.file.Paths;
import java.time.Duration;
import jdk.jfr.Recording;

/**
 * Small multi-plugin workload used to record {@code tests/fixtures/sample-session.jfr}
 * and to verify live JFR streaming in {@code tests/perf-summary.test.sh}.
 */
public final class GpuPlugin
{
	public static volatile long sink;
	public static volatile Object keepAlive;

	public static void draw(long ms)
	{
		long end = System.nanoTime() + ms * 1_000_000L;
		while (System.nanoTime() < end)
		{
			byte[] frame = new byte[4096];
			keepAlive = frame;
			for (int i = 0; i < 300; i++)
			{
				sink ^= (i * 13L);
			}
		}
	}

	private static void runWorkload(int rounds) throws InterruptedException
	{
		Thread client = new Thread(() -> {
			for (int r = 0; r < rounds; r++)
			{
				CombatVitalsOverlay.render(160);
				CombatVitalsOverlay.buildSnapshot(80);
				GroupPanel.refreshMembers(100);
				draw(200);
			}
		}, "Client");

		Thread edt = new Thread(() -> {
			try
			{
				Thread.sleep(20);
				VitalsPanel.blockingSync(180);
				Thread.sleep(20);
				VitalsPanel.rebuildAll(220);
			}
			catch (InterruptedException ignored)
			{
			}
		}, "AWT-EventQueue-0");

		client.start();
		edt.start();
		client.join();
		edt.join();
	}

	public static void main(String[] args) throws Exception
	{
		int rounds = 4;
		String outJfr = null;
		for (int i = 0; i < args.length; i++)
		{
			if ("--out".equals(args[i]) && i + 1 < args.length)
			{
				outJfr = args[++i];
			}
			else if (args[i].matches("[0-9]+"))
			{
				rounds = Integer.parseInt(args[i]);
			}
		}

		if (outJfr == null)
		{
			runWorkload(rounds);
			return;
		}

		// Record only profiling events (no host environment variables or process lists).
		try (Recording rec = new Recording())
		{
			rec.enable("jdk.ExecutionSample").withPeriod(Duration.ofMillis(10));
			rec.enable("jdk.ObjectAllocationSample").with("throttle", "300/s").withStackTrace();
			rec.enable("jdk.ThreadSleep").withThreshold(Duration.ofMillis(10)).withStackTrace();
			rec.enable("jdk.JavaMonitorEnter").withThreshold(Duration.ofMillis(10)).withStackTrace();
			rec.enable("jdk.GCPhasePause").withThreshold(Duration.ZERO);
			rec.start();
			runWorkload(rounds);
			rec.stop();
			rec.dump(Paths.get(outJfr));
		}
	}
}
