	@ConfigSection(
		name = "Lookups",
		description = "Fetching information from outside the client",
		position = 90,
		closedByDefault = true
	)
	String lookupSection = "lookups";

	@ConfigItem(
		keyName = "lookupEnabled",
		name = "Enable lookups",
		description = "Look up information from a third-party service",
		section = lookupSection,
		position = 0,
		warning = "This feature submits your IP address to a 3rd-party server not controlled or verified by RuneLite developers"
	)
	default boolean lookupEnabled()
	{
		// Opt-in, and it must stay that way. AGENTS.md requires any toggle
		// that involves a third-party server to default to false and to carry
		// the warning string above verbatim. Both are checked at review.
		return false;
	}
