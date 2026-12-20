---
name: "fqp-trace"
description: "Analyse a Forever Quest Planner session trace (/fqp trace) to find Roadbook bugs and optimisations. Use when the maintainer asks to analyse a traced session, a trace, or what went wrong or slow while playing."
argument-hint: "Optional: the character (Name-Realm) and what to look at"
---

# Analysing a session trace

The trace records, while `/fqp trace on`, the player's positions, the game events (numbers only), the clicks in
the addon and the Roadbook's own entries (specs/008-session-trace). The tool `tools/trace.lua` prepares a report;
the analysis is yours: findings argued from the trace's own entries, never from guesses.

## 1. Get the trace

- The maintainer turns the trace on (`/fqp trace on`), plays, then reloads (`/reload`) or logs out: the game
  writes the saved data only then. `/fqp trace` in game shows the sizes of the current and previous traces.
- The saved data file: `ForeverQuestPlanner.lua` in `WTF/Account/<ACCOUNT>/SavedVariables/` of the game folder.
  The game folder is the parent of `Interface/AddOns`, the `FQP_ADDONS` of `.env.local` (else `.env`). Ask the
  maintainer for the account folder or list `WTF/Account/` and ask which one, if several.
- The character is `Name-Realm`, as in `ForeverQuestPlannerSettings.chars`.

## 2. Write the report

```sh
lua5.1 tools/trace.lua "<SavedVariables file>" --char "<Name-Realm>" --out "<scratchpad>/trace-report.md"
```

Write it to the scratchpad, never into the repository: it holds the maintainer's play (the names are replaced,
the places are not). Keep a trace as a test case only when the maintainer asks, anonymised.

## 3. Read it

1. The header: sessions (a reload starts one, a full trace rotates into the previous one), entries per kind,
   `stats` (average ms per entry: under 0.1 expected), the number of names replaced.
2. The summaries, as leads, not conclusions (their rules: specs/008-session-trace/contracts/trace-format.md):
   steps late or not done, time on the spot, detours, jumps, recomputes and adaptive pairs, deaths, XP by
   source, gaps.
3. The timeline around each lead: what the player did (positions, events, clicks) against what the Roadbook
   planned (`plan` at `freeze`) and did (`rb` focus, mark, replan, adapt, recall, auto, keepdone, service).
4. Inside an instance (`inst` other than `none`) the game gives no position: no `pos` there is expected, and the
   Roadbook cannot compute until the player is out.

## 4. What to look for

- Steps ended much later than planned, or never: travel estimate, objective count, spawn place, a step marked
  by the wrong event or not at all (the `obj` progress and the quest events show when the work was done).
- Steps marked done before the work was done, or the focus jumping back and forth.
- Recomputes with no gain, adaptive checks in pairs, a "gain" announced but not seen afterwards.
- Detours and positions that cross a zone border where the plan expected a pass, or reach a dead end.
- Time on the spot against the planned `work`; deaths on a route (a level too low for the area).
- Services (vendor, trainer, mail, bank, flight master) taken, refused or cancelled, and what followed.
- Events the addon does not use today that would have told it something sooner (a zone change, a flight's end,
  a dialogue with the quest giver).

## 5. Report findings

- Each finding cites its entries: session, time (`+mm:ss.d`) and slot line (`current:123`), with the lines
  quoted when short.
- Say whether it is a bug (behaviour against the specs: `specs/`) or an optimisation (an estimate or a choice
  that cost time), and how sure you are; propose the fix and the spec it belongs to.
- Findings are proposals: change no code, and open, comment on or close no GitHub issue unless the maintainer
  asks.
