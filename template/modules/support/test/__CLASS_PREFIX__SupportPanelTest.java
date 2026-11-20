package __PACKAGE__;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import java.awt.Component;
import java.util.ArrayList;
import java.util.List;
import javax.swing.JButton;
import org.junit.Test;

/**
 * Adversarial cases first: a link that is not https, a missing donation page
 * and the user's hide switch must each leave nothing clickable. Then the
 * happy path: each button opens exactly its own URL.
 */
public class __CLASS_PREFIX__SupportPanelTest
{
	private static final String GUIDE = "https://github.com/example/plugin#readme";
	private static final String ISSUES = "https://github.com/example/plugin/issues";
	private static final String DONATE = "https://www.buymeacoffee.com/example";

	private final List<String> opened = new ArrayList<>();

	private __CLASS_PREFIX__SupportLinks links(String guide, String suggest, String donate)
	{
		return new __CLASS_PREFIX__SupportLinks(guide, suggest, donate, opened::add);
	}

	private static List<String> labels(__CLASS_PREFIX__SupportPanel panel)
	{
		List<String> out = new ArrayList<>();
		for (Component c : panel.getComponents())
		{
			out.add(((JButton) c).getText());
		}
		return out;
	}

	private static JButton find(__CLASS_PREFIX__SupportPanel panel, String text)
	{
		for (Component c : panel.getComponents())
		{
			if (((JButton) c).getText().equals(text))
			{
				return (JButton) c;
			}
		}
		throw new AssertionError("no button " + text);
	}

	@Test
	public void donateIsHiddenWhenThereIsNoDonationUrl()
	{
		__CLASS_PREFIX__SupportPanel panel = new __CLASS_PREFIX__SupportPanel(links(GUIDE, ISSUES, ""), false);
		assertEquals(2, panel.getComponentCount());
		assertFalse(labels(panel).contains(__CLASS_PREFIX__SupportPanel.DONATE_TEXT));
	}

	@Test
	public void nonHttpsLinksAreDroppedAndNeverOpened()
	{
		__CLASS_PREFIX__SupportLinks l = links("http://insecure.example", "javascript:alert(1)", "file:///etc/passwd");
		assertFalse(l.hasGuide() || l.hasSuggest() || l.hasDonate());
		l.openGuide();
		l.openSuggest();
		l.openDonate();
		assertTrue("nothing may reach the browser", opened.isEmpty());
		assertEquals(0, new __CLASS_PREFIX__SupportPanel(l, false).getComponentCount());
	}

	@Test
	public void nullAndBlankLinksAreTreatedAsMissing()
	{
		__CLASS_PREFIX__SupportLinks l = links(null, "   ", DONATE);
		assertFalse(l.hasGuide());
		assertFalse(l.hasSuggest());
		assertTrue(l.hasDonate());
	}

	@Test
	public void theHideSwitchRemovesEveryButtonAndTheStrip()
	{
		__CLASS_PREFIX__SupportPanel panel = new __CLASS_PREFIX__SupportPanel(links(GUIDE, ISSUES, DONATE), true);
		assertEquals(0, panel.getComponentCount());
		assertFalse(panel.isVisible());

		panel.refresh(false);
		assertEquals(3, panel.getComponentCount());
		assertTrue(panel.isVisible());

		panel.refresh(true);
		assertEquals(0, panel.getComponentCount());
	}

	@Test
	public void eachButtonOpensOnlyItsOwnUrl()
	{
		__CLASS_PREFIX__SupportPanel panel = new __CLASS_PREFIX__SupportPanel(links(GUIDE, ISSUES, DONATE), false);
		find(panel, __CLASS_PREFIX__SupportPanel.GUIDE_TEXT).doClick();
		find(panel, __CLASS_PREFIX__SupportPanel.SUGGEST_TEXT).doClick();
		find(panel, __CLASS_PREFIX__SupportPanel.DONATE_TEXT).doClick();
		assertEquals(List.of(GUIDE, ISSUES, DONATE), opened);
	}

	@Test
	public void nothingOpensWithoutAClick()
	{
		new __CLASS_PREFIX__SupportPanel(links(GUIDE, ISSUES, DONATE), false);
		assertTrue(opened.isEmpty());
	}
}
