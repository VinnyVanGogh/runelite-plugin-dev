package __PACKAGE__;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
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
 *   <li>{@code OverlayPanel}, {@code PanelComponent}, {@code TitleComponent} or
 *       {@code LineComponent} in a class that does not also call the plugin's
 *       overlay style ({@code OverlayStyle.x} or {@code OverlayTheme.x}; an
 *       import or a name in a string or comment does not count). Framing the
 *       stock components with the style (GIM's {@code OverlayStyle.frame}) is
 *       the accepted pattern; drawing them bare is the stock look.</li>
 *   <li>{@code renderTextLocation(...)} with white text: {@code Color.WHITE},
 *       a static-imported {@code WHITE}, {@code Color.white},
 *       {@code new Color(255, 255, 255)} / {@code 0xFFFFFF}, or a variable or
 *       constant this file set to one of those. The call is matched across
 *       lines. Not covered: white passed through a helper method or a
 *       computed value; review those by eye.</li>
 * </ul>
 * Comments and string literals are stripped first, as in {@link HubRulesTest}.
 */
public class OverlayRulesTest
{
	private static final Path MAIN = Paths.get("src", "main", "java");

	/** RuneLite's stock overlay look. OverlayPanel is the base class that draws it, so it is banned bare too. */
	private static final Pattern STOCK = Pattern.compile("\\b(OverlayPanel|PanelComponent|TitleComponent|LineComponent)\\b");
	/** A real use of the style (a call or field on it); an import or a bare mention does not count. */
	private static final Pattern STYLE = Pattern.compile("\\b\\w*(OverlayStyle|OverlayTheme)\\s*\\.\\s*\\w");
	private static final Pattern IMPORT = Pattern.compile("(?m)^\\s*(import|package)\\b[^;]*;");
	/** A white colour literal: Color.WHITE, a static-imported WHITE, Color.white, new Color(255, 255, 255), 0xFFFFFF. */
	private static final String WHITE_EXPR = "(?:\\b(?:\\w+\\s*\\.\\s*)*WHITE\\b|\\b(?:\\w+\\s*\\.\\s*)*Color\\s*\\.\\s*white\\b"
		+ "|\\bnew\\s+(?:\\w+\\s*\\.\\s*)*Color\\s*\\(\\s*(?:255\\s*,\\s*255\\s*,\\s*255(?:\\s*,\\s*(?:255|0xFF|0xff))?|0x[fF]{6}|0x[fF]{8}|16777215)\\s*\\))";
	private static final Pattern WHITE_NAME = Pattern.compile("\\b(\\w+)\\s*=\\s*" + WHITE_EXPR);
	private static final Pattern WHITE = Pattern.compile(WHITE_EXPR);
	/** The whole call, from the method name to the statement's semicolon, across lines. */
	private static final Pattern TEXT_CALL = Pattern.compile("\\brenderTextLocation\\s*\\(([^;]*);", Pattern.DOTALL);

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
		if (!STYLE.matcher(IMPORT.matcher(code).replaceAll("")).find())
		{
			Matcher m = STOCK.matcher(code);
			while (m.find())
			{
				out.add(name + ":" + lineOf(code, m.start()) + "  " + m.group(1)
					+ " without the plugin's OverlayStyle: that is the stock RuneLite look");
			}
		}

		// White text: a white literal in the call, or a name this file set to white.
		Set<String> whiteNames = new HashSet<>();
		Matcher n = WHITE_NAME.matcher(code);
		while (n.find())
		{
			whiteNames.add(n.group(1));
		}
		Matcher call = TEXT_CALL.matcher(code);
		while (call.find())
		{
			String args = call.group(1);
			boolean white = WHITE.matcher(args).find();
			for (String var : whiteNames)
			{
				white |= Pattern.compile("\\b" + Pattern.quote(var) + "\\b").matcher(args).find();
			}
			if (white)
			{
				out.add(name + ":" + lineOf(code, call.start()) + "  renderTextLocation with white text: plain white text, use the overlay style");
			}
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
		assertTrue("must name file and line: " + found, found.stream().anyMatch(v -> v.startsWith("Stock.java:3")));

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

		// OverlayPanel draws the stock look on its own: a bare subclass fails, a framed one passes.
		assertEquals("bare OverlayPanel must fail", 1,
			violations("Bare.java", "class B extends OverlayPanel { }").size());
		assertEquals("OverlayPanel framed by the style passes", List.of(),
			violations("FramedPanel.java", "class B extends OverlayPanel { void r(Graphics2D g) { OverlayStyle.frame(g, 1, 1); } }"));

		// Naming the style is not using it: an import or a bare mention must not unlock the stock look.
		assertEquals("an import alone must not count as framing", 1,
			violations("Import.java", "import com.x.OverlayTheme;\nclass I extends OverlayPanel { }").size());
		assertEquals("a string or comment naming OverlayTheme must not count as framing", 1,
			violations("Named.java", "class N extends OverlayPanel { String s = \"OverlayTheme.panel\"; /* OverlayTheme.x */ }").size());

		// White text however it is spelled: other lines, a variable, a static import, new Color(255, 255, 255).
		String[] whites = {
			"class W { void r() { OverlayUtil.renderTextLocation(g, p, \"x\",\n\t\tColor.WHITE); } }",
			"class W { void r() { renderTextLocation(g, p, \"x\", WHITE); } }",
			"class W { void r() { Color c = Color.WHITE; OverlayUtil.renderTextLocation(g, p, \"x\", c); } }",
			"class W { static final Color TEXT = Color.WHITE; void r() { OverlayUtil.renderTextLocation(g, p, \"x\", TEXT); } }",
			"class W { void r() { OverlayUtil.renderTextLocation(g, p, \"x\", new Color(255, 255, 255)); } }",
			"class W { void r() { OverlayUtil.renderTextLocation(g, p, \"x\", new Color(0xFFFFFF)); } }",
			"class W { void r() { Color t = new Color(255,255,255,255);\n OverlayUtil.renderTextLocation(g, p, \"x\", t); } }",
			"class W { void r() { OverlayUtil.renderTextLocation(g, p, \"x\", Color.white); } }",
		};
		for (String src : whites)
		{
			assertEquals("white text must fail: " + src, 1, violations("W.java", src).size());
		}
		String notWhite = "class N { static final Color TEXT = Color.WHITE; Color red = Color.RED;\n"
			+ "\tvoid r() { OverlayUtil.renderTextLocation(g, p, \"x\", red); g.setColor(TEXT); } }";
		assertEquals("white used outside renderTextLocation, and a red variable, pass", List.of(), violations("N.java", notWhite));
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
