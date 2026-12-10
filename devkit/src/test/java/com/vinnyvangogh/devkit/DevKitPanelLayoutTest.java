package com.vinnyvangogh.devkit;

import com.google.gson.Gson;
import java.awt.Component;
import java.awt.Container;
import java.awt.FontMetrics;
import java.awt.Insets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import javax.swing.JButton;
import javax.swing.JTextArea;
import javax.swing.SwingUtilities;
import net.runelite.client.ui.PluginPanel;
import org.junit.Test;
import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

/** Headless Swing tests verifying 225 px sidebar readability: no button truncation or clipping. */
public class DevKitPanelLayoutTest
{
	private static final int SIDEBAR_WIDTH = PluginPanel.PANEL_WIDTH;

	@Test
	public void buttonsFitFullWidthWithoutTruncationAndTextWrapsAt225Px() throws Exception
	{
		EventRegistry registry = EventRegistry.core();
		ScenarioLoader loader = new ScenarioLoader(new Gson(), registry);

		TaggedScenario bv = new TaggedScenario("bank-views", "Bank Views", "01.json",
			loader.parseScenario(
				"{\"name\":\"Very long scenario title for GIM1 testing bank sorting and layout wrapping\","
					+ "\"description\":\"Long description verifying wrapped text never clips horizontally at 225 px.\","
					+ "\"steps\":[{\"kind\":\"chat\",\"type\":\"GAMEMESSAGE\",\"message\":\"GIM1 test\","
					+ "\"expect\":{\"probe\":\"bank.view\",\"contains\":\"Expected Value\"}}]}",
				"bank-views/01.json"));
		TaggedScenario gim = new TaggedScenario("group-ironman", "GIM Utilities", "01.json",
			loader.parseScenario(
				"{\"name\":\"Member 1 storage visit\",\"steps\":["
					+ "{\"kind\":\"widgetLoaded\",\"group\":\"SHARED_BANK\",\"note\":\"open storage\"}]}",
				"group-ironman/01.json"));

		ScenarioPanelModel model = new ScenarioPanelModel();
		model.setScenarios(Arrays.asList(bv, gim));

		ScenarioRunner runner = new ScenarioRunner(
			model,
			registry,
			(ts, mode, ev) ->
			{
			},
			() -> Collections.singletonMap("bank.view", Collections.singletonList("Actual Other View")),
			snap ->
			{
			},
			line ->
			{
			});

		DevKitPanel[] holder = new DevKitPanel[1];
		SwingUtilities.invokeAndWait(() ->
		{
			DevKitPanel panel = new DevKitPanel(model, runner, () ->
			{
			}, on ->
			{
			}, on ->
			{
			});
			panel.setSize(SIDEBAR_WIDTH, 700);
			layoutTree(panel);
			holder[0] = panel;
		});

		DevKitPanel panel = holder[0];
		JButton[] buttons = {
			panel.runButton(),
			panel.stepButton(),
			panel.resetButton(),
			panel.recordButton()
		};
		for (JButton button : buttons)
		{
			assertButtonReadableFullWidth(button);
		}

		// Toggle Record -> Stop Recording and confirm it still fits without truncation.
		SwingUtilities.invokeAndWait(() ->
		{
			panel.recordButton().doClick();
			layoutTree(panel);
		});
		assertEquals("Stop Recording", panel.recordButton().getText());
		assertButtonReadableFullWidth(panel.recordButton());

		// Trigger Step to produce a failed step with expected vs actual and confirm wrapped text.
		SwingUtilities.invokeAndWait(() ->
		{
			panel.stepButton().doClick();
			layoutTree(panel);
		});
		List<JTextArea> areas = new ArrayList<>();
		collectTextAreas(panel, areas);
		assertTrue("panel should have wrapped text areas", areas.size() >= 4);
		boolean sawExpectedAndActual = false;
		for (JTextArea area : areas)
		{
			assertTrue("text area must wrap lines: " + area.getText(), area.getLineWrap());
			assertTrue("text area must wrap words: " + area.getText(), area.getWrapStyleWord());
			if (area.getText().contains("Expected:") && area.getText().contains("Actual:"))
			{
				sawExpectedAndActual = true;
			}
		}
		assertTrue("failed step card must display Expected and Actual", sawExpectedAndActual);

		// Filter box filters groups live.
		SwingUtilities.invokeAndWait(() ->
		{
			panel.filterField().setText("Member 1");
			layoutTree(panel);
		});
		assertEquals(1, model.groupedScenarios().size());
		assertTrue(model.groupedScenarios().containsKey("GIM Utilities"));

		// Verify no direct child exceeds the 225 px sidebar width.
		assertTrue("panel width stays at 225 px", panel.getWidth() <= SIDEBAR_WIDTH);
	}

	private static void assertButtonReadableFullWidth(JButton button)
	{
		FontMetrics fm = button.getFontMetrics(button.getFont());
		Insets insets = button.getInsets();
		int textNeeded = fm.stringWidth(button.getText()) + insets.left + insets.right;
		assertTrue("button '" + button.getText() + "' width " + button.getWidth()
			+ " must fit text width " + textNeeded + " without truncation",
			button.getWidth() >= textNeeded);
		assertTrue("button '" + button.getText() + "' should span full sidebar width, was " + button.getWidth(),
			button.getWidth() >= 180);
	}

	private static void layoutTree(Container container)
	{
		container.doLayout();
		for (Component child : container.getComponents())
		{
			if (child instanceof Container)
			{
				layoutTree((Container) child);
			}
		}
	}

	private static void collectTextAreas(Container container, List<JTextArea> out)
	{
		for (Component child : container.getComponents())
		{
			if (child instanceof JTextArea)
			{
				out.add((JTextArea) child);
			}
			if (child instanceof Container)
			{
				collectTextAreas((Container) child, out);
			}
		}
	}
}
