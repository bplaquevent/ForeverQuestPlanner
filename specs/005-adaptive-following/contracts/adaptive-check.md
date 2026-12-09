# Contract: the adaptive check

**Solver (`ns.RouteSolver.Plan`)**
- `Plan.Reposition(P, pos)`: moves the prepared problem to `pos` (copy of `P.player`, new `P.start`); no
  other field changes. Pure.
- `Plan.Improve(P, keys, ctx)`: `keys` = ordered keys of the steps to come. Evaluates the order from
  `P.start` (`Simulate.Run`), improves it (`Search.Local`) within `ctx`, returns
  `{ saved, best, evaluations }`; `nil, "mismatch"` when `keys` are not exactly the placed steps of P.
- `Plan.Run(facts, ctx)`: when `facts.incumbent` is given, its order (when feasible) is tried first
  (`Search.Try`); `Result.kept` is true when no better route was found.

**Game (`Roadbook.lua`)**
- `CP.AdaptCheck(force)`: gates of FR-001; builds or reuses facts and P (cache); `Plan.Reposition`; keys of
  the steps to come not done; `Plan.Improve`; if `saved - best ≥ K.ADAPT_GAIN`: `CP.Replan(message, { adapt =
  true })`. Trace line `adapt` with the elapsed time and the gain.
- `Geo.Recompute`: with `re.opts.adapt` and `info.kept`, the saved plan stays; the player is told once.
- Messages (`L[...]`, frFR): "Faster order found (%s saved): " and "No faster order found: the Roadbook
  stays as it is."
