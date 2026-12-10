package com.vinnyvangogh.devkit;

import com.google.gson.Gson;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import javax.inject.Inject;
import javax.swing.SwingUtilities;
import net.runelite.client.callback.ClientThread;
import net.runelite.client.eventbus.EventBus;
import net.runelite.client.eventbus.Subscribe;
import net.runelite.client.events.PluginMessage;
import net.runelite.client.plugins.Plugin;
import net.runelite.client.plugins.PluginDescriptor;
import net.runelite.client.plugins.PluginManager;
import net.runelite.client.ui.ClientToolbar;
import net.runelite.client.ui.NavigationButton;
import net.runelite.client.ui.overlay.OverlayManager;

/**
 * Dev-only host plugin for multi-plugin scenario testing. Loaded exclusively by
 * {@code scripts/dev-loader.sh} in developer mode; never included in a Plugin Hub build.
 */
@PluginDescriptor(
	name = "Dev Kit",
	internalName = "runelite-devkit",
	description = "Dev-only scenario runner fed from every loaded plugin",
	tags = {"developer", "scenarios", "testing"},
	developerPlugin = true
)
public class DevKitPlugin extends Plugin
{
	public static final String MSG_NAMESPACE = "devkit";
	public static final String MSG_DRY_RUN = "dry-run";
	public static final String MSG_DRY_RUN_SKIPPED = "dry-run-skipped";
	public static final String MSG_PROBE_RESPONSE = "probe-response";

	@Inject
	private ClientToolbar clientToolbar;

	@Inject
	private EventBus eventBus;

	@Inject
	private ClientThread clientThread;

	@Inject
	private PluginManager pluginManager;

	@Inject
	private OverlayManager overlayManager;

	@Inject
	private Gson gson;

	private final Map<String, List<String>> remoteProbes = Collections.synchronizedMap(new LinkedHashMap<>());
	private TargetEventBus targetBus;
	private DevKitOverlay overlay;
	private DevKitPanel panel;
	private ScenarioLoader loader;
	private ScenarioPanelModel model;
	private NavigationButton navButton;

	@Override
	protected void startUp()
	{
		EventRegistry registry = EventRegistry.core();
		loader = new ScenarioLoader(gson, registry);
		targetBus = new TargetEventBus();
		overlay = new DevKitOverlay();
		model = new ScenarioPanelModel();
		DryRunLog.shared().resetToDefault();

		ScenarioRunner runner = new ScenarioRunner(
			model,
			registry,
			this::dispatchEvent,
			this::snapshotProbes,
			overlay::update,
			line -> appendPanelLog(line));

		panel = new DevKitPanel(
			model,
			runner,
			this::reloadScenarios,
			this::broadcastDryRun,
			recording ->
			{
			});

		DryRunLog.shared().setListener(entry -> appendPanelLog(entry.format()));
		overlayManager.add(overlay);
		navButton = NavigationButton.builder()
			.tooltip("Dev Kit")
			.icon(buildIcon())
			.priority(98)
			.panel(panel)
			.build();
		clientToolbar.addNavigation(navButton);
		broadcastDryRun(DryRunLog.shared().isEnabled());
		SwingUtilities.invokeLater(this::reloadScenarios);
	}

	@Override
	protected void shutDown()
	{
		if (panel != null)
		{
			panel.stopRunTimer();
		}
		if (navButton != null)
		{
			clientToolbar.removeNavigation(navButton);
			navButton = null;
		}
		if (overlay != null)
		{
			overlay.update(DevKitOverlaySnapshot.IDLE);
			overlayManager.remove(overlay);
			overlay = null;
		}
		if (targetBus != null)
		{
			targetBus.clear();
			targetBus = null;
		}
		DryRunLog.shared().setListener(null);
		DryRunLog.shared().resetToDefault();
		remoteProbes.clear();
		panel = null;
	}

	@Subscribe
	public void onPluginMessage(PluginMessage message)
	{
		if (message == null || !isDevKitNamespace(message.getNamespace()))
		{
			return;
		}
		Map<String, Object> data = message.getData();
		if (data == null)
		{
			return;
		}
		if (MSG_DRY_RUN_SKIPPED.equals(message.getName()))
		{
			handleDryRunSkipped(data);
		}
		else if (MSG_PROBE_RESPONSE.equals(message.getName()))
		{
			handleProbeResponse(data);
		}
	}

	static boolean isDevKitNamespace(String namespace)
	{
		return MSG_NAMESPACE.equals(namespace) || "plugin-dev-kit".equals(namespace);
	}

	static void handleDryRunSkipped(Map<String, Object> data)
	{
		String plugin = stringField(data, "plugin", "");
		String channel = stringField(data, "output", "webhook");
		String summary = stringField(data, "summary", "");
		DryRunLog.shared().record(plugin, channel, summary);
	}

	private void handleProbeResponse(Map<String, Object> data)
	{
		Object raw = data.get("probes");
		if (!(raw instanceof Map))
		{
			return;
		}
		for (Map.Entry<?, ?> entry : ((Map<?, ?>) raw).entrySet())
		{
			recordProbeEntry(entry.getKey(), entry.getValue());
		}
	}

	private void recordProbeEntry(Object key, Object value)
	{
		if (!(key instanceof String) || !(value instanceof List))
		{
			return;
		}
		List<String> lines = new ArrayList<>();
		for (Object item : (List<?>) value)
		{
			lines.add(String.valueOf(item));
		}
		remoteProbes.put((String) key, lines);
	}

	private void reloadScenarios()
	{
		Path dir = ScenarioLoader.defaultScenariosDir();
		ScenarioLoader.LoadResult result = loader.loadDirectory(dir);
		model.setScenarios(result.scenarios);
		if (panel != null)
		{
			panel.setStatusText(result.summary());
			panel.rebuildView();
			panel.appendLog(result.summary() + " (" + dir + ")");
			for (String problem : result.problems)
			{
				panel.appendLog("WARN: " + problem);
			}
		}
	}

	private void dispatchEvent(TaggedScenario scenario, ScenarioPanelModel.TargetMode mode, Object event)
	{
		if (mode == ScenarioPanelModel.TargetMode.ALL_PLUGINS)
		{
			clientThread.invokeLater(() -> eventBus.post(event));
			return;
		}
		Plugin target = findTargetPlugin(scenario.pluginSlug, scenario.pluginName);
		if (target == null)
		{
			throw new DevKitException("target plugin '" + scenario.pluginName
				+ "' is not running; enable it or choose 'All plugins'");
		}
		clientThread.invokeLater(() ->
		{
			try
			{
				targetBus.postTo(target, scenario.pluginName, event);
			}
			catch (DevKitException ex)
			{
				appendPanelLog("ERROR: " + ex.getMessage());
			}
		});
	}

	private Plugin findTargetPlugin(String slug, String displayName)
	{
		String wantSlug = normalize(slug);
		String wantName = normalize(displayName);
		for (Plugin candidate : pluginManager.getPlugins())
		{
			if (!pluginManager.isPluginEnabled(candidate))
			{
				continue;
			}
			String candidateName = normalize(candidate.getName());
			String candidateClass = normalize(candidate.getClass().getSimpleName());
			if (matchesName(candidateName, candidateClass, wantSlug, wantName))
			{
				return candidate;
			}
		}
		return null;
	}

	static boolean matchesName(String candidateName, String candidateClass, String wantSlug, String wantName)
	{
		if (candidateName.equals(wantName) || candidateName.equals(wantSlug))
		{
			return true;
		}
		return !wantSlug.isEmpty() && (candidateClass.contains(wantSlug) || candidateName.contains(wantSlug));
	}

	static String normalize(String text)
	{
		if (text == null)
		{
			return "";
		}
		return text.toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9]", "");
	}

	private void broadcastDryRun(boolean enabled)
	{
		if (eventBus == null)
		{
			return;
		}
		Map<String, Object> payload = Collections.singletonMap("enabled", enabled);
		clientThread.invokeLater(() -> eventBus.post(new PluginMessage(MSG_NAMESPACE, MSG_DRY_RUN, payload)));
	}

	private Map<String, List<String>> snapshotProbes()
	{
		synchronized (remoteProbes)
		{
			return new LinkedHashMap<>(remoteProbes);
		}
	}

	private void appendPanelLog(String line)
	{
		if (panel != null)
		{
			panel.appendLog(line);
		}
	}

	private static String stringField(Map<String, Object> data, String key, String fallback)
	{
		Object value = data.get(key);
		return value == null ? fallback : String.valueOf(value);
	}

	private static BufferedImage buildIcon()
	{
		BufferedImage image = new BufferedImage(16, 16, BufferedImage.TYPE_INT_ARGB);
		Graphics2D g = image.createGraphics();
		g.setColor(new Color(0x1E, 0x6F, 0x9F));
		g.fillRoundRect(0, 0, 16, 16, 4, 4);
		g.setColor(Color.WHITE);
		g.drawString("D", 4, 13);
		g.dispose();
		return image;
	}
}
