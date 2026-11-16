# storage

Files on disk through RuneLite's **Filepath API**, the only way a new Plugin
Hub plugin may touch the filesystem. A reviewer on runelite/plugin-hub#20149:
*"New plugins are required to use the Filepath API."*

## What it adds

- `<Prefix>Files`: `read(name)` / `write(name, text)` in
  `.runelite/plugin-data/<slug>`, with an atomic temp-file-and-move write.
  Lifted from GIM Utilities `PluginFiles` / `GroupService.dataFile`
  (commit `a4394ac`, PR #26).
- A `files` field on the plugin, built from `this::getPluginDirectory`.

The core template already sets `@PluginDescriptor(internalName = "<slug>")`;
`getPluginDirectory()` throws without it. Needs runelite-client **1.13.x or
newer** (the API arrived after 1.12.37).

## Moving an existing plugin off `RUNELITE_DIR`

Add `legacyDataDirectory = "<old folder under .runelite>"` to the
`@PluginDescriptor`. RuneLite moves the old folder into the plugin directory
the first time `getPluginDirectory()` is called and the new one does not exist
yet. Combat Vitals 1.2.0 (PR #48, `68131b6`) moved *My sounds* this way; GIM
Utilities moved its cache the same way.

## Deliberately left out

- **Gson.** Inject the client's `Gson` in the plugin and pass strings here;
  a module that builds its own Gson is a preflight failure.
- **User-picked files.** Use `Filepath.Chooser`, not `JFileChooser`.
- **Per-account data.** Small per-character values belong in
  `ConfigManager.setRSProfileConfiguration`, not a file; see
  `skills/runelite-plugin-build/references/api-traps.md`.
