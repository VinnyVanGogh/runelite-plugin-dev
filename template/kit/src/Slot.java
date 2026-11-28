package __PACKAGE__.kit;

import java.awt.Color;
import java.awt.FontMetrics;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;

/**
 * The optional left slot of a row: nothing, a state dot, or a game icon.
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public abstract class Slot
{
	private static final Slot NONE = new Slot()
	{
		@Override
		public int width(FontMetrics fm)
		{
			return 0;
		}

		@Override
		public void draw(Graphics2D g, int x, int y, int rowHeight)
		{
		}
	};

	/** Pixels this slot takes, including the gap to the label. */
	public abstract int width(FontMetrics fm);

	/** Draws into the slot whose top-left is (x, y), vertically centred on rowHeight. */
	public abstract void draw(Graphics2D g, int x, int y, int rowHeight);

	public static Slot none()
	{
		return NONE;
	}

	/** A 7px state dot with a 1px black shadow, in a 12px slot. */
	public static Slot dot(Color color)
	{
		return new Slot()
		{
			@Override
			public int width(FontMetrics fm)
			{
				return KitStyle.DOT_SLOT;
			}

			@Override
			public void draw(Graphics2D g, int x, int y, int rowHeight)
			{
				final int top = y + (rowHeight - KitStyle.DOT) / 2;
				g.setColor(Color.BLACK);
				g.fillOval(x + 1, top + 1, KitStyle.DOT, KitStyle.DOT);
				g.setColor(color);
				g.fillOval(x, top, KitStyle.DOT, KitStyle.DOT);
			}
		};
	}

	/** A game icon (null or still loading draws a badge with the fallback letter). */
	public static Slot icon(BufferedImage image, String fallbackLetter)
	{
		return new Slot()
		{
			@Override
			public int width(FontMetrics fm)
			{
				return size(fm) + 4;
			}

			@Override
			public void draw(Graphics2D g, int x, int y, int rowHeight)
			{
				final int size = size(g.getFontMetrics());
				KitIcons.draw(g, image, fallbackLetter, x, y + (rowHeight - size) / 2, size);
			}

			private int size(FontMetrics fm)
			{
				return Math.max(8, fm.getHeight() - 2);
			}
		};
	}
}
