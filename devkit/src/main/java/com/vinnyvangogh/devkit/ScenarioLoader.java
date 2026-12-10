package com.vinnyvangogh.devkit;

import com.google.gson.Gson;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/**
 * Parses scenario JSON files and loads every plugin's staged scenarios directory produced by
 * {@code scripts/dev-loader.sh}, tagging each scenario with its owning plugin.
 */
public final class ScenarioLoader
{
	public static final String ENV_SCENARIOS_DIR = "DEVKIT_SCENARIOS_DIR";
	public static final String PROP_SCENARIOS_DIR = "devkit.scenarios.dir";
	public static final String PLUGINS_MANIFEST = "plugins.tsv";

	public static final class PluginMeta
	{
		public final String slug;
		public final String displayName;
		public final String sourceDir;

		public PluginMeta(String slug, String displayName, String sourceDir)
		{
			this.slug = slug;
			this.displayName = displayName;
			this.sourceDir = sourceDir;
		}
	}

	public static final class LoadResult
	{
		public final List<TaggedScenario> scenarios;
		public final List<PluginMeta> plugins;
		public final List<String> problems;

		public LoadResult(List<TaggedScenario> scenarios, List<PluginMeta> plugins, List<String> problems)
		{
			this.scenarios = Collections.unmodifiableList(scenarios);
			this.plugins = Collections.unmodifiableList(plugins);
			this.problems = Collections.unmodifiableList(problems);
		}

		public int pluginCountWithScenarios()
		{
			Set<String> slugs = new LinkedHashSet<>();
			for (TaggedScenario ts : scenarios)
			{
				slugs.add(ts.pluginSlug);
			}
			return slugs.size();
		}

		public String summary()
		{
			int p = pluginCountWithScenarios();
			return "Loaded " + scenarios.size() + " from " + p + (p == 1 ? " plugin" : " plugins");
		}
	}

	private final Gson gson;
	private final EventRegistry registry;

	public ScenarioLoader(Gson gson, EventRegistry registry)
	{
		this.gson = gson == null ? new Gson() : gson;
		this.registry = registry;
	}

	public static Path defaultScenariosDir()
	{
		String prop = System.getProperty(PROP_SCENARIOS_DIR);
		if (prop != null && !prop.trim().isEmpty())
		{
			return Paths.get(prop.trim());
		}
		String env = System.getenv(ENV_SCENARIOS_DIR);
		if (env != null && !env.trim().isEmpty())
		{
			return Paths.get(env.trim());
		}
		return Paths.get(System.getProperty("user.home"), ".runelite", "dev-loader", "scenarios");
	}

	public LoadResult loadDirectory(Path rootDir)
	{
		if (rootDir == null || !Files.isDirectory(rootDir))
		{
			return new LoadResult(Collections.emptyList(), Collections.emptyList(), Collections.emptyList());
		}
		List<String> problems = new ArrayList<>();
		List<PluginMeta> plugins = readManifestOrSubdirs(rootDir, problems);
		List<TaggedScenario> loaded = new ArrayList<>();
		for (PluginMeta meta : plugins)
		{
			loadPluginFolder(rootDir, meta, loaded, problems);
		}
		return new LoadResult(loaded, plugins, problems);
	}

	public ScenarioDefinition parseScenario(String json, String source)
	{
		JsonElement root = parseJsonTree(json, source);
		if (!root.isJsonObject())
		{
			throw new DevKitException(source + ": expected a JSON object");
		}
		try
		{
			return decodeScenario(root.getAsJsonObject(), source);
		}
		catch (DevKitException ex)
		{
			throw new DevKitException(source + ": " + ex.getMessage(), ex);
		}
	}

	public ScenarioDefinition parsePasted(String rawText)
	{
		JsonElement root = parseJsonTree(rawText, "pasted JSON");
		JsonObject wrapped = normalizePasted(root);
		return decodeScenario(wrapped, "pasted");
	}

	private List<PluginMeta> readManifestOrSubdirs(Path rootDir, List<String> problems)
	{
		Path manifest = rootDir.resolve(PLUGINS_MANIFEST);
		if (Files.isRegularFile(manifest))
		{
			return readManifest(manifest, problems);
		}
		return discoverSubdirs(rootDir, problems);
	}

	private List<PluginMeta> readManifest(Path manifest, List<String> problems)
	{
		List<PluginMeta> metas = new ArrayList<>();
		try
		{
			for (String line : Files.readAllLines(manifest, StandardCharsets.UTF_8))
			{
				PluginMeta meta = parseManifestLine(line);
				if (meta != null)
				{
					metas.add(meta);
				}
			}
		}
		catch (IOException ex)
		{
			problems.add("could not read " + manifest.getFileName() + ": " + ex.getMessage());
		}
		return metas;
	}

	private static PluginMeta parseManifestLine(String line)
	{
		if (line == null || line.trim().isEmpty())
		{
			return null;
		}
		String[] cols = line.split("\t", -1);
		String slug = cols[0].trim();
		if (slug.isEmpty())
		{
			return null;
		}
		String display = cols.length > 1 && !cols[1].trim().isEmpty() ? cols[1].trim() : slug;
		String sourceDir = cols.length > 2 ? cols[2].trim() : "";
		return new PluginMeta(slug, display, sourceDir);
	}

	private List<PluginMeta> discoverSubdirs(Path rootDir, List<String> problems)
	{
		List<PluginMeta> metas = new ArrayList<>();
		try (Stream<Path> entries = Files.list(rootDir))
		{
			List<Path> dirs = entries.filter(Files::isDirectory)
				.sorted(Comparator.comparing(p -> p.getFileName().toString()))
				.collect(Collectors.toList());
			for (Path dir : dirs)
			{
				String slug = dir.getFileName().toString();
				metas.add(new PluginMeta(slug, slug, dir.toString()));
			}
		}
		catch (IOException ex)
		{
			problems.add("could not list " + rootDir + ": " + ex.getMessage());
		}
		return metas;
	}

	private void loadPluginFolder(
		Path rootDir,
		PluginMeta meta,
		List<TaggedScenario> out,
		List<String> problems)
	{
		Path staged = rootDir.resolve(meta.slug);
		Path folder = Files.isDirectory(staged) ? staged : fallbackSourceDir(meta);
		if (folder == null || !Files.isDirectory(folder))
		{
			return;
		}
		for (Path file : listJsonFiles(folder, problems))
		{
			readTaggedFile(meta, file, out, problems);
		}
	}

	private static Path fallbackSourceDir(PluginMeta meta)
	{
		return meta.sourceDir.isEmpty() ? null : Paths.get(meta.sourceDir);
	}

	private List<Path> listJsonFiles(Path folder, List<String> problems)
	{
		try (Stream<Path> entries = Files.list(folder))
		{
			return entries
				.filter(Files::isRegularFile)
				.filter(p -> p.getFileName().toString().endsWith(".json"))
				.sorted(Comparator.comparing(p -> p.getFileName().toString()))
				.collect(Collectors.toList());
		}
		catch (IOException ex)
		{
			problems.add("could not list " + folder + ": " + ex.getMessage());
			return Collections.emptyList();
		}
	}

	private void readTaggedFile(
		PluginMeta meta,
		Path file,
		List<TaggedScenario> out,
		List<String> problems)
	{
		String fileName = file.getFileName().toString();
		try
		{
			String content = new String(Files.readAllBytes(file), StandardCharsets.UTF_8);
			ScenarioDefinition def = parseScenario(content, meta.slug + "/" + fileName);
			out.add(new TaggedScenario(meta.slug, meta.displayName, fileName, def));
		}
		catch (IOException | DevKitException ex)
		{
			problems.add(meta.displayName + " (" + fileName + "): " + ex.getMessage());
		}
	}

	private JsonElement parseJsonTree(String text, String source)
	{
		if (text == null || text.trim().isEmpty())
		{
			throw new DevKitException(source + ": empty");
		}
		try
		{
			JsonElement parsed = gson.fromJson(text, JsonElement.class);
			if (parsed == null || parsed.isJsonNull())
			{
				throw new DevKitException(source + ": empty");
			}
			return parsed;
		}
		catch (JsonParseException ex)
		{
			throw new DevKitException(source + ": invalid JSON: " + ex.getMessage(), ex);
		}
	}

	private JsonObject normalizePasted(JsonElement root)
	{
		if (root.isJsonArray())
		{
			return wrapSteps("Pasted steps", root.getAsJsonArray());
		}
		if (root.isJsonObject())
		{
			JsonObject obj = root.getAsJsonObject();
			if (obj.has("steps"))
			{
				JsonObject copy = obj.deepCopy();
				if (!copy.has("name"))
				{
					copy.addProperty("name", "Pasted scenario");
				}
				return copy;
			}
			if (obj.has(ScenarioStep.KEY_KIND))
			{
				JsonArray single = new JsonArray();
				single.add(obj.deepCopy());
				return wrapSteps("Pasted " + obj.get(ScenarioStep.KEY_KIND).getAsString(), single);
			}
		}
		throw new DevKitException("pasted JSON: expected a step, list of steps, or scenario; known kinds: "
			+ registry.kindNames());
	}

	private static JsonObject wrapSteps(String name, JsonArray steps)
	{
		JsonObject scenario = new JsonObject();
		scenario.addProperty("name", name);
		scenario.add("steps", steps);
		return scenario;
	}

	private ScenarioDefinition decodeScenario(JsonObject root, String source)
	{
		String name = optionalString(root, "name");
		if (name == null || name.trim().isEmpty())
		{
			throw new DevKitException("scenario is missing a 'name'");
		}
		List<ScenarioStep> steps = decodeSteps(optionalArray(root, "steps"));
		if (steps.isEmpty())
		{
			throw new DevKitException("scenario '" + name + "' has no steps");
		}
		List<ScenarioExpect> expectations = decodeExpectations(optionalArray(root, "expect"));
		return new ScenarioDefinition(source, name.trim(), optionalString(root, "description"), steps, expectations);
	}

	private List<ScenarioStep> decodeSteps(JsonArray array)
	{
		List<ScenarioStep> steps = new ArrayList<>();
		for (JsonElement item : array)
		{
			steps.add(decodeStep(item, steps.size() + 1));
		}
		return steps;
	}

	private ScenarioStep decodeStep(JsonElement element, int number)
	{
		if (!element.isJsonObject())
		{
			throw new DevKitException("step " + number + " must be a JSON object");
		}
		JsonObject obj = element.getAsJsonObject();
		String kind = optionalString(obj, ScenarioStep.KEY_KIND);
		if (kind == null || kind.isEmpty())
		{
			throw new DevKitException("step " + number + " is missing 'kind'");
		}
		long waitMs = decodeWait(obj, number);
		String note = optionalString(obj, ScenarioStep.KEY_NOTE);
		ScenarioExpect inlineExpect = obj.has(ScenarioStep.KEY_EXPECT)
			? decodeExpect(obj.get(ScenarioStep.KEY_EXPECT), number)
			: null;
		JsonObject fields = extractFields(obj);
		ScenarioStep step = new ScenarioStep(number, kind, waitMs, note, fields, inlineExpect);
		registry.buildEvent(step);
		return step;
	}

	private static JsonObject extractFields(JsonObject obj)
	{
		JsonObject fields = obj.deepCopy();
		fields.remove(ScenarioStep.KEY_KIND);
		fields.remove(ScenarioStep.KEY_WAIT);
		fields.remove(ScenarioStep.KEY_NOTE);
		fields.remove(ScenarioStep.KEY_EXPECT);
		return fields;
	}

	private static long decodeWait(JsonObject obj, int number)
	{
		if (!obj.has(ScenarioStep.KEY_WAIT))
		{
			return 0L;
		}
		try
		{
			long wait = obj.get(ScenarioStep.KEY_WAIT).getAsLong();
			if (wait < 0)
			{
				throw new DevKitException("step " + number + ": 'wait' must be >= 0");
			}
			return wait;
		}
		catch (RuntimeException ex)
		{
			if (ex instanceof DevKitException)
			{
				throw ex;
			}
			throw new DevKitException("step " + number + ": 'wait' must be milliseconds");
		}
	}

	private List<ScenarioExpect> decodeExpectations(JsonArray array)
	{
		List<ScenarioExpect> out = new ArrayList<>();
		for (JsonElement item : array)
		{
			out.add(decodeExpect(item, out.size() + 1));
		}
		return out;
	}

	private static ScenarioExpect decodeExpect(JsonElement element, int number)
	{
		if (!element.isJsonObject())
		{
			throw new DevKitException("expect " + number + " must be a JSON object");
		}
		JsonObject obj = element.getAsJsonObject();
		String probe = optionalString(obj, "probe");
		String contains = optionalString(obj, "contains");
		String absent = optionalString(obj, "absent");
		Integer count = optionalInt(obj, "count");
		if (probe == null || probe.isEmpty() || countNonNull(contains, absent, count) != 1)
		{
			throw new DevKitException("expect " + number + " needs 'probe' and one of contains, absent, or count");
		}
		return new ScenarioExpect(number, probe, contains, absent, count);
	}

	private static Integer optionalInt(JsonObject obj, String key)
	{
		return obj.has(key) ? obj.get(key).getAsInt() : null;
	}

	private static int countNonNull(Object... values)
	{
		int n = 0;
		for (Object v : values)
		{
			if (v != null)
			{
				n++;
			}
		}
		return n;
	}

	private static JsonArray optionalArray(JsonObject obj, String key)
	{
		if (obj.has(key) && obj.get(key).isJsonArray())
		{
			return obj.getAsJsonArray(key);
		}
		return new JsonArray();
	}

	private static String optionalString(JsonObject obj, String key)
	{
		if (obj.has(key) && obj.get(key).isJsonPrimitive())
		{
			return obj.get(key).getAsString();
		}
		return null;
	}
}
