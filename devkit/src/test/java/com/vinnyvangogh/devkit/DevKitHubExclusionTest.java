package com.vinnyvangogh.devkit;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import net.runelite.client.plugins.PluginDescriptor;
import org.junit.Test;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertTrue;

/** Verifies Dev Kit is strictly dev-only, excluded from Hub builds, ASCII-only, and reflection-free. */
public class DevKitHubExclusionTest
{
	private static final Pattern REFLECTION = Pattern.compile(
		"\\bClass\\.forName\\b|\\bgetDeclared(Method|Field|Constructor)s?\\b|\\bjava\\.lang\\.reflect\\b");

	@Test
	public void devKitDescriptorIsDeveloperOnlyAndHasNoHubManifest()
	{
		PluginDescriptor descriptor = DevKitPlugin.class.getAnnotation(PluginDescriptor.class);
		assertNotNull("DevKitPlugin must have @PluginDescriptor", descriptor);
		assertTrue("DevKitPlugin must set developerPlugin = true so Hub clients never load it",
			descriptor.developerPlugin());
		assertFalse("devkit/ must never ship a Hub runelite-plugin.properties manifest",
			Files.exists(Paths.get("runelite-plugin.properties")));
	}

	@Test
	public void templateMainSourcesAndSharePublisherExcludeDevKit() throws IOException
	{
		Path templateMain = Paths.get("..", "template", "core", "src", "main");
		if (Files.isDirectory(templateMain))
		{
			try (Stream<Path> walk = Files.walk(templateMain))
			{
				List<Path> files = walk.filter(Files::isRegularFile).collect(Collectors.toList());
				for (Path file : files)
				{
					String text = new String(Files.readAllBytes(file), StandardCharsets.UTF_8);
					assertFalse("Hub template main source must never reference devkit: " + file,
						text.toLowerCase().contains("devkit"));
				}
			}
		}

		Path shareScript = Paths.get("..", "scripts", "publish-runelite-share.sh");
		if (Files.isRegularFile(shareScript))
		{
			String text = new String(Files.readAllBytes(shareScript), StandardCharsets.UTF_8);
			assertFalse("publish-runelite-share.sh must not publish devkit", text.contains("devkit"));
		}
	}

	@Test
	public void devKitSourcesAreAsciiOnlyAndUseNoReflection() throws IOException
	{
		List<String> problems = new ArrayList<>();
		for (Path root : new Path[] {Paths.get("src", "main", "java"), Paths.get("src", "test", "java")})
		{
			if (!Files.isDirectory(root))
			{
				continue;
			}
			try (Stream<Path> walk = Files.walk(root))
			{
				for (Path file : walk.filter(p -> p.toString().endsWith(".java")).collect(Collectors.toList()))
				{
					checkFile(file, problems);
				}
			}
		}
		assertTrue("constraint violations:\n" + String.join("\n", problems), problems.isEmpty());
	}

	private static void checkFile(Path file, List<String> problems) throws IOException
	{
		List<String> lines = Files.readAllLines(file, StandardCharsets.UTF_8);
		for (int i = 0; i < lines.size(); i++)
		{
			String line = lines.get(i);
			checkAscii(file, i + 1, line, problems);
			if (!file.getFileName().toString().equals("DevKitHubExclusionTest.java")
				&& !line.trim().startsWith("//")
				&& !line.trim().startsWith("*")
				&& REFLECTION.matcher(line).find())
			{
				problems.add(file + ":" + (i + 1) + " uses forbidden reflection");
			}
		}
	}

	private static void checkAscii(Path file, int lineNo, String line, List<String> problems)
	{
		for (int c = 0; c < line.length(); c++)
		{
			char ch = line.charAt(c);
			if (ch > 127)
			{
				problems.add(file + ":" + lineNo + " contains non-ASCII char U+" + Integer.toHexString(ch));
				return;
			}
		}
	}
}
