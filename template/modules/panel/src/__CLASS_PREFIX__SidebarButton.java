package __PACKAGE__;

import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.io.IOException;
import java.io.InputStream;
import java.util.function.Consumer;
import javax.imageio.ImageIO;
import net.runelite.client.ui.ClientToolbar;
import net.runelite.client.ui.NavigationButton;
import net.runelite.client.ui.PluginPanel;
import net.runelite.client.util.ImageUtil;

/**
 * Manages the plugin's sidebar {@link NavigationButton}. There is deliberately
 * no "sidebar position" setting: RuneLite lets the user drag sidebar buttons
 * into any order and saves that in their profile, so the plugin only supplies
 * one fixed default priority.
 */
final class __CLASS_PREFIX__SidebarButton
{
	/** The one fixed default priority (lower numbers sit higher until the user drags it). */
	static final int DEFAULT_PRIORITY = 7;

	private final String tooltip;
	private final BufferedImage icon;
	private final PluginPanel panel;
	private final Consumer<NavigationButton> addNav;
	private final Consumer<NavigationButton> removeNav;
	private final Consumer<Runnable> dispatcher;

	private NavigationButton button;

	__CLASS_PREFIX__SidebarButton(
		String tooltip,
		BufferedImage icon,
		PluginPanel panel,
		ClientToolbar clientToolbar,
		Consumer<Runnable> dispatcher)
	{
		this(tooltip, icon, panel, clientToolbar::addNavigation, clientToolbar::removeNavigation, dispatcher);
	}

	__CLASS_PREFIX__SidebarButton(
		String tooltip,
		BufferedImage icon,
		PluginPanel panel,
		Consumer<NavigationButton> addNav,
		Consumer<NavigationButton> removeNav,
		Consumer<Runnable> dispatcher)
	{
		this.tooltip = tooltip;
		this.icon = icon;
		this.panel = panel;
		this.addNav = addNav;
		this.removeNav = removeNav;
		this.dispatcher = dispatcher;
	}

	void add()
	{
		NavigationButton next = build(DEFAULT_PRIORITY);
		dispatcher.accept(() ->
		{
			if (button != null)
			{
				removeNav.accept(button);
			}
			button = next;
			addNav.accept(next);
		});
	}

	void remove()
	{
		dispatcher.accept(() ->
		{
			if (button != null)
			{
				removeNav.accept(button);
				button = null;
			}
		});
	}

	NavigationButton current()
	{
		return button;
	}

	private NavigationButton build(int priority)
	{
		return NavigationButton.builder()
			.tooltip(tooltip)
			.icon(icon)
			.priority(priority)
			.panel(panel)
			.build();
	}

	/** Loads a bundled resource icon via getResourceAsStream and scales to 16x16, or draws a fallback tile. */
	static BufferedImage loadIcon(Class<?> owner, String resource)
	{
		try (InputStream in = owner.getResourceAsStream(resource))
		{
			if (in != null)
			{
				BufferedImage loaded = ImageIO.read(in);
				if (loaded != null)
				{
					return ImageUtil.resizeImage(loaded, 16, 16);
				}
			}
		}
		catch (IOException ignored)
		{
			// Fall back to a drawn 16x16 placeholder when no resource icon is bundled yet.
		}
		return fallbackIcon();
	}

	private static BufferedImage fallbackIcon()
	{
		BufferedImage image = new BufferedImage(16, 16, BufferedImage.TYPE_INT_ARGB);
		Graphics2D g = image.createGraphics();
		g.setColor(new Color(0x455A64));
		g.fillRoundRect(0, 0, 16, 16, 4, 4);
		g.setColor(Color.WHITE);
		g.drawRect(3, 3, 9, 9);
		g.dispose();
		return image;
	}
}
