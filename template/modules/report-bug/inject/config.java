	@ConfigSection(
		name = "Support",
		description = "Report a problem",
		position = 99,
		closedByDefault = true
	)
	String supportSection = "support";

	@ConfigItem(
		keyName = "reportBug",
		name = "Report a bug",
		description = "Opens a form, copies a ready bug report and opens<br>"
			+ "our Discord #bug-reports. Nothing is sent by the plugin",
		section = supportSection,
		position = 0
	)
	default boolean reportBug()
	{
		// A switch used as a button: the plugin flips it back at once.
		return false;
	}
