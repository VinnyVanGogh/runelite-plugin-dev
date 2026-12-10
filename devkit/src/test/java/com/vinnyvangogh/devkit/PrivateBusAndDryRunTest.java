package com.vinnyvangogh.devkit;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.function.Consumer;
import net.runelite.api.ChatMessageType;
import net.runelite.api.events.ChatMessage;
import net.runelite.client.eventbus.EventBus;
import net.runelite.client.eventbus.Subscribe;
import net.runelite.client.events.PluginMessage;
import org.junit.After;
import org.junit.Before;
import org.junit.Test;
import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;
import static org.junit.Assert.fail;

/** Tests TargetEventBus single-plugin isolation and DryRunLog default-ON webhook blocking. */
public class PrivateBusAndDryRunTest
{
	public static class RecordingPlugin
	{
		final List<String> messages = new ArrayList<>();

		@Subscribe
		public void onChatMessage(ChatMessage event)
		{
			messages.add(event.getMessage());
		}
	}

	@Before
	@After
	public void resetDryRun()
	{
		DryRunLog.shared().setListener(null);
		DryRunLog.shared().resetToDefault();
	}

	@Test
	public void privateBusDeliversOnlyToTargetPluginNeverBystanders()
	{
		RecordingPlugin targetA = new RecordingPlugin();
		RecordingPlugin targetB = new RecordingPlugin();
		RecordingPlugin bystander = new RecordingPlugin();

		EventBus clientBus = new EventBus();
		clientBus.register(bystander);

		TargetEventBus privateBus = new TargetEventBus();
		ChatMessage msg1 = new ChatMessage(null, ChatMessageType.GAMEMESSAGE, "", "GIM1 drop", null, 0);
		ChatMessage msg2 = new ChatMessage(null, ChatMessageType.GAMEMESSAGE, "", "Member 1 drop", null, 0);

		privateBus.postTo(targetA, "GIM Utilities", msg1);
		assertEquals(1, targetA.messages.size());
		assertEquals(0, targetB.messages.size());
		assertEquals("bystander on client bus must never receive private event", 0, bystander.messages.size());

		// Switching target unregisters targetA and registers targetB.
		privateBus.postTo(targetB, "Bank Views", msg2);
		assertEquals(1, targetA.messages.size());
		assertEquals(1, targetB.messages.size());
		assertEquals("Member 1 drop", targetB.messages.get(0));
		assertEquals(0, bystander.messages.size());

		privateBus.clear();
		assertEquals(null, privateBus.currentTarget());
	}

	@Test
	public void privateBusRefusesNullTargetWithActionableMessage()
	{
		TargetEventBus privateBus = new TargetEventBus();
		try
		{
			privateBus.postTo(null, "Bank Views", "payload");
			fail("expected DevKitException");
		}
		catch (DevKitException ex)
		{
			assertTrue(ex.getMessage(), ex.getMessage().contains("Bank Views") && ex.getMessage().contains("All plugins"));
		}
	}

	@Test
	public void webhookAndDiscordOutputsNeverLeaveWhileDryRunIsOn()
	{
		DryRunLog dry = DryRunLog.shared();
		assertTrue("dry run must start ON by default", dry.isEnabled());

		List<String> realWebhookCalls = new ArrayList<>();
		List<String> realDiscordCalls = new ArrayList<>();
		List<String> streamed = new ArrayList<>();
		dry.setListener(entry -> streamed.add(entry.format()));

		Consumer<String> webhook = dry.wrap("group-ironman", "webhook", realWebhookCalls::add);
		Consumer<String> discord = dry.wrap("group-ironman", "Discord", realDiscordCalls::add);

		webhook.accept("GIM1 got Twisted bow");
		discord.accept("Member 1 reached 99 Prayer");

		assertEquals("webhook must never leave while dry run is ON", 0, realWebhookCalls.size());
		assertEquals("Discord output must never leave while dry run is ON", 0, realDiscordCalls.size());
		assertEquals(2, dry.entries().size());
		assertEquals(2, streamed.size());
		assertTrue(streamed.get(0), streamed.get(0).contains("webhook") && streamed.get(0).contains("Twisted bow"));
		assertTrue(streamed.get(1), streamed.get(1).contains("Discord") && streamed.get(1).contains("99 Prayer"));

		// Explicit opt-out allows real sends.
		dry.setEnabled(false);
		assertFalse(dry.isEnabled());
		webhook.accept("live test payload");
		assertEquals(1, realWebhookCalls.size());
		assertEquals("live test payload", realWebhookCalls.get(0));
	}

	@Test
	public void pluginMessageDryRunSkippedRoutesIntoDryRunLog()
	{
		DevKitPlugin plugin = new DevKitPlugin();
		Map<String, Object> data = new LinkedHashMap<>();
		data.put("plugin", "discord-runner");
		data.put("output", "Discord webhook");
		data.put("summary", "GIM1 loot embed");

		plugin.onPluginMessage(new PluginMessage(DevKitPlugin.MSG_NAMESPACE, DevKitPlugin.MSG_DRY_RUN_SKIPPED, data));

		List<DryRunLog.Entry> entries = DryRunLog.shared().entries();
		assertEquals(1, entries.size());
		assertEquals("discord-runner", entries.get(0).plugin);
		assertEquals("Discord webhook", entries.get(0).channel);
		assertTrue(entries.get(0).format().contains("GIM1 loot embed"));
	}
}
