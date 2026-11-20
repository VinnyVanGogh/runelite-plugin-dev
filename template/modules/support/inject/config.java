	@ConfigItem(
		keyName = "hideSupportLinks",
		name = "Hide support links",
		description = "Hides the Guide, Suggest and Donate buttons",
		section = displaySection,
		position = 90
	)
	default boolean hideSupportLinks()
	{
		return false;
	}
