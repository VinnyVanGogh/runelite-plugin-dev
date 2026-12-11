package __PACKAGE__;

import java.awt.Component;
import java.awt.Container;
import java.awt.Dimension;
import java.awt.Rectangle;
import java.util.ArrayList;
import java.util.List;
import javax.swing.AbstractButton;
import javax.swing.Icon;
import javax.swing.JComponent;
import javax.swing.JLabel;

/**
 * Walks a Swing tree laid out at the sidebar width and reports every place a player could not read the full text
 * or would not get hover text. Headless: no window is shown.
 *
 * <p>Rules (Board 2026-12-10: "you can always read the full text; they always have hover text, whether they're
 * short or an icon"):
 * <ol>
 * <li><b>clipped</b>: a JLabel or button needs more room than the layout gave it (wider, or taller for wrapped
 * text), counting every ancestor that cuts it off.</li>
 * <li><b>short</b>: text of three characters or fewer, or an icon with no text, needs a tooltip.</li>
 * <li><b>ellipsis</b>: text ending in "..." or the ellipsis character must have a tooltip that carries the full
 * text, so a shortened form never loses its words.</li>
 * </ol>
 */
final class UiAudit
{
	/** RuneLite's sidebar is {@code PluginPanel.PANEL_WIDTH} (225) wide, minus its own scroll bar. */
	static final int PANEL_WIDTH = 225;
	static final int PANEL_HEIGHT = 600;
	static final int SHORT_TEXT_MAX = 3;

	private UiAudit()
	{
	}

	/** Lay {@code root} out at 225 px and return one message per violation (empty when it is clean). */
	static List<String> audit(JComponent root)
	{
		return audit(root, PANEL_WIDTH);
	}

	static List<String> audit(JComponent root, int width)
	{
		layout(root, width);
		List<String> found = new ArrayList<>();
		walk(root, root, found);
		return found;
	}

	/** Assert helper: one message with every violation, naming component, text and rule. */
	static String report(String what, List<String> violations)
	{
		return what + " has " + violations.size() + " unreadable or tooltip-less component(s):\n  "
			+ String.join("\n  ", violations);
	}

	/** Two passes: wrapping components change their height once they learn their width. */
	private static void layout(JComponent root, int width)
	{
		for (int pass = 0; pass < 2; pass++)
		{
			root.setSize(width, PANEL_HEIGHT);
			layoutTree(root);
			Dimension pref = root.getPreferredSize();
			root.setSize(width, Math.max(pref.height, 1));
			layoutTree(root);
		}
	}

	private static void layoutTree(Component c)
	{
		if (c instanceof Container)
		{
			((Container) c).doLayout();
			for (Component child : ((Container) c).getComponents())
			{
				layoutTree(child);
			}
		}
	}

	private static void walk(JComponent root, Component c, List<String> out)
	{
		if (!c.isVisible() && c != root)
		{
			return;
		}
		if (c instanceof JLabel)
		{
			JLabel l = (JLabel) c;
			check(root, l, l.getText(), l.getIcon(), l.getToolTipText(), out);
		}
		else if (c instanceof AbstractButton)
		{
			AbstractButton b = (AbstractButton) c;
			check(root, b, b.getText(), b.getIcon(), b.getToolTipText(), out);
		}
		if (c instanceof Container)
		{
			for (Component child : ((Container) c).getComponents())
			{
				walk(root, child, out);
			}
		}
	}

	private static void check(JComponent root, JComponent c, String text, Icon icon, String tip, List<String> out)
	{
		String plain = plain(text);
		boolean hasText = !plain.isEmpty();
		boolean hasTip = tip != null && !tip.trim().isEmpty();

		if (hasText && clipped(root, c))
		{
			out.add(describe(c, text) + ": clipped, the full text does not fit " + visible(root, c).width + "x"
				+ visible(root, c).height + " px (needs " + c.getPreferredSize().width + "x"
				+ c.getPreferredSize().height + "). Wrap it (ReadableLabel) instead of cutting it off.");
		}
		if (!hasTip && ((hasText && plain.length() <= SHORT_TEXT_MAX) || (!hasText && icon != null)))
		{
			out.add(describe(c, text) + ": " + (hasText ? "short text" : "icon only")
				+ " with no tooltip. Add hover text (ShortLabel / IconButton require it).");
		}
		if (hasText && (plain.endsWith("...") || plain.endsWith("…")))
		{
			String stem = plain.substring(0, plain.length() - (plain.endsWith("...") ? 3 : 1)).trim();
			if (!hasTip || !plain(tip).contains(stem))
			{
				out.add(describe(c, text) + ": ends in an ellipsis but the tooltip does not carry the full text.");
			}
		}
	}

	private static boolean clipped(JComponent root, JComponent c)
	{
		Rectangle seen = visible(root, c);
		Dimension need = c.getPreferredSize();
		if (need.width > seen.width)
		{
			return true;
		}
		// Wrapped (html) text that is cut off at the bottom.
		return isHtml(c) && need.height > seen.height;
	}

	/** The part of {@code c} that is not cut off by its own bounds or any ancestor up to {@code root}. */
	static Rectangle visible(JComponent root, JComponent c)
	{
		Rectangle r = new Rectangle(0, 0, c.getWidth(), c.getHeight());
		Component node = c;
		while (node != root && node.getParent() != null)
		{
			Component parent = node.getParent();
			r.translate(node.getX(), node.getY());
			r = r.intersection(new Rectangle(0, 0, parent.getWidth(), parent.getHeight()));
			if (r.isEmpty())
			{
				return new Rectangle(0, 0, 0, 0);
			}
			node = parent;
		}
		// Back to the component's own origin so width/height read as "room this label has".
		return new Rectangle(0, 0, r.width, r.height);
	}

	private static boolean isHtml(JComponent c)
	{
		Object html = c.getClientProperty("html");
		return html != null;
	}

	static String plain(String s)
	{
		if (s == null)
		{
			return "";
		}
		String t = s.replaceAll("(?is)<style.*?</style>", " ").replaceAll("(?s)<[^>]*>", " ")
			.replace("&nbsp;", " ").replace("&lt;", "<").replace("&gt;", ">").replace("&amp;", "&");
		return t.replaceAll("\\s+", " ").trim();
	}

	private static String describe(JComponent c, String text)
	{
		String name = c.getName() == null ? "" : " name=" + c.getName();
		String shown = plain(text);
		if (shown.length() > 60)
		{
			shown = shown.substring(0, 60) + " [...]";
		}
		return c.getClass().getSimpleName() + name + " \"" + shown + "\" at " + path(c);
	}

	private static String path(Component c)
	{
		StringBuilder sb = new StringBuilder();
		for (Component n = c; n != null; n = n.getParent())
		{
			sb.insert(0, "/" + n.getClass().getSimpleName());
		}
		return sb.toString() + " (" + c.getX() + "," + c.getY() + " " + c.getWidth() + "x" + c.getHeight() + ")";
	}
}
