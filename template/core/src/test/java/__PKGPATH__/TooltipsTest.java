package __PACKAGE__;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertTrue;

import org.junit.Test;

public class TooltipsTest
{
	private static final String LONG = "Opens a form, copies a ready bug report and opens our Discord "
		+ "bug-reports channel. Nothing is sent by the plugin unless you press the button and confirm it.";

	private static String[] lines(String html)
	{
		assertTrue(html.startsWith("<html>") && html.endsWith("</html>"));
		return html.substring(6, html.length() - 7).split("<br>");
	}

	@Test
	public void longTextWrapsAndKeepsEveryWordWhole()
	{
		String[] lines = lines(Tooltips.wrap(LONG));
		assertTrue("expected several lines, got " + lines.length, lines.length >= 3);
		for (String line : lines)
		{
			assertTrue("line too long: " + line, line.length() <= Tooltips.WIDTH);
		}
		assertEquals("no word may be dropped, split or duplicated", LONG, String.join(" ", lines));
	}

	@Test
	public void shortTextIsOneLine()
	{
		assertEquals("<html>Short and sweet</html>", Tooltips.wrap("Short and sweet"));
	}

	@Test
	public void aWordLongerThanTheWidthIsNeverBroken()
	{
		String word = "Supercalifragilisticexpialidocious";
		String[] lines = lines(Tooltips.wrap("a " + word + " b", 10));
		assertEquals(3, lines.length);
		assertEquals(word, lines[1]);
	}

	@Test
	public void escapesMarkupSoItShowsAsTyped()
	{
		assertEquals("<html>a &lt;b&gt; &amp; c &amp;lt;</html>", Tooltips.wrap("a <b> & c &lt;"));
		assertFalse(Tooltips.wrap("<script>x</script>").contains("<script>"));
	}

	@Test
	public void whitespaceIsCollapsedAndBlankGivesNoTooltip()
	{
		assertEquals("<html>a b c</html>", Tooltips.wrap("  a \n\t b   c "));
		assertNull(Tooltips.wrap(null));
		assertNull(Tooltips.wrap("   "));
	}
}
