package __PACKAGE__.kit;

import java.awt.BorderLayout;
import java.awt.Color;
import java.awt.Dimension;
import java.awt.FontMetrics;
import java.awt.Graphics;
import java.awt.Graphics2D;
import java.awt.Polygon;
import java.awt.event.MouseAdapter;
import java.awt.event.MouseEvent;
import java.util.Locale;
import javax.swing.JComponent;
import javax.swing.JPanel;
import javax.swing.border.EmptyBorder;

/**
 * A sidebar card: DARKER_GRAY ground, 6px padding, a header with a 3px accent
 * stripe, uppercase bold title and a right-aligned muted summary, and a body
 * {@link Column}. Optionally foldable with a painted chevron (never a "+"/"-"
 * or a Unicode arrow). Fold state is UI state only.
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public class PanelCard extends JPanel
{
	private final Header header;
	private final Column body = new Column();
	private boolean foldable;
	private boolean folded;

	public PanelCard(String title, String summary, Color accent)
	{
		super(new BorderLayout());
		setBackground(KitStyle.CARD_GROUND);
		setBorder(new EmptyBorder(6, 6, 6, 6));
		header = new Header(title, summary, accent);
		add(header, BorderLayout.NORTH);
		body.setBorder(new EmptyBorder(KitStyle.ROW_GAP, 0, 0, 0));
		add(body, BorderLayout.CENTER);
		header.addMouseListener(new MouseAdapter()
		{
			@Override
			public void mouseClicked(MouseEvent e)
			{
				if (foldable)
				{
					setFolded(!folded);
				}
			}
		});
	}

	/** Where rows, bars and grids go. */
	public Column body()
	{
		return body;
	}

	public PanelCard setSummary(String summary)
	{
		header.summary = summary;
		header.repaint();
		return this;
	}

	/** Makes the header a fold toggle with a painted chevron. */
	public PanelCard setFoldable(boolean foldable)
	{
		this.foldable = foldable;
		header.revalidate();
		header.repaint();
		return this;
	}

	public PanelCard setFolded(boolean folded)
	{
		this.folded = folded;
		body.setVisible(!folded);
		revalidate();
		repaint();
		return this;
	}

	public boolean isFolded()
	{
		return folded;
	}

	@Override
	public Dimension getMaximumSize()
	{
		return new Dimension(Integer.MAX_VALUE, getPreferredSize().height);
	}

	private final class Header extends JComponent
	{
		private final String title;
		private final Color accent;
		private String summary;

		private Header(String title, String summary, Color accent)
		{
			this.title = title == null ? "" : title;
			this.summary = summary;
			this.accent = accent == null ? KitStyle.ACCENT : accent;
		}

		@Override
		public Dimension getPreferredSize()
		{
			return new Dimension(KitStyle.CARD_INNER_WIDTH, getFontMetrics(KitStyle.bold()).getHeight() + 2);
		}

		@Override
		public Dimension getMinimumSize()
		{
			return new Dimension(0, getPreferredSize().height);
		}

		@Override
		protected void paintComponent(Graphics graphics)
		{
			final Graphics2D g = (Graphics2D) graphics.create();
			try
			{
				KitStyle.prepare(g);
				paintHeader(g);
			}
			finally
			{
				g.dispose();
			}
		}

		private void paintHeader(Graphics2D g)
		{
			final int h = getHeight();
			int x = 0;
			g.setColor(accent);
			g.fillRect(0, 0, KitStyle.STRIPE, h);
			x += KitStyle.STRIPE + 5;
			if (foldable)
			{
				paintChevron(g, x, h);
				x += 8 + 4;
			}
			g.setFont(KitStyle.regular());
			final FontMetrics plain = g.getFontMetrics();
			final int summaryWidth = summary == null || summary.isEmpty() ? 0 : plain.stringWidth(summary);
			if (summaryWidth > 0)
			{
				g.setColor(KitStyle.MUTED);
				g.drawString(summary, getWidth() - summaryWidth, (h - plain.getHeight()) / 2 + plain.getAscent());
			}
			g.setFont(KitStyle.bold());
			final FontMetrics bold = g.getFontMetrics();
			final int room = getWidth() - x - (summaryWidth > 0 ? summaryWidth + KitStyle.GAP : 0);
			g.setColor(accent);
			g.drawString(KitStyle.fit(bold, title.toUpperCase(Locale.ROOT), room), x,
				(h - bold.getHeight()) / 2 + bold.getAscent());
		}

		private void paintChevron(Graphics2D g, int x, int h)
		{
			final int top = (h - 8) / 2;
			final Polygon arrow = folded
				? new Polygon(new int[]{x, x + 8, x}, new int[]{top, top + 4, top + 8}, 3)
				: new Polygon(new int[]{x, x + 8, x + 4}, new int[]{top + 1, top + 1, top + 7}, 3);
			g.setColor(KitStyle.MUTED);
			g.fillPolygon(arrow);
		}
	}
}
