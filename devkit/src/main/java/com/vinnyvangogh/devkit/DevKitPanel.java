package com.vinnyvangogh.devkit;

import java.awt.BorderLayout;
import java.awt.Color;
import java.awt.Component;
import java.awt.Dimension;
import java.awt.Font;
import java.awt.GridLayout;
import java.awt.Insets;
import java.awt.Rectangle;
import java.util.List;
import java.util.Map;
import java.util.function.Consumer;
import javax.swing.BorderFactory;
import javax.swing.Box;
import javax.swing.BoxLayout;
import javax.swing.JButton;
import javax.swing.JCheckBox;
import javax.swing.JComboBox;
import javax.swing.JComponent;
import javax.swing.JLabel;
import javax.swing.JPanel;
import javax.swing.JScrollPane;
import javax.swing.JTextArea;
import javax.swing.JTextField;
import javax.swing.ScrollPaneConstants;
import javax.swing.Scrollable;
import javax.swing.SwingConstants;
import javax.swing.SwingUtilities;
import javax.swing.Timer;
import javax.swing.event.DocumentEvent;
import javax.swing.event.DocumentListener;
import net.runelite.client.ui.ColorScheme;
import net.runelite.client.ui.PluginPanel;

/**
 * Readable Dev Kit Scenarios sidebar designed for RuneLite's default 225 px panel width.
 * Features plugin grouping, live filter box, full-width non-truncating action buttons
 * (Run, Step, Reset, Record), wrapped text with no horizontal clipping, running-step
 * highlight, pass/fail expected-vs-actual cards, and a dry-run output log.
 */
public final class DevKitPanel extends PluginPanel
{
	private static final Color GROUP_BG = new Color(0x28, 0x28, 0x28);
	private static final Color SELECTED_BG = new Color(0x3B, 0x4A, 0x5E);
	private static final Color CARD_BG = new Color(0x1E, 0x1E, 0x1E);
	private static final Color RUNNING_BG = new Color(0x4A, 0x3D, 0x1A);
	private static final Color RUNNING_BORDER = new Color(0xE0, 0xA8, 0x2E);
	private static final Color PASS_BORDER = new Color(0x2E, 0x7D, 0x32);
	private static final Color FAIL_BORDER = new Color(0xC6, 0x28, 0x28);
	private static final Color MUTED_BORDER = new Color(0x48, 0x48, 0x48);
	private static final Color MUTED_TEXT = new Color(0xB8, 0xB8, 0xB8);

	private final ScenarioPanelModel model;
	private final ScenarioRunner runner;
	private final Runnable reloadAction;
	private final Consumer<Boolean> dryRunToggle;
	private final Consumer<Boolean> recordToggle;

	private final JTextArea statusArea = wrappedArea(2);
	private final JComboBox<ScenarioPanelModel.TargetMode> targetCombo =
		new JComboBox<>(ScenarioPanelModel.TargetMode.values());
	private final JCheckBox dryRunCheck = new JCheckBox("Dry run outputs (block webhooks)");
	private final JTextField filterField = new JTextField();

	private final JButton runButton = fullWidthButton("Run", "Play every step with its waits");
	private final JButton stepButton = fullWidthButton("Step", "Inject the next step only");
	private final JButton resetButton = fullWidthButton("Reset", "Stop, clear highlights and overlay");
	private final JButton recordButton = fullWidthButton("Record", "Toggle recording for Dev Kit captures");
	private final JButton reloadButton = fullWidthButton("Reload", "Reload staged scenarios from disk");

	private final JPanel groupsPanel = verticalStack();
	private final JTextArea aboutArea = wrappedArea(3);
	private final JPanel stepsPanel = verticalStack();
	private final JPanel expectationsPanel = verticalStack();
	private final JTextArea logArea = wrappedArea(8);

	private Timer runTimer;

	public DevKitPanel(
		ScenarioPanelModel model,
		ScenarioRunner runner,
		Runnable reloadAction,
		Consumer<Boolean> dryRunToggle,
		Consumer<Boolean> recordToggle)
	{
		super(false);
		this.model = model;
		this.runner = runner;
		this.reloadAction = reloadAction == null ? () ->
		{
		} : reloadAction;
		this.dryRunToggle = dryRunToggle == null ? on ->
		{
		} : dryRunToggle;
		this.recordToggle = recordToggle == null ? on ->
		{
		} : recordToggle;

		setLayout(new BorderLayout());
		setBackground(ColorScheme.DARK_GRAY_COLOR);
		setPreferredSize(new Dimension(PluginPanel.PANEL_WIDTH, 600));

		ScrollableBody body = new ScrollableBody();
		body.setLayout(new BoxLayout(body, BoxLayout.Y_AXIS));
		body.setBorder(BorderFactory.createEmptyBorder(6, 6, 6, 6));
		body.setBackground(ColorScheme.DARK_GRAY_COLOR);

		wireControls();
		assembleBody(body);

		JScrollPane scroll = new JScrollPane(
			body,
			ScrollPaneConstants.VERTICAL_SCROLLBAR_AS_NEEDED,
			ScrollPaneConstants.HORIZONTAL_SCROLLBAR_NEVER);
		scroll.setBorder(BorderFactory.createEmptyBorder());
		scroll.getVerticalScrollBar().setUnitIncrement(16);
		add(scroll, BorderLayout.CENTER);
		rebuildView();
	}

	public void setStatusText(String text)
	{
		statusArea.setText(text == null ? "" : text);
	}

	public void appendLog(String line)
	{
		Runnable append = () ->
		{
			logArea.append(line + "\n");
			logArea.setCaretPosition(logArea.getDocument().getLength());
		};
		if (SwingUtilities.isEventDispatchThread())
		{
			append.run();
		}
		else
		{
			SwingUtilities.invokeLater(append);
		}
	}

	public void rebuildView()
	{
		rebuildGroups();
		rebuildSelectedDetails();
		revalidate();
		repaint();
	}

	public void stopRunTimer()
	{
		if (runTimer != null)
		{
			runTimer.stop();
			runTimer = null;
		}
	}

	ScenarioPanelModel model()
	{
		return model;
	}

	JButton runButton()
	{
		return runButton;
	}

	JButton stepButton()
	{
		return stepButton;
	}

	JButton resetButton()
	{
		return resetButton;
	}

	JButton recordButton()
	{
		return recordButton;
	}

	JTextField filterField()
	{
		return filterField;
	}

	JTextArea aboutArea()
	{
		return aboutArea;
	}

	JTextArea logArea()
	{
		return logArea;
	}

	JPanel stepsPanel()
	{
		return stepsPanel;
	}

	JPanel groupsPanel()
	{
		return groupsPanel;
	}

	private void wireControls()
	{
		statusArea.setForeground(MUTED_TEXT);
		statusArea.setText("Loaded 0 from 0 plugins");

		targetCombo.setSelectedItem(model.targetMode());
		targetCombo.setMaximumSize(new Dimension(Integer.MAX_VALUE, 26));
		targetCombo.setAlignmentX(Component.LEFT_ALIGNMENT);
		targetCombo.addActionListener(e ->
		{
			model.setTargetMode((ScenarioPanelModel.TargetMode) targetCombo.getSelectedItem());
			runner.publishOverlay();
		});

		dryRunCheck.setSelected(DryRunLog.shared().isEnabled());
		dryRunCheck.setOpaque(false);
		dryRunCheck.setAlignmentX(Component.LEFT_ALIGNMENT);
		dryRunCheck.setToolTipText("On by default: webhook and Discord outputs go to the dry-run log.");
		dryRunCheck.addActionListener(e ->
		{
			boolean on = dryRunCheck.isSelected();
			DryRunLog.shared().setEnabled(on);
			dryRunToggle.accept(on);
			runner.publishOverlay();
			appendLog("Dry run outputs: " + (on ? "ON (blocking real webhooks)" : "OFF (live sends)"));
		});

		filterField.setMaximumSize(new Dimension(Integer.MAX_VALUE, 26));
		filterField.setAlignmentX(Component.LEFT_ALIGNMENT);
		filterField.setToolTipText("Filter by plugin name, scenario name, or step");
		filterField.getDocument().addDocumentListener(new DocumentListener()
		{
			@Override
			public void insertUpdate(DocumentEvent e)
			{
				onFilterChanged();
			}

			@Override
			public void removeUpdate(DocumentEvent e)
			{
				onFilterChanged();
			}

			@Override
			public void changedUpdate(DocumentEvent e)
			{
				onFilterChanged();
			}
		});

		runButton.addActionListener(e -> startRun());
		stepButton.addActionListener(e -> stepOnce());
		resetButton.addActionListener(e -> resetRun());
		recordButton.addActionListener(e -> onRecordClicked());
		reloadButton.addActionListener(e -> reloadAction.run());
	}

	private void assembleBody(JPanel body)
	{
		body.add(sectionTitle("Dev Kit - Scenarios"));
		body.add(statusArea);
		body.add(vGap(6));

		body.add(fieldLabel("Send to:"));
		body.add(targetCombo);
		body.add(vGap(4));
		body.add(dryRunCheck);
		body.add(vGap(6));

		body.add(fieldLabel("Filter:"));
		body.add(filterField);
		body.add(vGap(6));

		JPanel actions = new JPanel(new GridLayout(0, 1, 0, 4));
		actions.setOpaque(false);
		actions.setAlignmentX(Component.LEFT_ALIGNMENT);
		actions.setMaximumSize(new Dimension(Integer.MAX_VALUE, 160));
		actions.add(runButton);
		actions.add(stepButton);
		actions.add(resetButton);
		actions.add(recordButton);
		actions.add(reloadButton);
		body.add(actions);
		body.add(vGap(8));

		body.add(sectionTitle("Scenarios by Plugin"));
		body.add(groupsPanel);
		body.add(vGap(8));

		body.add(sectionTitle("Selected Scenario"));
		body.add(aboutArea);
		body.add(vGap(4));
		body.add(stepsPanel);
		body.add(vGap(4));
		body.add(expectationsPanel);
		body.add(vGap(8));

		body.add(sectionTitle("Dry-Run & Event Log"));
		body.add(logArea);
	}

	private void onFilterChanged()
	{
		model.setFilter(filterField.getText());
		rebuildGroups();
		revalidate();
		repaint();
	}

	private void onRecordClicked()
	{
		boolean active = model.toggleRecording();
		recordButton.setText(active ? "Stop Recording" : "Record");
		recordToggle.accept(active);
		appendLog(active ? "Recording: started" : "Recording: stopped");
	}

	private void startRun()
	{
		stopRunTimer();
		if (model.selected() == null)
		{
			appendLog("Select a scenario first.");
			return;
		}
		if (!model.hasNextStep())
		{
			runner.reset();
		}
		scheduleNextStep();
	}

	private void scheduleNextStep()
	{
		TaggedScenario current = model.selected();
		if (current == null || !model.hasNextStep())
		{
			rebuildSelectedDetails();
			appendLog("Scenario complete: " + (current == null ? "" : current.scenario.name));
			return;
		}
		long waitMs = current.scenario.steps.get(model.nextStepIndex()).waitMs;
		int delay = (int) Math.min(Integer.MAX_VALUE, Math.max(0L, waitMs));
		runTimer = new Timer(delay, e ->
		{
			runner.runNextStep();
			rebuildSelectedDetails();
			scheduleNextStep();
		});
		runTimer.setRepeats(false);
		runTimer.start();
	}

	private void stepOnce()
	{
		stopRunTimer();
		if (model.selected() == null)
		{
			appendLog("Select a scenario first.");
			return;
		}
		if (!model.hasNextStep())
		{
			runner.reset();
		}
		runner.runNextStep();
		rebuildSelectedDetails();
	}

	private void resetRun()
	{
		stopRunTimer();
		runner.reset();
		logArea.setText("");
		rebuildSelectedDetails();
	}

	private void rebuildGroups()
	{
		groupsPanel.removeAll();
		Map<String, List<TaggedScenario>> grouped = model.groupedScenarios();
		if (grouped.isEmpty())
		{
			JTextArea empty = wrappedArea(1);
			empty.setForeground(MUTED_TEXT);
			empty.setText(model.allScenarios().isEmpty()
				? "No scenarios loaded. Launch via scripts/dev-loader.sh."
				: "No scenarios match '" + model.filter() + "'.");
			groupsPanel.add(empty);
			return;
		}
		for (Map.Entry<String, List<TaggedScenario>> entry : grouped.entrySet())
		{
			groupsPanel.add(buildPluginGroup(entry.getKey(), entry.getValue()));
			groupsPanel.add(vGap(4));
		}
	}

	private JPanel buildPluginGroup(String pluginName, List<TaggedScenario> scenarios)
	{
		JPanel group = verticalStack();
		group.setBackground(GROUP_BG);
		group.setOpaque(true);
		group.setBorder(BorderFactory.createCompoundBorder(
			BorderFactory.createLineBorder(MUTED_BORDER, 1),
			BorderFactory.createEmptyBorder(4, 4, 4, 4)));

		JTextArea header = wrappedArea(1);
		header.setFont(header.getFont().deriveFont(Font.BOLD));
		header.setForeground(Color.WHITE);
		header.setText(pluginName + " (" + scenarios.size() + ")");
		group.add(header);

		for (TaggedScenario ts : scenarios)
		{
			group.add(vGap(2));
			group.add(buildScenarioRow(ts));
		}
		return group;
	}

	private JPanel buildScenarioRow(TaggedScenario ts)
	{
		boolean isSelected = model.selected() != null && model.selected().id().equals(ts.id());
		JPanel row = new JPanel(new BorderLayout());
		row.setAlignmentX(Component.LEFT_ALIGNMENT);
		row.setOpaque(true);
		row.setBackground(isSelected ? SELECTED_BG : CARD_BG);
		row.setBorder(BorderFactory.createCompoundBorder(
			BorderFactory.createLineBorder(isSelected ? RUNNING_BORDER : MUTED_BORDER, 1),
			BorderFactory.createEmptyBorder(3, 4, 3, 4)));

		JTextArea label = wrappedArea(1);
		label.setForeground(Color.WHITE);
		label.setText(ts.scenario.name);
		label.addMouseListener(new java.awt.event.MouseAdapter()
		{
			@Override
			public void mouseClicked(java.awt.event.MouseEvent e)
			{
				stopRunTimer();
				model.select(ts);
				runner.publishOverlay();
				rebuildView();
			}
		});
		row.add(label, BorderLayout.CENTER);
		return row;
	}

	private void rebuildSelectedDetails()
	{
		stepsPanel.removeAll();
		expectationsPanel.removeAll();
		TaggedScenario current = model.selected();
		if (current == null)
		{
			aboutArea.setText("No scenario selected.");
			return;
		}
		String desc = current.scenario.description.isEmpty()
			? current.scenario.name
			: current.scenario.description;
		aboutArea.setText("[" + current.pluginName + "] " + desc);

		for (ScenarioPanelModel.StepOutcome outcome : model.stepOutcomes())
		{
			stepsPanel.add(buildStepCard(outcome));
			stepsPanel.add(vGap(3));
		}
		for (ExpectEvaluator.CheckResult check : model.expectationResults())
		{
			expectationsPanel.add(buildExpectCard(check));
			expectationsPanel.add(vGap(3));
		}
		stepsPanel.revalidate();
		expectationsPanel.revalidate();
	}

	private JPanel buildStepCard(ScenarioPanelModel.StepOutcome outcome)
	{
		Color bg = outcome.status == ScenarioPanelModel.StepStatus.RUNNING ? RUNNING_BG : CARD_BG;
		Color border = stepBorderColor(outcome.status);
		JPanel card = new JPanel(new BorderLayout());
		card.setAlignmentX(Component.LEFT_ALIGNMENT);
		card.setOpaque(true);
		card.setBackground(bg);
		card.setBorder(BorderFactory.createCompoundBorder(
			BorderFactory.createMatteBorder(1, 3, 1, 1, border),
			BorderFactory.createEmptyBorder(3, 4, 3, 4)));

		JTextArea text = wrappedArea(1);
		text.setForeground(Color.WHITE);
		text.setText(outcome.formatRow());
		card.add(text, BorderLayout.CENTER);
		return card;
	}

	private JPanel buildExpectCard(ExpectEvaluator.CheckResult check)
	{
		Color border = check.passed ? PASS_BORDER : FAIL_BORDER;
		JPanel card = new JPanel(new BorderLayout());
		card.setAlignmentX(Component.LEFT_ALIGNMENT);
		card.setOpaque(true);
		card.setBackground(CARD_BG);
		card.setBorder(BorderFactory.createCompoundBorder(
			BorderFactory.createMatteBorder(1, 3, 1, 1, border),
			BorderFactory.createEmptyBorder(3, 4, 3, 4)));

		JTextArea text = wrappedArea(1);
		text.setForeground(Color.WHITE);
		text.setText(check.format());
		card.add(text, BorderLayout.CENTER);
		return card;
	}

	private static Color stepBorderColor(ScenarioPanelModel.StepStatus status)
	{
		if (status == ScenarioPanelModel.StepStatus.RUNNING)
		{
			return RUNNING_BORDER;
		}
		if (status == ScenarioPanelModel.StepStatus.PASSED)
		{
			return PASS_BORDER;
		}
		if (status == ScenarioPanelModel.StepStatus.FAILED)
		{
			return FAIL_BORDER;
		}
		return MUTED_BORDER;
	}

	private static JComponent vGap(int height)
	{
		JComponent gap = (JComponent) Box.createVerticalStrut(height);
		gap.setAlignmentX(Component.LEFT_ALIGNMENT);
		return gap;
	}

	private static JPanel verticalStack()
	{
		JPanel panel = new JPanel();
		panel.setLayout(new BoxLayout(panel, BoxLayout.Y_AXIS));
		panel.setOpaque(false);
		panel.setAlignmentX(Component.LEFT_ALIGNMENT);
		return panel;
	}

	private static JLabel sectionTitle(String text)
	{
		JLabel label = new JLabel(text);
		label.setFont(label.getFont().deriveFont(Font.BOLD));
		label.setForeground(Color.WHITE);
		label.setAlignmentX(Component.LEFT_ALIGNMENT);
		label.setBorder(BorderFactory.createEmptyBorder(2, 0, 2, 0));
		return label;
	}

	private static JLabel fieldLabel(String text)
	{
		JLabel label = new JLabel(text);
		label.setForeground(MUTED_TEXT);
		label.setAlignmentX(Component.LEFT_ALIGNMENT);
		return label;
	}

	private static JButton fullWidthButton(String label, String tooltip)
	{
		JButton button = new JButton(label);
		button.setToolTipText(tooltip);
		button.setMargin(new Insets(3, 6, 3, 6));
		button.setHorizontalAlignment(SwingConstants.CENTER);
		button.setAlignmentX(Component.LEFT_ALIGNMENT);
		button.setMaximumSize(new Dimension(Integer.MAX_VALUE, 28));
		return button;
	}

	private static JTextArea wrappedArea(int rows)
	{
		JTextArea area = new JTextArea(rows, 1);
		area.setEditable(false);
		area.setLineWrap(true);
		area.setWrapStyleWord(true);
		area.setOpaque(false);
		area.setForeground(Color.WHITE);
		area.setAlignmentX(Component.LEFT_ALIGNMENT);
		area.setBorder(BorderFactory.createEmptyBorder(2, 2, 2, 2));
		return area;
	}

	/** Tracks viewport width so wrapped text and buttons never clip horizontally at 225 px. */
	private static final class ScrollableBody extends JPanel implements Scrollable
	{
		@Override
		public Dimension getPreferredScrollableViewportSize()
		{
			return getPreferredSize();
		}

		@Override
		public int getScrollableUnitIncrement(Rectangle visibleRect, int orientation, int direction)
		{
			return 16;
		}

		@Override
		public int getScrollableBlockIncrement(Rectangle visibleRect, int orientation, int direction)
		{
			return Math.max(visibleRect.height - 16, 16);
		}

		@Override
		public boolean getScrollableTracksViewportWidth()
		{
			return true;
		}

		@Override
		public boolean getScrollableTracksViewportHeight()
		{
			return false;
		}
	}
}
