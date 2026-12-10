package __PACKAGE__;

import java.awt.BorderLayout;
import java.awt.GridLayout;
import java.awt.Toolkit;
import java.awt.datatransfer.StringSelection;
import java.util.function.Function;
import javax.swing.BorderFactory;
import javax.swing.JLabel;
import javax.swing.JOptionPane;
import javax.swing.JPanel;
import javax.swing.JScrollPane;
import javax.swing.JTextArea;
import javax.swing.JTextField;
import javax.swing.SwingUtilities;
import net.runelite.client.util.LinkBrowser;

/**
 * The "Report a bug" dialog: two questions and the tab, then Copy report.
 * Copy puts the Markdown on the clipboard and opens the Discord invite in the
 * browser. The plugin sends nothing itself.
 */
final class __CLASS_PREFIX__BugReportPanel extends JPanel
{
	private final JTextField tab = new JTextField();
	private final JTextArea happened = new JTextArea(4, 36);
	private final JTextArea doing = new JTextArea(3, 36);
	private final Function<String[], String> reportBuilder;

	/**
	 * @param currentTab   shown pre-filled; the user can correct it
	 * @param reportBuilder given {tab, whatHappened, whatWereYouDoing}, returns the report text
	 */
	__CLASS_PREFIX__BugReportPanel(String currentTab, Function<String[], String> reportBuilder)
	{
		super(new BorderLayout(0, 6));
		this.reportBuilder = reportBuilder;
		tab.setText(currentTab);
		happened.setLineWrap(true);
		happened.setWrapStyleWord(true);
		doing.setLineWrap(true);
		doing.setWrapStyleWord(true);

		JPanel fields = new JPanel(new GridLayout(0, 1, 0, 4));
		fields.add(new JLabel("Tab"));
		fields.add(tab);
		fields.add(new JLabel("What happened?"));
		add(fields, BorderLayout.NORTH);

		JPanel answers = new JPanel(new BorderLayout(0, 4));
		answers.add(new JScrollPane(happened), BorderLayout.NORTH);
		JPanel second = new JPanel(new BorderLayout(0, 4));
		second.add(new JLabel("What were you doing?"), BorderLayout.NORTH);
		second.add(new JScrollPane(doing), BorderLayout.CENTER);
		answers.add(second, BorderLayout.CENTER);
		add(answers, BorderLayout.CENTER);

		JLabel note = new JLabel("<html>Copy report puts the report on your clipboard and opens our Discord"
			+ " #bug-reports channel. Paste it there. Nothing is sent automatically; read it first.</html>");
		note.setBorder(BorderFactory.createEmptyBorder(4, 0, 0, 0));
		add(note, BorderLayout.SOUTH);
	}

	/** The report for what is typed now. Empty answers are fine. */
	String report()
	{
		return reportBuilder.apply(new String[]{tab.getText(), happened.getText(), doing.getText()});
	}

	/** Copies the report, then opens the Discord invite. */
	void copyAndOpenDiscord()
	{
		Toolkit.getDefaultToolkit().getSystemClipboard().setContents(new StringSelection(report()), null);
		LinkBrowser.browse(__CLASS_PREFIX__BugReport.DISCORD_INVITE);
	}

	/** Opens the dialog. Safe to call from any thread. */
	static void show(String currentTab, Function<String[], String> reportBuilder)
	{
		SwingUtilities.invokeLater(() ->
		{
			__CLASS_PREFIX__BugReportPanel panel = new __CLASS_PREFIX__BugReportPanel(currentTab, reportBuilder);
			Object[] options = {"Copy report", "Cancel"};
			int choice = JOptionPane.showOptionDialog(null, panel, "Report a bug",
				JOptionPane.DEFAULT_OPTION, JOptionPane.PLAIN_MESSAGE, null, options, options[0]);
			if (choice == 0)
			{
				panel.copyAndOpenDiscord();
			}
		});
	}
}
