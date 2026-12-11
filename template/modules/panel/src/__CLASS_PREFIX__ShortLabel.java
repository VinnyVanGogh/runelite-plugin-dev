package __PACKAGE__;

import javax.swing.Icon;
import javax.swing.JLabel;

/**
 * A label that is short (three characters or fewer) or only an icon. Such a label cannot explain itself, so the
 * tooltip is required: constructing one without hover text throws.
 */
public class __CLASS_PREFIX__ShortLabel extends JLabel
{
	static final int SHORT_TEXT_MAX = 3;

	public __CLASS_PREFIX__ShortLabel(String text, String tooltip)
	{
		super(text);
		init(tooltip);
	}

	public __CLASS_PREFIX__ShortLabel(Icon icon, String tooltip)
	{
		super(icon);
		init(tooltip);
	}

	private void init(String tooltip)
	{
		requireTooltip(tooltip);
		setToolTipText(tooltip);
		getAccessibleContext().setAccessibleName(tooltip);
	}

	static void requireTooltip(String tooltip)
	{
		if (tooltip == null || tooltip.trim().isEmpty())
		{
			throw new IllegalArgumentException("a short label or icon needs hover text (a non-blank tooltip)");
		}
	}
}
