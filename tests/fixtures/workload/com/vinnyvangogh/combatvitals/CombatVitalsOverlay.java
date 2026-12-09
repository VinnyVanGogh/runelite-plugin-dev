package com.vinnyvangogh.combatvitals;

public final class CombatVitalsOverlay
{
	public static volatile long sink;
	public static volatile Object keepAlive;

	public static void render(long ms)
	{
		long end = System.nanoTime() + ms * 1_000_000L;
		while (System.nanoTime() < end)
		{
			byte[] buf = new byte[8192];
			keepAlive = buf;
			for (int i = 0; i < 400; i++)
			{
				sink ^= (i * 31L);
			}
		}
	}

	public static void buildSnapshot(long ms)
	{
		long end = System.nanoTime() + ms * 1_000_000L;
		while (System.nanoTime() < end)
		{
			StringBuilder sb = new StringBuilder(256);
			for (int i = 0; i < 40; i++)
			{
				sb.append(i);
			}
			keepAlive = sb;
			sink += sb.length();
		}
	}
}
