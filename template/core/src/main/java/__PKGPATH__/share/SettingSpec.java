package __PACKAGE__.share;

import com.google.gson.JsonElement;
import com.google.gson.JsonNull;
import com.google.gson.JsonPrimitive;
import java.awt.Color;
import java.math.BigDecimal;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.function.Supplier;
import net.runelite.client.config.Keybind;

/**
 * One shareable setting: its {@code keyName}, its type, and a supplier of its
 * current value. The supplier is the typed config method
 * ({@code config::enabled}), so the module never needs reflection to find
 * a value or its default.
 *
 * <p>JSON forms: boolean and int are JSON booleans and whole numbers; string
 * and enum are JSON strings (enum = the constant's name); a colour is
 * {@code "#AARRGGBB"} (six digits {@code "#RRGGBB"} also accepted); a keybind
 * is {@code "keyCode:modifiers"}.
 */
public final class SettingSpec
{
	private static final int MAX_STRING = 4096;
	private static final Pattern COLOR = Pattern.compile("#?([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})");
	private static final Pattern KEYBIND = Pattern.compile("(\\d{1,9}):(\\d{1,9})");

	private enum Type
	{
		BOOL, INT, STRING, ENUM, COLOR, KEYBIND
	}

	private final String key;
	private final Type type;
	private final Supplier<?> current;
	private String label;
	private boolean secret;
	private int min = Integer.MIN_VALUE;
	private int max = Integer.MAX_VALUE;
	private Object[] constants = new Object[0];

	private SettingSpec(String key, Type type, Supplier<?> current)
	{
		this.key = key;
		this.type = type;
		this.current = current;
		this.label = key;
	}

	public static SettingSpec bool(String key, Supplier<Boolean> current)
	{
		return new SettingSpec(key, Type.BOOL, current);
	}

	public static SettingSpec integer(String key, Supplier<Integer> current)
	{
		return new SettingSpec(key, Type.INT, current);
	}

	public static SettingSpec string(String key, Supplier<String> current)
	{
		return new SettingSpec(key, Type.STRING, current);
	}

	public static <E extends Enum<E>> SettingSpec enumOf(String key, Class<E> type, Supplier<E> current)
	{
		SettingSpec spec = new SettingSpec(key, Type.ENUM, current);
		spec.constants = type.getEnumConstants();
		return spec;
	}

	public static SettingSpec color(String key, Supplier<Color> current)
	{
		return new SettingSpec(key, Type.COLOR, current);
	}

	public static SettingSpec keybind(String key, Supplier<Keybind> current)
	{
		return new SettingSpec(key, Type.KEYBIND, current);
	}

	/** Display name in the preview; defaults to the key. */
	public SettingSpec label(String label)
	{
		this.label = label;
		return this;
	}

	/** Webhook URLs, group keys, tokens: left out of Copy unless the user opts in. */
	public SettingSpec secret()
	{
		this.secret = true;
		return this;
	}

	/** Inclusive bounds for an int setting, matching its {@code @Range}. */
	public SettingSpec range(int min, int max)
	{
		this.min = min;
		this.max = max;
		return this;
	}

	public String key()
	{
		return key;
	}

	public String label()
	{
		return label;
	}

	public boolean isSecret()
	{
		return secret;
	}

	JsonElement currentJson()
	{
		return toJson(current.get());
	}

	JsonElement toJson(Object value)
	{
		if (value == null)
		{
			return JsonNull.INSTANCE;
		}
		switch (type)
		{
			case BOOL:
				return new JsonPrimitive((Boolean) value);
			case INT:
				return new JsonPrimitive((Integer) value);
			case ENUM:
				return new JsonPrimitive(((Enum<?>) value).name());
			case COLOR:
				return new JsonPrimitive(String.format("#%08X", ((Color) value).getRGB()));
			case KEYBIND:
				Keybind k = (Keybind) value;
				return new JsonPrimitive(k.getKeyCode() + ":" + k.getModifiers());
			default:
				return new JsonPrimitive((String) value);
		}
	}

	/**
	 * The typed value for {@code json}, ready for {@code ConfigManager}.
	 *
	 * @throws IllegalArgumentException with the reason shown to the user
	 */
	Object parse(JsonElement json)
	{
		if (!json.isJsonPrimitive())
		{
			throw new IllegalArgumentException("expected a single value");
		}
		JsonPrimitive p = json.getAsJsonPrimitive();
		switch (type)
		{
			case BOOL:
				return requireBoolean(p);
			case INT:
				return parseInt(p);
			case ENUM:
				return parseEnum(requireString(p));
			case COLOR:
				return parseColor(requireString(p));
			case KEYBIND:
				return parseKeybind(requireString(p));
			default:
				return parseString(requireString(p));
		}
	}

	private static Boolean requireBoolean(JsonPrimitive p)
	{
		if (!p.isBoolean())
		{
			throw new IllegalArgumentException("expected true or false");
		}
		return p.getAsBoolean();
	}

	private static String requireString(JsonPrimitive p)
	{
		if (!p.isString())
		{
			throw new IllegalArgumentException("expected text in quotes");
		}
		return p.getAsString();
	}

	private Integer parseInt(JsonPrimitive p)
	{
		if (!p.isNumber())
		{
			throw new IllegalArgumentException("expected a whole number");
		}
		int value;
		try
		{
			value = new BigDecimal(p.getAsString()).intValueExact();
		}
		catch (ArithmeticException | NumberFormatException e)
		{
			throw new IllegalArgumentException("expected a whole number");
		}
		if (value < min || value > max)
		{
			throw new IllegalArgumentException("must be between " + min + " and " + max);
		}
		return value;
	}

	private static String parseString(String s)
	{
		if (s.length() > MAX_STRING)
		{
			throw new IllegalArgumentException("text is longer than " + MAX_STRING + " characters");
		}
		return s;
	}

	private Object parseEnum(String name)
	{
		StringBuilder allowed = new StringBuilder();
		for (Object c : constants)
		{
			String n = ((Enum<?>) c).name();
			if (n.equals(name))
			{
				return c;
			}
			allowed.append(allowed.length() == 0 ? "" : ", ").append(n);
		}
		throw new IllegalArgumentException("not one of " + allowed);
	}

	private static Color parseColor(String s)
	{
		Matcher m = COLOR.matcher(s);
		if (!m.matches())
		{
			throw new IllegalArgumentException("expected a colour like #FF8800 or #FFFF8800");
		}
		String hex = m.group(1);
		int argb = (int) Long.parseLong(hex, 16);
		return new Color(argb, hex.length() == 8);
	}

	private static Keybind parseKeybind(String s)
	{
		Matcher m = KEYBIND.matcher(s);
		if (!m.matches())
		{
			throw new IllegalArgumentException("expected keyCode:modifiers, like 65:128");
		}
		return new Keybind(Integer.parseInt(m.group(1)), Integer.parseInt(m.group(2)));
	}
}
