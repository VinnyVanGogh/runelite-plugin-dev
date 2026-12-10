package com.vinnyvangogh.devkit;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import org.junit.Test;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

/** Unit tests for ExpectEvaluator contains, absent, and count checks with expected vs actual text. */
public class ExpectEvaluatorTest
{
	@Test
	public void evaluatesContainsAbsentAndCountWithExpectedVsActual()
	{
		Map<String, List<String>> probes = Collections.singletonMap(
			"storage.log",
			Arrays.asList("GIM1 deposited 50K Coins", "Member 1 took 14 Super restore(4)"));

		ExpectEvaluator.CheckResult passContains = ExpectEvaluator.evaluate(
			new ScenarioExpect(1, "storage.log", "50K Coins", null, null), probes);
		assertTrue(passContains.passed);
		assertTrue(passContains.format().startsWith("[PASS]"));

		ExpectEvaluator.CheckResult failContains = ExpectEvaluator.evaluate(
			new ScenarioExpect(2, "storage.log", "Twisted bow", null, null), probes);
		assertFalse(failContains.passed);
		assertTrue(failContains.expected.contains("Twisted bow"));
		assertTrue(failContains.actual.contains("50K Coins"));
		assertTrue(failContains.format().contains("[FAIL]"));

		ExpectEvaluator.CheckResult passAbsent = ExpectEvaluator.evaluate(
			new ScenarioExpect(3, "storage.log", null, "Shark", null), probes);
		assertTrue(passAbsent.passed);

		ExpectEvaluator.CheckResult failAbsent = ExpectEvaluator.evaluate(
			new ScenarioExpect(4, "storage.log", null, "50K Coins", null), probes);
		assertFalse(failAbsent.passed);
		assertTrue(failAbsent.actual.contains("50K Coins"));

		ExpectEvaluator.CheckResult passCount = ExpectEvaluator.evaluate(
			new ScenarioExpect(5, "storage.log", null, null, 2), probes);
		assertTrue(passCount.passed);

		ExpectEvaluator.CheckResult failCount = ExpectEvaluator.evaluate(
			new ScenarioExpect(6, "storage.log", null, null, 3), probes);
		assertFalse(failCount.passed);
		assertTrue(failCount.expected.contains("count == 3"));
		assertTrue(failCount.actual.contains("count == 2"));
	}

	@Test
	public void missingProbeReportsNoLinesRecorded()
	{
		ExpectEvaluator.CheckResult res = ExpectEvaluator.evaluate(
			new ScenarioExpect(1, "overlay", "Active", null, null),
			Collections.emptyMap());
		assertFalse(res.passed);
		assertTrue(res.actual.contains("no lines recorded"));
	}
}
