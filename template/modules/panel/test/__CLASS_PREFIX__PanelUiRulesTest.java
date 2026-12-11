package __PACKAGE__;

import static org.junit.Assert.assertTrue;

import java.util.List;
import org.junit.Test;

/**
 * Every panel the plugin ships, built headless at the sidebar width and walked by {@link UiAudit}. Add one test per
 * new panel: the build then fails on text a player cannot read in full, and on a short label or icon with no hover
 * text.
 */
public class __CLASS_PREFIX__PanelUiRulesTest
{
	@Test
	public void thePanelIsReadableAndEveryShortLabelHasHoverText()
	{
		List<String> found = UiAudit.audit(new __CLASS_PREFIX__Panel());
		assertTrue(UiAudit.report("__CLASS_PREFIX__Panel", found), found.isEmpty());
	}
}
