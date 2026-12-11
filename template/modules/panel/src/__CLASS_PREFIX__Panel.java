package __PACKAGE__;

import java.awt.BorderLayout;
import java.awt.Color;
import javax.swing.JLabel;
import javax.swing.border.EmptyBorder;
import net.runelite.client.ui.ColorScheme;
import net.runelite.client.ui.FontManager;
import net.runelite.client.ui.PluginPanel;

/**
 * Minimal sidebar panel shell for __DISPLAY_NAME__.
 */
class __CLASS_PREFIX__Panel extends PluginPanel
{
	__CLASS_PREFIX__Panel()
	{
		super(true);
		setBackground(ColorScheme.DARK_GRAY_COLOR);
		setLayout(new BorderLayout());
		setBorder(new EmptyBorder(8, 8, 8, 8));

		// Panel text uses ReadableLabel / IconButton / ShortLabel: UiRulesTest fails a clipped label.
		JLabel title = new __CLASS_PREFIX__ReadableLabel("__DISPLAY_NAME__");
		title.setFont(FontManager.getRunescapeBoldFont());
		title.setForeground(Color.WHITE);
		add(title, BorderLayout.NORTH);
	}
}
