package com.vinnyvangogh.devkit;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;

/**
 * Pure, Swing-free state model for the Dev Kit Scenarios panel: plugin grouping, text filtering,
 * step highlight state, pass/fail marks with expected vs actual, and overlay snapshot creation.
 */
public final class ScenarioPanelModel
{
	public enum TargetMode
	{
		TARGET_PLUGIN_ONLY("Target plugin only (private bus)"),
		ALL_PLUGINS("All plugins (client bus)");

		public final String label;

		TargetMode(String label)
		{
			this.label = label;
		}

		@Override
		public String toString()
		{
			return label;
		}
	}

	public enum StepStatus
	{
		PENDING("[ ]"),
		RUNNING("[RUN]"),
		PASSED("[PASS]"),
		FAILED("[FAIL]"),
		SKIPPED("[SKIP]");

		public final String tag;

		StepStatus(String tag)
		{
			this.tag = tag;
		}
	}

	public static final class StepOutcome
	{
		public final ScenarioStep step;
		public final StepStatus status;
		public final String detail;
		public final String expected;
		public final String actual;

		public StepOutcome(ScenarioStep step, StepStatus status, String detail, String expected, String actual)
		{
			this.step = step;
			this.status = status;
			this.detail = detail == null ? "" : detail;
			this.expected = expected == null ? "" : expected;
			this.actual = actual == null ? "" : actual;
		}

		public String formatRow()
		{
			StringBuilder sb = new StringBuilder();
			sb.append(status.tag).append(' ').append(step.summary());
			if (!detail.isEmpty())
			{
				sb.append(" (").append(detail).append(')');
			}
			if (status == StepStatus.FAILED)
			{
				sb.append("\n  Expected: ").append(expected);
				sb.append("\n  Actual: ").append(actual);
			}
			return sb.toString();
		}
	}

	private final List<TaggedScenario> allScenarios = new ArrayList<>();
	private final List<StepOutcome> stepOutcomes = new ArrayList<>();
	private final List<ExpectEvaluator.CheckResult> expectationResults = new ArrayList<>();
	private String filterText = "";
	private TaggedScenario selected;
	private TargetMode targetMode = TargetMode.TARGET_PLUGIN_ONLY;
	private boolean recording;
	private int runningStepIndex = -1;
	private int nextStepIndex;
	private int lastInjectedStepIndex = -1;

	public void setScenarios(List<TaggedScenario> loaded)
	{
		allScenarios.clear();
		if (loaded != null)
		{
			allScenarios.addAll(loaded);
		}
		if (selected != null && !containsScenario(selected))
		{
			selected = null;
		}
		if (selected == null && !allScenarios.isEmpty())
		{
			select(allScenarios.get(0));
		}
		else if (selected == null)
		{
			resetRun();
		}
	}

	public List<TaggedScenario> allScenarios()
	{
		return Collections.unmodifiableList(allScenarios);
	}

	public void setFilter(String query)
	{
		filterText = query == null ? "" : query.trim();
	}

	public String filter()
	{
		return filterText;
	}

	/** Filtered scenarios grouped by plugin display name, omitting plugins with zero matches. */
	public Map<String, List<TaggedScenario>> groupedScenarios()
	{
		String needle = filterText.toLowerCase(Locale.ROOT);
		Map<String, List<TaggedScenario>> grouped = new TreeMap<>(String.CASE_INSENSITIVE_ORDER);
		for (TaggedScenario ts : allScenarios)
		{
			if (matchesFilter(ts, needle))
			{
				grouped.computeIfAbsent(ts.pluginName, k -> new ArrayList<>()).add(ts);
			}
		}
		return grouped;
	}

	public void select(TaggedScenario scenario)
	{
		this.selected = scenario;
		resetRun();
	}

	public TaggedScenario selected()
	{
		return selected;
	}

	public TargetMode targetMode()
	{
		return targetMode;
	}

	public void setTargetMode(TargetMode mode)
	{
		this.targetMode = mode == null ? TargetMode.TARGET_PLUGIN_ONLY : mode;
	}

	public boolean isRecording()
	{
		return recording;
	}

	public boolean toggleRecording()
	{
		recording = !recording;
		return recording;
	}

	public int runningStepIndex()
	{
		return runningStepIndex;
	}

	public int nextStepIndex()
	{
		return nextStepIndex;
	}

	public boolean hasNextStep()
	{
		return selected != null && nextStepIndex < selected.scenario.steps.size();
	}

	public List<StepOutcome> stepOutcomes()
	{
		return Collections.unmodifiableList(stepOutcomes);
	}

	public List<ExpectEvaluator.CheckResult> expectationResults()
	{
		return Collections.unmodifiableList(expectationResults);
	}

	public void beginStep(int index)
	{
		if (index < 0 || index >= stepOutcomes.size())
		{
			return;
		}
		ScenarioStep step = stepOutcomes.get(index).step;
		stepOutcomes.set(index, new StepOutcome(step, StepStatus.RUNNING, "injecting", "", ""));
		runningStepIndex = index;
		lastInjectedStepIndex = index;
	}

	public void finishStep(int index, StepStatus status, String detail, String expected, String actual)
	{
		if (index < 0 || index >= stepOutcomes.size())
		{
			return;
		}
		ScenarioStep step = stepOutcomes.get(index).step;
		stepOutcomes.set(index, new StepOutcome(step, status, detail, expected, actual));
		if (runningStepIndex == index)
		{
			runningStepIndex = -1;
		}
		lastInjectedStepIndex = index;
		nextStepIndex = Math.max(nextStepIndex, index + 1);
	}

	public void setExpectationResults(List<ExpectEvaluator.CheckResult> results)
	{
		expectationResults.clear();
		if (results != null)
		{
			expectationResults.addAll(results);
		}
	}

	public void resetRun()
	{
		stepOutcomes.clear();
		expectationResults.clear();
		runningStepIndex = -1;
		nextStepIndex = 0;
		lastInjectedStepIndex = -1;
		if (selected != null)
		{
			for (ScenarioStep step : selected.scenario.steps)
			{
				stepOutcomes.add(new StepOutcome(step, StepStatus.PENDING, "", "", ""));
			}
		}
	}

	public DevKitOverlaySnapshot buildOverlaySnapshot(boolean dryRunEnabled)
	{
		if (selected == null || lastInjectedStepIndex < 0 || lastInjectedStepIndex >= stepOutcomes.size())
		{
			return DevKitOverlaySnapshot.IDLE;
		}
		StepOutcome outcome = stepOutcomes.get(lastInjectedStepIndex);
		int total = stepOutcomes.size();
		String stepLabel = outcome.step.number + "/" + total + " " + outcome.step.kind;
		if (outcome.step.note != null && !outcome.step.note.isEmpty())
		{
			stepLabel += " - " + outcome.step.note;
		}
		String mode = (dryRunEnabled ? "Dry run" : "Live outputs")
			+ " | "
			+ (targetMode == TargetMode.TARGET_PLUGIN_ONLY ? "Private bus" : "All plugins");
		return DevKitOverlaySnapshot.active(
			selected.pluginName,
			selected.scenario.name,
			stepLabel,
			outcome.status.tag,
			mode);
	}

	private boolean containsScenario(TaggedScenario target)
	{
		for (TaggedScenario ts : allScenarios)
		{
			if (ts.id().equals(target.id()))
			{
				return true;
			}
		}
		return false;
	}

	private static boolean matchesFilter(TaggedScenario ts, String needle)
	{
		if (needle.isEmpty() || matchesMetadata(ts, needle))
		{
			return true;
		}
		return matchesAnyStep(ts.scenario.steps, needle);
	}

	private static boolean matchesMetadata(TaggedScenario ts, String needle)
	{
		return containsIgnoreCase(ts.pluginName, needle)
			|| containsIgnoreCase(ts.pluginSlug, needle)
			|| containsIgnoreCase(ts.scenario.name, needle)
			|| containsIgnoreCase(ts.scenario.description, needle);
	}

	private static boolean matchesAnyStep(List<ScenarioStep> steps, String needle)
	{
		for (ScenarioStep step : steps)
		{
			if (containsIgnoreCase(step.kind, needle) || containsIgnoreCase(step.note, needle))
			{
				return true;
			}
		}
		return false;
	}

	private static boolean containsIgnoreCase(String value, String needle)
	{
		return value != null && value.toLowerCase(Locale.ROOT).contains(needle);
	}
}
