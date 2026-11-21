package __PACKAGE__.kit;

import java.awt.BorderLayout;
import java.awt.Color;
import java.awt.Dimension;
import java.awt.Graphics;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import javax.swing.JComponent;
import javax.swing.JLabel;
import javax.swing.JPanel;
import net.runelite.client.util.AsyncBufferedImage;

/**
 * A sidebar row: [optional icon or dot] label ........ value. The label is a
 * JLabel with a zero minimum width so Swing truncates a long name instead of
 * pushing the value off the right edge; the value is never truncated. The full
 * text goes in the tooltip (null, never "", which renders an empty balloon).
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public class PanelRow extends JPanel
{
	private static final int ROW_HEIGHT = 18;
	private static final int ICON = 16;

	private final JLabel label = new JLabel();
	private final JLabel value = new JLabel();

	public PanelRow(String text, String valueText)
	{
		this(null, null, text, valueText, KitStyle.MUTED);
	}

	/** A row with a state dot. */
	public PanelRow(Color dot, String text, String valueText, Color valueColor)
	{
		this(null, dot, text, valueText, valueColor);
	}

	/** A row with a game icon (ItemManager / SkillIconManager image). */
	public PanelRow(BufferedImage icon, String text, String valueText, Color valueColor)
	{
		this(icon, null, text, valueText, valueColor);
	}

	private PanelRow(BufferedImage icon, Color dot, String text, String valueText, Color valueColor)
	{
		super(new BorderLayout(4, 0));
		setOpaque(false);
		label.setFont(KitStyle.regular());
		label.setForeground(KitStyle.TEXT);
		label.setText(text);
		label.setMinimumSize(new Dimension(0, ROW_HEIGHT));
		value.setFont(KitStyle.regular());
		value.setForeground(valueColor == null ? KitStyle.MUTED : valueColor);
		value.setText(valueText);
		if (icon != null || dot != null)
		{
			add(new Glyph(icon, dot, text), BorderLayout.WEST);
		}
		add(label, BorderLayout.CENTER);
		add(value, BorderLayout.EAST);
	}

	/** Full untruncated text; pass null to clear (never ""). */
	public PanelRow tooltip(String text)
	{
		final String tip = text == null || text.isEmpty() ? null : text;
		setToolTipText(tip);
		label.setToolTipText(tip);
		value.setToolTipText(tip);
		return this;
	}

	@Override
	public Dimension getPreferredSize()
	{
		return new Dimension(super.getPreferredSize().width, ROW_HEIGHT);
	}

	@Override
	public Dimension getMaximumSize()
	{
		return new Dimension(Integer.MAX_VALUE, ROW_HEIGHT);
	}

	/** The painted left slot. */
	private static final class Glyph extends JComponent
	{
		private final BufferedImage icon;
		private final Color dot;
		private final String fallback;

		private Glyph(BufferedImage icon, Color dot, String fallback)
		{
			this.icon = icon;
			this.dot = dot;
			this.fallback = fallback;
			if (icon instanceof AsyncBufferedImage)
			{
				((AsyncBufferedImage) icon).onLoaded(this::repaint);
			}
		}

		@Override
		public Dimension getPreferredSize()
		{
			return new Dimension(icon != null ? ICON : KitStyle.DOT_SLOT - 4, ROW_HEIGHT);
		}

		@Override
		protected void paintComponent(Graphics graphics)
		{
			final Graphics2D g = (Graphics2D) graphics.create();
			try
			{
				KitStyle.prepare(g);
				if (icon != null)
				{
					KitIcons.draw(g, icon, fallback, 0, (getHeight() - ICON) / 2, ICON);
				}
				else
				{
					g.setColor(dot);
					g.fillOval(0, (getHeight() - KitStyle.DOT) / 2, KitStyle.DOT, KitStyle.DOT);
				}
			}
			finally
			{
				g.dispose();
			}
		}
	}
}
