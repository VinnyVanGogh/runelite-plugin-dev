package __PACKAGE__.share;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertTrue;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.awt.Color;
import java.awt.event.InputEvent;
import java.awt.event.KeyEvent;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import net.runelite.client.config.Keybind;
import org.junit.Before;
import org.junit.Test;

/** Round trip, secrets, wrong group, type validation, unknown keys, and the panel flow. */
public class SettingsShareTest
{
	private static final String GROUP = "demo";

	private enum Mode
	{
		FAST, SLOW
	}

	/** The live "config": what the suppliers read and what the sink writes. */
	private final Map<String, Object> store = new LinkedHashMap<>();
	private final Map<String, Object> written = new LinkedHashMap<>();
	private SettingsShare share;

	@Before
	public void setUp()
	{
		store.put("enabled", true);
		store.put("count", 5);
		store.put("name", "Iron Teacups");
		store.put("mode", Mode.FAST);
		store.put("tint", new Color(0xFF8800));
		store.put("hotkey", new Keybind(KeyEvent.VK_F, InputEvent.CTRL_DOWN_MASK));
		store.put("webhook", "https://example.invalid/hook/123");
		share = new SettingsShare(GROUP, List.of(
			SettingSpec.bool("enabled", () -> (Boolean) store.get("enabled")),
			SettingSpec.integer("count", () -> (Integer) store.get("count")).range(1, 10),
			SettingSpec.string("name", () -> (String) store.get("name")),
			SettingSpec.enumOf("mode", Mode.class, () -> (Mode) store.get("mode")),
			SettingSpec.color("tint", () -> (Color) store.get("tint")),
			SettingSpec.keybind("hotkey", () -> (Keybind) store.get("hotkey")),
			SettingSpec.string("webhook", () -> (String) store.get("webhook")).label("Discord webhook").secret()),
			(g, k, v) ->
			{
				assertEquals(GROUP, g);
				written.put(k, v);
				store.put(k, v);
			});
	}

	private static String doc(String plugin, String settings)
	{
		return "{\"plugin\":\"" + plugin + "\",\"version\":1,\"settings\":" + settings + "}";
	}

	@Test
	public void roundTripIsANoOp()
	{
		for (boolean secrets : new boolean[]{false, true})
		{
			Preview p = share.preview(share.export(secrets));
			assertNull(p.error());
			assertEquals(0, p.changeCount());
			assertTrue(p.problems.isEmpty() && p.unknown.isEmpty());
			assertFalse(p.canApply());
			assertEquals(0, share.apply(p));
		}
		assertTrue(written.isEmpty());
	}

	@Test
	public void exportsEveryRegisteredSettingInTheFormat()
	{
		JsonObject root = JsonParser.parseString(share.export(false)).getAsJsonObject();
		assertEquals(GROUP, root.get("plugin").getAsString());
		assertEquals(1, root.get("version").getAsInt());
		JsonObject s = root.getAsJsonObject("settings");
		assertEquals(true, s.get("enabled").getAsBoolean());
		assertEquals(5, s.get("count").getAsInt());
		assertEquals("FAST", s.get("mode").getAsString());
		assertEquals("#FFFF8800", s.get("tint").getAsString());
		assertTrue(s.has("hotkey"));
	}

	@Test
	public void secretsAreExcludedByDefaultAndIncludedOnRequest()
	{
		assertFalse(share.export(false).contains("webhook"));
		assertFalse(share.export(false).contains("example.invalid"));
		assertTrue(share.export(true).contains("https://example.invalid/hook/123"));
	}

	@Test
	public void importedSecretsAreFlaggedAndNeverShown()
	{
		Preview p = share.preview(doc(GROUP, "{\"webhook\":\"https://example.invalid/hook/999\"}"));
		assertEquals(1, p.changeCount());
		String text = p.describe();
		assertTrue(text, text.contains("webhook/key"));
		assertTrue(text, text.contains("Only apply this if you trust"));
		assertFalse(text, text.contains("example.invalid"));
		share.apply(p);
		assertEquals("https://example.invalid/hook/999", written.get("webhook"));
	}

	@Test
	public void aWrongPluginGroupIsRefused()
	{
		Preview p = share.preview(doc("other", "{\"count\":7}"));
		assertNotNull(p.error());
		assertFalse(p.canApply());
		assertEquals(0, share.apply(p));
		assertTrue(written.isEmpty());
	}

	@Test
	public void brokenDocumentsAreRefused()
	{
		for (String text : new String[]{"", "   ", "not json", "[1,2]", "{\"plugin\":\"demo\"}",
			"{\"plugin\":\"demo\",\"version\":2,\"settings\":{}}",
			"{\"plugin\":\"demo\",\"version\":1,\"settings\":[]}"})
		{
			Preview p = share.preview(text);
			assertNotNull(text, p.error());
			assertFalse(text, p.canApply());
		}
	}

	@Test
	public void valuesAreCheckedAgainstTheirType()
	{
		String bad = "{\"enabled\":\"yes\",\"count\":99,\"name\":5,\"mode\":\"MEDIUM\","
			+ "\"tint\":\"red\",\"hotkey\":\"F\"}";
		Preview p = share.preview(doc(GROUP, bad));
		assertEquals(0, p.changeCount());
		assertEquals(6, p.problems.size());
		assertFalse(p.canApply());
		assertTrue(written.isEmpty());
		assertEquals(1, share.preview(doc(GROUP, "{\"count\":1.5}")).problems.size());
	}

	@Test
	public void goodValuesApplyAndBadOnesAreSkipped()
	{
		Preview p = share.preview(doc(GROUP,
			"{\"enabled\":false,\"count\":99,\"mode\":\"SLOW\",\"tint\":\"#00FF00\",\"hotkey\":\"65:128\"}"));
		assertEquals(4, p.changeCount());
		assertEquals(1, p.problems.size());
		assertEquals(4, share.apply(p));
		assertEquals(false, written.get("enabled"));
		assertEquals(Mode.SLOW, written.get("mode"));
		assertEquals(new Color(0xFF00FF00, true), written.get("tint"));
		assertEquals(65, ((Keybind) written.get("hotkey")).getKeyCode());
		assertFalse(written.containsKey("count"));
		assertEquals(5, store.get("count"));
	}

	@Test
	public void unknownKeysAreListedAndIgnored()
	{
		Preview p = share.preview(doc(GROUP, "{\"count\":7,\"somethingNew\":1}"));
		assertEquals(List.of("somethingNew"), p.unknown);
		assertTrue(p.describe().contains("somethingNew"));
		assertEquals(1, share.apply(p));
		assertFalse(written.containsKey("somethingNew"));
	}

	@Test
	public void previewShowsKeyOldAndNew()
	{
		Preview p = share.preview(doc(GROUP, "{\"count\":7}"));
		assertEquals("count: 5 -> 7", p.describe());
	}

	@Test
	public void panelWritesNothingUntilConfirmed()
	{
		String[] clip = {doc(GROUP, "{\"count\":9}")};
		SharePanel panel = new SharePanel(share, new ShareClipboard()
		{
			@Override
			public void write(String text)
			{
				clip[0] = text;
			}

			@Override
			public String read()
			{
				return clip[0];
			}
		});
		panel.paste();
		assertTrue(panel.previewArea().getText().contains("count: 5 -> 9"));
		assertTrue(written.isEmpty());
		assertTrue(panel.confirmButton().isEnabled());

		panel.inputArea().setText(doc(GROUP, "{\"count\":8}"));
		assertFalse("editing the box invalidates the preview", panel.confirmButton().isEnabled());
		panel.confirm();
		assertTrue(written.isEmpty());

		panel.preview();
		panel.confirmButton().doClick();
		assertEquals(8, written.get("count"));
		assertEquals("Applied 1 setting.", panel.statusText());
	}

	@Test
	public void panelCopyHonoursTheSecretsTick()
	{
		String[] clip = {null};
		SharePanel panel = new SharePanel(share, new ShareClipboard()
		{
			@Override
			public void write(String text)
			{
				clip[0] = text;
			}

			@Override
			public String read()
			{
				return clip[0];
			}
		});
		panel.copy();
		assertFalse(clip[0].contains("example.invalid"));
		panel.includeSecretsBox().setSelected(true);
		panel.copy();
		assertTrue(clip[0].contains("example.invalid"));
	}
}
