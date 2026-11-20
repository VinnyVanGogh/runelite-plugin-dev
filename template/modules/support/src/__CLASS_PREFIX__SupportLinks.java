package __PACKAGE__;

import java.util.function.Consumer;
import net.runelite.client.util.LinkBrowser;

/**
 * Where the Guide / Suggest / Donate buttons point, and how they open.
 *
 * <p>Every link goes out through {@link LinkBrowser#browse(String)} on an
 * explicit click: the URL is handed to the user's own browser, so the plugin
 * makes no network call of its own. Never {@code java.awt.Desktop} (a Hub
 * review blocker) and never {@code LinkBrowser.open}.
 *
 * <p>Fill the three constants in once. An empty {@link #DONATE_URL} hides the
 * Donate button, so a plugin with no donation page ships no dead button.
 *
 * <p>Donating is optional appreciation and nothing else. The Hub rejects any
 * plugin that puts a feature, sync quota, preset or cosmetic behind a payment,
 * so the copy below must never say or imply that a donation unlocks anything.
 */
public final class __CLASS_PREFIX__SupportLinks
{
	/** README / SETUP page of the plugin's public repo. */
	public static final String GUIDE_URL = "";

	/** The repo's issue tracker, e.g. {@code https://github.com/<owner>/<repo>/issues}. */
	public static final String SUGGEST_URL = "";

	/** Buy Me a Coffee, Ko-fi or GitHub Sponsors. Empty hides the Donate button. */
	public static final String DONATE_URL = "";

	private final String guide;
	private final String suggest;
	private final String donate;
	private final Consumer<String> opener;

	/** The shipped links, opened through RuneLite's {@link LinkBrowser}. */
	public __CLASS_PREFIX__SupportLinks()
	{
		this(GUIDE_URL, SUGGEST_URL, DONATE_URL, LinkBrowser::browse);
	}

	/** Explicit links and opener, so a test can see what a click would open. */
	public __CLASS_PREFIX__SupportLinks(String guide, String suggest, String donate, Consumer<String> opener)
	{
		this.guide = clean(guide);
		this.suggest = clean(suggest);
		this.donate = clean(donate);
		this.opener = opener;
	}

	public boolean hasGuide()
	{
		return !guide.isEmpty();
	}

	public boolean hasSuggest()
	{
		return !suggest.isEmpty();
	}

	public boolean hasDonate()
	{
		return !donate.isEmpty();
	}

	public void openGuide()
	{
		open(guide);
	}

	public void openSuggest()
	{
		open(suggest);
	}

	public void openDonate()
	{
		open(donate);
	}

	/**
	 * Only https links are ever opened. A blank or non-https value is dropped
	 * to empty, which hides its button, rather than handed to the browser.
	 */
	private static String clean(String url)
	{
		String trimmed = url == null ? "" : url.trim();
		return trimmed.startsWith("https://") ? trimmed : "";
	}

	private void open(String url)
	{
		if (!url.isEmpty())
		{
			opener.accept(url);
		}
	}
}
