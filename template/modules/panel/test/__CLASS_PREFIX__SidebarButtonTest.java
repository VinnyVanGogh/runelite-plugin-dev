package __PACKAGE__;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertSame;
import static org.junit.Assert.assertTrue;

import java.awt.image.BufferedImage;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import net.runelite.client.events.ConfigChanged;
import net.runelite.client.ui.NavigationButton;
import org.junit.Test;

public class __CLASS_PREFIX__SidebarButtonTest
{
	private static final BufferedImage ICON = new BufferedImage(16, 16, BufferedImage.TYPE_INT_ARGB);

	@Test
	public void defaultEqualsCurrentPriority()
	{
		__CLASS_PREFIX__Config defaults = new __CLASS_PREFIX__Config()
		{
		};
		assertEquals(__CLASS_PREFIX__SidebarButton.DEFAULT_PRIORITY, defaults.sidebarPosition());
	}

	@Test
	public void keyExistsInConfigGroup() throws IOException
	{
		Path configFile = Paths.get("src", "main", "java", "__PKGPATH__", "__CLASS_PREFIX__Config.java");
		String src = new String(Files.readAllBytes(configFile), StandardCharsets.UTF_8);
		assertTrue("expected @ConfigGroup on config interface", src.contains("@ConfigGroup"));
		assertTrue("expected keyName = \"sidebarPosition\" in config interface",
			src.contains("keyName = \"" + __CLASS_PREFIX__SidebarButton.CONFIG_KEY + "\""));
	}

	@Test
	public void configChangeRebuildsButtonWithNewPriority()
	{
		List<NavigationButton> added = new ArrayList<>();
		List<NavigationButton> removed = new ArrayList<>();
		__CLASS_PREFIX__Panel panel = new __CLASS_PREFIX__Panel();
		__CLASS_PREFIX__SidebarButton holder = new __CLASS_PREFIX__SidebarButton(
			"__DISPLAY_NAME__", ICON, panel, added::add, removed::add, Runnable::run);

		holder.add(__CLASS_PREFIX__SidebarButton.DEFAULT_PRIORITY);
		assertEquals(1, added.size());
		assertEquals(0, removed.size());
		NavigationButton first = added.get(0);
		assertEquals(__CLASS_PREFIX__SidebarButton.DEFAULT_PRIORITY, first.getPriority());
		assertSame(panel, first.getPanel());
		assertSame(first, holder.current());

		ConfigChanged change = configChanged(__CLASS_PREFIX__Config.GROUP, __CLASS_PREFIX__SidebarButton.CONFIG_KEY);
		assertTrue(holder.onConfigChanged(change, __CLASS_PREFIX__Config.GROUP, 3));

		assertEquals(1, removed.size());
		assertSame(first, removed.get(0));
		assertEquals(2, added.size());
		NavigationButton rebuilt = added.get(1);
		assertEquals(3, rebuilt.getPriority());
		assertEquals("__DISPLAY_NAME__", rebuilt.getTooltip());
		assertSame(panel, rebuilt.getPanel());
		assertSame(rebuilt, holder.current());
	}

	@Test
	public void unrelatedConfigChangeIsIgnored()
	{
		List<NavigationButton> added = new ArrayList<>();
		List<NavigationButton> removed = new ArrayList<>();
		__CLASS_PREFIX__SidebarButton holder = new __CLASS_PREFIX__SidebarButton(
			"__DISPLAY_NAME__", ICON, new __CLASS_PREFIX__Panel(), added::add, removed::add, Runnable::run);

		holder.add(7);
		assertFalse(holder.onConfigChanged(configChanged("other-group", "sidebarPosition"),
			__CLASS_PREFIX__Config.GROUP, 2));
		assertFalse(holder.onConfigChanged(configChanged(__CLASS_PREFIX__Config.GROUP, "enabled"),
			__CLASS_PREFIX__Config.GROUP, 2));
		assertEquals(1, added.size());
		assertEquals(0, removed.size());
	}

	@Test
	public void samePriorityConfigChangeDoesNotRebuild()
	{
		List<NavigationButton> added = new ArrayList<>();
		List<NavigationButton> removed = new ArrayList<>();
		__CLASS_PREFIX__SidebarButton holder = new __CLASS_PREFIX__SidebarButton(
			"__DISPLAY_NAME__", ICON, new __CLASS_PREFIX__Panel(), added::add, removed::add, Runnable::run);

		holder.add(7);
		assertTrue(holder.onConfigChanged(
			configChanged(__CLASS_PREFIX__Config.GROUP, __CLASS_PREFIX__SidebarButton.CONFIG_KEY),
			__CLASS_PREFIX__Config.GROUP, 7));
		assertEquals(1, added.size());
		assertEquals(0, removed.size());
	}

	@Test
	public void removeClearsButtonAndIgnoresLaterConfigChanges()
	{
		List<NavigationButton> added = new ArrayList<>();
		List<NavigationButton> removed = new ArrayList<>();
		__CLASS_PREFIX__SidebarButton holder = new __CLASS_PREFIX__SidebarButton(
			"__DISPLAY_NAME__", ICON, new __CLASS_PREFIX__Panel(), added::add, removed::add, Runnable::run);

		holder.add(7);
		NavigationButton first = added.get(0);
		holder.remove();
		assertNull(holder.current());
		assertEquals(1, removed.size());
		assertSame(first, removed.get(0));

		assertTrue(holder.onConfigChanged(
			configChanged(__CLASS_PREFIX__Config.GROUP, __CLASS_PREFIX__SidebarButton.CONFIG_KEY),
			__CLASS_PREFIX__Config.GROUP, 2));
		assertNull(holder.current());
		assertEquals(1, added.size());
	}

	@Test
	public void loadIconFallsBackWhenResourceIsMissing()
	{
		BufferedImage img = __CLASS_PREFIX__SidebarButton.loadIcon(__CLASS_PREFIX__SidebarButtonTest.class,
			"does-not-exist.png");
		assertNotNull(img);
		assertEquals(16, img.getWidth());
		assertEquals(16, img.getHeight());
	}

	private static ConfigChanged configChanged(String group, String key)
	{
		ConfigChanged event = new ConfigChanged();
		event.setGroup(group);
		event.setKey(key);
		return event;
	}
}
