package __PACKAGE__;

import java.awt.GridLayout;
import javax.swing.JButton;
import javax.swing.JPanel;
import javax.swing.border.EmptyBorder;
import net.runelite.client.ui.ColorScheme;

/**
 * A compact "Guide / Suggest / Donate" strip for the bottom of a sidebar
 * panel. Follows the Inventory Setups v1.26.0 support panel (Plugin Hub PR
 * #16922): three buttons that only open a link.
 *
 * <p>Add it to your {@code PluginPanel} and call {@link #refresh(boolean)}
 * from the config-changed handler with {@code config.hideSupportLinks()}.
 */
public class __CLASS_PREFIX__SupportPanel extends JPanel
{
	static final String GUIDE_TEXT = "Guide";
	static final String SUGGEST_TEXT = "Suggest / Bug";
	static final String DONATE_TEXT = "Donate";

	private final JButton guide = button(GUIDE_TEXT, "How to use this plugin");
	private final JButton suggest = button(SUGGEST_TEXT, "Suggest a feature or report a bug");
	// The tooltip is the only place that says what a donation is: a thank-you.
	private final JButton donate = button(DONATE_TEXT, "Optional. Say thanks; nothing is locked behind it");

	private final __CLASS_PREFIX__SupportLinks links;

	public __CLASS_PREFIX__SupportPanel(__CLASS_PREFIX__SupportLinks links, boolean hidden)
	{
		this.links = links;
		setLayout(new GridLayout(0, 1, 0, 4));
		setBorder(new EmptyBorder(8, 0, 0, 0));
		setBackground(ColorScheme.DARK_GRAY_COLOR);

		guide.addActionListener(e -> links.openGuide());
		suggest.addActionListener(e -> links.openSuggest());
		donate.addActionListener(e -> links.openDonate());

		refresh(hidden);
	}

	/** Rebuilds the visible buttons. {@code hidden} is the user's own switch. */
	public void refresh(boolean hidden)
	{
		removeAll();
		if (!hidden)
		{
			addIf(links.hasGuide(), guide);
			addIf(links.hasSuggest(), suggest);
			addIf(links.hasDonate(), donate);
		}
		setVisible(getComponentCount() > 0);
		revalidate();
		repaint();
	}

	private void addIf(boolean wanted, JButton button)
	{
		if (wanted)
		{
			add(button);
		}
	}

	private static JButton button(String text, String tooltip)
	{
		JButton b = new JButton(text);
		b.setToolTipText(tooltip);
		b.setFocusable(false);
		return b;
	}
}
