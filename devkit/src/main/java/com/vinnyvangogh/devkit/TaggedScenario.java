package com.vinnyvangogh.devkit;

/** A parsed scenario tagged with the owning plugin's slug and display name. */
public final class TaggedScenario
{
	public final String pluginSlug;
	public final String pluginName;
	public final String fileName;
	public final ScenarioDefinition scenario;

	public TaggedScenario(String pluginSlug, String pluginName, String fileName, ScenarioDefinition scenario)
	{
		this.pluginSlug = pluginSlug;
		this.pluginName = pluginName;
		this.fileName = fileName;
		this.scenario = scenario;
	}

	public String id()
	{
		return pluginSlug + "/" + fileName;
	}

	@Override
	public String toString()
	{
		return scenario.name;
	}
}
