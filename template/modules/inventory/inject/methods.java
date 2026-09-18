	@Subscribe
	public void onItemContainerChanged(ItemContainerChanged event)
	{
		ownedItems.record(event.getItemContainer());
	}

	@Subscribe
	public void onGameStateChanged(GameStateChanged event)
	{
		// The next login may be a different account, so nothing survives a
		// logout. A stale bank attributed to the wrong account is worse than
		// no bank at all.
		if (event.getGameState() == GameState.LOGIN_SCREEN
			|| event.getGameState() == GameState.HOPPING)
		{
			ownedItems.clear();
		}
	}
