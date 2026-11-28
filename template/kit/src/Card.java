package __PACKAGE__.kit;

import java.awt.AlphaComposite;
import java.awt.Color;
import java.awt.Composite;
import java.awt.Dimension;
import java.awt.FontMetrics;
import java.awt.Graphics2D;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * An overlay card: dark slate ground, a 3px accent stripe in the header, an
 * uppercase bold title and an optional right-aligned muted badge, then rows
 * (standard section 3.1). Build one from the tick snapshot, hand it to
 * {@link CardOverlay} or call {@link #render} yourself.
 *
 * <p>An idle activity card is drawn dimmed: {@link #dimmed(boolean)} applies the
 * 0.55 alpha composite across the whole card and mutes the accent
 * (standard section 4.1).
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public final class Card
{
	private final String title;
	private final String badge;
	private final Color accent;
	private final Color badgeColor;
	private final List<CardRow> rows = new ArrayList<>();
	private boolean dimmed;

	public Card(String title, String badge, Color accent)
	{
		this(title, badge, accent, KitStyle.MUTED);
	}

	public Card(String title, String badge, Color accent, Color badgeColor)
	{
		this.title = title == null ? "" : title;
		this.badge = badge;
		this.accent = accent == null ? KitStyle.ACCENT : accent;
		this.badgeColor = badgeColor == null ? KitStyle.MUTED : badgeColor;
	}

	public Card add(CardRow row)
	{
		if (row != null)
		{
			rows.add(row);
		}
		return this;
	}

	/** Idle: render at 0.55 alpha with the accent muted. */
	public Card dimmed(boolean dimmed)
	{
		this.dimmed = dimmed;
		return this;
	}

	/** The widest of the rows' minimum widths and the header's, never below MIN_WIDTH. */
	public int minimumWidth(Graphics2D g)
	{
		int widest = KitStyle.MIN_WIDTH;
		for (CardRow row : rows)
		{
			widest = Math.max(widest, row.minimumWidth(g) + KitStyle.PAD_X * 2);
		}
		return widest;
	}

	private int headerHeight(Graphics2D g)
	{
		g.setFont(KitStyle.bold());
		return g.getFontMetrics().getHeight() + 2;
	}

	/** Total card height at the given width. */
	public int height(Graphics2D g, int width)
	{
		final int inner = width - KitStyle.PAD_X * 2;
		final int body = rows.isEmpty() ? 0 : KitStyle.ROW_GAP + CardRow.stackHeight(g, rows, inner);
		return KitStyle.PAD_Y * 2 + headerHeight(g) + body;
	}

	/** Draws the card with its top-left at (x, y) and returns its size. */
	public Dimension render(Graphics2D g, int x, int y, int width)
	{
		KitStyle.prepare(g);
		final Composite before = g.getComposite();
		try
		{
			if (dimmed)
			{
				g.setComposite(AlphaComposite.SrcOver.derive(KitStyle.IDLE_ALPHA));
			}
			final int height = height(g, width);
			g.setColor(KitStyle.BACKGROUND);
			g.fillRect(x, y, width, height);
			final int inner = width - KitStyle.PAD_X * 2;
			drawHeader(g, x + KitStyle.PAD_X, y + KitStyle.PAD_Y, inner);
			int rowY = y + KitStyle.PAD_Y + headerHeight(g) + KitStyle.ROW_GAP;
			for (CardRow row : rows)
			{
				row.draw(g, x + KitStyle.PAD_X, rowY, inner);
				rowY += row.height(g, inner) + KitStyle.ROW_GAP;
			}
			return new Dimension(width, height);
		}
		finally
		{
			g.setComposite(before);
		}
	}

	private void drawHeader(Graphics2D g, int x, int y, int width)
	{
		final Color stripe = dimmed ? KitStyle.MUTED : accent;
		final int height = headerHeight(g);
		g.setColor(stripe);
		g.fillRect(x, y, KitStyle.STRIPE, height);

		g.setFont(KitStyle.regular());
		final FontMetrics plain = g.getFontMetrics();
		final int badgeWidth = badge == null || badge.isEmpty() ? 0 : plain.stringWidth(badge);
		final int badgeBaseline = y + (height - plain.getHeight()) / 2 + plain.getAscent();
		if (badgeWidth > 0)
		{
			KitStyle.shadowed(g, badge, x + width - badgeWidth, badgeBaseline, badgeColor);
		}

		g.setFont(KitStyle.bold());
		final FontMetrics bold = g.getFontMetrics();
		final int titleX = x + KitStyle.STRIPE + 5;
		final int room = x + width - titleX - (badgeWidth > 0 ? badgeWidth + KitStyle.GAP : 0);
		final String text = KitStyle.fit(bold, title.toUpperCase(Locale.ROOT), room);
		KitStyle.shadowed(g, text, titleX, y + (height - bold.getHeight()) / 2 + bold.getAscent(), stripe);
	}
}
