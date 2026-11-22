package __PACKAGE__.kit;

import java.awt.Color;
import java.awt.Component;
import java.awt.Container;
import java.awt.Graphics2D;
import java.awt.Rectangle;
import java.awt.image.BufferedImage;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.stream.Stream;
import javax.imageio.ImageIO;
import javax.swing.JPanel;
import org.junit.Test;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertSame;
import static org.junit.Assert.assertTrue;

/**
 * Screenshot tests of the vendored overlay/panel kit. Every component is drawn
 * onto a dark ground and onto a light, bright game ground (desert sand), the
 * pixels are asserted, and the images are written to
 * build/kit-screenshots/ so a person can look at them.
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public class KitRenderTest
{
	private static final Color DARK = new Color(30, 30, 34);
	private static final Color LIGHT = new Color(226, 204, 150);
	private static final int WIDTH = KitStyle.WIDTH;

	private static BufferedImage canvas(int w, int h, Color ground)
	{
		final BufferedImage image = new BufferedImage(w, h, BufferedImage.TYPE_INT_ARGB);
		final Graphics2D g = image.createGraphics();
		if (ground != null)
		{
			g.setColor(ground);
			g.fillRect(0, 0, w, h);
		}
		g.dispose();
		return image;
	}

	private static Graphics2D measure()
	{
		return canvas(1, 1, null).createGraphics();
	}

	private static BufferedImage draw(Card card, int width, Color ground)
	{
		final Graphics2D probe = measure();
		final int height = card.height(probe, width);
		probe.dispose();
		final BufferedImage image = canvas(width, height, ground);
		final Graphics2D g = image.createGraphics();
		card.render(g, 0, 0, width);
		g.dispose();
		return image;
	}

	private static BufferedImage drawRow(CardRow row, int width)
	{
		final Graphics2D probe = measure();
		final int height = row.height(probe, width);
		probe.dispose();
		final BufferedImage image = canvas(width, height, null);
		final Graphics2D g = image.createGraphics();
		KitStyle.prepare(g);
		row.draw(g, 0, 0, width);
		g.dispose();
		return image;
	}

	private static Card sampleCard(boolean idle)
	{
		final List<CardRows.IconCell> cells = new ArrayList<>();
		cells.add(new CardRows.IconCell(null, "A", "+42", KitStyle.GOOD));
		cells.add(new CardRows.IconCell(null, "S", "+38", KitStyle.GOOD));
		cells.add(new CardRows.IconCell(null, "D", "+12", KitStyle.WARN));
		return new Card("Woodcutting", idle ? "Not cutting" : "Yew", idle ? KitStyle.MUTED : KitStyle.GOOD)
			.add(CardRows.row(Slot.icon(null, "W"), "Rate", KitStyle.TEXT, "42.5k/h", KitStyle.MUTED))
			.add(CardRows.row(Slot.dot(KitStyle.GOOD), "Iron Maple", KitStyle.TEXT, "Varrock", KitStyle.MUTED))
			.add(CardRows.sub("Woodcutting (Yew)", KitStyle.MUTED))
			.add(CardRows.bar(Slot.none(), "Lv 75", "68%", 0.68, KitStyle.GOOD))
			.add(CardRows.twoTierBar("Magic 54 -> 55", "76% ~54m", 0.76, KitStyle.WARN))
			.add(CardRows.rule())
			.add(CardRows.cells(cells))
			.add(CardRows.tabs(Arrays.asList("Live", "Goals", "Log"), 1))
			.dimmed(idle);
	}

	private static int rgb(BufferedImage image, int x, int y)
	{
		return image.getRGB(x, y) & 0xFFFFFF;
	}

	private static int blend(Color over, Color under)
	{
		final double a = over.getAlpha() / 255.0;
		final int r = (int) Math.round(over.getRed() * a + under.getRed() * (1 - a));
		final int g = (int) Math.round(over.getGreen() * a + under.getGreen() * (1 - a));
		final int b = (int) Math.round(over.getBlue() * a + under.getBlue() * (1 - a));
		return (r << 16) | (g << 8) | b;
	}

	private static double luminance(int rgb)
	{
		final double[] c = {(rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF};
		for (int i = 0; i < 3; i++)
		{
			final double s = c[i] / 255.0;
			c[i] = s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
		}
		return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
	}

	private static double contrast(int a, int b)
	{
		final double la = luminance(a);
		final double lb = luminance(b);
		return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
	}

	private static void assertNear(String what, int expected, int actual, int tolerance)
	{
		for (int shift = 0; shift <= 16; shift += 8)
		{
			final int e = (expected >> shift) & 0xFF;
			final int a = (actual >> shift) & 0xFF;
			assertTrue(what + ": expected #" + Integer.toHexString(expected) + " got #" + Integer.toHexString(actual),
				Math.abs(e - a) <= tolerance);
		}
	}

	private static void write(BufferedImage image, String name) throws IOException
	{
		final File dir = new File(System.getProperty("kit.screenshots", "build/kit-screenshots"));
		assertTrue(dir.isDirectory() || dir.mkdirs());
		ImageIO.write(image, "png", new File(dir, name + ".png"));
	}

	@Test
	public void tokensMatchTheStandard()
	{
		assertEquals(new Color(22, 22, 26, 220), KitStyle.BACKGROUND);
		assertEquals(0xE0B040, KitStyle.ACCENT.getRGB() & 0xFFFFFF);
		assertEquals(0x9A9AA2, KitStyle.MUTED.getRGB() & 0xFFFFFF);
		assertEquals(0x5CC85C, KitStyle.GOOD.getRGB() & 0xFFFFFF);
		assertEquals(0xE05A50, KitStyle.DANGER.getRGB() & 0xFFFFFF);
		assertEquals(0.55f, KitStyle.IDLE_ALPHA, 0f);
	}

	@Test
	public void cardHasAccentStripeAndReadableGroundOnDarkAndLight() throws IOException
	{
		for (Color ground : new Color[]{DARK, LIGHT})
		{
			final BufferedImage image = draw(sampleCard(false), WIDTH, ground);
			assertEquals("accent stripe", KitStyle.GOOD.getRGB() & 0xFFFFFF,
				rgb(image, KitStyle.PAD_X + 1, KitStyle.PAD_Y + 2));
			final int card = rgb(image, 2, 2);
			assertNear("card ground over " + ground, blend(KitStyle.BACKGROUND, ground), card, 1);
			assertTrue("MUTED text must stay readable on the card over " + ground,
				contrast(KitStyle.MUTED.getRGB() & 0xFFFFFF, card) >= 4.5);
			assertTrue("TEXT must stay readable", contrast(KitStyle.TEXT.getRGB() & 0xFFFFFF, card) >= 7);
			write(image, "overlay-active-" + (ground == DARK ? "dark" : "light"));
		}
	}

	@Test
	public void idleCardIsDimmedAndMutedUntilItsPainted() throws IOException
	{
		final BufferedImage active = draw(sampleCard(false), WIDTH, null);
		final BufferedImage idle = draw(sampleCard(true), WIDTH, null);
		assertEquals(220, new Color(active.getRGB(2, 2), true).getAlpha());
		assertEquals(Math.round(220 * KitStyle.IDLE_ALPHA), new Color(idle.getRGB(2, 2), true).getAlpha(), 2);
		// The muted stripe is composited at IDLE_ALPHA over the already-dimmed card ground.
		final Color stripe = new Color(idle.getRGB(KitStyle.PAD_X + 1, KitStyle.PAD_Y + 2), true);
		final double under = 220 / 255.0 * KitStyle.IDLE_ALPHA;
		final double outAlpha = KitStyle.IDLE_ALPHA + under * (1 - KitStyle.IDLE_ALPHA);
		final double red = (KitStyle.MUTED.getRed() * KitStyle.IDLE_ALPHA
			+ KitStyle.BACKGROUND.getRed() * under * (1 - KitStyle.IDLE_ALPHA)) / outAlpha;
		assertEquals(red, stripe.getRed(), 3);
		assertEquals(outAlpha * 255, stripe.getAlpha(), 3);
		for (Color ground : new Color[]{DARK, LIGHT})
		{
			write(draw(sampleCard(true), WIDTH, ground), "overlay-idle-" + (ground == DARK ? "dark" : "light"));
		}
	}

	private static boolean honoursNoTextAntialiasing()
	{
		final BufferedImage probe = canvas(80, 20, null);
		final Graphics2D g = probe.createGraphics();
		KitStyle.prepare(g);
		g.setFont(KitStyle.regular());
		g.setColor(Color.WHITE);
		g.drawString("Hello 1,234,567", 2, 14);
		g.dispose();
		for (int y = 0; y < probe.getHeight(); y++)
		{
			for (int x = 0; x < probe.getWidth(); x++)
			{
				final int alpha = probe.getRGB(x, y) >>> 24;
				if (alpha != 0 && alpha != 255)
				{
					return false;
				}
			}
		}
		return true;
	}

	@Test
	public void textIsNeverAntialiasedAndRightValueIsNeverTruncated()
	{
		// Some JVM/OS font stacks antialias the fallback font whatever the hint says;
		// the check only means something with a font that honours it.
		org.junit.Assume.assumeTrue("fallback font ignores TEXT_ANTIALIAS_OFF on this JVM", honoursNoTextAntialiasing());
		final String value = "1,234,567";
		final BufferedImage image = drawRow(CardRows.line("A very long label that cannot possibly fit", value), 120);
		int rightmost = -1;
		for (int y = 0; y < image.getHeight(); y++)
		{
			for (int x = 0; x < image.getWidth(); x++)
			{
				final int alpha = new Color(image.getRGB(x, y), true).getAlpha();
				assertTrue("antialiased text pixel at " + x + "," + y + " alpha " + alpha, alpha == 0 || alpha == 255);
				if (alpha > 0)
				{
					rightmost = Math.max(rightmost, x);
				}
			}
		}
		assertTrue("value must be flush right, rightmost pixel " + rightmost, rightmost >= 118);
		final Graphics2D g = measure();
		g.setFont(KitStyle.regular());
		final String fitted = KitStyle.fit(g.getFontMetrics(), "A very long label that cannot possibly fit", 60);
		g.dispose();
		assertTrue(fitted.endsWith(".."));
		assertTrue(fitted.chars().allMatch(c -> c < 128));
	}

	@Test
	public void barFillsToTheFractionAndClamps()
	{
		final Color fill = KitStyle.GOOD;
		final BufferedImage half = drawRow(CardRows.bar(Slot.none(), "", "", 0.5, fill), 100);
		final int filled = new Color(half.getRGB(25, 7), true).getRed();
		final int empty = new Color(half.getRGB(90, 7), true).getRed();
		assertTrue("filled part is brighter than the track", filled > empty);
		for (double bad : new double[]{-3, Double.NaN})
		{
			final BufferedImage none = drawRow(CardRows.bar(Slot.none(), "", "", bad, fill), 100);
			assertEquals(empty, new Color(none.getRGB(5, 7), true).getRed());
		}
		final BufferedImage full = drawRow(CardRows.bar(Slot.none(), "", "", 7, fill), 100);
		assertEquals(filled, new Color(full.getRGB(90, 7), true).getRed());
	}

	@Test
	public void tabStripUnderlinesOnlyTheSelectedTab()
	{
		final BufferedImage tabs = drawRow(CardRows.tabs(Arrays.asList("Live", "Goals", "Log"), 1), 192);
		final int y = tabs.getHeight() - 1;
		assertEquals(KitStyle.ACCENT.getRGB() & 0xFFFFFF, rgb(tabs, 96, y));
		assertEquals(0, new Color(tabs.getRGB(20, y), true).getAlpha());
		assertEquals(0, new Color(tabs.getRGB(170, y), true).getAlpha());
	}

	@Test
	public void iconsAreScaledOnceAndCached()
	{
		final BufferedImage source = new BufferedImage(36, 32, BufferedImage.TYPE_INT_ARGB);
		final BufferedImage first = KitIcons.scaled(source, 14);
		assertNotNull(first);
		assertEquals(14, first.getWidth());
		assertSame("a second request must hit the cache, not allocate", first, KitIcons.scaled(source, 14));
		assertEquals(null, KitIcons.scaled(null, 14));
		assertFalse(KitIcons.ready(null));
	}

	private static void layOut(Component c)
	{
		c.doLayout();
		if (c instanceof Container)
		{
			for (Component child : ((Container) c).getComponents())
			{
				layOut(child);
			}
		}
	}

	private static BufferedImage paint(JPanel panel, int width)
	{
		panel.setSize(width, panel.getPreferredSize().height);
		layOut(panel);
		final BufferedImage image = canvas(width, panel.getHeight(), KitStyle.PANEL_GROUND);
		final Graphics2D g = image.createGraphics();
		panel.paint(g);
		g.dispose();
		return image;
	}

	private static Column sampleSidebar()
	{
		final Column column = new Column();
		final PanelCard magic = new PanelCard("Magic", "Active", KitStyle.ACCENT);
		magic.body().add(new PanelRow("Session with a deliberately very long label", "+1.2k"));
		magic.body().add(new PanelRow(KitStyle.GOOD, "Iron Maple", "Varrock", KitStyle.GOOD));
		magic.body().add(new MeterBar(0.76, KitStyle.GOOD, "54 -> 55", "76%"));
		final PanelCard folded = new PanelCard("Supplies", "6", KitStyle.DANGER).setFoldable(true);
		folded.body().add(new PanelRow("Super restore(4)", "Buy 4"));
		final JPanel grid = new JPanel(new java.awt.GridLayout(0, 5, 2, 2));
		grid.setOpaque(false);
		for (int i = 0; i < 5; i++)
		{
			grid.add(new PanelIconCell(null, "I", i == 0 ? "12" : null));
		}
		magic.body().add(grid);
		column.addCard(magic);
		column.addCard(folded);
		return column;
	}

	@Test
	public void sidebarCardsFitTheFixedPanelWidth() throws IOException
	{
		final int interior = 209;
		final Column column = sampleSidebar();
		final BufferedImage image = paint(column, interior);
		assertOnlyInside(column, new Rectangle(0, 0, interior, column.getHeight()));
		write(image, "panel-dark");
		assertEquals(interior, image.getWidth());
	}

	private static void assertOnlyInside(Container parent, Rectangle limit)
	{
		assertOnlyInside(parent, 0, limit);
	}

	/** Sums parent offsets by hand: the tree is laid out but never shown, so it has no root to convert against. */
	private static void assertOnlyInside(Container parent, int originX, Rectangle limit)
	{
		for (Component child : parent.getComponents())
		{
			final Rectangle b = child.getBounds();
			assertTrue(child + " overflows " + limit,
				b.width == 0 || originX + b.x + b.width <= limit.width + 1);
			if (child instanceof Container)
			{
				assertOnlyInside((Container) child, originX + b.x, limit);
			}
		}
	}

	@Test
	public void foldedCardHidesItsBody()
	{
		final PanelCard card = new PanelCard("Supplies", "6", KitStyle.ACCENT).setFoldable(true);
		card.body().add(new PanelRow("a", "b"));
		assertTrue(card.body().isVisible());
		card.setFolded(true);
		assertFalse(card.body().isVisible());
		assertTrue(card.isFolded());
	}

	@Test
	public void segmentedTabsShowOnlyTheSelectedBody()
	{
		final JPanel one = new JPanel();
		final JPanel two = new JPanel();
		final SegmentedTabs tabs = new SegmentedTabs().addTab("One", one).addTab("Two", two);
		assertEquals(0, tabs.selectedIndex());
		assertTrue(one.isVisible());
		tabs.select(1);
		assertEquals(1, tabs.selectedIndex());
		assertTrue(two.isVisible());
		assertFalse(one.isVisible());
		tabs.select(9);
		assertEquals(1, tabs.selectedIndex());
	}

	@Test
	public void meterBarClampsItsFraction()
	{
		assertEquals(0, new MeterBar(Double.NaN, null, "", "").fraction(), 0);
		assertEquals(1, new MeterBar(4, null, "", "").fraction(), 0);
		assertEquals(0, new MeterBar(-4, null, "", "").fraction(), 0);
	}

	@Test
	public void kitSourcesAreAsciiOnly() throws IOException
	{
		final Path dir = Paths.get("src/main/java", KitStyle.class.getPackage().getName().replace('.', '/'));
		assertTrue(dir + " must exist", Files.isDirectory(dir));
		try (Stream<Path> files = Files.list(dir))
		{
			for (Path file : (Iterable<Path>) files::iterator)
			{
				final String text = new String(Files.readAllBytes(file), StandardCharsets.UTF_8);
				for (int i = 0; i < text.length(); i++)
				{
					assertTrue(file + " has non-ASCII char U+" + Integer.toHexString(text.charAt(i)) + " at " + i,
						text.charAt(i) < 128);
				}
			}
		}
	}

	@Test
	public void versionMarkerIsStamped()
	{
		assertTrue(KitVersion.VERSION.matches("\\d+\\.\\d+\\.\\d+"));
	}
}
