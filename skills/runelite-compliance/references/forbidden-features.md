# Forbidden and restricted features

Verbatim from `AGENTS.md`, which is itself sourced from Jagex's Third-Party
Client Guidelines and RuneLite's Rejected-or-Rolled-Back-Features wiki. Copied
here so the compliance skill is self-contained; `AGENTS.md` in the plugin repo
is the authority if the two ever disagree.

Sources, which change without warning and are worth re-reading before a
submission:

- <https://github.com/runelite/runelite/wiki/Rejected-or-Rolled-Back-Features>
- <https://secure.runescape.com/m=news/third-party-client-guidelines?oldschool=1>

---

# Plugin Rules & Restrictions

Features that are **forbidden or restricted** in RuneLite hub plugins.
Sourced from [Jagex's Third-Party Client Guidelines](https://secure.runescape.com/m=news/third-party-client-guidelines?oldschool=1) and RuneLite's [Rejected or Rolled-Back Features](https://github.com/runelite/runelite/wiki/Rejected-or-Rolled-Back-Features).

**If your plugin does any of the things listed below, it will be rejected.**

## Forbidden Language Features

- All code must be Java 11 compatible
- No use of reflection
- No use of JNI or JNA
- No direct access to native memory access via Unsafe or LWJGL
- No executing external processes, including with Process or ProcessBuilder
- No downloading or dynamic loading of code, including classloading
- No runtime generation of code
- No use of Java (de)serialization

## Boss & Combat Restrictions

Applies to all bosses, Raids sub-bosses, Slayer bosses, Demi-bosses, and wave-based minigames (Fight Caves, Inferno, etc.):

- No next-attack prediction (timing or attack style)
- No projectile target/landing indicators
- No prayer switching indicators
- No attack counters
- No automatic indicators showing where to stand or not stand (manual tile marking is allowed)
- No additional visual or audio indicators of a boss mechanic, unless it is a manually triggered external helper
- No advance warning of future hazards (highlighting currently active hazards is OK)
- No "flinch" timing helpers
- No combat prayer recommendations
- No NPC focus identification (which player the NPC is targeting)
- No content simulation (e.g. boss fight simulators)

New high-end PvM boss plugins are not accepted as a blanket policy.

## PvP Restrictions

- No removing or deprioritising attack/cast options in PvP
- No opponent freeze duration indicators
- No PvP clan opponent identification
- No PvP loot drop previews
- No identifying an opponent's opponent
- No PvP target scouting information
- No player group summaries (attackable counts, prayer usage, etc.)
- No level-based PvP player indicators (highlighting attackable players or those within level range)
- No spell targeting simplification (removing menu options to make targeting easier)

## Menu Restrictions

- No adding new menu entries that cause actions to be sent to the server
- No menu modifications for Construction
- No menu modifications for Blackjacking
- No conditional menu entry removal based on NPC type, friend status, etc. (can be overpowered)

## Interface Restrictions

- No unhiding hidden interface components (special attack bar, minimap)
- No moving or resizing click zones for 3D components
- No moving or resizing click zones for combat options, inventory, equipment, or spellbook
- No resizing prayer book click zones
- No resizing spellbook components
- No removing inventory pane background or making it click-through
- No detached camera world interaction (interacting with the game world from a camera position that isn't the player's)

## Input Restrictions

- No injecting input events, including mouse and keyboard events
- No autotyping — plugins must not programmatically insert text into the chatbox input (includes pasting, shorthand expansion)
- No modifying outgoing chat messages after the user sends them

## Data & Privacy Restrictions

- No exposing player information over HTTP
- No crowdsourcing data about other players (locations, gear, names, etc.)
- No credential manager plugins that stores account credentials

## Content Restrictions

- No adult or overtly sexual content
- No plugins that use player-provided IDs for their entire functionality (causes moderation issues)

---

# Reading these in practice

Notes from actually applying the list, rather than restating it.

## The rules are about information, not implementation

Almost every entry is phrased as a UI behaviour but enforced as an information
question. "No opponent freeze duration indicators" is not about drawing a
timer; it is about the player knowing how long the freeze has left. A sound
cue, a chat message, a config field, or a number in a side panel are the same
feature.

The practical test: **write the feature as a sentence about what the player
now knows.** If that sentence is on the list, the feature is on the list.

## Where it is stored does not matter

"No PvP target scouting information" and "no crowdsourcing data about other
players" both survive being kept locally. A fight history in `.runelite/` is
still a fight history.

## Restricted entries are design constraints, not warnings

Several entries allow a narrower version:

| Forbidden | Allowed |
| --- | --- |
| automatic indicators of where to stand | manual tile marking |
| advance warning of a hazard | highlighting a hazard that is active now |
| additional indicators of a boss mechanic | a manually triggered external helper |
| unhiding hidden interface components | leaving them hidden |

When a feature lands on one of these, the narrower version is usually the
whole design, and deciding that early is much cheaper than discovering it in
review.

## Two blanket policies

- **New high-end PvM boss plugins are not accepted**, as a category. Quality
  does not change this.
- **Plugins whose entire functionality runs on player-provided IDs** are not
  accepted, because of the moderation burden.

## Reflection is the one that catches good code

It is the normal way to read another plugin's state, and any design that wants
to integrate with Quest Helper, Shortest Path or similar will reach for it
within the hour. There is no compliant version. The answer is to not depend on
the other plugin — which usually means the feature changes shape, not that it
gets a different implementation.

`questpath-plugin`'s `QuestHelperBridge` is a worked example of exactly this
dead end: 16 reflection sites, all correct, all fatal.

## What Combat Vitals cut, and why

The one worked example with a published outcome:

| Cut | Rule |
| --- | --- |
| time-to-kill / kill-threshold against a player | PvP target scouting |
| DPS or damage-dealt history | PvP target scouting |
| opponent history or fight log | PvP target scouting, wherever stored |
| ~~hiding the game's own health bar~~ | ~~unhiding/altering interface components~~ |

The health bar cut was reversed on 2026-10-20 (Board): it had been cut as not
possible, but it is. The *Hide game health bar* option (default off) swaps the
`StandardHealth30-160` sprites for transparent ones through
`client.getSpriteOverrides()`, the same mechanism the base client's Interface
Styles plugin uses for its HD bars. It changes sprites, not interface
components, and it hides every actor's bar (sprites are global). No Hub plugin
does it yet, so name the base-client precedent in the Hub PR body. Details:
combat-vitals `docs/native-hp-bar.md`.

What survived: opponent health, because the base client's **Opponent
Information** plugin already shows it, and the user's own health, because the
hitpoints orb already does. Both had precedent in code shipped by RuneLite
itself, which is the strongest argument available.
