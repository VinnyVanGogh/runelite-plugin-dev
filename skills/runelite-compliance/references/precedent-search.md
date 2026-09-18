# Finding precedent

The cheapest compliance argument is "the client already does this". The second
cheapest is "an accepted Hub plugin already does this". Both are searchable,
and neither takes long.

## 1. The base client, first

RuneLite's own plugins are the strongest precedent available: they shipped,
they are maintained by the people who review your PR, and pointing at one ends
the argument.

```sh
git clone --depth 1 https://github.com/runelite/runelite.git
ls runelite/runelite-client/src/main/java/net/runelite/client/plugins/
```

Search for the behaviour, not the name:

```sh
grep -rn "getHealthRatio\|getHealthScale" runelite/runelite-client/src/main/java/net/runelite/client/plugins/
```

What to take from the match: **the shape**, not the code. Combat Vitals showed
opponent health because `opponentinfo` does, and copied its structure — one
tracked opponent, a hiscores lookup for players, a midpoint from the health
ratio. Copying the shape of something already accepted is most of the argument.

## 2. Accepted Hub plugins

```sh
git clone --depth 1 https://github.com/runelite/plugin-hub.git
```

`plugins/<slug>` is a three-line manifest naming the source repo. To find
plugins doing something specific, search the manifests for likely names, then
read the repo the manifest points at.

The Hub's own index tells you which are live and how many people use them:

```sh
VERSION=$(curl -s https://raw.githubusercontent.com/runelite/plugin-hub/master/runelite.version)
curl -s "https://api.runelite.net/runelite-$VERSION/pluginhub" | python3 -m json.tool | head
```

An accepted plugin with a large install count doing the thing you want is
decent evidence, but weaker than the base client: plugins are occasionally
rolled back after acceptance, and "it got through once" is not a rule.

## 3. Closed PRs — the most informative, the least read

**Do this before submitting, not after.** A closed submission that tried your
feature tells you the outcome and usually the reason, in a reviewer's own
words.

```sh
gh pr list --repo runelite/plugin-hub --state closed --limit 200 \
  --search "health overlay" --json number,title,url,closedAt
```

Then read the conversation, not just the title:

```sh
gh pr view <number> --repo runelite/plugin-hub --comments
```

Two measurement traps that will mislead you here, both learned the hard way:

- **`gh pr list` sorts by creation date**, so `--limit N` silently drops
  old-but-recently-closed PRs. Use `--search` with a date qualifier when you
  care about a time window.
- **`--limit` truncates silently.** A result set at exactly your limit is
  almost certainly truncated. Raise it and check whether the answer moves.

Both of these produced confidently wrong numbers about review timing before
being caught.

## 4. When there is no precedent

Say so explicitly, in `BRIEF.md` and in the PR body. State which rule the
feature is nearest to and why it falls outside. A reviewer who has to work
that out themselves is a reviewer who may not bother.

A feature with no precedent, near a restricted rule, is the single most likely
thing to sink a submission. Consider whether the narrower version is actually
what you wanted.
