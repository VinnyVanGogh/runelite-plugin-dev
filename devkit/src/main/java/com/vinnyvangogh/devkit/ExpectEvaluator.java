package com.vinnyvangogh.devkit;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;

/** Evaluates ScenarioExpect checks against recorded probe outputs, reporting expected vs actual. */
public final class ExpectEvaluator
{
	public static final class CheckResult
	{
		public final boolean passed;
		public final String label;
		public final String expected;
		public final String actual;

		public CheckResult(boolean passed, String label, String expected, String actual)
		{
			this.passed = passed;
			this.label = label;
			this.expected = expected;
			this.actual = actual;
		}

		public String format()
		{
			String mark = passed ? "[PASS]" : "[FAIL]";
			if (passed)
			{
				return mark + " " + label + ": " + expected;
			}
			return mark + " " + label + "\n  Expected: " + expected + "\n  Actual: " + actual;
		}
	}

	private ExpectEvaluator()
	{
	}

	public static CheckResult evaluate(ScenarioExpect expect, Map<String, List<String>> probes)
	{
		List<String> lines = probes.getOrDefault(expect.probe, Collections.emptyList());
		String label = "expect " + expect.number + " (" + expect.probe + ")";
		String expected = expect.describeExpected();

		if (expect.contains != null)
		{
			return checkContains(label, expected, expect.contains, lines);
		}
		if (expect.absent != null)
		{
			return checkAbsent(label, expected, expect.absent, lines);
		}
		return checkCount(label, expected, expect.count, lines);
	}

	public static List<CheckResult> evaluateAll(List<ScenarioExpect> expectations, Map<String, List<String>> probes)
	{
		List<CheckResult> results = new ArrayList<>();
		for (ScenarioExpect expect : expectations)
		{
			results.add(evaluate(expect, probes));
		}
		return results;
	}

	private static CheckResult checkContains(String label, String expected, String needle, List<String> lines)
	{
		for (String line : lines)
		{
			if (line != null && line.contains(needle))
			{
				return new CheckResult(true, label, expected, line);
			}
		}
		return new CheckResult(false, label, expected, describeActualLines(lines));
	}

	private static CheckResult checkAbsent(String label, String expected, String forbidden, List<String> lines)
	{
		for (String line : lines)
		{
			if (line != null && line.contains(forbidden))
			{
				return new CheckResult(false, label, expected, "found forbidden text in: " + line);
			}
		}
		return new CheckResult(true, label, expected, describeActualLines(lines));
	}

	private static CheckResult checkCount(String label, String expected, int want, List<String> lines)
	{
		int got = lines.size();
		String actual = "count == " + got + " " + describeActualLines(lines);
		return new CheckResult(got == want, label, expected, actual);
	}

	private static String describeActualLines(List<String> lines)
	{
		if (lines.isEmpty())
		{
			return "(no lines recorded)";
		}
		return "[" + String.join("; ", lines) + "]";
	}
}
