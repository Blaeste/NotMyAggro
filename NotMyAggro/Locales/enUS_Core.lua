-- Traductions anglaises : Threat.lua et Diag.lua
local _, ns = ...
local EN = ns.L_EN

EN["Relevé de menace activé : il se remplit tout seul en combat."] = "Threat log on: it fills itself during combat."
EN["Relevé de menace désactivé."] = "Threat log off."
EN["Relevé de menace effacé."] = "Threat log cleared."
EN["Relevé de menace"] = "Threat log"
EN["oui"] = "yes"
EN["non"] = "no"
EN["Rien de mesuré pour l'instant : fais un combat, puis recommence."] = "Nothing measured yet: fight something, then try again."
EN["état : lisible %d, secret %d, vide %d, erreur %d"] = "state: readable %d, secret %d, empty %d, error %d"
EN["pourcentage : lisible %d, secret %d, vide %d, erreur %d"] = "percentage: readable %d, secret %d, empty %d, error %d"
EN["... et %d autres situations"] = "... and %d more situations"
EN["Affichage d'une valeur secrète : barre %s, texte %s"] = "Displaying a secret value: bar %s, text %s"
EN["pas encore essayé"] = "not tried yet"
EN["Autres tanks reconnus dans le groupe : %d"] = "Other tanks found in the group: %d"
EN["Couleurs apparues : %s"] = "Colors shown: %s"
EN["(rôles en partie illisibles)"] = "(some roles unreadable)"
EN["Le détail est écrit dans NotMyAggroDB après un /reload."] = "Full details are saved to NotMyAggroDB after a /reload."

-- /nma status : remarques
EN["Boss seulement : certains boss de donjon sont de simples élites pour le jeu, ils ne sont alors pas reconnus."] =
    "Bosses only: the game treats some dungeon bosses as plain elites, so they are not recognized."
EN["Aucun autre tank reconnu dans le raid : ses monstres s'affichent comme perdus. Donne-lui le rôle de tank ou de tank principal."] =
    "No other tank found in the raid: their monsters show as lost. Give them the tank or main tank role."
EN["Aucun tank déclaré dans le groupe : « pas sur le tank » ne peut pas s'afficher."] =
    "No tank role in the group: \"not on tank\" cannot be shown."
EN["Des rôles sont illisibles : « pas sur le tank » est coupé pour ne pas se tromper."] =
    "Some roles cannot be read: \"not on tank\" is off to avoid mistakes."
EN["En raid, « pas sur le tank » n'est vérifié que sur ta cible."] =
    "In a raid, \"not on tank\" is only checked on your target."
