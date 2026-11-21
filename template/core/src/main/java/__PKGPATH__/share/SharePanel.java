package __PACKAGE__.share;

import java.awt.BorderLayout;
import java.awt.Dimension;
import java.awt.GridLayout;
import javax.swing.BorderFactory;
import javax.swing.JButton;
import javax.swing.JCheckBox;
import javax.swing.JLabel;
import javax.swing.JPanel;
import javax.swing.JScrollPane;
import javax.swing.JTextArea;
import javax.swing.event.DocumentEvent;
import javax.swing.event.DocumentListener;

/**
 * "Share settings": Copy settings, Paste settings, a JSON box for typing or
 * pasting by hand, and a preview that must be confirmed before anything is
 * written. Drop it into a sidebar {@code PluginPanel}, or open it on its own
 * with {@link ShareDialog#open}.
 *
 * <p>Swing: build and use on the EDT. Every handler runs from a button click,
 * so it already is.
 */
public final class SharePanel extends JPanel
{
	private final SettingsShare share;
	private final ShareClipboard clipboard;

	private final JCheckBox includeSecrets = new JCheckBox("Include webhooks/keys");
	private final JLabel secretWarning = new JLabel("<html>Only send this to people you trust.</html>");
	private final JTextArea input = new JTextArea(5, 20);
	private final JTextArea previewBox = new JTextArea(6, 20);
	private final JButton confirm = new JButton("Confirm");
	private final JLabel status = new JLabel(" ");
	private Preview pending;

	public SharePanel(SettingsShare share)
	{
		this(share, ShareClipboard.system());
	}

	SharePanel(SettingsShare share, ShareClipboard clipboard)
	{
		super(new BorderLayout(0, 6));
		this.share = share;
		this.clipboard = clipboard;
		setBorder(BorderFactory.createEmptyBorder(6, 6, 6, 6));
		add(buildTop(), BorderLayout.NORTH);
		add(buildCenter(), BorderLayout.CENTER);
		add(status, BorderLayout.SOUTH);
		confirm.setEnabled(false);
	}

	private JPanel buildTop()
	{
		JPanel top = new JPanel(new GridLayout(0, 1, 0, 4));
		JButton copy = new JButton("Copy settings");
		copy.addActionListener(e -> copy());
		top.add(copy);
		if (share.hasSecrets())
		{
			secretWarning.setVisible(false);
			includeSecrets.addActionListener(e -> secretWarning.setVisible(includeSecrets.isSelected()));
			top.add(includeSecrets);
			top.add(secretWarning);
		}
		JButton paste = new JButton("Paste settings");
		paste.addActionListener(e -> paste());
		top.add(paste);
		return top;
	}

	private JPanel buildCenter()
	{
		input.setLineWrap(true);
		input.getDocument().addDocumentListener(new DocumentListener()
		{
			@Override
			public void insertUpdate(DocumentEvent e)
			{
				discardPreview();
			}

			@Override
			public void removeUpdate(DocumentEvent e)
			{
				discardPreview();
			}

			@Override
			public void changedUpdate(DocumentEvent e)
			{
				discardPreview();
			}
		});
		previewBox.setEditable(false);
		previewBox.setLineWrap(true);
		previewBox.setWrapStyleWord(true);

		JButton preview = new JButton("Preview");
		preview.addActionListener(e -> preview());
		JButton cancel = new JButton("Cancel");
		cancel.addActionListener(e -> cancel());
		confirm.addActionListener(e -> confirm());
		JPanel buttons = new JPanel(new GridLayout(1, 0, 4, 0));
		buttons.add(preview);
		buttons.add(confirm);
		buttons.add(cancel);

		JPanel center = new JPanel(new BorderLayout(0, 4));
		center.add(titled("Or type / paste JSON here", input), BorderLayout.NORTH);
		center.add(titled("Preview", previewBox), BorderLayout.CENTER);
		center.add(buttons, BorderLayout.SOUTH);
		return center;
	}

	private static JPanel titled(String title, JTextArea area)
	{
		JPanel p = new JPanel(new BorderLayout(0, 2));
		p.add(new JLabel(title), BorderLayout.NORTH);
		JScrollPane scroll = new JScrollPane(area);
		scroll.setPreferredSize(new Dimension(220, area.getPreferredSize().height));
		p.add(scroll, BorderLayout.CENTER);
		return p;
	}

	void copy()
	{
		try
		{
			clipboard.write(share.export(includeSecrets.isSelected()));
			status.setText(includeSecrets.isSelected()
				? "Copied, including webhooks/keys." : "Copied to clipboard.");
		}
		catch (Exception e)
		{
			status.setText("Could not use the clipboard.");
		}
	}

	void paste()
	{
		String text;
		try
		{
			text = clipboard.read();
		}
		catch (Exception e)
		{
			status.setText("Could not read the clipboard.");
			return;
		}
		if (text == null)
		{
			status.setText("The clipboard has no text.");
			return;
		}
		input.setText(text);
		preview();
	}

	void preview()
	{
		pending = share.preview(input.getText());
		previewBox.setText(pending.describe());
		confirm.setEnabled(pending.canApply());
		status.setText(pending.canApply() ? "Review, then Confirm." : " ");
	}

	void confirm()
	{
		if (pending == null || !pending.canApply())
		{
			return;
		}
		int applied = share.apply(pending);
		discardPreview();
		previewBox.setText("");
		status.setText("Applied " + applied + " setting" + (applied == 1 ? "." : "s."));
	}

	void cancel()
	{
		discardPreview();
		input.setText("");
		previewBox.setText("");
		status.setText(" ");
	}

	/** The previewed text is no longer what is in the box, so it can't be confirmed. */
	private void discardPreview()
	{
		pending = null;
		confirm.setEnabled(false);
	}

	JButton confirmButton()
	{
		return confirm;
	}

	JCheckBox includeSecretsBox()
	{
		return includeSecrets;
	}

	JTextArea inputArea()
	{
		return input;
	}

	JTextArea previewArea()
	{
		return previewBox;
	}

	String statusText()
	{
		return status.getText();
	}
}
