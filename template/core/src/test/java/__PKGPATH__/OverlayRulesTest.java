package __PACKAGE__;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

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
import org.junit.Test;

/**
 * Hard rule (Board 2026-12-10): every overlay uses the plugin's own overlay
 * style, never RuneLite's stock look. "None of it should be the stock panel
 * component; it should all be using our overlays."
 *
 * <p>Two things fail the build in {@code src/main}:
 * <ul>
 *   <li>{@code PanelComponent}, {@code TitleComponent} or {@code LineComponent}
 *       in a class that does not also use the plugin's overlay style
 *       ({@code OverlayStyle} or {@code OverlayTheme}). Framing the stock
 *       components with the style (GIM's {@code OverlayStyle.frame}) is the
 *       accepted pattern; drawing them bare is the stock look.</li>
 *   <li>{@code OverlayUtil.renderTextLocation(..., Color.WHITE)}: plain white
 *       text with no shadow or style.</li>
 * </ul>
 * Comments and string literals are stripped first, as in {@link HubRulesTest}.
 */
public class OverlayRulesTest
{
	private static final Path MAIN = Paths.get("src", "main", "java");

	private static final Pattern STOCK = Pattern.compile("\\b(PanelComponent|TitleComponent|LineComponent)\\b");
	private static final Pattern STYLE = Pattern.compile("\\b\\w*(OverlayStyle|OverlayTheme)\\b");
	private static final Pattern WHITE_TEXT = Pattern.compile(
		"\\bOverlayUtil\\s*\\.\\s*renderTextLocation\\s*\\([^;]*\\bColor\\s*\\.\\s*WHITE\\b", Pattern.DOTALL);

	@Test
	public void mainSourcesUseTheOverlayStyle() throws IOException
	{
		List<String> violations = new ArrayList<>();
		for (Path file : javaFiles())
		{
			violations.addAll(violations(file.toString(), new String(Files.readAllBytes(file), StandardCharsets.UTF_8)));
		}
		assertTrue("Stock-styled overlays (hard rule: use the plugin's OverlayStyle/OverlayTheme):\n  "
			+ String.join("\n  ", violations), violations.isEmpty());
	}

	/** One {@code file:line  why} entry per stock-look use in {@code src}. */
	static List<String> violations(String name, String src)
	{
		String code = HubRulesTest.stripCommentsAndStrings(src);
		List<String> out = new ArrayList<>();
		if (!STYLE.matcher(code).find())
		{
			Matcher m = STOCK.matcher(code);
			while (m.find())
			{
				out.add(name + ":" + lineOf(code, m.start()) + "  " + m.group(1)
					+ " without the plugin's OverlayStyle: that is the stock RuneLite look");
			}
		}
		Matcher w = WHITE_TEXT.matcher(code);
		while (w.find())
		{
			out.add(name + ":" + lineOf(code, w.start()) + "  OverlayUtil.renderTextLocation with Color.WHITE: plain white text, use the overlay style");
		}
		return out;
	}

	/** The checker has to fire on what it is meant to catch, and stay quiet on what is allowed. */
	@Test
	public void ruleCatchesWhatItClaims()
	{
		String stock = "class AggressionOverlay extends OverlayPanel\n{\n"
			+ "\tprivate final PanelComponent panel = new PanelComponent();\n"
			+ "\tvoid r() { panel.getChildren().add(TitleComponent.builder().text(\"x\").build()); }\n}\n";
		List<String> found = violations("Stock.java", stock);
		assertTrue("stock PanelComponent must fail: " + found, found.size() >= 2);
		assertTrue("must name file and line: " + found.get(0), found.get(0).startsWith("Stock.java:3"));

		String framed = "class GroupBoxOverlay extends Overlay\n{\n"
			+ "\tprivate final PanelComponent panel = new PanelComponent();\n"
			+ "\tvoid r(Graphics2D g) { OverlayStyle.frame(g, panel); }\n}\n";
		assertEquals("a component framed by OverlayStyle passes", List.of(), violations("Framed.java", framed));

		String themed = "class X { LineComponent l; void r(Graphics2D g) { OverlayTheme.panel(g, 1, 1); } }";
		assertEquals("OverlayTheme counts as the plugin's style", List.of(), violations("Themed.java", themed));

		String white = "class W { void r(Graphics2D g, Point p) {\n"
			+ "\tOverlayUtil.renderTextLocation(g, p, \"hi\",\n\t\tColor.WHITE);\n} }";
		List<String> whiteFound = violations("White.java", white);
		assertEquals("white renderTextLocation must fail: " + whiteFound, 1, whiteFound.size());

		String coloured = "class C { void r(Graphics2D g, Point p) { OverlayUtil.renderTextLocation(g, p, \"hi\", OverlayTheme.TEXT); } }";
		assertEquals("a styled colour passes", List.of(), violations("Coloured.java", coloured));

		String mention = "// never use PanelComponent bare\nclass M { String s = \"PanelComponent\"; }";
		assertEquals("comments and strings are not code", List.of(), violations("Mention.java", mention));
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
}
