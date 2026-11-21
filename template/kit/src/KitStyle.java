package __PACKAGE__.kit;

import java.awt.Color;
import java.awt.Font;
import java.awt.FontMetrics;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import net.runelite.client.ui.ColorScheme;
import net.runelite.client.ui.FontManager;

/**
 * Design tokens, fonts and text helpers of the overlay standard
 * (docs/overlay-standard.md in runelite-plugin-dev, section 2).
 *
 * <p>VENDORED FILE. Do not edit here: change it in runelite-plugin-dev
 * {@code template/kit/} and re-sync with {@code scripts/kit-sync.sh}. An edited
 * copy is reported as modified by {@code scripts/kit-sync.sh --check}.
 *
 * <p>ASCII only. The OSRS bitmap fonts have no glyphs beyond ASCII, so a
 * Unicode ellipsis or arrow renders as a tofu box. Truncate with "..", paint
 * arrows and dots, use sprites for icons.
 */
public final class KitStyle
{
	private KitStyle()
	{
	}

	// ---- In-game overlay tokens (standard 2.1) ----
	public static final Color BACKGROUND = new Color(22, 22, 26, 220);
	public static final Color ACCENT = new Color(0xE0, 0xB0, 0x40);
	public static final Color TEXT = new Color(0xEE, 0xEE, 0xEE);
	public static final Color MUTED = new Color(0x9A, 0x9A, 0xA2);
	public static final Color DIM = new Color(0x80, 0x80, 0x88);
	public static final Color GOOD = new Color(0x5C, 0xC8, 0x5C);
	public static final Color WARN = new Color(0xE8, 0xB1, 0x3F);
	public static final Color DANGER = new Color(0xE0, 0x5A, 0x50);
	public static final Color RULE = new Color(255, 255, 255, 36);
	public static final Color BAR_TRACK = new Color(0, 0, 0, 140);
	public static final Color BAR_BORDER = new Color(255, 255, 255, 28);

	// ---- Sidebar tokens (standard 2.2) ----
	public static final Color PANEL_GROUND = ColorScheme.DARK_GRAY_COLOR;
	public static final Color CARD_GROUND = ColorScheme.DARKER_GRAY_COLOR;
	public static final Color SLOT_GROUND = new Color(0x3A, 0x3A, 0x3A);
	public static final Color METER_TRACK = new Color(20, 20, 20);

	// ---- Geometry (standard 2.3) ----
	public static final int WIDTH = 220;
	public static final int MIN_WIDTH = 140;
	public static final int PAD_X = 8;
	public static final int PAD_Y = 6;
	public static final int ROW_GAP = 3;
	public static final int GAP = 6;
	public static final int STRIPE = 3;
	public static final int DOT = 7;
	public static final int DOT_SLOT = 12;
	public static final int INDENT = 12;
	/** PluginPanel.PANEL_WIDTH minus the 8px panel border and 6px card padding. */
	public static final int CARD_INNER_WIDTH = 197;
	/** Dimmed (idle) activity card alpha, standard 4.1. */
	public static final float IDLE_ALPHA = 0.55f;

	public static Font small()
	{
		return font(0);
	}

	public static Font regular()
	{
		return font(1);
	}

	public static Font bold()
	{
		return font(2);
	}

	/**
	 * Headless unit tests may not have the client's font cache; fall back to a
	 * plain font so layout tests still run. Never mix in the default Swing
	 * fonts in production, only the OSRS ones.
	 */
	private static Font font(int kind)
	{
		try
		{
			switch (kind)
			{
				case 0:
					return FontManager.getRunescapeSmallFont();
				case 1:
					return FontManager.getRunescapeFont();
				default:
					return FontManager.getRunescapeBoldFont();
			}
		}
		catch (LinkageError | RuntimeException e)
		{
			return new Font(Font.SANS_SERIF, kind == 2 ? Font.BOLD : Font.PLAIN, kind == 0 ? 11 : 12);
		}
	}

	/**
	 * Shape antialiasing ON (smooth dots and chevrons), text antialiasing OFF:
	 * the OSRS fonts are pixel bitmaps and blur into grey halos otherwise.
	 */
	public static void prepare(Graphics2D g)
	{
		g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
		g.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_OFF);
	}

	/** Text with the mandatory 1px black drop shadow. Never call bare drawString on the canvas. */
	public static void shadowed(Graphics2D g, String text, int x, int baseline, Color color)
	{
		if (text == null || text.isEmpty())
		{
			return;
		}
		g.setColor(Color.BLACK);
		g.drawString(text, x + 1, baseline + 1);
		g.setColor(color);
		g.drawString(text, x, baseline);
	}

	/** Fits text into maxWidth pixels, truncating with ".." (two ASCII periods). */
	public static String fit(FontMetrics fm, String text, int maxWidth)
	{
		if (text == null || text.isEmpty() || maxWidth <= 0)
		{
			return "";
		}
		if (fm.stringWidth(text) <= maxWidth)
		{
			return text;
		}
		final int dots = fm.stringWidth("..");
		if (dots > maxWidth)
		{
			return "";
		}
		int end = text.length();
		while (end > 0 && fm.stringWidth(text.substring(0, end)) + dots > maxWidth)
		{
			end--;
		}
		return text.substring(0, end).trim() + "..";
	}

	/** Same colour at a fraction of its alpha. */
	public static Color withAlpha(Color c, int alpha)
	{
		return new Color(c.getRed(), c.getGreen(), c.getBlue(), Math.max(0, Math.min(255, alpha)));
	}

	/** Clamps a progress fraction to 0..1 and maps NaN to 0. */
	public static double clamp01(double v)
	{
		return Double.isNaN(v) ? 0 : Math.max(0, Math.min(1, v));
	}
}
