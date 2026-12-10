package com.vinnyvangogh.devkit;

import com.google.gson.Gson;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.Test;
import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

/** Tests ScenarioPanelModel grouping/filtering and ScenarioRunner step highlight + expected vs actual. */
public class ScenarioPanelModelTest
{
	private final EventRegistry registry = EventRegistry.core();
	private final ScenarioLoader loader = new ScenarioLoader(new Gson(), registry);

	private TaggedScenario tagged(String slug, String pluginName, String fileName, String json)
	{
		return new TaggedScenario(slug, pluginName, fileName, loader.parseScenario(json, slug + "/" + fileName));
	}

	@Test
	public void groupsByPluginAndFiltersByNameDescriptionAndStep()
	{
		TaggedScenario bv1 = tagged("bank-views", "Bank Views", "01.json",
			"{\"name\":\"Sort by value\",\"description\":\"GIM1 sorts bank\",\"steps\":["
				+ "{\"kind\":\"widgetLoaded\",\"group\":\"BANK_GROUP\",\"note\":\"open bank\"}]}");
		TaggedScenario bv2 = tagged("bank-views", "Bank Views", "02.json",
			"{\"name\":\"Search filter\",\"steps\":["
				+ "{\"kind\":\"container\",\"id\":\"BANK\",\"items\":{\"SHARK\":12}}]}");
		TaggedScenario gim1 = tagged("group-ironman", "GIM Utilities", "01.json",
			"{\"name\":\"Storage withdraw\",\"description\":\"Member 1 takes potions\",\"steps\":["
				+ "{\"kind\":\"widgetLoaded\",\"group\":\"SHARED_BANK\",\"note\":\"shared storage\"}]}");

		ScenarioPanelModel model = new ScenarioPanelModel();
		model.setScenarios(Arrays.asList(bv1, bv2, gim1));

		Map<String, List<TaggedScenario>> all = model.groupedScenarios();
		assertEquals(2, all.size());
		assertEquals(2, all.get("Bank Views").size());
		assertEquals(1, all.get("GIM Utilities").size());

		model.setFilter("bank views");
		Map<String, List<TaggedScenario>> onlyBv = model.groupedScenarios();
		assertEquals(1, onlyBv.size());
		assertEquals(2, onlyBv.get("Bank Views").size());

		model.setFilter("member 1");
		Map<String, List<TaggedScenario>> byDesc = model.groupedScenarios();
		assertEquals(1, byDesc.size());
		assertTrue(byDesc.containsKey("GIM Utilities"));

		model.setFilter("shared storage");
		Map<String, List<TaggedScenario>> byStepNote = model.groupedScenarios();
		assertEquals(1, byStepNote.size());
		assertTrue(byStepNote.containsKey("GIM Utilities"));

		model.setFilter("");
		assertEquals(2, model.groupedScenarios().size());
	}

	@Test
	public void highlightsRunningStepAndReportsExpectedVsActualOnFailure()
	{
		TaggedScenario scenario = tagged("bank-views", "Bank Views", "check.json",
			"{\"name\":\"Expected check\",\"steps\":["
				+ "{\"kind\":\"chat\",\"type\":\"GAMEMESSAGE\",\"message\":\"GIM1 opens bank\","
				+ "\"expect\":{\"probe\":\"events\",\"contains\":\"ChatMessage\"}},"
				+ "{\"kind\":\"stat\",\"skill\":\"PRAYER\",\"level\":77,"
				+ "\"expect\":{\"probe\":\"panel.status\",\"contains\":\"77 Prayer\"}}],"
				+ "\"expect\":[{\"probe\":\"panel.status\",\"count\":1}]}");

		ScenarioPanelModel model = new ScenarioPanelModel();
		model.setScenarios(Collections.singletonList(scenario));

		Map<String, List<String>> probes = new LinkedHashMap<>();
		probes.put("panel.status", Collections.singletonList("70 Prayer"));

		List<Integer> observedRunningIndices = new ArrayList<>();
		List<DevKitOverlaySnapshot> overlayHistory = new ArrayList<>();
		AtomicInteger dispatched = new AtomicInteger();

		ScenarioRunner runner = new ScenarioRunner(
			model,
			registry,
			(ts, mode, event) ->
			{
				observedRunningIndices.add(model.runningStepIndex());
				assertEquals(ScenarioPanelModel.StepStatus.RUNNING,
					model.stepOutcomes().get(model.runningStepIndex()).status);
				dispatched.incrementAndGet();
			},
			() -> probes,
			overlayHistory::add,
			line ->
			{
			});

		ScenarioPanelModel.StepOutcome first = runner.runNextStep();
		assertEquals(ScenarioPanelModel.StepStatus.PASSED, first.status);
		assertEquals(-1, model.runningStepIndex());

		ScenarioPanelModel.StepOutcome second = runner.runNextStep();
		assertEquals(ScenarioPanelModel.StepStatus.FAILED, second.status);
		assertTrue("expected field mentions probe and text: " + second.expected,
			second.expected.contains("panel.status") && second.expected.contains("77 Prayer"));
		assertTrue("actual field shows observed value: " + second.actual,
			second.actual.contains("70 Prayer"));
		String formatted = second.formatRow();
		assertTrue(formatted, formatted.contains("[FAIL]") && formatted.contains("Expected:") && formatted.contains("Actual:"));

		assertEquals(Arrays.asList(0, 1), observedRunningIndices);
		assertEquals(2, dispatched.get());
		assertEquals(1, model.expectationResults().size());
		assertTrue(model.expectationResults().get(0).passed);

		DevKitOverlaySnapshot latestOverlay = overlayHistory.get(overlayHistory.size() - 1);
		assertTrue(latestOverlay.active);
		assertEquals("Bank Views", latestOverlay.pluginName);
		assertEquals("Expected check", latestOverlay.scenarioName);
		assertTrue(latestOverlay.stepLabel.contains("2/2"));

		runner.reset();
		assertFalse(overlayHistory.get(overlayHistory.size() - 1).active);
		assertEquals(ScenarioPanelModel.StepStatus.PENDING, model.stepOutcomes().get(0).status);
		assertTrue(model.expectationResults().isEmpty());
	}

	@Test
	public void dispatchFailureMarksStepFailedWithExpectedVsActual()
	{
		TaggedScenario scenario = tagged("group-ironman", "GIM Utilities", "fail.json",
			"{\"name\":\"Missing plugin\",\"steps\":[{\"kind\":\"chat\",\"type\":\"GAMEMESSAGE\",\"message\":\"hi\"}]}");

		ScenarioPanelModel model = new ScenarioPanelModel();
		model.setScenarios(Collections.singletonList(scenario));

		ScenarioRunner runner = new ScenarioRunner(
			model,
			registry,
			(ts, mode, event) ->
			{
				throw new DevKitException("target plugin 'GIM Utilities' is not running");
			},
			Collections::emptyMap,
			snap ->
			{
			},
			line ->
			{
			});

		ScenarioPanelModel.StepOutcome outcome = runner.runNextStep();
		assertEquals(ScenarioPanelModel.StepStatus.FAILED, outcome.status);
		assertTrue(outcome.expected, outcome.expected.contains("GIM Utilities"));
		assertTrue(outcome.actual, outcome.actual.contains("not running"));
	}
}
