	@Inject
	private Gson gson;

	@Inject
	private ConfigManager configManager;

	/** Last WARN/ERROR lines this plugin logged, for the bug report. Memory only. */
	private __CLASS_PREFIX__LogTail logTail;
