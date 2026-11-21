package __PACKAGE__.share;

import com.google.gson.Gson;
import com.google.gson.GsonBuilder;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;
import com.google.gson.JsonParser;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import net.runelite.client.config.ConfigManager;

/**
 * Copy a plugin's settings out as JSON, and read them back in with a preview.
 *
 * <p>Format: {@code {"plugin":"<config group>","version":1,"settings":{...}}}.
 * Only this plugin's own config group is ever read or written, and every value
 * is checked against its {@link SettingSpec} before anything is applied. A bad
 * value is reported and skipped; the rest still apply once the user confirms.
 *
 * <p>No Swing and no clipboard here, so it is unit-testable without a display.
 * Call {@link #apply} on the thread that owns {@code ConfigManager} writes
 * (the EDT from {@link SharePanel}).
 */
public final class SettingsShare
{
	public static final int VERSION = 1;
	/** A pasted document longer than this is refused outright. */
	static final int MAX_CHARS = 65_536;

	private static final Gson GSON = new GsonBuilder().setPrettyPrinting().create();

	/** Where applied values go: {@code ConfigManager} in the plugin, a map in tests. */
	public interface Sink
	{
		void set(String group, String key, Object value);
	}

	private final String group;
	private final List<SettingSpec> specs;
	private final Sink sink;

	public SettingsShare(String group, List<SettingSpec> specs, Sink sink)
	{
		this.group = group;
		this.specs = List.copyOf(specs);
		this.sink = sink;
	}

	/** The usual wiring: writes go through {@code ConfigManager}. */
	public static Sink sink(ConfigManager configManager)
	{
		return (g, k, v) -> configManager.setConfiguration(g, k, v);
	}

	public boolean hasSecrets()
	{
		return specs.stream().anyMatch(SettingSpec::isSecret);
	}

	/** Every registered setting, except secrets unless {@code includeSecrets}. */
	public String export(boolean includeSecrets)
	{
		JsonObject settings = new JsonObject();
		for (SettingSpec spec : specs)
		{
			if (includeSecrets || !spec.isSecret())
			{
				settings.add(spec.key(), spec.currentJson());
			}
		}
		JsonObject root = new JsonObject();
		root.addProperty("plugin", group);
		root.addProperty("version", VERSION);
		root.add("settings", settings);
		return GSON.toJson(root);
	}

	/** What importing {@code text} would do. Changes nothing. */
	public Preview preview(String text)
	{
		Preview p = new Preview();
		JsonObject settings = readSettings(text, p);
		if (settings == null)
		{
			return p;
		}
		Map<String, SettingSpec> byKey = new LinkedHashMap<>();
		specs.forEach(s -> byKey.put(s.key(), s));
		for (Map.Entry<String, JsonElement> e : settings.entrySet())
		{
			SettingSpec spec = byKey.get(e.getKey());
			if (spec == null)
			{
				p.unknown.add(e.getKey());
			}
			else
			{
				classify(spec, e.getValue(), p);
			}
		}
		return p;
	}

	/** Writes every change in {@code preview}; returns how many. */
	public int apply(Preview preview)
	{
		if (!preview.canApply())
		{
			return 0;
		}
		for (Preview.Change c : preview.changes)
		{
			sink.set(group, c.spec.key(), c.value);
		}
		return preview.changes.size();
	}

	private JsonObject readSettings(String text, Preview p)
	{
		if (text == null || text.trim().isEmpty())
		{
			p.error = "Nothing to import: the text is empty.";
			return null;
		}
		if (text.length() > MAX_CHARS)
		{
			p.error = "That text is too long to be a settings export.";
			return null;
		}
		JsonElement root;
		try
		{
			root = JsonParser.parseString(text);
		}
		catch (JsonParseException e)
		{
			p.error = "That is not valid JSON.";
			return null;
		}
		return checkHeader(root, p);
	}

	private JsonObject checkHeader(JsonElement root, Preview p)
	{
		JsonObject obj = root.isJsonObject() ? root.getAsJsonObject() : null;
		if (obj == null || !isText(obj.get("plugin"), group))
		{
			p.error = "These settings are for a different plugin. Expected \"" + group + "\".";
		}
		else if (!isVersion(obj.get("version")))
		{
			p.error = "Unsupported settings version. This plugin reads version " + VERSION + ".";
		}
		else if (!(obj.get("settings") instanceof JsonObject))
		{
			p.error = "No \"settings\" object found.";
		}
		return p.error == null ? obj.getAsJsonObject("settings") : null;
	}

	private static boolean isText(JsonElement e, String expected)
	{
		return e != null && e.isJsonPrimitive() && e.getAsString().equals(expected);
	}

	private static boolean isVersion(JsonElement v)
	{
		return v != null && v.isJsonPrimitive() && v.getAsJsonPrimitive().isNumber()
			&& v.getAsString().equals(String.valueOf(VERSION));
	}

	private static void classify(SettingSpec spec, JsonElement given, Preview p)
	{
		JsonElement old = spec.currentJson();
		if (given.equals(old))
		{
			p.unchanged++;
			return;
		}
		Object value;
		try
		{
			value = spec.parse(given);
		}
		catch (IllegalArgumentException e)
		{
			p.problems.add(spec.label() + ": " + e.getMessage());
			return;
		}
		JsonElement normalised = spec.toJson(value);
		if (normalised.equals(old))
		{
			p.unchanged++;
		}
		else
		{
			p.changes.add(new Preview.Change(spec, old, normalised, value));
		}
	}
}
