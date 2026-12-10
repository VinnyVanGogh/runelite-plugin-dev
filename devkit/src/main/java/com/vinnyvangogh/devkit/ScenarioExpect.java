package com.vinnyvangogh.devkit;

/** One assertion evaluated against a named probe after a step or scenario runs. */
public final class ScenarioExpect
{
	public final int number;
	public final String probe;
	public final String contains;
	public final String absent;
	public final Integer count;

	public ScenarioExpect(int number, String probe, String contains, String absent, Integer count)
	{
		this.number = number;
		this.probe = probe;
		this.contains = contains;
		this.absent = absent;
		this.count = count;
	}

	public String describeExpected()
	{
		if (contains != null)
		{
			return "probe '" + probe + "' contains '" + contains + "'";
		}
		if (absent != null)
		{
			return "probe '" + probe + "' omits '" + absent + "'";
		}
		return "probe '" + probe + "' count == " + count;
	}
}
