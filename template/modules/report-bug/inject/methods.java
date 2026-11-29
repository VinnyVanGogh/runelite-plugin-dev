	@Subscribe
	public void onConfigChanged(ConfigChanged event)
	{
		// The "Report a bug" switch is a button in disguise: flip it, the
		// dialog opens, it flips back. Nothing about it is stored.
		if (!__CLASS_PREFIX__Config.GROUP.equals(event.getGroup()) || !"reportBug".equals(event.getKey()))
		{
			return;
		}
		if (Boolean.parseBoolean(event.getNewValue()))
		{
			configManager.setConfiguration(__CLASS_PREFIX__Config.GROUP, "reportBug", false);
			openBugReport("Settings");
		}
	}

	/**
	 * Opens the "Report a bug" dialog. Call it from any other entry point (a
	 * sidebar button, a panel) with the tab the user is looking at.
	 */
	void openBugReport(String currentTab)
	{
		__CLASS_PREFIX__BugReportPanel.show(currentTab, answers ->
		{
			__CLASS_PREFIX__BugReport.Inputs in = new __CLASS_PREFIX__BugReport.Inputs();
			in.runeLiteVersion = RuneLiteProperties.getVersion();
			in.os = __CLASS_PREFIX__BugReport.osDescription();
			in.tab = answers[0];
			in.whatHappened = answers[1];
			in.whatWereYouDoing = answers[2];
			in.settings = currentSettings();
			in.recentLog = logTail == null ? java.util.List.of() : logTail.recent();
			return __CLASS_PREFIX__BugReport.build(in, gson);
		});
	}

	private Map<String, String> currentSettings()
	{
		Map<String, String> settings = new HashMap<>();
		String prefix = __CLASS_PREFIX__Config.GROUP + ".";
		for (String full : configManager.getConfigurationKeys(prefix))
		{
			String key = full.substring(prefix.length());
			if (key.contains("rsprofile.") || key.contains("."))
			{
				continue; // profile-scoped or nested keys are not this plugin's own settings
			}
			settings.put(key, configManager.getConfiguration(__CLASS_PREFIX__Config.GROUP, key));
		}
		return settings;
	}
