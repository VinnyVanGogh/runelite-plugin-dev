package __PACKAGE__;

import com.google.gson.Gson;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.regex.Pattern;

/**
 * Builds the Discord-ready Markdown bug report. Pure: no Swing, no clipboard,
 * no client, so a test can read exactly what a user would paste.
 *
 * <p>Nothing here sends anything anywhere. The user copies the text and posts
 * it themselves.
 */
final class __CLASS_PREFIX__BugReport
{
	/** The one place the support channel lives. The #bug-reports invite. */
	static final String DISCORD_INVITE = "https://discord.gg/5kGk7aRDN8";

	/** Bump with every release; it is what the report says the user is running. */
	static final String PLUGIN_VERSION = "0.1.0";

	static final String NOT_PROVIDED = "(not provided)";
	static final String REDACTED = "<redacted>";

	/** Discord limits a message to 2000 characters; a long report is cut, not refused. */
	static final int MAX_LENGTH = 1900;

	/**
	 * Setting names that never leave the machine: webhook urls, tokens, group
	 * keys and anything that looks like a credential. Matched case-insensitively
	 * against the config key. Over-redacting a harmless setting costs one line
	 * of a report; under-redacting leaks a webhook.
	 */
	private static final Pattern SECRET_KEY = Pattern.compile(
		"webhook|hook|token|secret|password|passphrase|pass$|pin$|credential|cookie|session|apikey|api_key|auth|group.?(key|id|code)|(^|[^a-z])key($|[^a-z])|[a-z]Key($|[A-Z])|url$",
		Pattern.CASE_INSENSITIVE);

	/** A value that is a secret whatever its key is called. */
	private static final Pattern SECRET_VALUE = Pattern.compile(
		"discord(app)?\\.com/api/webhooks|hooks\\.slack\\.com|Bearer\\s+\\S+",
		Pattern.CASE_INSENSITIVE);

	private static final Pattern LOG_SECRET = Pattern.compile(
		"https?://(discord(app)?\\.com/api/webhooks|hooks\\.slack\\.com)\\S*|Bearer\\s+\\S+"
			+ "|(token|secret|password|apikey|api_key|auth)=\\S+",
		Pattern.CASE_INSENSITIVE);

	private static final Pattern QUERY_STRING = Pattern.compile("\\?[^\\s]+");

	private __CLASS_PREFIX__BugReport()
	{
	}

	/** Everything a report needs, gathered by the caller. */
	static final class Inputs
	{
		String pluginName = "__DISPLAY_NAME__";
		String pluginVersion = PLUGIN_VERSION;
		String runeLiteVersion = "unknown";
		String os = "unknown";
		String tab = "";
		String whatHappened = "";
		String whatWereYouDoing = "";
		Map<String, String> settings = Map.of();
		Collection<String> extraSecretKeys = List.of();
		List<String> recentLog = List.of();
	}

	static String build(Inputs in, Gson gson)
	{
		StringBuilder sb = new StringBuilder(1024);
		sb.append("**Bug report: ").append(in.pluginName).append("**\n");
		sb.append("Plugin version: ").append(orNone(in.pluginVersion)).append('\n');
		sb.append("RuneLite: ").append(orNone(in.runeLiteVersion)).append('\n');
		sb.append("OS: ").append(orNone(in.os)).append('\n');
		sb.append("Tab: ").append(orNone(in.tab)).append("\n\n");
		sb.append("**What happened?**\n").append(orNone(in.whatHappened)).append("\n\n");
		sb.append("**What were you doing?**\n").append(orNone(in.whatWereYouDoing)).append("\n\n");

		Map<String, String> safe = redact(in.settings, in.extraSecretKeys);
		sb.append("**Settings**\n```json\n")
			.append(gson.newBuilder().setPrettyPrinting().disableHtmlEscaping().create().toJson(safe))
			.append("\n```\n");

		if (!in.recentLog.isEmpty())
		{
			sb.append("**Recent warnings/errors**\n```\n");
			for (String line : in.recentLog)
			{
				sb.append(redactLine(line)).append('\n');
			}
			sb.append("```\n");
		}
		return fit(sb.toString());
	}

	/** Log lines can carry webhook urls, bearer tokens and url query strings. */
	static String redactLine(String line)
	{
		if (line == null)
		{
			return "";
		}
		String out = LOG_SECRET.matcher(line).replaceAll(REDACTED);
		return QUERY_STRING.matcher(out).replaceAll("?" + REDACTED);
	}

	/** Same keys, secrets replaced. Sorted so two reports diff cleanly. */
	static Map<String, String> redact(Map<String, String> settings, Collection<String> extraSecretKeys)
	{
		Map<String, String> out = new TreeMap<>();
		for (Map.Entry<String, String> e : settings.entrySet())
		{
			out.put(e.getKey(), isSecret(e.getKey(), e.getValue(), extraSecretKeys) ? REDACTED : e.getValue());
		}
		return out;
	}

	static boolean isSecret(String key, String value, Collection<String> extraSecretKeys)
	{
		for (String extra : extraSecretKeys)
		{
			if (extra.equalsIgnoreCase(key))
			{
				return true;
			}
		}
		return SECRET_KEY.matcher(key).find()
			|| (value != null && SECRET_VALUE.matcher(value).find());
	}

	/** Keeps the Markdown fences balanced when a long report is cut. */
	private static String fit(String text)
	{
		if (text.length() <= MAX_LENGTH)
		{
			return text;
		}
		String cut = text.substring(0, MAX_LENGTH - 40);
		int fences = cut.split("```", -1).length - 1;
		String tail = (fences % 2 == 1 ? "\n```" : "") + "\n(report cut to fit Discord)\n";
		return cut + tail;
	}

	private static String orNone(String s)
	{
		return s == null || s.trim().isEmpty() ? NOT_PROVIDED : s.trim();
	}

	static String osDescription()
	{
		return System.getProperty("os.name", "?") + " " + System.getProperty("os.version", "")
			+ " (" + System.getProperty("os.arch", "?") + "), Java " + System.getProperty("java.version", "?");
	}
}
