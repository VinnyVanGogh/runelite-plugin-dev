package __PACKAGE__.kit;

import java.awt.Color;
import java.awt.Dimension;
import java.awt.FontMetrics;
import java.awt.Graphics;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import javax.swing.JComponent;
import net.runelite.client.util.AsyncBufferedImage;

/**
 * A sidebar icon cell: an item or skill image on the #3A3A3A slot ground (so an
 * empty slot visibly reads against the #1E1E1E card) with an optional stack
 * count in the corner. Lay several out in a {@code GridLayout(0, 5, 2, 2)}
 * (36x32 cells = 188px, fits the 197px card interior).
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public class PanelIconCell extends JComponent
{
	public static final int WIDTH = 36;
	public static final int HEIGHT = 32;

	private final BufferedImage image;
	private final String fallback;
	private final String count;

	public PanelIconCell(BufferedImage image, String fallback, String count)
	{
		this.image = image;
		this.fallback = fallback;
		this.count = count;
		if (image instanceof AsyncBufferedImage)
		{
			((AsyncBufferedImage) image).onLoaded(this::repaint);
		}
	}

	@Override
	public Dimension getPreferredSize()
	{
		return new Dimension(WIDTH, HEIGHT);
	}

	@Override
	protected void paintComponent(Graphics graphics)
	{
		final Graphics2D g = (Graphics2D) graphics.create();
		try
		{
			KitStyle.prepare(g);
			g.setColor(KitStyle.SLOT_GROUND);
			g.fillRect(0, 0, getWidth(), getHeight());
			final int size = Math.min(getWidth(), getHeight()) - 4;
			KitIcons.draw(g, image, fallback, (getWidth() - size) / 2, (getHeight() - size) / 2, size);
			if (count != null && !count.isEmpty())
			{
				g.setFont(KitStyle.small());
				final FontMetrics fm = g.getFontMetrics();
				KitStyle.shadowed(g, count, 2, fm.getAscent(), new Color(0xFF, 0xFF, 0x00));
			}
		}
		finally
		{
			g.dispose();
		}
	}
}
