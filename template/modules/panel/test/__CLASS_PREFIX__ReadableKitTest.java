package __PACKAGE__;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertTrue;
import static org.junit.Assert.fail;

import java.awt.BorderLayout;
import java.awt.image.BufferedImage;
import java.util.List;
import javax.swing.ImageIcon;
import javax.swing.JLabel;
import javax.swing.JPanel;
import org.junit.Test;

/** The readable-UI kit: wrapped text passes the audit, and short labels and icons cannot lack hover text. */
public class __CLASS_PREFIX__ReadableKitTest
{
	private static final String LONG = "Quick settings for everything the group needs on a normal play session, "
		+ "including the parts that are easy to miss when you are in a hurry to start";
	private static final ImageIcon ICON = new ImageIcon(new BufferedImage(16, 16, BufferedImage.TYPE_INT_ARGB));

	private static JPanel host(JLabel... labels)
	{
		JPanel p = new JPanel();
		p.setLayout(new java.awt.GridLayout(0, 1));
		for (JLabel l : labels)
		{
			p.add(l);
		}
		JPanel outer = new JPanel(new BorderLayout());
		outer.add(p, BorderLayout.NORTH);
		return outer;
	}

	@Test
	public void aReadableLabelWrapsAtThePanelWidthAndPassesTheAudit()
	{
		__CLASS_PREFIX__ReadableLabel label = new __CLASS_PREFIX__ReadableLabel(LONG);
		JPanel root = host(label);
		List<String> found = UiAudit.audit(root);
		assertTrue(UiAudit.report("panel", found), found.isEmpty());
		assertEquals(LONG, label.fullText());
		assertFalse(label.getText().contains("..."));
		assertTrue("wrapped onto several lines", label.getPreferredSize().height > label.getFontMetrics(label.getFont()).getHeight() * 2);
	}

	@Test
	public void aReadableLabelIsEscapedNotParsed()
	{
		__CLASS_PREFIX__ReadableLabel label = new __CLASS_PREFIX__ReadableLabel("Gold <b>& more</b>");
		assertTrue(label.getText(), label.getText().contains("&lt;b&gt;&amp; more&lt;/b&gt;"));
	}

	@Test
	public void aNarrowerPanelStillReadsInFull()
	{
		List<String> found = UiAudit.audit(host(new __CLASS_PREFIX__ReadableLabel(LONG)), 120);
		assertTrue(UiAudit.report("narrow panel", found), found.isEmpty());
	}

	@Test
	public void shortFormKeepsTheFullTextInTheTooltip()
	{
		JLabel label = __CLASS_PREFIX__ReadableLabel.shortForm("Quick sett...", "Quick settings for the group");
		assertEquals("Quick settings for the group", label.getToolTipText());
		assertTrue(UiAudit.audit(host(label)).isEmpty());
		try
		{
			__CLASS_PREFIX__ReadableLabel.shortForm("Quick sett...", " ");
			fail("shortForm without the full text must not build");
		}
		catch (IllegalArgumentException expected)
		{
			assertNotNull(expected.getMessage());
		}
	}

	@Test
	public void anIconButtonWithoutATooltipFailsToConstruct()
	{
		for (String bad : new String[] {null, "", "   "})
		{
			try
			{
				new __CLASS_PREFIX__IconButton(ICON, bad);
				fail("IconButton built with tooltip [" + bad + "]");
			}
			catch (IllegalArgumentException expected)
			{
				assertTrue(expected.getMessage(), expected.getMessage().contains("hover text"));
			}
		}
	}

	@Test
	public void anIconButtonCannotLoseItsTooltipLater()
	{
		__CLASS_PREFIX__IconButton b = new __CLASS_PREFIX__IconButton(ICON, "Refresh");
		try
		{
			b.setToolTipText(null);
			fail("tooltip cleared");
		}
		catch (IllegalArgumentException expected)
		{
			assertEquals("Refresh", b.getToolTipText());
		}
	}

	@Test
	public void aShortLabelNeedsATooltipAndPassesWithOne()
	{
		try
		{
			new __CLASS_PREFIX__ShortLabel("HP", "");
			fail("ShortLabel built without hover text");
		}
		catch (IllegalArgumentException expected)
		{
			assertNotNull(expected);
		}
		JLabel ok = new __CLASS_PREFIX__ShortLabel("HP", "Hitpoints");
		assertTrue(UiAudit.audit(host(ok)).isEmpty());
		assertTrue(UiAudit.audit(host(new __CLASS_PREFIX__ShortLabel(ICON, "Bank"))).isEmpty());
	}

	/** A short label built the plain way, past the kit, is what the walk exists to catch. */
	@Test
	public void aPlainShortLabelFailsTheWalk()
	{
		List<String> found = UiAudit.audit(host(new JLabel("HP")));
		assertEquals(found.toString(), 1, found.size());
		assertTrue(found.get(0), found.get(0).contains("no tooltip"));
	}
}
