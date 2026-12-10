package com.vinnyvangogh.devkit;

import java.util.Collections;
import java.util.List;

/** Parsed scenario: metadata, ordered steps, and scenario-level expectations. */
public final class ScenarioDefinition
{
	public final String source;
	public final String name;
	public final String description;
	public final List<ScenarioStep> steps;
	public final List<ScenarioExpect> expectations;

	public ScenarioDefinition(
		String source,
		String name,
		String description,
		List<ScenarioStep> steps,
		List<ScenarioExpect> expectations)
	{
		this.source = source;
		this.name = name;
		this.description = description == null ? "" : description;
		this.steps = Collections.unmodifiableList(steps);
		this.expectations = Collections.unmodifiableList(expectations);
	}

	@Override
	public String toString()
	{
		return name;
	}
}
