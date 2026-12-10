# report-bug

A "Report a bug" switch in the plugin's settings (a **Support** section, last).
Flipping it opens a small form (tab, *What happened?*, *What were you doing?*).
**Copy report** puts a Discord-ready Markdown report on the clipboard and opens
our `#bug-reports` invite with `LinkBrowser`. The plugin sends nothing and makes
no network call; the user pastes the report themselves.

## What the report holds

Plugin name and version, RuneLite version, OS and Java, the tab, both answers,
the plugin's settings as JSON, and the last 20 WARN/ERROR lines this plugin
logged (memory only). Cut to 1900 characters so it fits one Discord message.

## What it adds

- `<Prefix>BugReport`: pure report builder, the invite constant
  (`DISCORD_INVITE`), `PLUGIN_VERSION`, and the secret redaction.
- `<Prefix>BugReportPanel`: the form, clipboard copy and `LinkBrowser.browse`.
- `<Prefix>LogTail`: logback appender on this plugin's own package logger.
- Config `reportBug` in a `support` section (**appended only**; the key is
  frozen once published) and an `onConfigChanged` that flips it back.
- `openBugReport(tab)` on the plugin: call it from a sidebar button or panel.
- A test: version present, secrets absent, empty answers fine, fences balanced.

## Secrets

Redacted by key (`webhook`, `token`, `secret`, `password`, `auth`, `key`,
`group key/id/code`, anything ending in `url`) and by value (Discord and Slack
webhook URLs, bearer tokens). Over-redacting costs a line; under-redacting
leaks a webhook. A plugin with its own sensitive keys adds them to
`Inputs.extraSecretKeys` in `openBugReport`.

## Per plugin

- Bump `PLUGIN_VERSION` each release.
- Pass the real tab to `openBugReport` from each panel (the settings switch
  passes "Settings").
- The invite is one constant, `DISCORD_INVITE`.

## Deliberately left out

- **A webhook or relay.** The Board chose copy-and-open: no data leaves
  through the plugin.
- **A sidebar button.** The template has no panel module yet (`panel` in
  `BACKLOG.md`); the settings switch is the entry point every plugin has.
- **Log files or screenshots.** File I/O needs the Filepath API and screenshots
  can show account names.
