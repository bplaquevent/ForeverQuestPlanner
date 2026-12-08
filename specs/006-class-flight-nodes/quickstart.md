# Quickstart: in-game check of spec 006 (SC-001, SC-003)

Prerequisites: `tools/test.sh` green; character Kaiju-Gozu (Tauren druid) in Moonglade.

1. `tools/install.sh`, then `/reload` with Kaiju-Gozu in Moonglade.
2. The Roadbook is computed again: no "Activer le vol" step at Bunthen Plainswind; a saved one, if any, is
   done at once.
3. With quests in Mulgore, a step "Vol vers Thunder Bluff, départ : Havrenuit" may appear. Talk to Bunthen
   and take the flight: the focus moves at take-off, and landing at Thunder Bluff ends the step.
4. With two activation steps of other flight masters: open the map of the second one first. Its step is
   done at once, the first stays followed.
5. `/fqp dump`, `/reload`, then
   `lua5.1 tools/bench.lua <SavedVariables> --char Kaiju-Gozu --steps`: no activation step at node 63
   (SC-001). `tools/bench_compare.sh` leaves the saved cases' routes unchanged.
