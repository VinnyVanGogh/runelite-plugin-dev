package __PACKAGE__;

import javax.inject.Inject;
import __PACKAGE__.kit.Card;
import __PACKAGE__.kit.CardOverlay;
import __PACKAGE__.kit.CardRows;
import __PACKAGE__.kit.KitStyle;

/**
 * The overlay for __DISPLAY_NAME__, drawn with the shared overlay kit
 * (docs/overlay-standard.md in runelite-plugin-dev): a dark slate card, a 3px
 * accent stripe, an uppercase title, aligned rows.
 *
 * <p>This runs <b>every frame</b>. It reads the snapshot the plugin published
 * on the last game tick and describes it as rows. It computes nothing: no scene
 * scans, no lookups, no image loading. Anything expensive belongs in the
 * plugin's tick handler.
 *
 * <p>The classes under {@code kit/} are vendored. Do not edit them here; change
 * them in runelite-plugin-dev {@code template/kit/} and re-sync with
 * {@code scripts/kit-sync.sh}.
 */
class __CLASS_PREFIX__Overlay extends CardOverlay
{
	private final __CLASS_PREFIX__Config config;

	@Inject
	__CLASS_PREFIX__Overlay(__CLASS_PREFIX__Config config)
	{
		this.config = config;
	}

	@Override
	protected Card card()
	{
		if (!config.enabled())
		{
			// Returning null draws nothing at all, rather than an empty box.
			return null;
		}

		// One frame, one header, aligned rows. Never a wrapped sentence: a
		// number is a row, progress is a bar. Replace this placeholder with the
		// plugin's snapshot (see the kit's CardRows for the vocabulary).
		return new Card("__DISPLAY_NAME__", "Ready", KitStyle.ACCENT)
			.add(CardRows.line("Status", "Waiting"));
	}
}
