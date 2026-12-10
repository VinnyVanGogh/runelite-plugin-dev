	@Subscribe
	public void onSidebarConfigChanged(ConfigChanged event)
	{
		if (sidebarButton != null)
		{
			sidebarButton.onConfigChanged(event, __CLASS_PREFIX__Config.GROUP, config.sidebarPosition());
		}
	}
