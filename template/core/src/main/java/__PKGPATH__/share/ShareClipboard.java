package __PACKAGE__.share;

import java.awt.Toolkit;
import java.awt.datatransfer.DataFlavor;
import java.awt.datatransfer.StringSelection;

/**
 * The system clipboard through the AWT Toolkit, the same call Plugin Hub
 * plugins use to export to the clipboard (Inventory Setups
 * {@code InventorySetupsPlugin.exportSetup}:
 * {@code Toolkit.getDefaultToolkit().getSystemClipboard().setContents(...)}).
 * An interface so tests can swap in a fake: a headless JVM has no clipboard.
 */
public interface ShareClipboard
{
	void write(String text) throws Exception;

	/** The clipboard's text, or null when it holds something else. */
	String read() throws Exception;

	static ShareClipboard system()
	{
		return new ShareClipboard()
		{
			@Override
			public void write(String text)
			{
				StringSelection selection = new StringSelection(text);
				Toolkit.getDefaultToolkit().getSystemClipboard().setContents(selection, selection);
			}

			@Override
			public String read() throws Exception
			{
				java.awt.datatransfer.Clipboard board = Toolkit.getDefaultToolkit().getSystemClipboard();
				return board.isDataFlavorAvailable(DataFlavor.stringFlavor)
					? (String) board.getData(DataFlavor.stringFlavor) : null;
			}
		};
	}
}
