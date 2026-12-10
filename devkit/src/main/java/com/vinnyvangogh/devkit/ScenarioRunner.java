package com.vinnyvangogh.devkit;

import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.function.Consumer;
import java.util.function.Supplier;

/**
 * Executes steps of the currently selected scenario in ScenarioPanelModel, updating step
 * highlight state, pass/fail outcomes with expected vs actual, and the in-game overlay snapshot.
 */
public final class ScenarioRunner
{
	@FunctionalInterface
	public interface StepDispatcher
	{
		void dispatch(TaggedScenario scenario, ScenarioPanelModel.TargetMode mode, Object event);
	}

	private final ScenarioPanelModel model;
	private final EventRegistry registry;
	private final StepDispatcher dispatcher;
	private final Supplier<Map<String, List<String>>> probeSupplier;
	private final Consumer<DevKitOverlaySnapshot> overlaySink;
	private final Consumer<String> logSink;
	private final List<String> injectedEventLog = new ArrayList<>();
	private boolean liveMode = true;

	public ScenarioRunner(
		ScenarioPanelModel model,
		EventRegistry registry,
		StepDispatcher dispatcher,
		Supplier<Map<String, List<String>>> probeSupplier,
		Consumer<DevKitOverlaySnapshot> overlaySink,
		Consumer<String> logSink)
	{
		this.model = model;
		this.registry = registry;
		this.dispatcher = dispatcher;
		this.probeSupplier = probeSupplier == null ? Collections::emptyMap : probeSupplier;
		this.overlaySink = overlaySink == null ? snap ->
		{
		} : overlaySink;
		this.logSink = logSink == null ? line ->
		{
		} : logSink;
	}

	public ScenarioRunner liveMode(boolean live)
	{
		this.liveMode = live;
		return this;
	}

	public ScenarioPanelModel.StepOutcome runNextStep()
	{
		TaggedScenario current = model.selected();
		if (current == null || !model.hasNextStep())
		{
			return null;
		}
		int idx = model.nextStepIndex();
		ScenarioStep step = current.scenario.steps.get(idx);
		model.beginStep(idx);
		publishOverlay();

		EventRegistry.KindSpec spec = registry.spec(step.kind);
		if (liveMode && spec.isHeadlessOnly())
		{
			return finishSkipped(idx, step, spec.headlessReason);
		}
		ScenarioPanelModel.StepOutcome outcome = executeStep(current, idx, step);
		if (!model.hasNextStep())
		{
			evaluateScenarioExpectations(current);
		}
		publishOverlay();
		return outcome;
	}

	public void reset()
	{
		injectedEventLog.clear();
		model.resetRun();
		overlaySink.accept(DevKitOverlaySnapshot.IDLE);
	}

	public List<String> injectedEvents()
	{
		return Collections.unmodifiableList(injectedEventLog);
	}

	public void publishOverlay()
	{
		overlaySink.accept(model.buildOverlaySnapshot(DryRunLog.shared().isEnabled()));
	}

	private ScenarioPanelModel.StepOutcome finishSkipped(int idx, ScenarioStep step, String reason)
	{
		String msg = "headless only: " + reason;
		model.finishStep(idx, ScenarioPanelModel.StepStatus.SKIPPED, msg, "", "");
		logSink.accept(step.summary() + " -> skipped (" + msg + ")");
		if (!model.hasNextStep())
		{
			evaluateScenarioExpectations(model.selected());
		}
		publishOverlay();
		return model.stepOutcomes().get(idx);
	}

	private ScenarioPanelModel.StepOutcome executeStep(TaggedScenario current, int idx, ScenarioStep step)
	{
		try
		{
			Object event = registry.buildEvent(step);
			dispatcher.dispatch(current, model.targetMode(), event);
			String eventName = event.getClass().getSimpleName();
			injectedEventLog.add(eventName + ": " + step.summary());
			return checkInlineExpectation(idx, step, eventName);
		}
		catch (RuntimeException ex)
		{
			String expected = "deliver " + step.kind + " to " + targetLabel(current);
			String actual = ex.getMessage() == null ? ex.toString() : ex.getMessage();
			model.finishStep(idx, ScenarioPanelModel.StepStatus.FAILED, "dispatch error", expected, actual);
			logSink.accept("[FAIL] " + step.summary() + " | Expected: " + expected + " | Actual: " + actual);
			return model.stepOutcomes().get(idx);
		}
	}

	private ScenarioPanelModel.StepOutcome checkInlineExpectation(int idx, ScenarioStep step, String eventName)
	{
		if (step.expect == null)
		{
			model.finishStep(idx, ScenarioPanelModel.StepStatus.PASSED, "posted " + eventName, "", "");
			logSink.accept("[PASS] " + step.summary() + " -> posted " + eventName);
			return model.stepOutcomes().get(idx);
		}
		ExpectEvaluator.CheckResult check = ExpectEvaluator.evaluate(step.expect, mergedProbes());
		ScenarioPanelModel.StepStatus status = check.passed
			? ScenarioPanelModel.StepStatus.PASSED
			: ScenarioPanelModel.StepStatus.FAILED;
		model.finishStep(idx, status, "posted " + eventName, check.expected, check.actual);
		logSink.accept(check.format());
		return model.stepOutcomes().get(idx);
	}

	private void evaluateScenarioExpectations(TaggedScenario current)
	{
		if (current == null || current.scenario.expectations.isEmpty())
		{
			return;
		}
		List<ExpectEvaluator.CheckResult> results = ExpectEvaluator.evaluateAll(
			current.scenario.expectations,
			mergedProbes());
		model.setExpectationResults(results);
		for (ExpectEvaluator.CheckResult result : results)
		{
			logSink.accept(result.format());
		}
	}

	private Map<String, List<String>> mergedProbes()
	{
		Map<String, List<String>> merged = new LinkedHashMap<>();
		Map<String, List<String>> external = probeSupplier.get();
		if (external != null)
		{
			merged.putAll(external);
		}
		List<String> dryLines = DryRunLog.shared().formattedLines();
		merged.putIfAbsent("events", new ArrayList<>(injectedEventLog));
		merged.putIfAbsent("dryRun", dryLines);
		merged.putIfAbsent("webhook", dryLines);
		merged.putIfAbsent("discord", dryLines);
		return merged;
	}

	private String targetLabel(TaggedScenario current)
	{
		if (model.targetMode() == ScenarioPanelModel.TargetMode.ALL_PLUGINS)
		{
			return "All plugins";
		}
		return current.pluginName;
	}
}
