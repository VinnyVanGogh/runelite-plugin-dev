	@Subscribe
	public void onStatChanged(StatChanged event)
	{
		// StatChanged fires per skill; rebuilding the whole snapshot is 23
		// map writes and keeps every reader on one consistent moment.
		stats = StatSnapshot.of(client);
	}
