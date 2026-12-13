# Windows tester bundle

One double-click launcher that gives a friend the current test builds of Quest
Route, GIM Utilities v2 and its helpers, and Combat & Skilling Vitals, with no
Gradle build and no git submodules on their machine.

The jars are built here on the Mac, attached to a GitHub Release of this repo,
and `Run-TestBundle.cmd` downloads them from that release and checks every
SHA-256 before RuneLite opens.

## What is in the default bundle

`quest-route-plugin`, `group-ironman-plugin` (GIM Utilities v2),
`discord-relay-plugin`, `player-compare-plugin`, `group-shopping-plugin`,
`skill-boosts-plugin`, `build-guard-plugin`, `combat-vitals-plugin`, taken from
`~/Documents/dev/runelite_plugins/10-plugins-owned/`.

## Cutting a release (the Board)

1. Commit and push the plugin repos you want in the bundle. The script refuses
   a repo with uncommitted changes, because the manifest records the commit.
2. Build and stage:

   ```bash
   scripts/build-test-bundle.sh bundle-test-1
   ```

   - `--dry-run` lists the 8 plugins and their commits and builds nothing.
   - `--no-build` reuses the thin `build/libs/*.jar` already on disk
     (`*-all.jar` shadow jars are ignored).
   - `--only a-plugin,b-plugin` bundles a subset; `--out DIR` picks the staging
     folder (default `build/test-bundle/<tag>/`, which must be empty).
   - It runs `./gradlew jar` (thin jar, not `shadowJar`) in each plugin and
     copies the jar as `<plugin>.jar`. It refuses a jar that bundles RuneLite
     or dependency classes, or contains macOS natives (`.dylib`, `.jnilib`).
3. Look in the staging folder: the jars, `SHA256SUMS`, `BUNDLE-MANIFEST.txt`
   (jar, full commit SHA, clean/dirty, origin URL) and `Run-TestBundle.cmd`,
   already pinned to the tag and to the hash of `SHA256SUMS`.
4. The script does not publish. It prints the exact command; run it yourself:

   ```bash
   gh release create bundle-test-1 --repo VinnyVanGogh/runelite-plugin-dev --prerelease \
     --title "Test bundle bundle-test-1" --notes-file <staging>/BUNDLE-MANIFEST.txt <staging>/*
   ```

5. Send the tester the link to `Run-TestBundle.cmd` on that release page. The
   repo must be public for the download links to work without a login.

A new bundle is a new tag. Re-running the launcher from an older release keeps
working, since each launcher is pinned to its own tag.

## Running it (Windows testers)

1. Install RuneLite from runelite.net and start it once.
2. Download `Run-TestBundle.cmd` from the release page and double-click it.
   If SmartScreen warns, choose More info, then Run anyway.
3. It downloads only the jars that changed, verifies every checksum, then
   starts the RuneLite client directly with `--developer-mode`. It does not
   start `RuneLite.exe`: a client started by the RuneLite launcher ignores
   `--developer-mode`, so `sideloaded-plugins` would never load. It runs the
   JRE from the RuneLite install (`jre\bin\javaw.exe`) on the client jars in
   `%USERPROFILE%\.runelite\repository2\`, which RuneLite fills the first time
   it starts. Only those two places are read; nothing in them changes.
4. For Jagex-account sign-in (`Add Jagex Account`), `Run-TestBundle.cmd` checks
   for `jagexauth.exe` / `JagexAuth*.exe` next to `RuneLite.exe` (and in
   `bin\`), for `jagexauth*.jar` in `%USERPROFILE%\.runelite\repository2\`, or
   for an explicit `TB_JAGEXAUTH` environment variable override. If an
   executable is found, it passes `-Drunelite.jagexauth=<path>` before `-cp`
   (RuneLite's `JagexAuthService` expects a filesystem path to the native
   executable for that property, or `/net/runelite/jagexauth/JagexAuth-Win-<arch>.exe`
   on the classpath from `jagexauth*.jar`). If not found, it still launches
   cleanly and prints a note to add the account once in normal RuneLite first
   if `Add Jagex Account` fails.
5. Close RuneLite before running `Run-TestBundle.cmd` to update plugins. If a
   jar in `sideloaded-plugins` is still open (for example, by a lingering
   `javaw.exe`), the launcher catches the Windows file-lock error and tells the
   tester to close RuneLite (or `javaw.exe` in Task Manager) and run it again.

What it touches: only `%USERPROFILE%\.runelite\sideloaded-plugins\`. A jar
that is replaced is kept as `<name>.jar.bak`. A jar whose hash already matches
is skipped. A checksum mismatch stops the launcher before RuneLite opens.
Normal Hub plugins, settings, profiles and `runelite.sidebarOrder` are never
read or written.

If the tester also has GIM Utilities installed from the Plugin Hub, they should
turn one copy off in RuneLite's plugin list; the launcher prints a reminder.

Developer mode shows extra tools and logging in RuneLite. Starting RuneLite the
normal way later keeps the sideloaded plugins out of the way.

## Not verified here

`Run-TestBundle.cmd` was checked for structure and placeholders only
(`tests/build-test-bundle.test.sh`); it has not been run on Windows. The first
real run on a Windows machine is the test.
