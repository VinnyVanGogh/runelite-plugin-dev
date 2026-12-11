package __PACKAGE__;

import javax.swing.Icon;
import javax.swing.JButton;

/**
 * An icon-only button. The tooltip is required: constructing one without hover text throws, so there is no way to
 * ship a button a player has to guess at.
 */
public class __CLASS_PREFIX__IconButton extends JButton
{
	public __CLASS_PREFIX__IconButton(Icon icon, String tooltip)
	{
		super(icon);
		__CLASS_PREFIX__ShortLabel.requireTooltip(tooltip);
		setToolTipText(tooltip);
		getAccessibleContext().setAccessibleName(tooltip);
		setFocusable(false);
	}

	@Override
	public void setToolTipText(String text)
	{
		// Clearing the hover text later would undo the guarantee.
		__CLASS_PREFIX__ShortLabel.requireTooltip(text);
		super.setToolTipText(text);
	}
}
