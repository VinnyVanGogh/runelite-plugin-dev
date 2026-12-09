package com.vinnyvangogh.combatvitals.ui;

public final class VitalsPanel
{
	public static volatile long sink;

	public static void rebuildAll(long ms)
	{
		long end = System.nanoTime() + ms * 1_000_000L;
		while (System.nanoTime() < end)
		{
			for (int i = 0; i < 500; i++)
			{
				sink += (i * 17L);
			}
		}
	}

	public static void blockingSync(long ms) throws InterruptedException
	{
		Thread.sleep(ms);
	}
}
