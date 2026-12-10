package com.vinnyvangogh.devkit;

import java.awt.Color;
import java.awt.Dimension;
import java.awt.FontMetrics;
import java.awt.Graphics2D;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import net.runelite.client.ui.FontManager;
import net.runelite.client.ui.overlay.Overlay;
import net.runelite.client.ui.overlay.OverlayLayer;
import net.runelite.client.ui.overlay.OverlayPosition;

/**
 * In-game overlay banner naming the active scenario and step being injected.
 * Reads only a volatile immutable snapshot so rendering computes nothing per frame.
 */
public final class DevKitOverlay extends Overlay
{
	private static final Color GROUND = new Color(22, 22, 26, 224);
	private static final Color BORDER = new Color(72, 74, 82);
	private static final Color ACCENT_RUN = new Color(0xE0, 0xA8, 0x2E);
	private static final Color ACCENT_PASS = new Color(0x4C, 0xC3, 0x80);
	private static final Color ACCENT_FAIL = new Color(0xF0, 0x69, 0x64);
	private static final Color TEXT_MAIN = new Color(0xEC, 0xEC, 0xF0);
	private static final Color TEXT_MUTED = new Color(0xB4, 0xB8, 0xC2);
	private static final int PAD_X = 8;
	private static final int PAD_Y = 6;
	private static final int STRIPE_W = 3;
	private static final int MIN_WIDTH = 180;

	private volatile DevKitOverlaySnapshot snapshot = DevKitOverlaySnapshot.IDLE;

	public DevKitOverlay()
	{
		setPosition(OverlayPosition.TOP_LEFT);
		setLayer(OverlayLayer.ABOVE_WIDGETS);
		setPriority(Overlay.PRIORITY_HIGH);
	}

	public void update(DevKitOverlaySnapshot next)
	{
		snapshot = next == null ? DevKitOverlaySnapshot.IDLE : next;
	}

	public DevKitOverlaySnapshot currentSnapshot()
	{
		return snapshot;
	}

	public List<String> linesFor(DevKitOverlaySnapshot s)
	{
		if (s == null || !s.active)
		{
			return Collections.emptyList();
		}
		List<String> lines = new ArrayList<>();
		lines.add("DEV KIT: " + s.pluginName);
		lines.add("Scenario: " + s.scenarioName);
		lines.add("Step: " + s.stepLabel);
		if (!s.modeLabel.isEmpty())
		{
			lines.add(s.statusTag + " " + s.modeLabel);
		}
		return lines;
	}

	@Override
	public Dimension render(Graphics2D g)
	{
		DevKitOverlaySnapshot current = snapshot;
		List<String> lines = linesFor(current);
		if (lines.isEmpty())
		{
			return null;
		}
		g.setFont(FontManager.getRunescapeSmallFont());
		FontMetrics fm = g.getFontMetrics();
		int lineHeight = fm.getHeight() + 2;
		int width = computeWidth(fm, lines);
		int height = PAD_Y * 2 + lines.size() * lineHeight;

		drawFrame(g, width, height, accentColor(current.statusTag));
		drawLines(g, fm, lines, lineHeight, accentColor(current.statusTag));
		return new Dimension(width, height);
	}

	private static int computeWidth(FontMetrics fm, List<String> lines)
	{
		int maxText = 0;
		for (String line : lines)
		{
			maxText = Math.max(maxText, fm.stringWidth(line));
		}
		return Math.max(MIN_WIDTH, maxText + STRIPE_W + PAD_X * 2 + 4);
	}

	private static void drawFrame(Graphics2D g, int width, int height, Color accent)
	{
		g.setColor(GROUND);
		g.fillRect(0, 0, width, height);
		g.setColor(accent);
		g.fillRect(0, 0, STRIPE_W, height);
		g.setColor(BORDER);
		g.drawRect(0, 0, width - 1, height - 1);
	}

	private static void drawLines(Graphics2D g, FontMetrics fm, List<String> lines, int lineHeight, Color accent)
	{
		int x = STRIPE_W + PAD_X;
		int y = PAD_Y + fm.getAscent();
		for (int i = 0; i < lines.size(); i++)
		{
			Color color = i == 0 ? accent : (i == lines.size() - 1 ? TEXT_MUTED : TEXT_MAIN);
			String text = lines.get(i);
			g.setColor(Color.BLACK);
			g.drawString(text, x + 1, y + 1);
			g.setColor(color);
			g.drawString(text, x, y);
			y += lineHeight;
		}
	}

	private static Color accentColor(String statusTag)
	{
		if ("[PASS]".equals(statusTag))
		{
			return ACCENT_PASS;
		}
		if ("[FAIL]".equals(statusTag))
		{
			return ACCENT_FAIL;
		}
		return ACCENT_RUN;
	}
}
