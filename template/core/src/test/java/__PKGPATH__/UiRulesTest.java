package __PACKAGE__;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

import java.awt.BorderLayout;
import java.util.List;
import javax.swing.ImageIcon;
import javax.swing.JButton;
import javax.swing.JLabel;
import javax.swing.JPanel;
import org.junit.Test;

/**
 * UI rules, proven on made-up panels so a rule that stops catching anything fails here (Board 2026-12-10: the full
 * text is always readable; every short label and icon has hover text). The plugin's own panels are audited with
 * {@link UiAudit#audit} by the panel module's {@code PanelUiRulesTest}; add one line per new panel there.
 */
public class UiRulesTest
{
	private static final String LONG = "Quick settings for everything the group needs on a normal play session";

	private static JPanel host(JLabel label)
	{
		JPanel p = new JPanel(new BorderLayout());
		p.add(label, BorderLayout.NORTH);
		return p;
	}

	@Test
	public void aClippedLabelFails()
	{
		List<String> found = UiAudit.audit(host(new JLabel(LONG)));
		assertEquals(found.toString(), 1, found.size());
		assertTrue(found.get(0), found.get(0).contains("clipped") && found.get(0).contains("Quick settings"));
	}

	@Test
	public void aWrappedLabelPasses()
	{
		JLabel wrapped = new JLabel("<html><body style='width:200px'>" + LONG + "</body></html>");
		assertTrue(UiAudit.audit(host(wrapped)).toString(), UiAudit.audit(host(wrapped)).isEmpty());
	}

	@Test
	public void aShortLabelWithoutATooltipFails()
	{
		List<String> found = UiAudit.audit(host(new JLabel("HP")));
		assertEquals(found.toString(), 1, found.size());
		assertTrue(found.get(0), found.get(0).contains("no tooltip"));
	}

	@Test
	public void aShortLabelWithATooltipPasses()
	{
		JLabel hp = new JLabel("HP");
		hp.setToolTipText("Hitpoints");
		assertTrue(UiAudit.audit(host(hp)).isEmpty());
	}

	@Test
	public void anIconButtonWithoutATooltipFails()
	{
		JPanel p = new JPanel(new BorderLayout());
		p.add(new JButton(new ImageIcon(new java.awt.image.BufferedImage(16, 16, 2))), BorderLayout.NORTH);
		List<String> found = UiAudit.audit(p);
		assertEquals(found.toString(), 1, found.size());
		assertTrue(found.get(0), found.get(0).contains("icon only"));
	}

	@Test
	public void anEllipsisThatLosesWordsFailsAndOneThatKeepsThemPasses()
	{
		JLabel cut = new JLabel("Quick sett...");
		assertEquals(1, UiAudit.audit(host(cut)).size());
		cut.setToolTipText(LONG.replace("Quick settings", "Quick sett"));
		assertTrue(UiAudit.audit(host(cut)).isEmpty());
	}

	@Test
	public void theFailureMessageNamesTheComponentAndItsText()
	{
		String msg = UiAudit.report("Panel", UiAudit.audit(host(new JLabel(LONG))));
		assertTrue(msg, msg.contains("JLabel") && msg.contains("Quick settings") && msg.contains("JPanel"));
	}
}
