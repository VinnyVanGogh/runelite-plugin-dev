package __PACKAGE__.kit;

import java.awt.Color;
import java.awt.FontMetrics;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * The row vocabulary an overlay writes in: aligned rows, progress bars, icon
 * cells, rules and a tab strip. Every row is one line; there is deliberately
 * no wrapped-prose row (standard section 1, rule 2).
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public final class CardRows
{
	private static final int INLINE_BAR_HEIGHT = 14;
	private static final int TWO_TIER_BAR_HEIGHT = 6;

	private CardRows()
	{
	}

	/** Label left, value right in the default colours. */
	public static CardRow line(String label, String value)
	{
		return row(Slot.none(), label, KitStyle.TEXT, value, KitStyle.MUTED);
	}

	/** [slot] label ........ value. The value is measured first and never truncated. */
	public static CardRow row(Slot slot, String label, Color labelColor, String value, Color valueColor)
	{
		return new Row(slot, label, labelColor, value, valueColor, 0);
	}

	/** One indented, muted secondary line under a row. */
	public static CardRow sub(String text, Color color)
	{
		return new Row(Slot.none(), text, color, null, color, KitStyle.INDENT);
	}

	/** An inline 14px progress bar: left text and right text drawn inside the bar. */
	public static CardRow bar(Slot slot, String left, String right, double fraction, Color color)
	{
		return new InlineBar(slot, left, right, fraction, color);
	}

	/** A key/value line over a 6px bar, for denser cards. */
	public static CardRow twoTierBar(String left, String right, double fraction, Color color)
	{
		return new TwoTierBar(left, right, fraction, color);
	}

	/** A 1px divider inside one card. */
	public static CardRow rule()
	{
		return new Rule();
	}

	public static CardRow spacer(int pixels)
	{
		return new Spacer(pixels);
	}

	/** A horizontal strip of icon cells (icon over a small count). */
	public static CardRow cells(List<IconCell> cells)
	{
		return new Cells(new ArrayList<>(cells));
	}

	/** A tab strip; the selected tab gets a 2px accent underline. */
	public static CardRow tabs(List<String> labels, int selected)
	{
		return new Tabs(new ArrayList<>(labels), selected);
	}

	/** An icon and a short caption, e.g. "+42" under an attack icon. */
	public static final class IconCell
	{
		private final BufferedImage image;
		private final String fallback;
		private final String caption;
		private final Color color;

		public IconCell(BufferedImage image, String fallback, String caption, Color color)
		{
			this.image = image;
			this.fallback = fallback;
			this.caption = caption;
			this.color = color;
		}
	}

	private static final class Row extends CardRow
	{
		private final Slot slot;
		private final String label;
		private final Color labelColor;
		private final String value;
		private final Color valueColor;
		private final int indent;

		private Row(Slot slot, String label, Color labelColor, String value, Color valueColor, int indent)
		{
			this.slot = slot;
			this.label = label;
			this.labelColor = labelColor;
			this.value = value;
			this.valueColor = valueColor;
			this.indent = indent;
		}

		@Override
		public int height(Graphics2D g, int width)
		{
			g.setFont(KitStyle.regular());
			return g.getFontMetrics().getHeight();
		}

		@Override
		public void draw(Graphics2D g, int x, int y, int width)
		{
			g.setFont(KitStyle.regular());
			final FontMetrics fm = g.getFontMetrics();
			final int baseline = y + fm.getAscent();
			final int left = x + indent;
			slot.draw(g, left, y, fm.getHeight());
			final int valueWidth = value == null ? 0 : fm.stringWidth(value);
			final int labelX = left + slot.width(fm);
			final int room = x + width - labelX - (valueWidth > 0 ? valueWidth + KitStyle.GAP : 0);
			KitStyle.shadowed(g, KitStyle.fit(fm, label, room), labelX, baseline, labelColor);
			if (valueWidth > 0)
			{
				KitStyle.shadowed(g, value, x + width - valueWidth, baseline, valueColor);
			}
		}

		@Override
		public int minimumWidth(Graphics2D g)
		{
			g.setFont(KitStyle.regular());
			final FontMetrics fm = g.getFontMetrics();
			final int valueWidth = value == null ? 0 : fm.stringWidth(value) + KitStyle.GAP;
			final int labelWidth = label == null ? 0 : Math.min(fm.stringWidth(label), 60);
			return indent + slot.width(fm) + labelWidth + valueWidth;
		}
	}

	private static final class InlineBar extends CardRow
	{
		private final Slot slot;
		private final String left;
		private final String right;
		private final double fraction;
		private final Color color;

		private InlineBar(Slot slot, String left, String right, double fraction, Color color)
		{
			this.slot = slot;
			this.left = left;
			this.right = right;
			this.fraction = KitStyle.clamp01(fraction);
			this.color = color;
		}

		@Override
		public int height(Graphics2D g, int width)
		{
			return INLINE_BAR_HEIGHT;
		}

		@Override
		public void draw(Graphics2D g, int x, int y, int width)
		{
			g.setFont(KitStyle.small());
			final FontMetrics fm = g.getFontMetrics();
			g.setColor(KitStyle.BAR_TRACK);
			g.fillRect(x, y, width, INLINE_BAR_HEIGHT);
			g.setColor(KitStyle.withAlpha(color, 170));
			g.fillRect(x, y, (int) Math.round(width * fraction), INLINE_BAR_HEIGHT);
			final int baseline = y + (INLINE_BAR_HEIGHT - fm.getHeight()) / 2 + fm.getAscent();
			slot.draw(g, x + 2, y, INLINE_BAR_HEIGHT);
			final int rightWidth = right == null ? 0 : fm.stringWidth(right);
			final int leftX = x + 2 + slot.width(fm);
			final int room = x + width - 2 - leftX - (rightWidth > 0 ? rightWidth + KitStyle.GAP : 0);
			KitStyle.shadowed(g, KitStyle.fit(fm, left, room), leftX, baseline, Color.WHITE);
			if (rightWidth > 0)
			{
				KitStyle.shadowed(g, right, x + width - 2 - rightWidth, baseline, Color.WHITE);
			}
		}

		@Override
		public int minimumWidth(Graphics2D g)
		{
			g.setFont(KitStyle.small());
			final FontMetrics fm = g.getFontMetrics();
			return slot.width(fm) + 40 + (right == null ? 0 : fm.stringWidth(right));
		}
	}

	private static final class TwoTierBar extends CardRow
	{
		private final String left;
		private final String right;
		private final double fraction;
		private final Color color;

		private TwoTierBar(String left, String right, double fraction, Color color)
		{
			this.left = left;
			this.right = right;
			this.fraction = KitStyle.clamp01(fraction);
			this.color = color;
		}

		@Override
		public int height(Graphics2D g, int width)
		{
			g.setFont(KitStyle.small());
			return g.getFontMetrics().getHeight() + 1 + TWO_TIER_BAR_HEIGHT;
		}

		@Override
		public void draw(Graphics2D g, int x, int y, int width)
		{
			g.setFont(KitStyle.small());
			final FontMetrics fm = g.getFontMetrics();
			final int baseline = y + fm.getAscent();
			final int rightWidth = right == null ? 0 : fm.stringWidth(right);
			final int room = width - (rightWidth > 0 ? rightWidth + KitStyle.GAP : 0);
			KitStyle.shadowed(g, KitStyle.fit(fm, left, room), x, baseline, KitStyle.TEXT);
			if (rightWidth > 0)
			{
				KitStyle.shadowed(g, right, x + width - rightWidth, baseline, KitStyle.MUTED);
			}
			final int top = y + fm.getHeight() + 1;
			g.setColor(KitStyle.BAR_TRACK);
			g.fillRect(x, top, width, TWO_TIER_BAR_HEIGHT);
			g.setColor(color);
			g.fillRect(x + 1, top + 1, (int) Math.round((width - 2) * fraction), TWO_TIER_BAR_HEIGHT - 2);
			g.setColor(KitStyle.BAR_BORDER);
			g.drawRect(x, top, width - 1, TWO_TIER_BAR_HEIGHT - 1);
		}
	}

	private static final class Rule extends CardRow
	{
		@Override
		public int height(Graphics2D g, int width)
		{
			return 3;
		}

		@Override
		public void draw(Graphics2D g, int x, int y, int width)
		{
			g.setColor(KitStyle.RULE);
			g.fillRect(x, y + 1, width, 1);
		}
	}

	private static final class Spacer extends CardRow
	{
		private final int pixels;

		private Spacer(int pixels)
		{
			this.pixels = Math.max(0, pixels);
		}

		@Override
		public int height(Graphics2D g, int width)
		{
			return pixels;
		}

		@Override
		public void draw(Graphics2D g, int x, int y, int width)
		{
		}
	}

	private static final class Cells extends CardRow
	{
		private static final int ICON = 16;
		private static final int CELL_GAP = 4;

		private final List<IconCell> cells;

		private Cells(List<IconCell> cells)
		{
			this.cells = cells;
		}

		@Override
		public int height(Graphics2D g, int width)
		{
			return ICON + 1 + captionHeight(g);
		}

		private int captionHeight(Graphics2D g)
		{
			g.setFont(KitStyle.small());
			return g.getFontMetrics().getHeight();
		}

		@Override
		public void draw(Graphics2D g, int x, int y, int width)
		{
			g.setFont(KitStyle.small());
			final FontMetrics fm = g.getFontMetrics();
			final int slotWidth = cells.isEmpty() ? 0 : Math.max(ICON, width / cells.size() - CELL_GAP);
			int cx = x;
			for (IconCell cell : cells)
			{
				KitIcons.draw(g, cell.image, cell.fallback, cx + (slotWidth - ICON) / 2, y, ICON);
				final String text = KitStyle.fit(fm, cell.caption, slotWidth + CELL_GAP);
				final int tx = cx + (slotWidth - fm.stringWidth(text)) / 2;
				KitStyle.shadowed(g, text, tx, y + ICON + 1 + fm.getAscent(), cell.color);
				cx += slotWidth + CELL_GAP;
			}
		}

		@Override
		public int minimumWidth(Graphics2D g)
		{
			return cells.size() * (ICON + CELL_GAP);
		}
	}

	private static final class Tabs extends CardRow
	{
		private final List<String> labels;
		private final int selected;

		private Tabs(List<String> labels, int selected)
		{
			this.labels = labels;
			this.selected = selected;
		}

		@Override
		public int height(Graphics2D g, int width)
		{
			g.setFont(KitStyle.regular());
			return g.getFontMetrics().getHeight() + 4;
		}

		@Override
		public void draw(Graphics2D g, int x, int y, int width)
		{
			g.setFont(KitStyle.regular());
			final FontMetrics fm = g.getFontMetrics();
			final int tabWidth = labels.isEmpty() ? 0 : width / labels.size();
			for (int i = 0; i < labels.size(); i++)
			{
				final boolean active = i == selected;
				final String text = KitStyle.fit(fm, labels.get(i).toUpperCase(Locale.ROOT), tabWidth - 4);
				final int tx = x + i * tabWidth + (tabWidth - fm.stringWidth(text)) / 2;
				KitStyle.shadowed(g, text, tx, y + fm.getAscent(), active ? KitStyle.TEXT : KitStyle.MUTED);
				if (active)
				{
					g.setColor(KitStyle.ACCENT);
					g.fillRect(x + i * tabWidth, y + fm.getHeight() + 2, tabWidth, 2);
				}
			}
		}
	}
}
