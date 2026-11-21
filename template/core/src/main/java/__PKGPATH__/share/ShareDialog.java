package __PACKAGE__.share;

import java.awt.Component;
import javax.swing.JDialog;
import javax.swing.SwingUtilities;

/** Opens {@link SharePanel} in its own window, for plugins with no sidebar panel. */
public final class ShareDialog
{
	private ShareDialog()
	{
	}

	/** Safe to call from any thread. {@code owner} may be null. */
	public static void open(Component owner, SettingsShare share)
	{
		SwingUtilities.invokeLater(() ->
		{
			JDialog dialog = new JDialog(owner == null ? null : SwingUtilities.getWindowAncestor(owner),
				"Share settings");
			dialog.setContentPane(new SharePanel(share));
			dialog.pack();
			dialog.setLocationRelativeTo(owner);
			dialog.setVisible(true);
		});
	}
}
