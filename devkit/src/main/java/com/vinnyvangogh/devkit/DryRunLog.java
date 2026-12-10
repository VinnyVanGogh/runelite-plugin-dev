package com.vinnyvangogh.devkit;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.function.Consumer;

/**
 * Dry-run gate for plugin outbound effects (webhooks, Discord posts, notifications).
 * Starts ON by default so scenario runs never send real webhook or Discord traffic unless
 * explicitly disabled. Blocked outputs are captured in an in-memory dry-run log.
 */
public final class DryRunLog
{
	public static final class Entry
	{
		public final String plugin;
		public final String channel;
		public final String payload;

		public Entry(String plugin, String channel, String payload)
		{
			this.plugin = plugin;
			this.channel = channel;
			this.payload = payload;
		}

		public String format()
		{
			String prefix = (plugin == null || plugin.isEmpty()) ? "" : "[" + plugin + "] ";
			return "dry-run: " + prefix + channel + " blocked: " + payload;
		}

		@Override
		public String toString()
		{
			return format();
		}
	}

	private static final DryRunLog SHARED = new DryRunLog();

	private volatile boolean enabled = true;
	private volatile Consumer<Entry> listener = entry ->
	{
	};
	private final List<Entry> entries = new ArrayList<>();

	public static DryRunLog shared()
	{
		return SHARED;
	}

	public boolean isEnabled()
	{
		return enabled;
	}

	public void setEnabled(boolean on)
	{
		enabled = on;
	}

	public void setListener(Consumer<Entry> sink)
	{
		listener = sink == null ? entry ->
		{
		} : sink;
	}

	/**
	 * Wraps an outbound sender (such as a Discord webhook). While dry-run is ON, {@code realSender}
	 * is never invoked and the payload is appended to the dry-run log instead.
	 */
	public <T> Consumer<T> wrap(String plugin, String channel, Consumer<T> realSender)
	{
		return value ->
		{
			if (enabled)
			{
				record(plugin, channel, String.valueOf(value));
			}
			else
			{
				realSender.accept(value);
			}
		};
	}

	/** Records an output that was suppressed (locally or reported over PluginMessage). */
	public void record(String plugin, String channel, String payload)
	{
		Entry entry = new Entry(plugin, channel, payload);
		synchronized (entries)
		{
			entries.add(entry);
		}
		listener.accept(entry);
	}

	public List<Entry> entries()
	{
		synchronized (entries)
		{
			return Collections.unmodifiableList(new ArrayList<>(entries));
		}
	}

	public List<String> formattedLines()
	{
		List<Entry> snapshot = entries();
		List<String> lines = new ArrayList<>(snapshot.size());
		for (Entry entry : snapshot)
		{
			lines.add(entry.format());
		}
		return lines;
	}

	public void clear()
	{
		synchronized (entries)
		{
			entries.clear();
		}
	}

	public void resetToDefault()
	{
		enabled = true;
		clear();
	}
}
