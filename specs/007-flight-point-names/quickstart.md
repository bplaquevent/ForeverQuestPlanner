# Quickstart: in-game check of spec 007 (SC-001, SC-003)

Prerequisites: `tools/test.sh` green; a Horde character with La Croisée and Camp Taurajo not learned, and
the setting "Activate nearby flight masters" or quests in Les Tarides so that both activations are planned.

1. `tools/install.sh`, then `/reload`; compute the Roadbook again.
2. Steps panel: "Activer le vol de La Croisée, Les Tarides" and "Activer le vol de Camp Taurajo, Les Tarides".
   Hovering their map pins and the Objective button show the same titles, with "Parler à <PNJ>".
3. A flight step from La Croisée reads "Prendre le vol : La Croisée, Les Tarides -> …", the same name.
4. `tools/bench_compare.sh`: the saved cases keep their routes (SC-001).
