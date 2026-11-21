package __PACKAGE__.kit;

import java.awt.Color;
import java.awt.Dimension;
import java.awt.FontMetrics;
import java.awt.Graphics;
import java.awt.Graphics2D;
import javax.swing.JComponent;

/**
 * A sidebar progress bar: recessed #141414 track, clamped 0..1 fill in a
 * semantic colour, optional shadowed inline text on the left and right. Replaces
 * every "x to go" sentence; put the exact figures in the tooltip.
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public class MeterBar extends JComponent
{
	private static final int HEIGHT = 14;

	private double fraction;
	private Color color;
	private String left;
	private String right;

	public MeterBar(double fraction, Color color, String left, String right)
	{
		set(fraction, color, left, right);
	}

	public MeterBar set(double fraction, Color color, String left, String right)
	{
		this.fraction = KitStyle.clamp01(fraction);
		this.color = color == null ? KitStyle.GOOD : color;
		this.left = left;
		this.right = right;
		repaint();
		return this;
	}

	/** Full untruncated figures; pass null to clear (never ""). */
	public MeterBar tooltip(String text)
	{
		setToolTipText(text == null || text.isEmpty() ? null : text);
		return this;
	}

	public double fraction()
	{
		return fraction;
	}

	@Override
	public Dimension getPreferredSize()
	{
		return new Dimension(KitStyle.CARD_INNER_WIDTH, HEIGHT);
	}

	@Override
	public Dimension getMinimumSize()
	{
		return new Dimension(0, HEIGHT);
	}

	@Override
	public Dimension getMaximumSize()
	{
		return new Dimension(Integer.MAX_VALUE, HEIGHT);
	}

	@Override
	protected void paintComponent(Graphics graphics)
	{
		final Graphics2D g = (Graphics2D) graphics.create();
		try
		{
			KitStyle.prepare(g);
			final int w = getWidth();
			g.setColor(KitStyle.METER_TRACK);
			g.fillRect(0, 0, w, HEIGHT);
			g.setColor(color);
			g.fillRect(0, 0, (int) Math.round(w * fraction), HEIGHT);
			paintText(g, w);
		}
		finally
		{
			g.dispose();
		}
	}

	private void paintText(Graphics2D g, int w)
	{
		g.setFont(KitStyle.small());
		final FontMetrics fm = g.getFontMetrics();
		final int baseline = (HEIGHT - fm.getHeight()) / 2 + fm.getAscent();
		final int rightWidth = right == null ? 0 : fm.stringWidth(right);
		final int room = w - 4 - (rightWidth > 0 ? rightWidth + KitStyle.GAP : 0) - 2;
		KitStyle.shadowed(g, KitStyle.fit(fm, left, room), 2, baseline, Color.WHITE);
		if (rightWidth > 0)
		{
			KitStyle.shadowed(g, right, w - 2 - rightWidth, baseline, Color.WHITE);
		}
	}
}
