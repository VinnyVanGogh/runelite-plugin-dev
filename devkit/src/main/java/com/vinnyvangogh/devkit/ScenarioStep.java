package com.vinnyvangogh.devkit;

import com.google.gson.JsonObject;

/** One event step inside a scenario, with optional delay, note, and inline expectation. */
public final class ScenarioStep
{
	static final String KEY_KIND = "kind";
	static final String KEY_WAIT = "wait";
	static final String KEY_NOTE = "note";
	static final String KEY_EXPECT = "expect";

	public final int number;
	public final String kind;
	public final long waitMs;
	public final String note;
	public final ScenarioExpect expect;
	final JsonObject fields;

	public ScenarioStep(int number, String kind, long waitMs, String note, JsonObject fields, ScenarioExpect expect)
	{
		this.number = number;
		this.kind = kind;
		this.waitMs = waitMs;
		this.note = note;
		this.fields = fields;
		this.expect = expect;
	}

	public String label()
	{
		return "step " + number + " (" + kind + ")";
	}

	public String summary()
	{
		if (note == null || note.isEmpty())
		{
			return label();
		}
		return label() + " - " + note;
	}

	@Override
	public String toString()
	{
		return summary();
	}
}
