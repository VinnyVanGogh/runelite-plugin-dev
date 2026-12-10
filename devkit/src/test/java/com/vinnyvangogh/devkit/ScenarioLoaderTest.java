package com.vinnyvangogh.devkit;

import com.google.gson.Gson;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import org.junit.Rule;
import org.junit.Test;
import org.junit.rules.TemporaryFolder;
import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;
import static org.junit.Assert.fail;

/** Tests ScenarioLoader feeding JSON from 2+ plugins, plugin tagging, and error handling. */
public class ScenarioLoaderTest
{
	@Rule
	public final TemporaryFolder temp = new TemporaryFolder();

	private final EventRegistry registry = EventRegistry.core();
	private final ScenarioLoader loader = new ScenarioLoader(new Gson(), registry);

	@Test
	public void loadsScenariosFromTwoPlusPluginsTaggedByPlugin() throws Exception
	{
		Path root = temp.newFolder("staged-scenarios").toPath();
		Path bvDir = Files.createDirectories(root.resolve("bank-views"));
		Path gimDir = Files.createDirectories(root.resolve("group-ironman"));
		Path cvDir = Files.createDirectories(root.resolve("combat-vitals"));

		write(root.resolve("plugins.tsv"),
			"bank-views\tBank Views\t/fake/bank-views\n"
				+ "group-ironman\tGIM Utilities\t/fake/group-ironman\n"
				+ "combat-vitals\tCombat Vitals\t/fake/combat-vitals\n");

		write(bvDir.resolve("01-bank.json"),
			"{\"name\":\"Bank visit\",\"description\":\"GIM1 opens bank\",\"steps\":["
				+ "{\"kind\":\"widgetLoaded\",\"group\":\"BANK_GROUP\",\"note\":\"open bank\"}]}");
		write(bvDir.resolve("02-deposit.json"),
			"{\"name\":\"Deposit loot\",\"steps\":["
				+ "{\"kind\":\"container\",\"id\":\"BANK\",\"items\":{\"SHARK\":5,\"COINS\":1000}}]}");
		write(gimDir.resolve("01-storage.json"),
			"{\"name\":\"Group storage\",\"steps\":["
				+ "{\"kind\":\"widgetLoaded\",\"group\":\"SHARED_BANK\",\"note\":\"Member 1 opens storage\"},"
				+ "{\"kind\":\"container\",\"id\":\"INV_GROUP_TEMP\",\"items\":{\"SUPER_RESTORE_4\":4}}]}");
		write(cvDir.resolve("01-level.json"),
			"{\"name\":\"Level up\",\"steps\":["
				+ "{\"kind\":\"stat\",\"skill\":\"PRAYER\",\"level\":70,\"note\":\"GIM1 reaches 70\"}]}");

		ScenarioLoader.LoadResult result = loader.loadDirectory(root);
		assertEquals(4, result.scenarios.size());
		assertEquals(3, result.pluginCountWithScenarios());
		assertEquals("Loaded 4 from 3 plugins", result.summary());
		assertTrue("no load problems expected: " + result.problems, result.problems.isEmpty());

		assertEquals("bank-views", result.scenarios.get(0).pluginSlug);
		assertEquals("Bank Views", result.scenarios.get(0).pluginName);
		assertEquals("Bank visit", result.scenarios.get(0).scenario.name);

		assertEquals("group-ironman", result.scenarios.get(2).pluginSlug);
		assertEquals("GIM Utilities", result.scenarios.get(2).pluginName);
		assertEquals("Group storage", result.scenarios.get(2).scenario.name);

		assertEquals("combat-vitals", result.scenarios.get(3).pluginSlug);
		assertEquals("Combat Vitals", result.scenarios.get(3).pluginName);
	}

	@Test
	public void brokenFileInOnePluginDoesNotBlockOtherPlugins() throws Exception
	{
		Path root = temp.newFolder("staged-mixed").toPath();
		Path p1 = Files.createDirectories(root.resolve("plugin-a"));
		Path p2 = Files.createDirectories(root.resolve("plugin-b"));

		write(p1.resolve("broken.json"), "{\"name\":\"Bad\",\"steps\":[{\"kind\":\"unknownKind\"}]}");
		write(p2.resolve("good.json"),
			"{\"name\":\"Valid chat\",\"steps\":[{\"kind\":\"chat\",\"type\":\"GAMEMESSAGE\",\"message\":\"GIM1 ok\"}]}");

		ScenarioLoader.LoadResult result = loader.loadDirectory(root);
		assertEquals(1, result.scenarios.size());
		assertEquals("plugin-b", result.scenarios.get(0).pluginSlug);
		assertEquals("Loaded 1 from 1 plugin", result.summary());
		assertEquals(1, result.problems.size());
		assertTrue(result.problems.get(0), result.problems.get(0).contains("broken.json"));
	}

	@Test
	public void parsesPastedShapesAndRefusesInvalidPayloads()
	{
		ScenarioDefinition single = loader.parsePasted("{\"kind\":\"stat\",\"skill\":\"PRAYER\",\"level\":43}");
		assertEquals(1, single.steps.size());

		ScenarioDefinition list = loader.parsePasted(
			"[{\"kind\":\"stat\",\"skill\":\"ATTACK\",\"level\":60},"
				+ "{\"kind\":\"chat\",\"type\":\"GAMEMESSAGE\",\"message\":\"Member 1 leveled up\"}]");
		assertEquals(2, list.steps.size());

		ScenarioDefinition full = loader.parsePasted(
			"{\"name\":\"Inline check\",\"steps\":[{\"kind\":\"chat\",\"type\":\"GAMEMESSAGE\","
				+ "\"message\":\"hi\",\"expect\":{\"probe\":\"events\",\"contains\":\"ChatMessage\"}}]}");
		assertEquals("Inline check", full.name);
		assertEquals("events", full.steps.get(0).expect.probe);

		assertFails(() -> loader.parsePasted("{bad"), "invalid JSON");
		assertFails(() -> loader.parsePasted("{\"kind\":\"nope\"}"), "unknown kind");
		assertFails(() -> loader.parsePasted("{\"kind\":\"stat\",\"skill\":\"PRAYER\"}"), "missing required field 'level'");
	}

	private static void write(Path path, String content) throws Exception
	{
		Files.write(path, content.getBytes(StandardCharsets.UTF_8));
	}

	private static void assertFails(Runnable call, String expectedSnippet)
	{
		try
		{
			call.run();
		}
		catch (DevKitException ex)
		{
			assertTrue("expected '" + expectedSnippet + "' in: " + ex.getMessage(),
				ex.getMessage().contains(expectedSnippet));
			return;
		}
		fail("expected DevKitException containing: " + expectedSnippet);
	}
}
