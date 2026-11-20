# Module: support

A **Guide / Suggest / Donate** button strip for a sidebar panel, and a
`hideSupportLinks` toggle (default `false`).

Pattern: `Inventory Setups` v1.26.0 (`dillydill123/inventory-setups` @
`16f2c0a3`, Plugin Hub PR #16922, `InventorySetupsUpdateNewsPanel.java`):
three buttons, each calling `LinkBrowser.browse(url)`, and nothing else.
Research and citations: `docs/research/plugin-idea-scan-2026-11.md` section 3.2
(task-69784206, branch `staypoint/task-69784206`; StayPoint doc
`plugin-idea-scan-2026-11`).

## What you get

- `<Prefix>SupportLinks`: three URL constants to fill in, https only, opened
  through `LinkBrowser.browse` (the opener is injectable so a test can see
  what a click would open).
- `<Prefix>SupportPanel`: the strip. `refresh(hidden)` rebuilds it, so the
  config toggle applies live.
- `<Prefix>SupportPanelTest`: headless; the failure cases come first.
- `hideSupportLinks` in the config's Display section.

## Wiring

The core template has no sidebar, so this module does not add one. In your
`PluginPanel`: `add(new <Prefix>SupportPanel(new <Prefix>SupportLinks(),
config.hideSupportLinks()))`, keep the reference, and call
`refresh(config.hideSupportLinks())` when the config group changes.

## Rules this stays inside

- **Links only (`R07`).** `LinkBrowser.browse` on a click. Never
  `java.awt.Desktop` (preflight fails it). The plugin makes no HTTP call, so
  the third-party-server warning string and the manifest `warning=` do not
  apply. That is the difference between this and the `http` module.
- **Nothing is paywalled (`R25`).** The Hub rejects plugins that lock a
  feature, sync quota, preset or cosmetic behind a payment (plugin-hub
  #19415, #19621). Donate is optional appreciation: no badge, no perk, no
  copy that implies one.
- **Empty URL hides the button.** An unset `DONATE_URL` ships no Donate
  button, so a plugin without a donation page has nothing dead to click.
- **The config key freezes at first publish.** `hideSupportLinks` is
  permanent like every other `keyName`.

## Left out on purpose

- The Inventory Setups "What's new" card shown on a version bump. It needs a
  `seenVersion` setting and a patch-notes resource, and is only worth having
  when a plugin has release notes users should read. Add it as a second
  module on the second use, not speculatively.
- A config-supplied donation URL. A URL a user can edit is a URL a reviewer
  has to distrust; a constant in the repo is reviewed once.
