package com.vinnyvangogh.gim;

public final class GroupPanel
{
	public static volatile long sink;
	public static volatile Object keepAlive;

	public static void refreshMembers(long ms)
	{
		long end = System.nanoTime() + ms * 1_000_000L;
		while (System.nanoTime() < end)
		{
			byte[] buf = new byte[2048];
			keepAlive = buf;
			for (int i = 0; i < 200; i++)
			{
				sink += i;
			}
		}
	}
}
