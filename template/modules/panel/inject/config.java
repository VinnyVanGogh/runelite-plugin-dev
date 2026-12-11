	@Range(min = -99, max = 99)
	@ConfigItem(
		keyName = "sidebarPosition",
		name = "Sidebar position",
		description = "Order of the sidebar icon (lower numbers sit higher)",
		section = displaySection,
		position = 1
	)
	default int sidebarPosition()
	{
		return __CLASS_PREFIX__SidebarButton.DEFAULT_PRIORITY;
	}
