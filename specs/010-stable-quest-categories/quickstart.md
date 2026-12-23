# Quickstart: checks of spec 010

## Automatic checks

`tools/test.sh`. In a Git worktree, the container must also see the main repository's `.git` folder: run the same
`docker run` with `-v <repository>/.git:<repository>/.git:ro` added.

## In game

Prerequisites: `tools/install.sh`, then `/reload`; a log with a dungeon quest, a zone with a single quest and, if
possible, a class or profession quest.

1. Quest log tab: no "À rendre", "Quêtes isolées faisables" nor "Plus tard" category; the zone with a single quest has
   its own (FR-001, FR-002, FR-009).
2. Compare with the game's quest log: outside dungeons, raids, PvP, professions and class, each quest is under its game
   category (FR-004).
3. Note the category of a quest in progress, then finish its objectives: it is unchanged, and its line tells whom to
   turn it in to (SC-001). Its game category does not change either (checked on 2026-12-23).
4. Check the filter "À rendre": only the quests ready to turn in, each under its category (SC-004).
5. Add the quest to the Roadbook: same category in the Roadbook tab. Turn it in: it goes to "Rendues" (FR-010).
6. Abandon one of the two quests of a zone: the other does not move (SC-002).
7. Available tab: note the category of a quest, pick it up: same category in the Quest log tab (SC-003).
8. "Autour de moi" still has its section "À rendre".
9. The three tabs: Class, Seasonal, zones, dungeons, raids, PvP, Professions, alphabetically in each type; "Rendues" first
   in the Roadbook tab (FR-013). An event quest ("Des friandises pour Grand-père Hiver") is under "Saisonnier".
