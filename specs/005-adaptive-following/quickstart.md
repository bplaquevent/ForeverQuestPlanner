# Quickstart: validating the adaptive following

1. `tools/test.sh`: green, the FR-041 checks of spec 003 replaced by those of spec 005.
2. Bench: `lua5.1 tools/bench.lua tools/cases/hunter-orgrimmar-20q.lua --improve`: prints the time of a check
   and the gain after moving the start to the last step; under 1 s.
3. In game, `tools/install.sh`, a character with a followed Roadbook of several groups (`/fqp trace on`):
   - take a flight or a teleport that ends near a later step: within 10 s "Faster order found (…)" then the
     Roadbook computed again with that step first;
   - walk next to the turn-in of a completed quest not yet next: same;
   - stay where nothing is gained: no message, no computation (`/fqp trace` shows `adapt` lines only);
   - after a recompute that finds nothing better: "No faster order found", the plan unchanged.
4. `/fqp trace`: the elapsed time of the checks (SC-002).
