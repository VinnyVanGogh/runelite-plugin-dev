package __PACKAGE__;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import com.google.gson.Gson;
import java.util.List;
import java.util.Map;
import org.junit.Test;

public class __CLASS_PREFIX__BugReportTest
{
	private static final Gson GSON = new Gson();

	private static __CLASS_PREFIX__BugReport.Inputs inputs()
	{
		__CLASS_PREFIX__BugReport.Inputs in = new __CLASS_PREFIX__BugReport.Inputs();
		in.runeLiteVersion = "1.13.6";
		in.os = "TestOS 1.0";
		in.tab = "Overview";
		in.whatHappened = "The panel froze";
		in.whatWereYouDoing = "Opening the bank";
		return in;
	}

	@Test
	public void reportNamesPluginVersionClientOsTabAndAnswers()
	{
		String report = __CLASS_PREFIX__BugReport.build(inputs(), GSON);
		assertTrue(report, report.contains("__DISPLAY_NAME__"));
		assertTrue(report, report.contains("Plugin version: " + __CLASS_PREFIX__BugReport.PLUGIN_VERSION));
		assertTrue(report, report.contains("RuneLite: 1.13.6"));
		assertTrue(report, report.contains("OS: TestOS 1.0"));
		assertTrue(report, report.contains("Tab: Overview"));
		assertTrue(report, report.contains("The panel froze"));
		assertTrue(report, report.contains("Opening the bank"));
	}

	@Test
	public void secretsNeverReachTheReport()
	{
		__CLASS_PREFIX__BugReport.Inputs in = inputs();
		in.settings = Map.of(
			"discordWebhook", "https://discord.com/api/webhooks/123/abc",
			"notes", "see https://discord.com/api/webhooks/9/zzz",
			"groupKey", "hunter2-group",
			"apiToken", "tok-12345",
			"myCustomThing", "customsecret",
			"showOverlay", "true");
		in.extraSecretKeys = List.of("myCustomThing");
		String report = __CLASS_PREFIX__BugReport.build(in, GSON);
		for (String leaked : new String[]{"123/abc", "9/zzz", "hunter2-group", "tok-12345", "customsecret"})
		{
			assertFalse("leaked " + leaked + " in:\n" + report, report.contains(leaked));
		}
		assertTrue(report, report.contains("\"showOverlay\": \"true\""));
		assertTrue(report, report.contains(__CLASS_PREFIX__BugReport.REDACTED));
	}

	@Test
	public void emptyAnswersStillMakeAReport()
	{
		__CLASS_PREFIX__BugReport.Inputs in = inputs();
		in.whatHappened = "";
		in.whatWereYouDoing = null;
		in.tab = "  ";
		String report = __CLASS_PREFIX__BugReport.build(in, GSON);
		assertTrue(report, report.contains("Tab: " + __CLASS_PREFIX__BugReport.NOT_PROVIDED));
		assertTrue(report, report.contains("**What happened?**\n" + __CLASS_PREFIX__BugReport.NOT_PROVIDED));
	}

	@Test
	public void panelWorksWithEmptyAnswers()
	{
		__CLASS_PREFIX__BugReportPanel panel = new __CLASS_PREFIX__BugReportPanel("Overview", answers ->
		{
			__CLASS_PREFIX__BugReport.Inputs in = inputs();
			in.tab = answers[0];
			in.whatHappened = answers[1];
			in.whatWereYouDoing = answers[2];
			return __CLASS_PREFIX__BugReport.build(in, GSON);
		});
		String report = panel.report();
		assertTrue(report, report.contains("Tab: Overview"));
		assertTrue(report, report.contains(__CLASS_PREFIX__BugReport.NOT_PROVIDED));
	}

	@Test
	public void longReportsFitDiscordAndKeepFencesBalanced()
	{
		__CLASS_PREFIX__BugReport.Inputs in = inputs();
		in.recentLog = java.util.Collections.nCopies(20, "WARN Thing: " + "x".repeat(200));
		String report = __CLASS_PREFIX__BugReport.build(in, GSON);
		assertTrue(report.length() <= 2000);
		assertEquals(0, (report.split("```", -1).length - 1) % 2);
	}

	@Test
	public void logLinesAreRedacted()
	{
		__CLASS_PREFIX__BugReport.Inputs in = inputs();
		in.recentLog = List.of(
			"WARN post https://discord.com/api/webhooks/123/abcSECRET failed",
			"WARN Authorization: Bearer abc123SECRET",
			"WARN GET https://example.com/x?user=bob&sig=SECRETSIG");
		String report = __CLASS_PREFIX__BugReport.build(in, GSON);
		assertFalse(report, report.contains("abcSECRET"));
		assertFalse(report, report.contains("abc123SECRET"));
		assertFalse(report, report.contains("SECRETSIG"));
	}

	@Test
	public void camelCaseKeySettingsAreRedacted()
	{
		assertTrue(__CLASS_PREFIX__BugReport.isSecret("groupKey", "x", List.of()));
		assertTrue(__CLASS_PREFIX__BugReport.isSecret("sessionId", "x", List.of()));
		assertFalse(__CLASS_PREFIX__BugReport.isSecret("showOverlay", "true", List.of()));
	}

	@Test
	public void inviteIsARealDiscordLink()
	{
		assertTrue(__CLASS_PREFIX__BugReport.DISCORD_INVITE.startsWith("https://discord.gg/"));
		assertFalse(__CLASS_PREFIX__BugReport.DISCORD_INVITE.contains("REPLACE_ME"));
	}
}
