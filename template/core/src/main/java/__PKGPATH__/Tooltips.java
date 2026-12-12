package __PACKAGE__;

/**
 * Builds Swing tooltips that wrap like a paragraph.
 *
 * <p>Swing draws a plain tooltip on one line, however long. RuneLite's config
 * panel does the same for setting descriptions: it builds
 * {@code "<html>" + name + ":<br>" + description + "</html>"} with no width, so
 * a 200-character description runs across the whole screen. The description
 * sits inside that HTML, so a config description wraps by carrying its own
 * {@code <br>} at word boundaries (about 50-60 characters a line;
 * {@code HubRulesTest} fails a longer run). A tooltip built in code wraps with
 * {@link #wrap(String)} instead.
 */
public final class Tooltips
{
	/** Characters a line may hold before the next word starts a new one. */
	public static final int WIDTH = 55;

	private Tooltips()
	{
	}

	/** {@code text} as an HTML tooltip, wrapped at {@link #WIDTH} characters. */
	public static String wrap(String text)
	{
		return wrap(text, WIDTH);
	}

	/**
	 * {@code text} as an HTML tooltip with a {@code <br>} at a word boundary
	 * once a line would pass {@code width} characters. A word longer than
	 * {@code width} stays whole on its own line. The text is escaped, so
	 * {@code <}, {@code >} and {@code &} are shown as typed. Null or blank
	 * text gives null, which Swing treats as no tooltip.
	 */
	public static String wrap(String text, int width)
	{
		if (text == null || text.trim().isEmpty())
		{
			return null;
		}
		StringBuilder out = new StringBuilder("<html>");
		int line = 0;
		for (String word : text.trim().split("\\s+"))
		{
			if (line > 0 && line + 1 + word.length() > width)
			{
				out.append("<br>");
				line = 0;
			}
			else if (line > 0)
			{
				out.append(' ');
				line++;
			}
			out.append(escape(word));
			line += word.length();
		}
		return out.append("</html>").toString();
	}

	private static String escape(String s)
	{
		return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;");
	}
}
