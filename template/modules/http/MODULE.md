# Module: http

One outbound-request client, done the way `AGENTS.md` requires.

## What you get

- `<Prefix>Client` — injected `OkHttpClient` + `Gson`, `enqueue()` onto
  okhttp's pool, result handed back via `ClientThread.invoke`.
- `<Prefix>Response` — a plain Gson target.
- A config section with the **opt-in toggle** and the **verbatim warning
  string**. Both are mandatory and both are checked at review.

## The part that is not mechanical

The code above is the easy half. The half that decides whether the plugin is
accepted is the *gate*: what triggers the request.

Combat Vitals makes exactly one kind of outbound request — a hiscores lookup
for the single opponent the user has engaged — gated on
`event.getSource() == client.getLocalPlayer()`, cached through
`HiscoreManager`, and switchable off. **That single-target gate is the entire
compliance argument.** A design that wants a second concurrent lookup, or one
per player in view, or one on a timer, is not an optimisation problem; it is a
different plugin with a different (probably failing) argument.

Before writing the first request, write the gate down in `CLAUDE.md`: what is
sent, to whom, what triggers it, which toggle disables it. If you cannot state
it in four lines, a reviewer will not be able to find it either.

## Before reaching for this module at all

RuneLite already provides managers for the common lookups — `HiscoreManager`,
`ItemManager`, `NPCManager`, `ChatClient`. They are cached, rate-limited and
already accepted. Using one is strictly better than rolling a request here.
