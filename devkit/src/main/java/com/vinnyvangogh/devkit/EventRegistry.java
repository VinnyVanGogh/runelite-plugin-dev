package com.vinnyvangogh.devkit;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.function.Function;
import net.runelite.api.ChatMessageType;
import net.runelite.api.GameState;
import net.runelite.api.Item;
import net.runelite.api.Skill;
import net.runelite.api.events.ChatMessage;
import net.runelite.api.events.GameStateChanged;
import net.runelite.api.events.GameTick;
import net.runelite.api.events.ItemContainerChanged;
import net.runelite.api.events.StatChanged;
import net.runelite.api.events.VarbitChanged;
import net.runelite.api.events.WidgetClosed;
import net.runelite.api.events.WidgetLoaded;
import net.runelite.client.party.events.UserPart;

/**
 * Registry of event kinds and named numeric constants supported by Dev Kit scenarios.
 * Builds plain RuneLite event value objects without reflection.
 */
public final class EventRegistry
{
	public static final class KindSpec
	{
		public final String kind;
		public final String fieldsDoc;
		public final String exampleJson;
		public final String headlessReason;
		private final Function<StepFields, Object> builder;

		KindSpec(
			String kind,
			String fieldsDoc,
			String exampleJson,
			String headlessReason,
			Function<StepFields, Object> builder)
		{
			this.kind = kind;
			this.fieldsDoc = fieldsDoc;
			this.exampleJson = exampleJson;
			this.headlessReason = headlessReason;
			this.builder = builder;
		}

		public boolean isHeadlessOnly()
		{
			return headlessReason != null;
		}

		Object build(StepFields fields)
		{
			return builder.apply(fields);
		}
	}

	private final Map<String, KindSpec> specs = new TreeMap<>();
	private final Map<String, Integer> constants = new TreeMap<>();

	public static EventRegistry core()
	{
		EventRegistry reg = new EventRegistry();
		registerDefaultConstants(reg);
		registerCoreKinds(reg);
		return reg;
	}

	public EventRegistry register(String kind, String fieldsDoc, String exampleJson, Function<StepFields, Object> builder)
	{
		return putSpec(new KindSpec(kind, fieldsDoc, exampleJson, null, builder));
	}

	public EventRegistry registerHeadless(
		String kind,
		String fieldsDoc,
		String exampleJson,
		String reason,
		Function<StepFields, Object> builder)
	{
		return putSpec(new KindSpec(kind, fieldsDoc, exampleJson, reason, builder));
	}

	public EventRegistry constant(String name, int value)
	{
		Integer existing = constants.put(name, value);
		if (existing != null && existing != value)
		{
			throw new DevKitException("constant '" + name + "' already mapped to " + existing);
		}
		return this;
	}

	public boolean hasKind(String kind)
	{
		return specs.containsKey(kind);
	}

	public KindSpec spec(String kind)
	{
		KindSpec found = specs.get(kind);
		if (found == null)
		{
			throw new DevKitException("unknown kind '" + kind + "'; known kinds: " + kindNames());
		}
		return found;
	}

	public Object buildEvent(ScenarioStep step)
	{
		KindSpec found = spec(step.kind);
		try
		{
			return found.build(new StepFields(step, this));
		}
		catch (DevKitException ex)
		{
			throw ex;
		}
		catch (RuntimeException ex)
		{
			throw new DevKitException(step.label() + ": " + ex.getMessage(), ex);
		}
	}

	public List<String> kindNames()
	{
		return Collections.unmodifiableList(new ArrayList<>(specs.keySet()));
	}

	public List<KindSpec> allSpecs()
	{
		return Collections.unmodifiableList(new ArrayList<>(specs.values()));
	}

	Integer constantValue(String name)
	{
		return constants.get(name);
	}

	private EventRegistry putSpec(KindSpec spec)
	{
		if (specs.containsKey(spec.kind))
		{
			throw new DevKitException("event kind '" + spec.kind + "' is already registered");
		}
		specs.put(spec.kind, spec);
		return this;
	}

	private static void registerDefaultConstants(EventRegistry reg)
	{
		reg.constant("INVENTORY", 93)
			.constant("EQUIPMENT", 94)
			.constant("BANK", 95)
			.constant("LOOTING_BAG", 516)
			.constant("INV_GROUP_TEMP", 659)
			.constant("BANK_GROUP", 12)
			.constant("SHARED_BANK", 724)
			.constant("COINS", 995)
			.constant("SHARK", 385)
			.constant("LOBSTER", 379)
			.constant("LOGS", 1511)
			.constant("OAK_LOGS", 1521)
			.constant("WILLOW_LOGS", 1519)
			.constant("YEW_LOGS", 1515)
			.constant("DRAGON_BONES", 536)
			.constant("ABYSSAL_WHIP", 4151)
			.constant("RUNE_SCIMITAR", 1333)
			.constant("LOOTING_BAG_ITEM", 11941)
			.constant("RING_OF_DUELING_8", 2552)
			.constant("AMULET_OF_GLORY_6", 11978)
			.constant("PRAYER_POTION_4", 2434)
			.constant("SUPER_RESTORE_4", 3024);
	}

	private static void registerCoreKinds(EventRegistry reg)
	{
		registerMessageAndStats(reg);
		registerContainersAndVars(reg);
		registerWidgetsAndHeadless(reg);
	}

	private static void registerMessageAndStats(EventRegistry reg)
	{
		reg.register("chat", "type, message, name?, sender?, timestamp?",
			"{\"kind\":\"chat\",\"type\":\"GAMEMESSAGE\",\"message\":\"GIM1 receives loot.\"}",
			f -> new ChatMessage(
				null,
				f.enumValue("type", ChatMessageType.class),
				f.string("name", ""),
				f.string("message"),
				f.string("sender", null),
				f.intValue("timestamp", 0)));

		reg.register("stat", "skill, level, xp?, boosted?",
			"{\"kind\":\"stat\",\"skill\":\"WOODCUTTING\",\"level\":61,\"xp\":272000}",
			f ->
			{
				int level = f.intValue("level");
				return new StatChanged(
					f.enumValue("skill", Skill.class),
					f.intValue("xp", 0),
					level,
					f.intValue("boosted", level));
			});

		reg.register("userPart", "memberId?",
			"{\"kind\":\"userPart\",\"memberId\":2}",
			f -> new UserPart(f.longValue("memberId", 0)));
	}

	private static void registerContainersAndVars(EventRegistry reg)
	{
		reg.register("container", "id, items ({item: qty})",
			"{\"kind\":\"container\",\"id\":\"INVENTORY\",\"items\":{\"SHARK\":10}}",
			f ->
			{
				int id = f.intValue("id");
				return new ItemContainerChanged(id, new SyntheticItemContainer(id, toItems(f.itemCounts("items"))));
			});

		reg.register("varbit", "varbit, value",
			"{\"kind\":\"varbit\",\"varbit\":4070,\"value\":1}",
			f -> makeVarbit(f.intValue("varbit"), -1, f.intValue("value")));

		reg.register("varp", "varp, value",
			"{\"kind\":\"varp\",\"varp\":281,\"value\":10}",
			f -> makeVarbit(-1, f.intValue("varp"), f.intValue("value")));
	}

	private static void registerWidgetsAndHeadless(EventRegistry reg)
	{
		reg.register("widgetLoaded", "group",
			"{\"kind\":\"widgetLoaded\",\"group\":\"BANK_GROUP\"}",
			f ->
			{
				WidgetLoaded e = new WidgetLoaded();
				e.setGroupId(f.intValue("group"));
				return e;
			});

		reg.register("widgetClosed", "group, modalMode?, unload?",
			"{\"kind\":\"widgetClosed\",\"group\":\"BANK_GROUP\"}",
			f -> new WidgetClosed(
				f.intValue("group"),
				f.intValue("modalMode", 0),
				f.boolValue("unload", true)));

		reg.registerHeadless("tick", "(no fields)",
			"{\"kind\":\"tick\"}",
			"the live client ticks on its own",
			f -> new GameTick());

		reg.registerHeadless("gameState", "state",
			"{\"kind\":\"gameState\",\"state\":\"LOGGED_IN\"}",
			"synthetic GameStateChanged affects every plugin",
			f ->
			{
				GameStateChanged e = new GameStateChanged();
				e.setGameState(f.enumValue("state", GameState.class));
				return e;
			});
	}

	private static VarbitChanged makeVarbit(int varbitId, int varpId, int value)
	{
		VarbitChanged e = new VarbitChanged();
		e.setVarbitId(varbitId);
		e.setVarpId(varpId);
		e.setValue(value);
		return e;
	}

	private static List<Item> toItems(Map<Integer, Integer> counts)
	{
		List<Item> out = new ArrayList<>();
		for (Map.Entry<Integer, Integer> entry : counts.entrySet())
		{
			out.add(new Item(entry.getKey(), entry.getValue()));
		}
		return out;
	}
}
