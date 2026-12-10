package com.vinnyvangogh.devkit;

import java.awt.Dimension;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.util.List;
import org.junit.Test;
import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertTrue;

/** Tests DevKitOverlay renders scenario and step labels when active and nothing when idle. */
public class DevKitOverlayTest
{
	@Test
	public void rendersNullWhenIdleAndShowsScenarioAndStepWhenInjecting()
	{
		DevKitOverlay overlay = new DevKitOverlay();
		BufferedImage canvas = new BufferedImage(360, 200, BufferedImage.TYPE_INT_ARGB);
		Graphics2D g = canvas.createGraphics();
		try
		{
			assertNull("idle overlay must not draw", overlay.render(g));

			DevKitOverlaySnapshot snap = DevKitOverlaySnapshot.active(
				"Bank Views",
				"Sort by value",
				"1/3 widgetLoaded - open bank",
				"[RUN]",
				"Dry run | Private bus");
			overlay.update(snap);

			Dimension size = overlay.render(g);
			assertNotNull("active overlay must render", size);
			assertTrue(size.width >= 180 && size.height > 0);

			List<String> lines = overlay.linesFor(overlay.currentSnapshot());
			assertEquals(4, lines.size());
			assertEquals("DEV KIT: Bank Views", lines.get(0));
			assertEquals("Scenario: Sort by value", lines.get(1));
			assertTrue(lines.get(2), lines.get(2).contains("1/3 widgetLoaded"));
			assertTrue(lines.get(3), lines.get(3).contains("[RUN]") && lines.get(3).contains("Dry run"));

			overlay.update(DevKitOverlaySnapshot.IDLE);
			assertNull("cleared overlay must return null", overlay.render(g));
		}
		finally
		{
			g.dispose();
		}
	}
}
