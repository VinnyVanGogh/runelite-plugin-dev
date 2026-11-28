package __PACKAGE__.kit;

import java.awt.BorderLayout;
import java.awt.CardLayout;
import java.awt.Color;
import java.awt.Dimension;
import java.awt.FontMetrics;
import java.awt.Graphics;
import java.awt.Graphics2D;
import java.awt.GridLayout;
import java.awt.event.MouseAdapter;
import java.awt.event.MouseEvent;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import javax.swing.JComponent;
import javax.swing.JPanel;

/**
 * A compact tab strip with a 2px accent underline on the active tab and a
 * CardLayout body. Replaces JTabbedPane. Switching uses CardLayout, which
 * hides inactive bodies, so AWT's heavyweight/lightweight mixing pass over the
 * game canvas runs once instead of once per child.
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public class SegmentedTabs extends JPanel
{
	private static final int STRIP_HEIGHT = 22;

	private final JPanel strip = new JPanel(new GridLayout(1, 0, 1, 0));
	private final CardLayout cards = new CardLayout();
	private final JPanel bodies = new JPanel(cards);
	private final List<Segment> segments = new ArrayList<>();
	private int selected = -1;

	public SegmentedTabs()
	{
		super(new BorderLayout(0, 4));
		setOpaque(false);
		strip.setOpaque(false);
		bodies.setOpaque(false);
		add(strip, BorderLayout.NORTH);
		add(bodies, BorderLayout.CENTER);
	}

	/** Adds a tab; the first one added is selected. */
	public SegmentedTabs addTab(String label, JComponent body)
	{
		final int index = segments.size();
		final Segment segment = new Segment(label);
		segment.addMouseListener(new MouseAdapter()
		{
			@Override
			public void mouseClicked(MouseEvent e)
			{
				select(index);
			}
		});
		segments.add(segment);
		strip.add(segment);
		bodies.add(body, String.valueOf(index));
		if (selected < 0)
		{
			select(0);
		}
		return this;
	}

	public void select(int index)
	{
		if (index < 0 || index >= segments.size())
		{
			return;
		}
		selected = index;
		cards.show(bodies, String.valueOf(index));
		for (int i = 0; i < segments.size(); i++)
		{
			segments.get(i).active = i == index;
			segments.get(i).repaint();
		}
	}

	public int selectedIndex()
	{
		return selected;
	}

	private static final class Segment extends JComponent
	{
		private final String label;
		private boolean active;

		private Segment(String label)
		{
			this.label = label == null ? "" : label.toUpperCase(Locale.ROOT);
		}

		@Override
		public Dimension getPreferredSize()
		{
			return new Dimension(40, STRIP_HEIGHT);
		}

		@Override
		protected void paintComponent(Graphics graphics)
		{
			final Graphics2D g = (Graphics2D) graphics.create();
			try
			{
				KitStyle.prepare(g);
				g.setColor(KitStyle.CARD_GROUND);
				g.fillRect(0, 0, getWidth(), getHeight());
				g.setFont(KitStyle.regular());
				final FontMetrics fm = g.getFontMetrics();
				final String text = KitStyle.fit(fm, label, getWidth() - 6);
				final Color color = active ? KitStyle.TEXT : KitStyle.MUTED;
				g.setColor(color);
				g.drawString(text, (getWidth() - fm.stringWidth(text)) / 2,
					(getHeight() - 2 - fm.getHeight()) / 2 + fm.getAscent());
				if (active)
				{
					g.setColor(KitStyle.ACCENT);
					g.fillRect(0, getHeight() - 2, getWidth(), 2);
				}
			}
			finally
			{
				g.dispose();
			}
		}
	}
}
