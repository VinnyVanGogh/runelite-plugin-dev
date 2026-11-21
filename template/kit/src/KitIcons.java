package __PACKAGE__.kit;

import java.awt.Color;
import java.awt.Font;
import java.awt.FontMetrics;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.util.LinkedHashMap;
import java.util.Map;
import net.runelite.api.Skill;
import net.runelite.client.game.ItemManager;
import net.runelite.client.game.SkillIconManager;
import net.runelite.client.util.AsyncBufferedImage;

/**
 * Game icons for the kit: items via ItemManager, skills via SkillIconManager,
 * scaled once and cached so {@code render()} never allocates a BufferedImage
 * per frame, with a painted badge while an image loads or no icon exists.
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public final class KitIcons
{
	private static final int MAX_CACHED = 256;

	private static final Map<Key, BufferedImage> SCALED = new LinkedHashMap<Key, BufferedImage>(64, 0.75f, true)
	{
		@Override
		protected boolean removeEldestEntry(Map.Entry<Key, BufferedImage> eldest)
		{
			return size() > MAX_CACHED;
		}
	};

	private KitIcons()
	{
	}

	/** Identity-keyed (image, size) pair. */
	private static final class Key
	{
		private final BufferedImage image;
		private final int size;

		private Key(BufferedImage image, int size)
		{
			this.image = image;
			this.size = size;
		}

		@Override
		public boolean equals(Object o)
		{
			return o instanceof Key && ((Key) o).image == image && ((Key) o).size == size;
		}

		@Override
		public int hashCode()
		{
			return System.identityHashCode(image) * 31 + size;
		}
	}

	/** An item sprite, or null when there is no ItemManager (tests). */
	public static BufferedImage item(ItemManager items, int itemId)
	{
		return items == null ? null : items.getImage(itemId);
	}

	/** A small skill icon, or null when there is no SkillIconManager (tests). */
	public static BufferedImage skill(SkillIconManager skills, Skill skill)
	{
		return skills == null ? null : skills.getSkillImage(skill, true);
	}

	/** True once the image has real pixels to draw. */
	public static boolean ready(BufferedImage image)
	{
		return image != null && image.getWidth() > 0 && image.getHeight() > 0;
	}

	/**
	 * The image scaled to fit size x size, cached. An AsyncBufferedImage is
	 * blank until the client fills it in, so its cache entry is dropped the
	 * moment it finishes loading rather than serving the blank copy forever.
	 */
	public static BufferedImage scaled(BufferedImage image, int size)
	{
		if (!ready(image) || size <= 0)
		{
			return null;
		}
		if (image.getWidth() == size && image.getHeight() == size)
		{
			return image;
		}
		final Key key = new Key(image, size);
		synchronized (SCALED)
		{
			final BufferedImage hit = SCALED.get(key);
			if (hit != null)
			{
				return hit;
			}
			final BufferedImage out = scale(image, size);
			SCALED.put(key, out);
			if (image instanceof AsyncBufferedImage)
			{
				((AsyncBufferedImage) image).onLoaded(() ->
				{
					synchronized (SCALED)
					{
						SCALED.remove(key);
					}
				});
			}
			return out;
		}
	}

	private static BufferedImage scale(BufferedImage image, int size)
	{
		final double ratio = Math.min((double) size / image.getWidth(), (double) size / image.getHeight());
		final int w = Math.max(1, (int) Math.round(image.getWidth() * ratio));
		final int h = Math.max(1, (int) Math.round(image.getHeight() * ratio));
		final BufferedImage out = new BufferedImage(size, size, BufferedImage.TYPE_INT_ARGB);
		final Graphics2D g = out.createGraphics();
		try
		{
			g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
			g.drawImage(image, (size - w) / 2, (size - h) / 2, w, h, null);
		}
		finally
		{
			g.dispose();
		}
		return out;
	}

	/** Draws the icon centred in a size x size cell, or a badge when it is not ready. */
	public static void draw(Graphics2D g, BufferedImage image, String fallbackLetter, int x, int y, int size)
	{
		final BufferedImage scaled = scaled(image, size);
		if (scaled != null)
		{
			g.drawImage(scaled, x, y, null);
			return;
		}
		badge(g, fallbackLetter, x, y, size);
	}

	/** A crisp rounded badge with a one-letter glyph: the placeholder for every icon. */
	public static void badge(Graphics2D g, String letter, int x, int y, int size)
	{
		g.setColor(KitStyle.withAlpha(Color.BLACK, 120));
		g.fillRoundRect(x, y, size, size, 4, 4);
		g.setColor(KitStyle.BAR_BORDER);
		g.drawRoundRect(x, y, size - 1, size - 1, 4, 4);
		if (letter == null || letter.isEmpty())
		{
			return;
		}
		final Font before = g.getFont();
		g.setFont(KitStyle.bold());
		final FontMetrics fm = g.getFontMetrics();
		final String glyph = letter.substring(0, 1).toUpperCase(java.util.Locale.ROOT);
		final int gx = x + (size - fm.stringWidth(glyph)) / 2;
		final int gy = y + (size - fm.getHeight()) / 2 + fm.getAscent();
		KitStyle.shadowed(g, glyph, gx, gy, KitStyle.MUTED);
		g.setFont(before);
	}
}
