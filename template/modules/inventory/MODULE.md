# Module: inventory

`OwnedItems` — bank, inventory and equipment as one queryable snapshot.
Harvested from `questpath-plugin`, trimmed to the plugin-agnostic core.

## The insight worth keeping

**The bank is unknown until it has been opened.** The client does not hold its
contents before then. A plugin that reports `0` for an unopened bank is making
a claim it cannot support, and the player acts on it — walks to a shop, buys a
thing they already own. `bankSeen()` exists so the UI can say "not looked yet"
instead.

## The pattern worth keeping

Maintained from `ItemContainerChanged`, never from a scan. `AGENTS.md`:
*don't scan the entire scene every tick or frame — use events and maintain
your own collection.* The same reasoning applies to containers.

## What was left behind

questpath's version also tracks **bank placeholders** — the empty slots the
bank keeps for something you have run out of. It is the only evidence in the
game distinguishing "never owned" from "owned and spent", which is genuinely
useful at a bank and worth lifting if a plugin needs it. It costs a bank-widget
read, so it is not here by default.
