# Module: pure-logic

The discipline, plus one real example of it.

## The discipline

Separate the arithmetic from the client. A class that takes numbers and
returns numbers can be tested exhaustively on a laptop; a class that reads
`Client` can only be tested by you, in game, by hand, once.

This matters more for RuneLite plugins than for most code, because **you
cannot verify in-game behaviour without playing the game**. Every piece of
logic you move out of the client-touching classes is a piece you can actually
prove correct before handing the user something to look at.

The rule that follows: if a value is *recovered* rather than *read*, return a
**range**, not a guess. A midpoint presented as a fact is the kind of claim
that gets a plugin uninstalled the first time a player notices it is wrong.

## The example

`HealthRecovery` inverts the server's health-bar quantisation. It is shipped
here because it is genuinely reusable — any plugin reading `getHealthRatio()`
faces the same inversion — and because its test is what the discipline looks
like in practice:

- expectations pinned to **measurements**, not to what the implementation
  happens to return;
- a `serverRatio()` helper that re-runs the server's own formula, so the
  inverse is checked by round-trip rather than by agreeing with itself;
- exhaustive sweeps over the whole input domain, which is only possible
  because the domain is small and the function is pure.

If your plugin has no health bars, delete both files. Keep the shape.

## Sourcing the numbers

Measured claims need a method someone else could repeat. Record it in
`BRIEF.md` Phase 0.5, keep the raw capture in `docs/measurements/` (gitignored
— live captures name real accounts), and never soften or restate a measured
number in the README without re-measuring it.
