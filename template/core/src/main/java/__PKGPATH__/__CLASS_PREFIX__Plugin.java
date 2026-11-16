package __PACKAGE__;

import com.google.inject.Provides;
import javax.inject.Inject;
import lombok.extern.slf4j.Slf4j;
import net.runelite.api.Client;
import net.runelite.api.events.GameTick;
import net.runelite.client.config.ConfigManager;
import net.runelite.client.eventbus.Subscribe;
import net.runelite.client.plugins.Plugin;
import net.runelite.client.plugins.PluginDescriptor;
// __INJECT_IMPORTS__

/**
 * __DISPLAY_NAME__.
 *
 * <p>The shape to keep: state is rebuilt once per game tick and published as
 * an immutable snapshot. Anything that renders reads the latest snapshot and
 * computes nothing itself, because rendering runs every frame and the game
 * state it describes only changes on a tick.
 */
@Slf4j
@PluginDescriptor(
	name = "__DISPLAY_NAME__",
	// The Plugin Hub name. getPluginDirectory() (the Filepath API, required for
	// new Hub plugins) is .runelite/plugin-data/__SLUG__. Frozen like the
	// config group: changing it orphans every user's files.
	internalName = "__SLUG__",
	description = "__DESCRIPTION__",
	tags = {__TAGS_ARRAY__}
)
public class __CLASS_PREFIX__Plugin extends Plugin
{
	@Inject
	private Client client;

	@Inject
	private __CLASS_PREFIX__Config config;

	// __INJECT_FIELDS__

	@Provides
	__CLASS_PREFIX__Config provideConfig(ConfigManager configManager)
	{
		return configManager.getConfig(__CLASS_PREFIX__Config.class);
	}

	@Override
	protected void startUp()
	{
		// Everything registered here must be unregistered in shutDown().
		// __INJECT_STARTUP__
	}

	@Override
	protected void shutDown()
	{
		// Mirror of startUp(), in reverse. Never block here: no
		// awaitTermination, no joins, no sleeps.
		// __INJECT_SHUTDOWN__
	}

	@Subscribe
	public void onGameTick(GameTick tick)
	{
		// Rebuild the snapshot here. Cheap work only: this runs 100 times a
		// minute. Scanning the whole scene belongs in a spawn/despawn
		// listener that maintains its own collection, not here.
	}

	// __INJECT_METHODS__
}
