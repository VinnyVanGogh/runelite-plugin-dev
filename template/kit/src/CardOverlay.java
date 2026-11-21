package __PACKAGE__.kit;

import java.awt.Dimension;
import java.awt.Graphics2D;
import net.runelite.client.ui.overlay.Overlay;
import net.runelite.client.ui.overlay.OverlayLayer;
import net.runelite.client.ui.overlay.OverlayPosition;

/**
 * Base class for an overlay that is one {@link Card}. Subclasses implement
 * {@link #card()}: read the snapshot the plugin published on the last game tick
 * and return a Card (or null to draw nothing). This runs every frame, so it
 * must not call the client, scan the scene or allocate images.
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public abstract class CardOverlay extends Overlay
{
	protected CardOverlay()
	{
		setPosition(OverlayPosition.TOP_LEFT);
		setLayer(OverlayLayer.ABOVE_WIDGETS);
	}

	/** The card to draw this frame, or null to draw nothing. */
	protected abstract Card card();

	/** Card width; override for a banner (250) or compact card (140). */
	protected int cardWidth()
	{
		return KitStyle.WIDTH;
	}

	@Override
	public Dimension render(Graphics2D g)
	{
		final Card card = card();
		if (card == null)
		{
			return null;
		}
		KitStyle.prepare(g);
		final int width = Math.max(cardWidth(), card.minimumWidth(g));
		return card.render(g, 0, 0, width);
	}
}
