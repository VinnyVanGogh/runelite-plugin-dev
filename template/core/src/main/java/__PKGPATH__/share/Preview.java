package __PACKAGE__.share;

import com.google.gson.JsonElement;
import java.util.ArrayList;
import java.util.List;
import java.util.stream.Collectors;

/** The result of reading a settings export: what would change, and what was refused. */
public final class Preview
{
	/** One setting that would change. Secret values are never shown in {@link #describe()}. */
	static final class Change
	{
		final SettingSpec spec;
		final JsonElement oldValue;
		final JsonElement newValue;
		final Object value;

		Change(SettingSpec spec, JsonElement oldValue, JsonElement newValue, Object value)
		{
			this.spec = spec;
			this.oldValue = oldValue;
			this.newValue = newValue;
			this.value = value;
		}
	}

	private static final String MASK = "(hidden)";

	/** Set when nothing can be imported at all: bad JSON, wrong plugin, wrong version. */
	String error;
	final List<Change> changes = new ArrayList<>();
	final List<String> problems = new ArrayList<>();
	final List<String> unknown = new ArrayList<>();
	int unchanged;

	public String error()
	{
		return error;
	}

	public int changeCount()
	{
		return changes.size();
	}

	public boolean canApply()
	{
		return error == null && !changes.isEmpty();
	}

	/** Plain text for the preview box. */
	public String describe()
	{
		if (error != null)
		{
			return error;
		}
		StringBuilder sb = new StringBuilder();
		if (changes.isEmpty())
		{
			sb.append("Nothing would change.\n");
		}
		for (Change c : changes)
		{
			sb.append(c.spec.label()).append(": ")
				.append(show(c.spec, c.oldValue)).append(" -> ").append(show(c.spec, c.newValue)).append('\n');
		}
		secretLine(sb);
		list(sb, "Not applied (bad value)", problems);
		list(sb, "Unknown keys (ignored)", unknown);
		if (unchanged > 0)
		{
			sb.append(unchanged).append(" already match.\n");
		}
		return sb.toString().trim();
	}

	private void secretLine(StringBuilder sb)
	{
		List<String> names = changes.stream().filter(c -> c.spec.isSecret())
			.map(c -> c.spec.label()).collect(Collectors.toList());
		if (!names.isEmpty())
		{
			sb.append("Includes ").append(names.size()).append(" webhook/key value(s): ")
				.append(String.join(", ", names))
				.append(". Only apply this if you trust whoever sent it.\n");
		}
	}

	private static void list(StringBuilder sb, String title, List<String> items)
	{
		if (!items.isEmpty())
		{
			sb.append(title).append(": ").append(String.join("; ", items)).append('\n');
		}
	}

	private static String show(SettingSpec spec, JsonElement v)
	{
		if (spec.isSecret())
		{
			return MASK;
		}
		return v.isJsonPrimitive() ? v.getAsString() : v.toString();
	}
}
