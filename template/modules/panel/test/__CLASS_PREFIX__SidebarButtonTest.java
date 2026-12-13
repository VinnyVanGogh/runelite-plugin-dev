package __PACKAGE__;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertSame;

import java.awt.image.BufferedImage;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import net.runelite.client.ui.NavigationButton;
import org.junit.Test;

public class __CLASS_PREFIX__SidebarButtonTest
{
	private static final BufferedImage ICON = new BufferedImage(16, 16, BufferedImage.TYPE_INT_ARGB);

	@Test
	public void noSidebarPositionSetting() throws IOException
	{
		// RuneLite's own drag order is the only control; a per-plugin setting fights it.
		Path configFile = Paths.get("src", "main", "java", "__PKGPATH__", "__CLASS_PREFIX__Config.java");
		String src = new String(Files.readAllBytes(configFile), StandardCharsets.UTF_8);
		assertFalse("sidebarPosition must not be a config item", src.contains("sidebarPosition"));
	}

	@Test
	public void addRegistersOneButtonWithFixedPriority()
	{
		List<NavigationButton> added = new ArrayList<>();
		List<NavigationButton> removed = new ArrayList<>();
		__CLASS_PREFIX__Panel panel = new __CLASS_PREFIX__Panel();
		__CLASS_PREFIX__SidebarButton holder = new __CLASS_PREFIX__SidebarButton(
			"__DISPLAY_NAME__", ICON, panel, added::add, removed::add, Runnable::run);

		holder.add();
		assertEquals(1, added.size());
		assertEquals(0, removed.size());
		NavigationButton first = added.get(0);
		assertEquals(__CLASS_PREFIX__SidebarButton.DEFAULT_PRIORITY, first.getPriority());
		assertEquals("__DISPLAY_NAME__", first.getTooltip());
		assertSame(panel, first.getPanel());
		assertSame(first, holder.current());
	}

	@Test
	public void removeClearsButton()
	{
		List<NavigationButton> added = new ArrayList<>();
		List<NavigationButton> removed = new ArrayList<>();
		__CLASS_PREFIX__SidebarButton holder = new __CLASS_PREFIX__SidebarButton(
			"__DISPLAY_NAME__", ICON, new __CLASS_PREFIX__Panel(), added::add, removed::add, Runnable::run);

		holder.add();
		NavigationButton first = added.get(0);
		holder.remove();
		assertNull(holder.current());
		assertEquals(1, removed.size());
		assertSame(first, removed.get(0));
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
}
