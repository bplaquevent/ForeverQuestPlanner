# Quickstart: Roadbook computation left pending

## Automated

1. `tools/test.sh`: every check and test passes. Case 14 of `tests/test_roadbook_follow.lua` covers:
   - a list change with no position: one error plus one new message, no Roadbook; then no message on
     the next `CP.Resume` tries while the position stays unknown;
   - the position given back, then the timer run: computed and followed; paused: computed, not
     followed; former Roadbook followed: computed again with its steps done kept;
   - the Objective button with a list and no Roadbook: computed and followed; empty list: the window
     opens; computation running: nothing new;
   - login with a list and no saved Roadbook: computed and followed;
   - "Empty" while pending: nothing computed afterwards; a failure for another reason: not retried by
     a timer;
   - several failures in a row: one timer.
2. `tools/bench_compare.sh`: 0 differences (no solver change).

## In game (maintainer)

1. `tools/install.sh`, then log in with version `0.1.1+<commit>`.
2. Inside a dungeon, add a quest to the list. The chat shows "Unknown position…" and "The Roadbook will
   be computed when your position is known again." once.
3. Leave the dungeon. Within about 10 s the Roadbook is computed and its first step is followed.
4. Inside a dungeon again, add a quest, then click the Objective button. The same two messages appear
   again. Out of the dungeon, click the Objective button: computed and followed.
5. `/reload` with a list and no Roadbook. It is computed at login.
