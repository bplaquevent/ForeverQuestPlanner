-- French translation (frFR).
local _, ns = ...
if GetLocale() ~= "frFR" then return end
local L = ns.L
L["    Goal: "] = "    But : "
L["    Turn in to: "] = "    Rendre à : "
L["  (default %s)"] = "  (défaut %s)"
L["  (filtered)"] = "  (filtré)"
L[" (+%d prerequisite quest(s))"] = " (+%d quête(s) prérequise(s))"
L[" (and %d prerequisite quest(s))"] = " (et %d quête(s) prérequise(s))"
L[" (bag)"] = " (sac)"
L[" (done)"] = " (fait)"
L[" (entrance)"] = " (entrée)"
L[" (upgrade)"] = " (amélioration)"
L[" - updated automatically every 3 s."] = " - mise à jour automatique toutes les 3 s."
L[" [crosses %s, level %d+]"] = " [traverse %s, niv. %d+]"
L[" lvl"] = " niv."
L[" min"] = " min"
L[" or "] = " ou "
L[" s"] = " s"
L[" through %d zone pass(es)"] = " par %d passage(s) entre zones"
L[" to "] = " vers "
L[" x"] = " x"
L["%.0f m"] = "%.0f m"
L["%.1f kyd"] = "%.1f km"
L["%d quest step(s) inside"] = "%d étape(s) de quête à l'intérieur"
L["%d quest(s) added to the Roadbook list"] = "%d quête(s) ajoutée(s) à la liste du Roadbook"
L["%d quest(s) of the chain added to the Roadbook list"] =
  "%d quête(s) de la suite ajoutée(s) à la liste du Roadbook"
L["%d quest(s) removed from the Roadbook list"] = "%d quête(s) retirée(s) de la liste du Roadbook"
L["%d quests exported, reloading the UI to write the file…"] =
  "%d quêtes exportées, rechargement de l'interface pour écrire le fichier…"
L["%d s (up to %d s) · you can keep playing meanwhile"] =
  "%d s (jusqu'à %d s) · tu peux continuer à jouer pendant ce temps"
L["%d to abandon"] = "%d à abandonner"
L["%d tracked"] = "%d suivie(s)"
L["%d yd"] = "%d m"
L["%d/%d steps finished"] = "%d/%d étapes terminées"
L["%s %d required to turn in (you: %d)"] = "%s %d requis pour la rendre (toi : %d)"
L["%s (%s)"] = "%s (%s)"
L["%s available (low level excluded), according to QuestieDB. Quests specific to Forever may be missing."] =
  "%s disponible(s) (hors bas niveau), d'après QuestieDB. Les quêtes propres à Forever peuvent manquer."
L["%s available, low level included, according to QuestieDB. Quests specific to Forever may be missing."] =
  "%s disponible(s), bas niveau compris, d'après QuestieDB. Les quêtes propres à Forever peuvent manquer."
L["%s cannot be planned"] = "%s impossible(s) à planifier"
L["%s recommended for abandoning: orange lines marked [To abandon], in their category."] =
  "%s recommandée(s) à l'abandon : lignes orange marquées [À abandonner], dans leur catégorie."
L["%s. Abandon the quest, then pick it up again from %s."] = "%s. Abandonne la quête, puis reprends-la auprès de %s."
L["%s: %s"] = "%s : %s"
L["%s: %s required"] = "%s : %s requis"
L["%s: next Roadbook step."] = "%s : étape suivante du Roadbook."
L["+ Roadbook"] = "+ Roadbook"
L[", class"] = ", classe"
L[", do not interrupt"] = ", sans interruption"
L[", profession"] = ", métier"
L[", the most efficient (travel + density)"] = ", le plus rentable (trajet + densité)"
L["- Roadbook"] = "- Roadbook"
L[": "] = " : "
L[": back to "] = " : retour à "
L["< Back to the quest log"] = "< Retour au journal"
L["A copy of your former data was kept when an update could not convert it; it can now be converted.\n\nGet it " ..
  "back in place of the current data? The current data of every character (settings, quest lists, Roadbooks) and " ..
  "what was learned in game since are then replaced, and the interface is reloaded. Whatever the answer, the " ..
  "copy is then deleted."] =
  "Une copie de tes anciennes données a été gardée quand une mise à jour n'a pas pu les convertir ; elle peut " ..
  "maintenant être convertie.\n\nLa récupérer à la place des données actuelles ? Les données actuelles de tous " ..
  "les personnages (réglages, listes de quêtes, Roadbooks) et ce qui a été appris en jeu depuis sont alors " ..
  "remplacés, et l'interface est rechargée. Quelle que soit la réponse, la copie est ensuite supprimée."
L["Forever Quest Planner is disabled (see the message at login): only /fqp reset and /fqp reset all work."] =
  "Forever Quest Planner est désactivé (voir le message à la connexion) : seuls /fqp reset et /fqp reset all " ..
  "fonctionnent."
L["Forever Quest Planner is disabled: its saved data could not be converted to this version.\nError: %s\nYour " ..
  "data is unchanged, and a copy of it is kept. Ways out, in this order:\n1. Install the previous version of the " ..
  "addon back.\n2. Or wait for a fixed version, and report this error.\n3. Or type /fqp reset: erases every " ..
  "character's settings, quest lists, Roadbooks and captures; what the addon learned in game is kept.\n4. Only " ..
  "if that is not enough, /fqp reset all: also erases what was learned in game (zone passes, teleport arrivals, " ..
  "hearthstone places, mount speeds)."] =
  "Forever Quest Planner est désactivé : ses données sauvegardées n'ont pas pu être converties pour cette " ..
  "version.\nErreur : %s\nTes données sont inchangées et une copie en est gardée. Pour en sortir, dans cet ordre " ..
  ":\n1. Réinstalle la version précédente de l'addon.\n2. Ou attends une version corrigée, et signale cette " ..
  "erreur.\n3. Ou tape /fqp reset : efface les réglages, listes de quêtes, Roadbooks et captures de tous les " ..
  "personnages ; ce que l'addon a appris en jeu est gardé.\n4. Seulement si cela ne suffit pas, /fqp reset all : " ..
  "efface aussi ce qui a été appris en jeu (passages de zone, arrivées de téléportation, lieux de pierre de " ..
  "foyer, vitesses de monture)."
L["Forever Quest Planner is disabled: its saved data was written by a newer version of the " ..
  "addon (data format %d, this version knows up to %d). Install the newer version back; your data is " ..
  "unchanged."] =
  "Forever Quest Planner est désactivé : ses données sauvegardées ont été écrites par une version plus " ..
  "récente de l'addon (format de données %d, cette version connaît jusqu'au %d). Réinstalle la version " ..
  "plus récente ; tes données sont inchangées."
L["Get it back"] =
  "Récupérer"
L["Keep current data"] =
  "Garder les données actuelles"
L["The copy of your former data still cannot be converted (error: %s): it stays kept. The addon works with the " ..
  "current data."] =
  "La copie de tes anciennes données ne peut toujours pas être convertie (erreur : %s) : elle reste gardée. " ..
  "L'addon fonctionne avec les données actuelles."
L["[Pin] "] = "[Repère] "
L["[To abandon] "] = "[À abandonner] "
L["\"%s\""] = "« %s »"
L["\"%s\" and %d of its follow-up quest(s) are in the Roadbook list. Remove the whole chain, or this " ..
  "quest only?"] = "« %s » et %d de ses quêtes de suite sont dans la liste du Roadbook. Retirer toute la suite, ou "
  .. "cette quête seule ?"
L["\"%s\" has %d follow-up quest(s). Add it to the Roadbook list with its whole chain, or alone?"] =
  "« %s » a %d quête(s) de suite. L'ajouter à la liste du Roadbook avec toute sa suite, ou seule ?"
L["A Roadbook computation is running: try again in a moment."] =
  "Un calcul de Roadbook est en cours : réessaie dans un instant."
L["A Roadbook is followed: the map shows only its steps (turn its tracking off to place a pin)."] =
  "Un Roadbook est suivi : la carte n'affiche que ses étapes (désactive son suivi pour placer un repère)."
L["Abandon"] = "Abandonner"
L["Abandon API not found in this client."] = "API d'abandon introuvable dans ce client."
L["Abandon the quest \"%s\"?\n\nYour progress on this quest will be lost."] =
  "Abandonner la quête « %s » ?\n\nLa progression de cette quête sera perdue."
L["Abandons the quest (asks for confirmation)."] = "Abandonne la quête (demande une confirmation)."
L["Activate nearby flight masters"] = "Activer les maîtres de vol proches"
L["activate the flight master"] = "activer le maître de vol"
L["Activate the flight path of "] = "Activer le vol de "
L["Add"] = "Ajouter"
L["Add \"%s\" to the Roadbook list?"] = "Ajouter « %s » à la liste du Roadbook ?"
L["Add all"] = "Tout ajouter"
L["Add every quest of this category to the Roadbook list"] =
  "Ajouter toutes les quêtes de cette catégorie à la liste du Roadbook"
L["Add to the Roadbook list"] = "Ajouter à la liste du Roadbook"
L["Added to the Roadbook list: "] = "Ajoutée à la liste du Roadbook : "
L["airship"] = "dirigeable"
L["Alchemy"] = "Alchimie"
L["All"] = "Tout"
L["an objective is not located"] = "un objectif n'est pas localisé"
L["Applies at the next computation of the Roadbook."] = "S'applique au prochain calcul du Roadbook."
L["Around me"] = "Autour de moi"
L["Arrival of the "] = "Arrivée du "
L["Arrived at the hearthstone destination"] = "Arrivé à destination de la pierre de foyer"
L["Assassination"] = "Assassinat"
L["Auto"] = "Auto"
L["Auto mode off."] = "Mode Auto désactivé."
L["Auto mode on: each quest you accept is proposed for the Roadbook list."] =
  "Mode Auto activé : chaque quête acceptée est proposée pour la liste du Roadbook."
L["Available"] = "Disponibles"
L["Available quests"] = "Quêtes disponibles"
L["Back by hearthstone"] = "Retour par la pierre de foyer"
L["Bank"] = "Banque"
L["Bank: "] = "Banque : "
L["bind the hearthstone"] = "lier la pierre de foyer"
L["Bind your hearthstone: "] = "Lier la pierre de foyer : "
L["Blacksmithing"] = "Forge"
L["boat"] = "bateau"
L["c"] = " pc"
L["C_QuestLog API not found, cannot export."] = "API C_QuestLog introuvable, export impossible."
L["Cancel"] = "Annuler"
L["Cannot be planned: "] = "Impossible à planifier : "
L["Capture error: "] = "Erreur de capture : "
L["Capture interrupted by a Roadbook computation: try again."] =
  "Capture interrompue par un calcul de Roadbook : réessaie."
L["Capturing the Roadbook problem for the test bench…"] = "Capture du problème du Roadbook pour le banc d'essai…"
L["Cast "] = "Lancer "
L["Center horizontally"] = "Centrer horizontalement"
L["Chain refused: \"%s\" requires level %d, the quests of the list only reach level %d."] =
  "Suite refusée : \"%s\" demande le niveau %d, les quêtes de la liste n'atteignent que le niveau %d."
L["Class"] = "Classe"
L["Class & professions"] = "Classe & métiers"
L["Class teleports ignored by the Roadbook."] = "Téléportations de classe ignorées par le Roadbook."
L["Class teleports used by the Roadbook."] = "Téléportations de classe utilisées par le Roadbook."
L["Class trainer"] = "Maître de classe"
L["Click to copy the link"] = "Clic pour copier le lien"
L["Click: cancel this priority"] = "Clic : annuler cette priorité"
L["Click: center the map and select the quest in the quest log"] =
  "Clic : centrer la carte et sélectionner la quête dans le journal"
L["Click: go there first, then carry on with the Roadbook"] = "Clic : y aller en priorité, puis reprendre le Roadbook"
L["Click: open or close the map on the objective"] = "Clic : ouvrir ou fermer la carte sur l'objectif"
L["Close"] = "Fermer"
L["Collect"] = "Collecte"
L["Compass"] = "Boussole"
L["COMPLETE"] = "TERMINÉE"
L["Computation error: "] = "Erreur de calcul : "
L["Computing the Roadbook (up to %d s), please wait…"] = "Calcul du Roadbook en cours (jusqu'à %d s)…"
L["Computing the Roadbook (up to %d s)…"] = "Calcul du Roadbook (jusqu'à %d s)…"
L["Cooking"] = "Cuisine"
L["Copy the link with Ctrl+C:"] = "Copie le lien avec Ctrl+C :"
L["Current zone"] = "Zone actuelle"
L["daily"] = "journalière"
L["Default value: "] = "Valeur par défaut : "
L["Defaults"] = "Valeurs par défaut"
L["Delivery"] = "Livraison"
L["Departure: "] = "Départ : "
L["Difficulty"] = "Difficulté"
L["Difficulty, time estimates, Roadbook and Objective options."] =
  "Difficulté, estimation du temps, options du Roadbook et de l'Objectif."
L["Doable single quests"] = "Quêtes isolées faisables"
L["Doubtful"] = "Douteuse"
L["Dungeon"] = "Donjon"
L["dungeon: "] = "donjon : "
L["Dungeons"] = "Donjons"
L["Each quest you accept is proposed for the Roadbook list (a window asks each time)."] =
  "Chaque quête acceptée est proposée pour la liste du Roadbook (une fenêtre demande à chaque fois)."
L["Elite"] = "Élite"
L["Empties the Roadbook: its steps, their progress and the quest list."] =
  "Vide le Roadbook : ses étapes, leur progression et la liste de quêtes."
L["Empty"] = "Vider"
L["Empty the Roadbook?\n\nIts steps, their progress and the quest list are lost."] =
  "Vider le Roadbook ?\n\nSes étapes, leur progression et la liste de quêtes sont perdues."
L["Enchanting"] = "Enchantement"
L["Engineering"] = "Ingénierie"
L["enter the instance"] = "entrer dans l'instance"
L["Erase"] = "Effacer"
L["Erase ALL the data saved by Forever Quest Planner?\n\nFor EVERY character: settings and window " ..
  "positions, quest lists and Roadbooks, and the captures. What the addon learned in game (zone " ..
  "passes, teleport arrivals, hearthstone places, mount speeds) is erased TOO. This cannot be " ..
  "undone. The interface is then reloaded."] =
  "Effacer TOUTES les données enregistrées par Forever Quest Planner ?\n\nPour TOUS les " ..
  "personnages : réglages et position des fenêtres, listes de quêtes et Roadbooks, et les " ..
  "captures. Ce que l'addon a appris en jeu (passages de zone, arrivées de téléportation, lieux " ..
  "de pierre de foyer, vitesses de monture) est AUSSI effacé. Cette action est irréversible. " ..
  "L'interface est ensuite rechargée."
L["Erase the characters' saved data?\n\nFor EVERY character: settings and window positions, quest " ..
  "lists and Roadbooks, and the captures. What the addon learned in game (zone passes, teleport " ..
  "arrivals, hearthstone places, mount speeds) is kept. This cannot be undone. The interface is then reloaded."] =
  "Effacer les données des personnages ?\n\nPour TOUS les personnages : réglages et position des " ..
  "fenêtres, listes de quêtes et Roadbooks, et les captures. Ce que l'addon a appris en jeu " ..
  "(passages de zone, arrivées de téléportation, lieux de pierre de foyer, vitesses de monture) " ..
  "est conservé. Cette action est irréversible. L'interface est ensuite rechargée."
L["Error after computing the Roadbook: "] = "Erreur après le calcul du Roadbook : "
L["Escort"] = "Escorte"
L["escort"] = "escorte"
L["excluded by %s"] = "exclue par %s"
L["Escort failed: "] = "Escorte échouée : "
L["Escort failed: abandon the quest and pick it up again"] = "Escorte échouée : abandonne la quête et reprends-la"
L["Escort: "] = "Escorte : "
L["Exalted"] = "Exalté"
L["Exploration"] = "Exploration"
L["Export"] = "Exporter"
L["Faction "] = "Faction "
L["faction "] = "faction "
L["FAILED"] = "ÉCHOUÉE"
L["Failed quest"] = "Quête échouée"
L["failed: abandon it and pick it up again"] = "échouée : abandonne-la et reprends-la"
L["failed: abandon it first"] = "échouée : abandonne-la d'abord"
L["First Aid"] = "Secourisme"
L["Fishing"] = "Pêche"
L["Faster order found (%s saved): "] = "Ordre plus rapide trouvé (%s gagnées) : "
L["Faster order found: "] = "Ordre plus rapide trouvé : "
L["Flight"] = "Vol"
L["flight"] = "vol"
L["flight "] = "vol "
L["Flight Master"] = "Maître de vol"
L["Flight master activated"] = "Maître de vol activé"
L["flight path to activate"] = "maître de vol à découvrir"
L["Focus update error: "] = "Erreur de mise à jour du focus : "
L["Focus: "] = "Focus : "
L["Follow-up"] = "Suite"
L["Follow-up:"] = "Suite :"
L["follow-up: %d quest(s) up to level %d"] = "suite : %d quête(s) jusqu'au niv. %d"
L["for later trips"] = "pour les prochains trajets"
L["Forever Quest Planner - Roadbook settings"] = "Forever Quest Planner - Réglages du Roadbook"
L["Friendly"] = "Amical"
L["g"] = " po"
L["Gathering"] = "Ramassage"
L["General"] = "Général"
L["Given by: "] = "Donnée par : "
L["Going to %s first. "] = "Direction %s en priorité. "
L["gray (level %d)"] = "grise (niv. %d)"
L["gray follow-up (%d quest(s))"] = "suite grise (%d quête(s))"
L["group "] = "groupe "
L["Hated"] = "Détesté"
L["Hearth: "] = "Foyer : "
L["Hearthstone"] = "Pierre de foyer"
L["hearthstone"] = "pierre de foyer"
L["Hearthstone bound"] = "Pierre de foyer liée"
L["Hearthstone ignored"] = "Pierre de foyer ignorée"
L["Hearthstone ignored by the Roadbook."] = "Pierre de foyer ignorée par le Roadbook."
L["Hearthstone used by the Roadbook."] = "Pierre de foyer prise en compte par le Roadbook."
L["Hearthstone: back to "] = "Pierre de foyer : retour à "
L["Herbalism"] = "Herboristerie"
L["Hide the finished steps"] = "Masquer les étapes terminées"
L["Honored"] = "Honoré"
L["Hostile"] = "Hostile"
L["Ignore"] = "Ignorer"
L["In progress"] = "En cours"
L["in the quest log"] = "dans le journal"
L["In the whole current zone"] = "Dans toute la zone actuelle"
L["Include elite quests"] = "Inclure les quêtes élites"
L["Info"] = "Infos"
L["Innkeeper"] = "Aubergiste"
L["Instance done"] = "Instance terminée"
L["Interaction"] = "Interaction"
L["Item obtained"] = "Objet obtenu"
L["item that starts the quest"] = "objet qui démarre la quête"
L["Later - level too high"] = "Plus tard - niveau trop élevé"
L["Learned zone passes forgotten."] = "Passages entre zones appris oubliés."
L["Leatherworking"] = "Travail du cuir"
L["level "] = "niv. "
L["level %d reached"] = "niveau %d atteint"
L["level %d required"] = "niv. %d requis"
L["level %d required to pick up (at most %d reached)"] = "niveau %d requis pour la prendre (au plus %d atteint)"
L["little money (%s)"] = "peu d'argent (%s)"
L["Loading quest types: %d / %d"] = "Chargement des types de quêtes : %d / %d"
L["location: "] = "lieu : "
L["Look for "] = "Chercher "
L["low level"] = "bas niveau"
L["Low-level quests"] = "Quêtes de bas niveau"
L["Mailbox"] = "Boîte aux lettres"
L["Mailbox: "] = "Boîte aux lettres : "
L["Map drawing error: "] = "Erreur d'affichage sur la carte : "
L["Marks this step as done (already there, other way of travel…); the Objective button moves to " ..
  "the next step."] = "Marque cette étape comme faite (déjà sur place, autre moyen de transport…) ; le bouton " ..
  "Objectif passe à l'étape suivante."
L["Marks this step as done; the steps to come are planned again without this transport for the way " ..
  "to the next step."] =
  "Marque cette étape comme faite ; les étapes à venir sont recalculées sans ce transport pour " ..
  "aller à l'étape suivante."
L["Max elite quest level"] = "Niveau de quête élite max"
L["Max quest level"] = "Niveau de quête max"
L["Minimap icon"] = "Icône de la minimap"
L["Minimap icon hidden."] = "Icône de la minimap masquée."
L["Minimap icon shown."] = "Icône de la minimap affichée."
L["Mining"] = "Minage"
L["Missing prerequisites: "] = "Pré-requis manquants : "
L["Monsters per item (unknown drop rate)"] = "Monstres par objet (taux de drop inconnu)"
L["multiple spots (%d)"] = "spots multiples (%d)"
L["Nearest: %s (~%s)"] = "Le plus proche : %s (~%s)"
L["Neutral"] = "Neutre"
L["No data."] = "Aucune donnée."
L["needs %s"] = "nécessite %s"
L["no flight master recorded (open a flight map)"] = "aucun maître de vol enregistré (ouvre une carte de vol)"
L["no follow-up"] = "pas de suite"
L["No faster order found: the Roadbook stays as it is."] = "Aucun ordre plus rapide : le Roadbook reste tel quel."
L["No map found for this position."] = "Carte introuvable pour cette position."
L["no money"] = "pas d'argent"
L["No objective tracked · click to start"] = "Aucun objectif suivi · clic pour démarrer"
L["No quest available for this filter."] = "Aucune quête disponible pour ce filtre."
L["no quest giver of your faction"] = "aucun donneur de ta faction"
L["No quest matches the search or filters."] = "Aucune quête ne correspond à la recherche ou aux filtres."
L["No quest matches the search."] = "Aucune quête ne correspond à la recherche."
L["No quest of the list can be located."] = "Aucune quête de la liste ne peut être localisée."
L["No results for this search or these filters."] = "Aucun résultat pour cette recherche ou ces filtres."
L["No Roadbook. Fill the list with the \"Add\" button (or \"Add all\" on a category) of the Around " ..
  "me, Quest log and Available tabs. The Roadbook is computed at each change of the list: it does " ..
  "every quest of the list in the least time, and the Objective button follows it."] =
  "Aucun Roadbook. Remplis la liste avec le bouton \"Ajouter\" (ou \"Tout ajouter\" sur une " ..
  "catégorie) des onglets Autour de moi, Journal et Disponibles. Le Roadbook est calculé à chaque " ..
  "changement de la liste : il fait toutes les quêtes de la liste au plus vite, et le bouton Objectif le suit."
L["No Roadbook: no quest of the list can be planned (see below)."] =
  "Aucun Roadbook : aucune quête de la liste ne peut être planifiée (voir ci-dessous)."
L["No such place found."] = "Aucun lieu de ce type trouvé."
L["no turn-in NPC of your faction"] = "aucun PNJ de rendu de ta faction"
L["No usable quest found around you."] = "Aucune quête exploitable trouvée autour de toi."
L["no useful item"] = "aucun objet utile"
L["no XP"] = "aucune XP"
L["No zone"] = "Sans zone"
L["not for your class or race"] = "pas pour ta classe ou ta race"
L["Not here"] = "Pas ici"
L["not planned yet"] = "pas encore planifiée"
L["Not possible in combat, try again once out of combat."] = "Impossible en combat, réessaie une fois sorti du combat."
L["Nothing to do in the current zone."] = "Rien à faire dans la zone actuelle."
L["Nothing to do within this radius. Try a larger radius or \"Current zone\"."] =
  "Rien à faire dans ce rayon. Essaie un rayon plus grand ou « Zone actuelle »."
L["NPC of the other faction: "] = "PNJ de l'autre faction : "
L["object: "] = "objet : "
L["Objective"] = "Objectif"
L["objective"] = "objectif"
L["Objective completed"] = "Objectif terminé"
L["Objective: "] = "Objectif : "
L["Objectives not completed yet: "] = "Objectifs pas encore remplis : "
L["On, as soon as the Roadbook exists: the Objective button, the map pin and the watched quest " ..
  "follow it. Off: paused until turned on again, even after a change of the list; the Roadbook is " ..
  "only computed again by the Recompute icon or a change of its list (greyed steps). Turning it on " ..
  "computes the steps to come again."] =
  "Activé, dès que le Roadbook existe : le bouton Objectif, le repère sur la carte et la quête " ..
  "suivie le suivent. Désactivé : en pause jusqu'à la réactivation, même après une " ..
  "modification de la liste ; le Roadbook n'est recalculé que par l'icône Recalculer ou une " ..
  "modification de sa liste (étapes grisées). Réactiver le suivi recalcule les étapes à venir."
L["OpenMap is not loaded."] = "OpenMap n'est pas chargé."
L["OpenMap version not supported (data changed: "] = "Version d'OpenMap non prise en charge (données modifiées : "
L["opens a chain"] = "ouvre une suite"
L["Opens the quest in the quest log beside the map."] = "Ouvre la quête dans le journal à côté de la carte."
L["order of the prerequisites not respected"] = "ordre des prérequis non respecté"
L["order rules cannot be met"] = "règles d'ordre impossibles à respecter"
L["Other"] = "Autre"
L["other continent: no known route (open a flight master's map to record it)"] =
  "autre continent : aucun trajet connu (ouvre la carte d'un maître de vol pour l'enregistrer)"
L["Pick it up again"] = "La reprendre"
L["pick up"] = "prendre"
L["Pick up from "] = "Prendre auprès de "
L["pick up the quest"] = "prendre la quête"
L["Pin"] = "Repère"
L["Pin: "] = "Repère : "
L["Plans the steps to come again from where you are: the steps done and the tracking are kept."] =
  "Planifie à nouveau les étapes à venir depuis ta position : les étapes faites et le suivi sont conservés."
L["Position or hearthstone / teleport cooldowns changed: the steps to come are updated. "] =
  "Position ou délais de la pierre de foyer / des téléportations changés : les étapes à venir " ..
  "sont mises à jour. "
L["possible place %d/%d"] = "lieu possible %d/%d"
L["Possible rewards: "] = "Récompenses possibles : "
L["prerequisite of \"%s\""] = "prérequis de \"%s\""
L["Profession"] = "Métier"
L["profession"] = "métier"
L["Professions"] = "Métiers"
L["PvP"] = "JcJ"
L["PvP: "] = "JcJ : "
L["quest"] = "quête"
L["Quest abandoned, out of the Roadbook list until you answer: "] =
  "Quête abandonnée, hors de la liste du Roadbook jusqu'à ta réponse : "
L["Quest abandoned, to pick up again: "] = "Quête abandonnée, à reprendre : "
L["Quest already done: "] = "Quête déjà faite : "
L["Quest giver found: "] = "Donneur de quête trouvé : "
L["quest giver not located"] = "donneur de quête non localisé"
L["Quest log"] = "Journal"
L["Quest log - %s (%s level %s) - %s - %s - %d quests"] = "Journal de quêtes - %s (%s niv. %s) - %s - %s - %d quêtes"
L["Quest picked up"] = "Quête prise"
L["Quest turned in"] = "Quête rendue"
L["QuestieDB data in doubt: "] = "données QuestieDB douteuses : "
L["QuestieDB found but incompatible: "] = "QuestieDB présent mais incompatible : "
L["QuestieDB is not loaded."] = "QuestieDB n'est pas chargé."
L["Quests"] = "Quêtes"
L["Quests in progress"] = "Quêtes en cours"
L["Quests of the list: "] = "Quêtes de la liste : "
L["Quests:"] = "Quêtes :"
L["Quests: "] = "Quêtes : "
L["Radius:"] = "Rayon :"
L["Raid"] = "Raid"
L["raid: "] = "raid : "
L["Raise the %s skill to level %d"] = "Monter la compétence %s au niveau %d"
L["raise the skill"] = "monter la compétence"
L["ready"] = "prête"
L["ready to cast"] = "disponible"
L["ready to turn in"] = "prête à rendre"
L["Reason: "] = "Raison : "
L["Recompute"] = "Recalculer"
L["Recompute requested. "] = "Recalcul demandé. "
L["Recomputing…"] = "Recalcul en cours…"
L["Recomputing… the Roadbook cannot be changed"] = "Recalcul en cours… le Roadbook ne peut pas être modifié"
L["Reload"] = "Recharger"
L["Remove"] = "Retirer"
L["Remove \"%s\" from the list?\n\nThe prerequisite quests added only for it leave too, and the " ..
  "steps to come of the Roadbook are computed again (the steps done stay)."] =
  "Retirer \"%s\" de la liste ?\n\nLes quêtes prérequises ajoutées seulement pour elle partent " ..
  "aussi, et les étapes à venir du Roadbook sont recalculées (les étapes faites restent)."
L["Remove all"] = "Tout retirer"
L["Remove every quest of this category from the Roadbook list"] =
  "Retirer toutes les quêtes de cette catégorie de la liste du Roadbook"
L["Remove from the list"] = "Retirer de la liste"
L["Remove from the Roadbook list"] = "Retirer de la liste du Roadbook"
L["Remove the quest"] = "Retirer la quête"
L["Removed from the Roadbook list: "] = "Retirée de la liste du Roadbook : "
L["Removes the quest from the list (with the prerequisites added only for it); the steps to come of " ..
  "the Roadbook are computed again."] =
  "Retire la quête de la liste (avec les prérequis ajoutés seulement pour elle) ; les étapes à " ..
  "venir du Roadbook sont recalculées."
L["Repair"] = "Réparation"
L["Repair: "] = "Réparer : "
L["repeatable"] = "répétable"
L["Reputation"] = "Réputation"
L["Reputation: "] = "Réputation : "
L["requires level "] = "requiert le niveau "
L["Revered"] = "Révéré"
L["Riding"] = "Monte"
L["right here"] = "sur place"
L["Right-click: actions of the step"] = "Clic droit : actions de l'étape"
L["Right-click: the steps"] = "Clic droit : les étapes"
L["Roadbook"] = "Roadbook"
L["Roadbook computed."] = "Roadbook calculé."
L["Roadbook emptied."] = "Roadbook vidé."
L["Roadbook finished: add quests to the list to extend it, or delete it."] =
  "Roadbook terminé : ajoute des quêtes à la liste pour le prolonger, ou supprime-le."
L["Roadbook finished: every quest of the list is done."] =
  "Roadbook terminé : toutes les quêtes de la liste sont faites."
L["Roadbook list"] = "Liste du Roadbook"
L["Roadbook list: the quests the Roadbook does, along the fastest route."] =
  "Liste du Roadbook : les quêtes que fait le Roadbook, par le chemin le plus rapide."
L["Roadbook resumed: the steps to come are computed again. "] =
  "Reprise du Roadbook : les étapes à venir sont recalculées. "
L["Roadbook settings"] = "Réglages du Roadbook"
L["Roadbook step"] = "Étape du Roadbook"
L["Roadbook step %d"] = "Étape %d du Roadbook"
L["Roadbook step done"] = "Étape du Roadbook faite"
L["Roadbook update error: "] = "Erreur de mise à jour du Roadbook : "
L["Route: "] = "Trajet : "
L["s"] = " pa"
L["saves ~"] = "gain ~"
L["Scanning available quests: \"Available quests\" will fill in."] =
  "Analyse des quêtes disponibles en cours : « Quêtes disponibles » va se compléter."
L["Scanning the QuestieDB database…"] = "Analyse de la base QuestieDB en cours…"
L["Search…"] = "Rechercher…"
L["Sell and buy: "] = "Vendre et acheter : "
L["Service cancelled. "] = "Service annulé. "
L["Service done"] = "Service rendu"
L["Session trace off (/fqp trace on to record)."] = "Trace de session désactivée (/fqp trace on pour enregistrer)."
L["Session trace off."] = "Trace de session désactivée."
L["Session trace on."] = "Trace de session activée."
L["Session trace: %d entries now (maximum %d), %d in the previous one; the last 20:"] =
  "Trace de session : %d entrées en cours (maximum %d), %d dans la précédente ; les 20 dernières :"
L["Session traces emptied."] = "Traces de session vidées."
L["Settings are saved. They apply to the next Roadbook computation; \"Defaults\" resets the " ..
  "difficulty and the estimates."] =
  "Les réglages sont enregistrés. Ils s'appliquent au prochain calcul du Roadbook ; \"Valeurs par " ..
  "défaut\" réinitialise la difficulté et les estimations."
L["Shift-drag: move"] = "Maj-glisser : déplacer"
L["Show"] = "Afficher"
L["Show objective"] = "Afficher l'objectif"
L["Show the quest"] = "Voir la quête"
L["Show:"] = "Afficher :"
L["Shows or hides the information at the top of the panel (quests, steps, XP, travel, warnings)."] =
  "Affiche ou masque les informations en haut du panneau (quêtes, étapes, XP, voyage, alertes)."
L["skill %d/%d"] = "compétence %d/%d"
L["Skill level reached"] = "Niveau de compétence atteint"
L["Skinning"] = "Dépeçage"
L["Skip"] = "Passer"
L["Slaying"] = "Élimination"
L["spot of %d monsters"] = "spot de %d monstres"
L["started by an item (%s): the giver listed may not give it"] =
  "lancée par un objet (%s) : le donneur indiqué ne la donne peut-être pas"
L["Stay close to "] = "Reste près de "
L["Stay close to %s, then turn in to %s"] = "Reste près de %s, puis rends la quête à %s"
L["Step done ahead: "] = "Étape faite en avance : "
L["Step skipped: "] = "Étape passée : "
L["Tailoring"] = "Couture"
L["Take the "] = "Prendre le "
L["Take the flight"] = "Prendre le vol"
L["Talk"] = "Discussion"
L["Talk to "] = "Parler à "
L["teleport"] = "téléportation"
L["Teleport done"] = "Téléportation faite"
L["teleports: %d rune(s)"] = "téléportations : %d rune(s)"
L["Test bench capture done: %d quests, %d map cells. Type /reload to write it to the file."] =
  "Capture du banc d'essai terminée : %d quêtes, %d cases de carte. Tape /reload pour l'écrire " ..
  "dans le fichier."
L["Text already selected: Ctrl+C to copy, Escape to close."] =
  "Texte déjà sélectionné : Ctrl+C pour copier, Échap pour fermer."
L["The list is empty: add quests with the \"Add\" button of the other tabs."] =
  "La liste est vide : ajoute des quêtes avec le bouton \"Ajouter\" des autres onglets."
L["the NPC"] = "le PNJ"
L["The quest giver is not at this place: the step is marked done and the Objective button moves to " ..
  "the next place to check."] =
  "Le donneur de quête n'est pas à cet endroit : l'étape est marquée faite et le bouton Objectif " ..
  "passe au lieu suivant à vérifier."
L["The Roadbook is being computed: it can be changed when it is ready."] =
  "Le Roadbook est en cours de calcul : il pourra être modifié quand il sera prêt."
L["The Roadbook is being computed: its list can be changed when it is ready."] =
  "Le Roadbook est en cours de calcul : sa liste pourra être modifiée quand il sera prêt."
L["The Roadbook is empty: no step to follow."] = "Le Roadbook est vide : aucune étape à suivre."
L["The Roadbook will be computed when your position is known again."] =
  "Le Roadbook sera calculé dès que votre position sera de nouveau connue."
L["The scan of the available quests failed."] = "Le scan des quêtes disponibles a échoué."
L["The session trace is %s full.\n\nReload the interface to write it to disk: a new trace then " ..
  "starts and this one is kept as the previous one. Past its maximum, its oldest entries are dropped."] =
  "La trace de session est pleine à %s.\n\nRecharge l'interface pour l'écrire sur le disque : une nouvelle " ..
  "trace commence alors et celle-ci est gardée comme précédente. Au-delà de son maximum, ses entrées les plus " ..
  "anciennes sont supprimées."
L["This client cannot place a pin here (%s)."] = "Ce client ne permet pas de poser un repère ici (%s)."
L["This quest only"] = "Cette quête seule"
L["This Roadbook has no step: add quests to its list."] =
  "Ce Roadbook n'a aucune étape : ajoute des quêtes à sa liste."
L["Time estimates"] = "Estimation du temps"
L["Time in a dungeon (Roadbook list)"] = "Temps dans un donjon (liste du Roadbook)"
L["Time per elite monster"] = "Temps par monstre élite"
L["Time per monster"] = "Temps par monstre"
L["Time per skill point"] = "Temps par point de compétence"
L["To abandon"] = "À abandonner"
L["To pick up"] = "À prendre"
L["to pick up"] = "à prendre"
L["To turn in"] = "À rendre"
L["Too many expanded lines: collapse some categories, pick a narrower filter or search."] =
  "Trop de lignes dépliées : replie des catégories, choisis un filtre plus précis ou fais une recherche."
L["Tracked"] = "Suivie"
L["Tracking"] = "Suivi"
L["Tracking on."] = "Suivi activé."
L["Tracking on: the steps to come are computed again. "] = "Suivi activé : les étapes à venir sont recalculées. "
L["Tracking paused: until you turn it on again, the Roadbook is only computed again by the Recompute " ..
  "icon or a change of its list."] =
  "Suivi en pause : tant que tu ne le réactives pas, le Roadbook n'est recalculé que par l'icône " ..
  "Recalculer ou une modification de sa liste."
L["Train with "] = "S'entraîner auprès de "
L["Train: "] = "S'entraîner : "
L["trainer not located"] = "maître de métier non localisé"
L["Transport"] = "Transport"
L["transport"] = "transport"
L["Transport skipped: the Roadbook is adapted without it. "] = "Transport passé : le Roadbook est adapté sans lui. "
L["turn in"] = "rendre"
L["turn in the quest"] = "rendre la quête"
L["Turn in to "] = "Rendre à "
L["Turn in to: "] = "Rendre à : "
L["Turn OpenMap's map on to see the Roadbook on it."] = "Active la carte d'OpenMap pour y voir le Roadbook."
L["turn-in NPC not located"] = "PNJ de rendu non localisé"
L["Turned in"] = "Rendues"
L["turned in"] = "rendue"
L["Unable to convert QuestieDB positions to this client's map."] =
  "Impossible de convertir les positions QuestieDB sur la carte de ce client."
L["Unable to read the QuestieDB quest list."] = "Impossible de lire la liste des quêtes de QuestieDB."
L["Unfriendly"] = "Inamical"
L["Unknown position (in an instance or map unavailable)."] = "Position inconnue (en instance ou carte indisponible)."
L["Unknown position for \"%s\"."] = "Position inconnue pour « %s »."
L["Use class teleports"] = "Téléportations de classe"
L["Use the hearthstone"] = "Utiliser la pierre de foyer"
L["used afterwards by the route"] = "utilisé ensuite par la route"
L["Vendor"] = "Marchand"
L["walk %.0f m"] = "à pied %.0f m"
L["walk to %s (%.0f m)"] = "à pied jusqu'à %s (%.0f m)"
L["Warning: the QuestieDB data of these quests contradict each other: "] =
  "Attention : les données QuestieDB de ces quêtes se contredisent : "
L["Warning: this quest is not for your class or race."] =
  "Attention : cette quête n'est pas pour ta classe ou ta race."
L["weekly"] = "hebdo"
L["Whole chain"] = "Toute la suite"
L["Whole Roadbook on the map"] = "Roadbook entier sur la carte"
L["Within %d m"] = "Dans un rayon de %d m"
L["Wrong destination: %s instead of %s. The route will be computed again on landing."] =
  "Mauvaise destination : %s au lieu de %s. Le trajet sera recalculé à l'atterrissage."
L["Wrong destination: new route. "] = "Mauvaise destination : nouveau trajet. "
L["Yes"] = "Oui"
L["You abandoned \"%s\".\n\nRemove it from the list, or keep it and pick it up again? The steps to " ..
  "come of the Roadbook are computed again (the steps done stay)."] =
  "Tu as abandonné \"%s\".\n\nLa retirer de la liste, ou la garder et la reprendre ? Les étapes à " ..
  "venir du Roadbook sont recalculées (les étapes faites restent)."
L["Your quest log is empty."] = "Ton journal de quêtes est vide."
L["zeppelin"] = "zeppelin"
L["Zone "] = "Zone "
L["Zone pass learned: %s - %s."] = "Passage entre zones appris : %s - %s."
L["Zone passes from QuestieDB's patrols unavailable: "] = "Passages issus des rondes de QuestieDB indisponibles : "
L["Zone passes: %d learned on foot, %d in all."] = "Passages entre zones : %d appris à pied, %d en tout."
L["|cffff6060Error while updating the window|r (copy it to report it):\n"] =
  "|cffff6060Erreur pendant la mise à jour de la fenêtre|r (copie-la pour la signaler) :\n"
L["|cffff6060Error while validating the checkpoint|r (copy it to report it):\n"] =
  "|cffff6060Erreur pendant la validation du checkpoint|r (copie-la pour la signaler) :\n"
L["|cffff6060Error|r (copy it to report it):\n"] = "|cffff6060Erreur|r (copie-la pour la signaler) :\n"
L["|cffff6060Roadbook computation error|r: "] = "|cffff6060Erreur du calcul du Roadbook|r : "
L["|cffff6060The game did not take the abandon into account.|r Abandon it from the quest log (L)."] =
  "|cffff6060L'abandon n'a pas été pris en compte par le jeu.|r Abandonne-la depuis le journal de quêtes (L)."
L["|cffffff00Click|r: Roadbook / close the window"] = "|cffffff00Clic|r : Roadbook / fermer la fenêtre"
L["|cffffff00Drag|r: move the icon"] = "|cffffff00Glisser|r : déplacer l'icône"
L["|cffffff00Right-click|r: settings"] = "|cffffff00Clic droit|r : réglages"
