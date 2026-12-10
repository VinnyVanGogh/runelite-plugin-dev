package com.vinnyvangogh.devkit;

/** Immutable state rendered by DevKitOverlay on the game canvas. */
public final class DevKitOverlaySnapshot
{
	public static final DevKitOverlaySnapshot IDLE = new DevKitOverlaySnapshot(false, "", "", "", "", "");

	public final boolean active;
	public final String pluginName;
	public final String scenarioName;
	public final String stepLabel;
	public final String statusTag;
	public final String modeLabel;

	public DevKitOverlaySnapshot(
		boolean active,
		String pluginName,
		String scenarioName,
		String stepLabel,
		String statusTag,
		String modeLabel)
	{
		this.active = active;
		this.pluginName = pluginName == null ? "" : pluginName;
		this.scenarioName = scenarioName == null ? "" : scenarioName;
		this.stepLabel = stepLabel == null ? "" : stepLabel;
		this.statusTag = statusTag == null ? "" : statusTag;
		this.modeLabel = modeLabel == null ? "" : modeLabel;
	}

	public static DevKitOverlaySnapshot active(
		String pluginName,
		String scenarioName,
		String stepLabel,
		String statusTag,
		String modeLabel)
	{
		return new DevKitOverlaySnapshot(true, pluginName, scenarioName, stepLabel, statusTag, modeLabel);
	}
}
