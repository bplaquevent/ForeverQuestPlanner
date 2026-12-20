# Quickstart: in-game check of spec 008

Prerequisites: `tools/test.sh` green; a character with a Roadbook.

1. `tools/install.sh`, then `/reload`. `/fqp trace on`.
2. Play about 20 minutes: walk, kill monsters, take and turn in a quest, take a flight, click the Objective
   button and a step of the panel, change a setting.
3. `/fqp trace`: the sizes of the current and previous traces are shown.
4. `/reload` (the trace is written to disk), then on the computer:
   `lua5.1 tools/trace.lua "<game>/WTF/Account/<ACCOUNT>/SavedVariables/ForeverQuestPlanner.lua" --char <Name-Realm>`.
5. The report shows positions while moving and none while still, the events with numbers only, the clicks and
   the setting, the Roadbook entries and the `plan` of the steps; no character, realm or other player's name.
6. Window (SC-003): play long enough to reach 80 % (4000 entries), or test with the game faked; the window offers
   a reload; after it, `/fqp trace` shows the previous trace filled and a new current one.
7. SC-002: the `stats` mark of the session gives the average time per entry (under 0.1 ms).
8. SC-005: ask for an analysis with the skill `fqp-trace` on that session.
