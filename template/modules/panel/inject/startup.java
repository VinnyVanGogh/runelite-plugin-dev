		panel = new __CLASS_PREFIX__Panel();
		sidebarButton = new __CLASS_PREFIX__SidebarButton(
			"__DISPLAY_NAME__",
			__CLASS_PREFIX__SidebarButton.loadIcon(__CLASS_PREFIX__Plugin.class, "icon.png"),
			panel,
			clientToolbar,
			SwingUtilities::invokeLater);
		sidebarButton.add(config.sidebarPosition());
