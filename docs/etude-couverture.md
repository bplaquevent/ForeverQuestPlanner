# Étude : détecter ce que les tests ne vérifient pas (29/11/2026)

## Décision (29/11/2026)
**Option A : pas de test par mutation** (la recommandation ci-dessous, B, n'est pas retenue). La couverture des lignes reste un filet de sécurité et la preuve vient des règles validées et de leurs exemples ; les angles morts décrits ici sont acceptés. **luacheck est ajouté** (`.luacheckrc`, paquet Debian `lua-check` 1.2.0).

## Conclusion
- **Couverture des branches en Lua 5.1 :** je n'ai trouvé aucun outil qui réponde au besoin.
- **Test par mutation :** **Universal Mutator** a détecté nos quatre pièges, sans fausse alerte sur le témoin. Mais il n'est pas conçu pour Lua : tel quel, il **ignore une partie du fichier sans le dire**. Il n'est utilisable qu'avec un script d'adaptation à nous.

## Le point de départ
Exemple piégé : une branche d'une ligne jamais prise ; un cas de `a and b or c` non testé ; un résultat jamais vérifié ; une limite non testée (`>=` pour `>`).
**Avec des tests faibles qui laissent passer les quatre pièges, luacov affiche 100 %** (11 lignes sur 11).

## Les candidats

| Outil | Verdict | Comment il est établi |
|---|---|---|
| Paquet Debian de couverture des branches ou de mutation pour Lua | aucun trouvé | `apt-cache search` (archive du 23/11 de l'image de test) |
| [cluacov officiel](https://github.com/lunarmodules/cluacov) | ne mesure pas les branches : il améliore la précision des lignes | README et liste des sources lus |
| [Dérivé yeshan333/cluacov](https://github.com/yeshan333/cluacov) | écarté. En 5.1, approximation par ligne ; d'après son README, elle écarte les branches qu'une ligne ne permet pas de distinguer et ne voit pas les conditions composées. La mesure exacte exige Lua 5.4 ou LuaJIT | README et `branchfilter.lua` lus ; **non exécuté** |
| [luamut](https://luarocks.org/modules/ligurio/luamut) | **non évaluable** : le dépôt que déclare sa fiche (`github.com/ligurio/luamut`) répond « introuvable » | constaté ; LuaRocks non utilisé pour installer |
| Script `test_mutants.sh.lua` de [Prosody](https://prosody.im/doc/developers/mutation_testing) (13.0.7) | ne fonctionne pas tel quel en 5.1 : il utilise `package.searchpath` et `package.searchers`, absents ; il exige aussi `ltokenp`. Il ne modifie ni les comparaisons ni les décimaux | script lu ; absence des deux fonctions constatée en 5.1 ; script non exécuté |
| [Universal Mutator](https://github.com/agroce/universalmutator) (commit `fec4223`) | fonctionne avec adaptation | **exécuté** |

La recherche d’autres outils (moteur de recherche et GitHub) n'a rien ajouté. Elle n'est pas exhaustive.

## Universal Mutator

### Défauts rencontrés
| Défaut | Contournement essayé |
|---|---|
| **Après un `/*` (ici dans un commentaire), plus rien n'est muté, sans avertissement.** Sur `tools/check_solver.lua` : 17 mutants, tous sur le commentaire de la ligne 1 | masquer `/*` pendant la génération, puis le rétablir. Résultat : 1088 mutants |
| Plante si le premier argument est un fichier de règles et que l'extension est `.lua` | indiquer le langage `none` avant le fichier |
| L'option `--cmd`, qui écarte les mutants invalides, plante | `--noCheck`, puis tri par `luac5.1 -p` |
| Mute les commentaires | écarter tout mutant dont le **code compilé** (`luac5.1 -s`) est identique à l'original |
| Règles génériques sans `and`, `or`, `not`, `~=` | un fichier de six règles à nous (`and`, `or`, `not`, `~=`, `true`, `false`). Sur l'exemple, 74 mutants sans lui, 76 avec |

### Résultats avec les contournements
| Cible | Mutants générés / utiles | Survivants | Durée des tests |
|---|---|---|---|
| Piège, tests faibles | 76 / 32 | **24 : les quatre pièges sont signalés** | environ 1 s |
| Piège, tests complets (témoin) | 76 / 32 | **0** | moins de 1 s |
| `tools/check_solver.lua`, non modifié (21 tests) | 1088 / 344 (625 invalides, 119 sans effet) | 40, les mêmes à la seconde exécution | 8 à 9 s |

La durée ne compte pas la génération des mutants. Elle vaut pour des tests très rapides : elle croît avec le nombre de mutants et la durée des tests.

### Ce qu'il a trouvé dans nos propres tests
Les 40 survivants ne sont pas tous examinés. On y trouve :
- **de vraies lacunes :** la case `[X]` en majuscule n'est jamais testée ; aucun test ne vérifie qu'un fichier qui n'est pas un test est ignoré ;
- **des mutants sans effet utile :** inverser l'ordre de `describe` et `it` dans une liste ;
- **du code hors de portée des tests :** la ligne qui lance le script en ligne de commande.

Chaque survivant demande donc un jugement. Un contrôle qui exigerait zéro survivant aurait besoin d'une liste d'exceptions justifiées.

### Fiabilité (principe 5)
Licence Apache 2.0 ; 173 étoiles, 50 dérivés, dernier commit le 20/05/2026, 6 tickets ouverts. Python, avec `python3`, `python3-levenshtein` et `python3-tabulate`, installés depuis « main » sans `pip`. **Lecture partielle du code** (1239 lignes dans les trois fichiers Python principaux) : imports, lancements de commandes, choix du langage. Les commandes vues sont celles qu'on lui passe ; il a été exécuté sans réseau.

## Ce qui reste indétectable, même avec la mutation
- Une règle **oubliée** dans le code.
- Un résultat attendu **faux** : seul l'exemple que vous validez le garantit.
- Les erreurs qu'aucune modification essayée ne reproduit.
- Une zone que l'outil ignorerait pour une raison encore inconnue. Un script d'adaptation doit donc signaler les lignes de code sans aucun mutant.

## Choix possibles

| Option | Contenu |
|---|---|
| A | Rien de plus : couverture des lignes et exemples par cas |
| **B (recommandée)** | Universal Mutator, à un commit fixé, avec notre script d'adaptation, lancé avant de déclarer un module terminé |
| C | Notre propre outil de mutation, en Lua |

| Principe | A | B | C |
|---|---|---|---|
| 5. Réutiliser un composant fiable | rien à évaluer | réutilisation ; outil actif, **mais non conçu pour Lua** et défaillant sur plusieurs points | non |
| 6. Une responsabilité par élément | oui | oui : outil de mutation et adaptation séparés | à concevoir |
| 7. Pas de duplication | oui | oui | réécrit ce qui existe en partie |
| 8. Simplicité | **la plus simple** | Python dans l'image et un script d'environ 40 lignes | le plus de code à maintenir, avec un découpage fiable du code Lua |
| 11. Pratiques du projet | oui | ajoute Python à l'image de test | tout en Lua |
| Besoin (détecter les oublis) | **non couvert** | couvert sur nos essais | selon ce que nous écririons |

Les principes 2 à 4, 9 et 10 ne les départagent pas. Pour le 1 (OWASP), B et C gardent les protections de `tools/test.sh`.

**Coût de C**, estimation grossière et non vérifiée : 150 à 300 lignes avec leurs tests.

**Mise en œuvre de B :** Universal Mutator récupéré à son commit dans l'image, comme luacov ; paquets Python à version fixée ; script testé ; signalement des lignes sans mutant. **Au début, un rapport et non un contrôle bloquant** : chaque survivant reçoit un test ou une justification.

## Reproduire
Les essais sont dans le dossier temporaire de la session, non conservé : exemple piégé, deux jeux de tests, fichier de règles et scripts `try.sh` / `try2.sh`. Chaque essai tourne dans une image jetable (image de test, plus Python 3.13.5, `python3-levenshtein` 0.27.1 et `python3-tabulate` 0.9.0), sans réseau ni root, avec les limites de `tools/test.sh`. Seuls le dossier d'essai et l'outil sont montés ; le code réel testé est une copie de quatre fichiers sans données personnelles.

Commande de l'outil : `python3 -m universalmutator.genmutants <fichier> none lua.rules --mutantDir m --noCheck`, avec `PYTHONPATH` sur sa source.
