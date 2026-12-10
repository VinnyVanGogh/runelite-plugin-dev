package com.vinnyvangogh.devkit;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonPrimitive;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.Map;

/** Typed reader over a ScenarioStep's JSON fields with constant name resolution. */
public final class StepFields
{
	private final ScenarioStep step;
	private final EventRegistry registry;

	StepFields(ScenarioStep step, EventRegistry registry)
	{
		this.step = step;
		this.registry = registry;
	}

	public boolean has(String key)
	{
		return step.fields.has(key) && !step.fields.get(key).isJsonNull();
	}

	public String string(String key)
	{
		JsonElement el = require(key);
		if (!el.isJsonPrimitive())
		{
			throw mismatch(key, "a string");
		}
		return el.getAsString();
	}

	public String string(String key, String fallback)
	{
		return has(key) ? string(key) : fallback;
	}

	public int intValue(String key)
	{
		return Math.toIntExact(resolveNumber(require(key), key));
	}

	public int intValue(String key, int fallback)
	{
		return has(key) ? intValue(key) : fallback;
	}

	public long longValue(String key, long fallback)
	{
		return has(key) ? resolveNumber(require(key), key) : fallback;
	}

	public boolean boolValue(String key, boolean fallback)
	{
		if (!has(key))
		{
			return fallback;
		}
		JsonElement el = require(key);
		if (!el.isJsonPrimitive() || !((JsonPrimitive) el).isBoolean())
		{
			throw mismatch(key, "a boolean");
		}
		return el.getAsBoolean();
	}

	public <E extends Enum<E>> E enumValue(String key, Class<E> enumType)
	{
		String raw = string(key);
		for (E candidate : enumType.getEnumConstants())
		{
			if (candidate.name().equals(raw))
			{
				return candidate;
			}
		}
		throw fail("field '" + key + "' is '" + raw + "', expected one of "
			+ Arrays.toString(enumType.getEnumConstants()));
	}

	public Map<Integer, Integer> itemCounts(String key)
	{
		JsonElement el = require(key);
		if (!el.isJsonObject())
		{
			throw mismatch(key, "an object mapping item id/name to quantity");
		}
		Map<Integer, Integer> counts = new LinkedHashMap<>();
		for (Map.Entry<String, JsonElement> entry : el.getAsJsonObject().entrySet())
		{
			int itemId = resolveConstantOrInt(entry.getKey(), key);
			int qty = Math.toIntExact(resolveNumber(entry.getValue(), key + "." + entry.getKey()));
			counts.put(itemId, qty);
		}
		return counts;
	}

	public DevKitException fail(String reason)
	{
		return new DevKitException(step.label() + ": " + reason);
	}

	private JsonElement require(String key)
	{
		if (!has(key))
		{
			throw fail("missing required field '" + key + "'");
		}
		return step.fields.get(key);
	}

	private long resolveNumber(JsonElement el, String key)
	{
		if (!el.isJsonPrimitive())
		{
			throw mismatch(key, "a number or constant name");
		}
		JsonPrimitive primitive = (JsonPrimitive) el;
		if (primitive.isNumber())
		{
			return primitive.getAsLong();
		}
		return resolveConstantOrInt(primitive.getAsString(), key);
	}

	private int resolveConstantOrInt(String text, String key)
	{
		Integer mapped = registry.constantValue(text);
		if (mapped != null)
		{
			return mapped;
		}
		try
		{
			return Integer.parseInt(text.trim());
		}
		catch (NumberFormatException ex)
		{
			throw fail("field '" + key + "': unknown constant '" + text + "'");
		}
	}

	private DevKitException mismatch(String key, String expected)
	{
		return fail("field '" + key + "' must be " + expected + ", got " + step.fields.get(key));
	}
}
