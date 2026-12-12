package __PACKAGE__;

import static org.junit.Assert.assertTrue;

import java.awt.Font;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import net.runelite.client.ui.FontManager;
import org.junit.Test;

/**
 * Plugin Hub rules that a reviewer has rejected a plugin for, checked on every
 * {@code ./gradlew build} so they fail here instead of in review.
 *
 * <p>Each rule names where it came from. Comments and string literals are
 * stripped first, so a javadoc saying "never use java.io.File" does not fail
 * the build and teach everyone to ignore it.
 */
public class HubRulesTest
{
	private static final Path MAIN = Paths.get("src", "main", "java");

	private static final class Rule
	{
		final Pattern pattern;
		final String why;

		Rule(String regex, String why)
		{
			this.pattern = Pattern.compile(regex);
			this.why = why;
		}
	}

	private static final List<Rule> RULES = List.of(
		// plugin-hub #20149: "New plugins are required to use the Filepath API".
		new Rule("\\bjava\\.io\\.File\\b(?![A-Za-z0-9_])",
			"java.io.File: use the Filepath API (@PluginDescriptor internalName + the plugin's data directory)"),
		new Rule("\\bnew\\s+File\\s*\\(",
			"new File(...): use the Filepath API, never a hand-built path"),
		new Rule("\\bRUNELITE_DIR\\b",
			"RuneLite.RUNELITE_DIR: use the Filepath API's plugin directory"),
		// Plugins run from inside a jar; getResource returns a jar: URL that
		// breaks on the Hub even when it works from ./gradlew run.
		new Rule("\\.getResource\\s*\\(",
			"getResource(...): use getResourceAsStream, even to check that a resource exists"),
		new Rule("\\bClass\\.forName\\b|\\bgetDeclared(Method|Field|Constructor)s?\\b|\\bjava\\.lang\\.reflect\\b",
			"reflection: an automatic rejection. Talk to other plugins through PluginMessage"),
		new Rule("\\bProcessBuilder\\b|Runtime\\.getRuntime\\(\\)\\.exec",
			"subprocess: an automatic rejection"),
		new Rule("\\bURLClassLoader\\b|\\bdefineClass\\b",
			"dynamic class loading: an automatic rejection"),
		// Performance monitoring is dev-only (src/test: PerfMonitor, PerfWatchdog).
		// Shipped code carries PerfProbe and nothing that samples threads or GC.
		new Rule("\\bjava\\.lang\\.management\\b|\\bManagementFactory\\b|\\bThreadMXBean\\b",
			"java.lang.management in shipped code: monitoring belongs in src/test (PerfMonitor), so it cannot cost a player anything")
	);

	@Test
	public void mainSourcesFollowHubRules() throws IOException
	{
		List<String> violations = new ArrayList<>();
		for (Path file : javaFiles())
		{
			String code = stripCommentsAndStrings(new String(Files.readAllBytes(file), StandardCharsets.UTF_8));
			for (Rule rule : RULES)
			{
				Matcher m = rule.pattern.matcher(code);
				while (m.find())
				{
					violations.add(file + ":" + lineOf(code, m.start()) + "  " + rule.why);
				}
			}
		}
		assertTrue("Plugin Hub rule violations:\n  " + String.join("\n  ", violations), violations.isEmpty());
	}

	/**
	 * RuneLite saves the user's dragged sidebar order in their profile; a per-plugin
	 * "Sidebar position" setting fights it (Board 2026-12-11). The key is a string
	 * literal, which the rules above strip, so this reads the raw source.
	 */
	private static final Pattern SIDEBAR_POSITION_KEY =
		Pattern.compile("keyName\\s*=\\s*\"sidebarPosition\"");

	@Test
	public void noSidebarPositionSetting() throws IOException
	{
		List<String> violations = new ArrayList<>();
		for (Path file : javaFiles())
		{
			String raw = new String(Files.readAllBytes(file), StandardCharsets.UTF_8);
			Matcher m = SIDEBAR_POSITION_KEY.matcher(raw);
			while (m.find())
			{
				violations.add(file + ":" + lineOf(raw, m.start())
					+ "  keyName \"sidebarPosition\": drop the setting, RuneLite's drag order is the only control");
			}
		}
		assertTrue("Sidebar position setting found:\n  " + String.join("\n  ", violations), violations.isEmpty());
	}

	@Test
	public void sidebarPositionCheckCatchesWhatItClaims()
	{
		assertTrue(SIDEBAR_POSITION_KEY.matcher("@ConfigItem(keyName = \"sidebarPosition\", name = \"x\")").find());
		assertTrue(SIDEBAR_POSITION_KEY.matcher("keyName=\"sidebarPosition\"").find());
		assertTrue(!SIDEBAR_POSITION_KEY.matcher("keyName = \"showOverlay\"").find());
	}

	/** The checker has to fire on what it is meant to catch, or its silence means nothing. */
	@Test
	public void rulesCatchWhatTheyClaim()
	{
		String[] bad = {
			"import java.io.File;",
			"Path p = new File(x).toPath();",
			"Path p = RuneLite.RUNELITE_DIR.toPath();",
			"URL u = getClass().getResource(\"/a.png\");",
			"Class.forName(\"x\");",
			"new ProcessBuilder(\"ls\");",
			"ManagementFactory.getThreadMXBean();",
		};
		for (String line : bad)
		{
			String code = stripCommentsAndStrings(line);
			assertTrue("no rule caught: " + line, RULES.stream().anyMatch(r -> r.pattern.matcher(code).find()));
		}
		String[] good = {
			"import java.io.FileInputStream;",
			"InputStream in = getClass().getResourceAsStream(\"/a.png\");",
			"// never use java.io.File or getResource(",
			"String s = \"new File(\";",
		};
		for (String line : good)
		{
			String code = stripCommentsAndStrings(line);
			assertTrue("false positive: " + line, RULES.stream().noneMatch(r -> r.pattern.matcher(code).find()));
		}
	}

	/** Longest run of text, in characters, a tooltip may show without a {@code <br>}. */
	static final int MAX_TOOLTIP_LINE = 60;

	private static final Pattern DESCRIPTION = Pattern.compile("\\bdescription\\s*=\\s*((?:\"(?:[^\"\\\\\n]|\\\\.)*\"\\s*\\+?\\s*)+)");
	private static final Pattern STRING = Pattern.compile("\"((?:[^\"\\\\\n]|\\\\.)*)\"");

	/**
	 * RuneLite builds every setting tooltip as {@code "<html>" + name + ":<br>" +
	 * description + "</html>"} with no width, so a long description shows on one
	 * line across the screen (ConfigPanel.java:356; :221 for the plugin title and
	 * :310 for sections). Put a {@code <br>} at a word boundary every 50-60
	 * characters in each {@code description}, and build tooltips in code with
	 * {@code Tooltips.wrap(...)}.
	 */
	@Test
	public void tooltipsWrapLikeAParagraph() throws IOException
	{
		List<String> violations = new ArrayList<>();
		for (Path file : javaFiles())
		{
			violations.addAll(longTooltips(file.toString(), new String(Files.readAllBytes(file), StandardCharsets.UTF_8)));
		}
		assertTrue("Tooltip text over " + MAX_TOOLTIP_LINE + " characters with no <br> (it shows on one line across the screen):\n  "
			+ String.join("\n  ", violations), violations.isEmpty());
	}

	/** The wrap check has to fail on a 200-character description and pass on a wrapped one. */
	@Test
	public void wrapCheckCatchesWhatItClaims()
	{
		String twoHundred = "word ".repeat(40).trim();
		assertTrue(twoHundred.length() >= 160);
		String bad = "@ConfigItem(keyName = \"a\", description = \"" + twoHundred + "\")";
		assertTrue("a long description must fail", longTooltips("F.java", bad).size() == 1);
		assertTrue("a long concatenated description must fail",
			longTooltips("F.java", "description = \"" + "word ".repeat(8) + "\" + \"" + "word ".repeat(8) + "\"").size() == 1);
		assertTrue("a long setToolTipText literal must fail",
			longTooltips("F.java", "label.setToolTipText(\"" + twoHundred + "\");").size() == 1);
		assertTrue("a long literal with a trailing variable must fail",
			longTooltips("F.java", "label.setToolTipText(\"" + twoHundred + "\" + name);").size() == 1);

		String wrapped = String.join("<br>", "word word word word word word word word word word",
			"word word word word word word word word word word");
		assertTrue("a wrapped description must pass",
			longTooltips("F.java", "description = \"" + wrapped + "\"").isEmpty());
		assertTrue("Tooltips.wrap must pass",
			longTooltips("F.java", "label.setToolTipText(Tooltips.wrap(\"" + twoHundred + "\"));").isEmpty());
		assertTrue("a comment is not a tooltip",
			longTooltips("F.java", "// description = \"" + twoHundred + "\"").isEmpty());
		assertTrue("a variable tooltip has no literal to check",
			longTooltips("F.java", "b.setToolTipText(tooltip);").isEmpty());
	}

	/** One {@code file:line  "text"} entry per description or tooltip literal in {@code src} with an over-long unwrapped run. */
	static List<String> longTooltips(String name, String src)
	{
		String code = stripComments(src);
		List<String> out = new ArrayList<>();
		Matcher d = DESCRIPTION.matcher(code);
		while (d.find())
		{
			check(name, code, d.start(), joinLiterals(d.group(1)), out);
		}
		Matcher t = Pattern.compile("\\bsetToolTipText\\s*\\(").matcher(code);
		while (t.find())
		{
			String arg = argument(code, t.end());
			if (!arg.contains("Tooltips.wrap("))
			{
				check(name, code, t.start(), joinLiterals(arg), out);
			}
		}
		return out;
	}

	private static void check(String name, String code, int at, String text, List<String> out)
	{
		for (String run : text.split("(?i)<br\\s*/?>"))
		{
			String shown = run.replaceAll("<[^>]*>", "").trim();
			if (shown.length() > MAX_TOOLTIP_LINE)
			{
				out.add(name + ":" + lineOf(code, at) + "  " + shown.length() + " characters with no <br>: \""
					+ shown.substring(0, 40) + "...\"");
				return;
			}
		}
	}

	/** Every string literal in {@code expr}, concatenated, as the compiler would see them. */
	private static String joinLiterals(String expr)
	{
		StringBuilder sb = new StringBuilder();
		Matcher m = STRING.matcher(expr);
		while (m.find())
		{
			sb.append(m.group(1).replace("\\\"", "\"").replace("\\\\", "\\"));
		}
		return sb.toString();
	}

	/** The text from {@code from} up to the parenthesis that closes the call, string literals skipped over. */
	private static String argument(String code, int from)
	{
		int depth = 1;
		int i = from;
		while (i < code.length() && depth > 0)
		{
			char c = code.charAt(i);
			if (c == '"')
			{
				i = literalEnd(code, i, c);
				continue;
			}
			depth += c == '(' ? 1 : c == ')' ? -1 : 0;
			i++;
		}
		return code.substring(from, Math.min(i, code.length()));
	}

	/** Blanks comments, keeping string literals and newlines. */
	private static String stripComments(String src)
	{
		StringBuilder out = new StringBuilder(src.length());
		int i = 0;
		while (i < src.length())
		{
			int end = commentOrLiteralEnd(src, i);
			if (end < 0 || src.charAt(i) == '"' || src.charAt(i) == '\'')
			{
				int to = end < 0 ? i + 1 : end;
				out.append(src, i, to);
				i = to;
			}
			else
			{
				blank(src, i, end, out);
				i = end;
			}
		}
		return out.toString();
	}

	/** Marker a line can carry when a non-RuneLite-font character in a literal is deliberate (never drawn in Swing). */
	private static final String GLYPH_OK = "glyph-ok";

	/**
	 * RuneLite draws every Swing label, tooltip, button and config row in the
	 * RuneScape font. A character that font lacks renders as a broken box
	 * (GIM's Quick Settings label did). Every string literal in shipped code
	 * has to be drawable, so a stray arrow, emoji or gear fails here and is sent
	 * back instead of reaching a player. Put {@code glyph-ok} in a comment on
	 * the same line for a literal that is never displayed.
	 */
	@Test
	public void stringLiteralsOnlyUseGlyphsTheRuneLiteFontDraws() throws IOException
	{
		Font font = FontManager.getRunescapeFont();
		List<String> violations = new ArrayList<>();
		for (Path file : javaFiles())
		{
			violations.addAll(undisplayableLiterals(file.toString(),
				new String(Files.readAllBytes(file), StandardCharsets.UTF_8), font));
		}
		assertTrue("String literals the RuneLite font cannot draw (they show as a broken box):\n  "
			+ String.join("\n  ", violations), violations.isEmpty());
	}

	/** The glyph check has to fail on the broken box and pass on plain text, or its silence means nothing. */
	@Test
	public void glyphCheckCatchesWhatItClaims()
	{
		Font font = FontManager.getRunescapeFont();
		// U+2699 GEAR and U+1F680 ROCKET are not in the RuneScape font.
		String broken = "String label = \"\\u2699 Quick Settings\"; String tip = \"Go 🚀\";";
		List<String> found = undisplayableLiterals("Fixture.java", broken, font);
		assertTrue("expected both broken strings to be named, got " + found, found.size() == 2);
		assertTrue("the failure must name the file and the string: " + found.get(0),
			found.get(0).startsWith("Fixture.java:1") && found.get(0).contains("Quick Settings"));

		assertTrue("plain ASCII must pass",
			undisplayableLiterals("Fixture.java", "String s = \"Quick Settings (3 of 10) - ok!\";", font).isEmpty());
		assertTrue("a comment is not displayed",
			undisplayableLiterals("Fixture.java", "// \"⚙\"\n/* ⚙ */", font).isEmpty());
		assertTrue("glyph-ok opts a line out",
			undisplayableLiterals("Fixture.java", "String s = \"⚙\"; // " + GLYPH_OK, font).isEmpty());
	}

	/** One {@code file:line  "text"} entry per string literal in {@code src} that {@code font} cannot draw. */
	static List<String> undisplayableLiterals(String name, String src, Font font)
	{
		List<String> out = new ArrayList<>();
		String[] lines = src.split("\n", -1);
		int i = 0;
		int line = 1;
		while (i < src.length())
		{
			int end = commentOrLiteralEnd(src, i);
			if (end < 0)
			{
				line += src.charAt(i++) == '\n' ? 1 : 0;
				continue;
			}
			if (src.charAt(i) == '"' && end - i >= 2)
			{
				String text = unescapeUnicode(src.substring(i + 1, end - 1));
				if (font.canDisplayUpTo(text) != -1 && !lines[line - 1].contains(GLYPH_OK))
				{
					out.add(name + ":" + line + "  \"" + text + "\"  has a character the RuneLite font cannot draw");
				}
			}
			for (int k = i; k < end; k++)
			{
				line += src.charAt(k) == '\n' ? 1 : 0;
			}
			i = end;
		}
		return out;
	}

	/** Java resolves {@code \}{@code uXXXX} before lexing; do the same so an escaped glyph is checked too. */
	private static String unescapeUnicode(String s)
	{
		Matcher m = Pattern.compile("\\\\u+([0-9a-fA-F]{4})").matcher(s);
		StringBuilder sb = new StringBuilder();
		while (m.find())
		{
			m.appendReplacement(sb, Matcher.quoteReplacement(String.valueOf((char) Integer.parseInt(m.group(1), 16))));
		}
		return m.appendTail(sb).toString();
	}

	private static List<Path> javaFiles() throws IOException
	{
		if (!Files.isDirectory(MAIN))
		{
			return List.of();
		}
		try (Stream<Path> walk = Files.walk(MAIN))
		{
			return walk.filter(p -> p.toString().endsWith(".java")).collect(Collectors.toList());
		}
	}

	private static int lineOf(String code, int offset)
	{
		int line = 1;
		for (int i = 0; i < offset; i++)
		{
			if (code.charAt(i) == '\n')
			{
				line++;
			}
		}
		return line;
	}

	/**
	 * Replaces comments and the contents of string and char literals with
	 * spaces, keeping newlines so reported line numbers stay right.
	 */
	static String stripCommentsAndStrings(String src)
	{
		StringBuilder out = new StringBuilder(src.length());
		int i = 0;
		while (i < src.length())
		{
			int end = commentOrLiteralEnd(src, i);
			if (end < 0)
			{
				out.append(src.charAt(i));
				i++;
			}
			else
			{
				blank(src, i, end, out);
				i = end;
			}
		}
		return out.toString();
	}

	/** Where the comment or literal starting at {@code i} ends, or -1 when none starts there. */
	private static int commentOrLiteralEnd(String src, int i)
	{
		if (src.startsWith("//", i))
		{
			int end = src.indexOf('\n', i);
			return end < 0 ? src.length() : end;
		}
		if (src.startsWith("/*", i))
		{
			int end = src.indexOf("*/", i + 2);
			return end < 0 ? src.length() : end + 2;
		}
		char c = src.charAt(i);
		return c == '"' || c == '\'' ? literalEnd(src, i, c) : -1;
	}

	private static int literalEnd(String src, int start, char quote)
	{
		int i = start + 1;
		while (i < src.length() && src.charAt(i) != quote && src.charAt(i) != '\n')
		{
			i += src.charAt(i) == '\\' ? 2 : 1;
		}
		return Math.min(i + 1, src.length());
	}

	private static void blank(String src, int from, int to, StringBuilder out)
	{
		for (int i = from; i < to; i++)
		{
			out.append(src.charAt(i) == '\n' ? '\n' : ' ');
		}
	}
}
