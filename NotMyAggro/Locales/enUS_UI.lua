-- Not My Aggro : traductions anglaises (options, minimap, commandes)
local ADDON, ns = ...
local EN = ns.L_EN

-- fenêtre : barres du haut et du bas
EN["Activé"] = "Enabled"
EN["Bouton minimap"] = "Minimap button"
EN["Réinitialiser"] = "Reset"
EN["Réglages remis à zéro."] = "Settings reset."
EN["Clique encore une fois pour tout remettre à zéro."] = "Click again to reset everything."
EN["Mode test"] = "Test mode"
EN["Mode test : ON"] = "Test mode: ON"
EN["Mode test : OFF"] = "Test mode: OFF"
EN["Affiche de fausses valeurs, marquées TEST, sur les nameplates ennemies visibles. Hors combat seulement."] =
    "Shows fake values, marked TEST, on visible enemy nameplates. Out of combat only."
EN["Langue : %s"] = "Language: %s"
EN["Langue enregistrée : tape /reload pour l'appliquer."] = "Language saved: type /reload to apply it."
EN["APERÇU"] = "PREVIEW"

-- colonne gauche
EN["AFFICHAGE"] = "DISPLAY"
EN["Visuel"] = "Visual"
EN["Numérique"] = "Numeric"
EN["Les deux"] = "Both"
EN["STYLE VISUEL"] = "VISUAL STYLE"
EN["Barre"] = "Bar"
EN["Lueur"] = "Glow"
EN["POSITION AUTOUR DE LA BARRE DE VIE"] = "POSITION AROUND THE HEALTH BAR"
EN["Haut"] = "Top"
EN["Bas"] = "Bottom"
EN["Gauche"] = "Left"
EN["Droite"] = "Right"
EN["DÉCALAGE  (MAJ + CLIC = 1 PX)"] = "OFFSET  (SHIFT + CLICK = 1 PX)"
EN["DIMENSIONS"] = "SIZES"
EN["Largeur"] = "Width"
EN["Hauteur"] = "Height"
EN["Épaisseur de la lueur"] = "Glow thickness"
EN["Taille du texte"] = "Text size"
EN["Opacité"] = "Opacity"
EN["Auto"] = "Auto"

-- colonne droite
EN["MODE DE JEU  (CE PERSONNAGE)"] = "PLAY MODE  (THIS CHARACTER)"
EN["DPS / Soigneur"] = "DPS / Healer"
EN["Tank"] = "Tank"
EN["Avoir l'aggro est bon signe : %sje la tiens|r, %sje la perds|r, %sje ne l'ai pas|r."] =
    "Having aggro is good: %sI hold it|r, %sI am losing it|r, %sI do not have it|r."
EN["Avoir l'aggro est mauvais signe : %selle est basse|r, %sje vais la prendre|r, %sje l'ai|r."] =
    "Having aggro is bad: %sit is low|r, %sI am about to pull|r, %sI have it|r."
EN["Poursuivant le plus proche (mode tank)"] = "Closest chaser (tank mode)"
EN["Quand tu as l'aggro, affiche le pourcentage du joueur le plus près de te la prendre."] =
    "When you have aggro, shows the percentage of the player closest to taking it from you."
EN["Signaler « pas sur le tank » (mode DPS)"] = "Flag \"not on tank\" (DPS mode)"
EN["Colore un monstre qui attaque un membre du groupe au lieu du tank. Les rôles du groupe doivent être attribués."] =
    "Colors a monster attacking a group member instead of the tank. Group roles must be assigned."
EN["QUAND"] = "WHEN"
EN["En groupe"] = "In a group"
EN["Toujours"] = "Always"
EN["Cible seulement"] = "Target only"
EN["AVERTIR À PARTIR DE (%)"] = "WARN FROM (%)"
EN["Sur ta cible, le seuil porte sur le pourcentage exact. Sur les autres monstres, le jeu cache ce chiffre aux addons : au seuil, seule la barre change de couleur, sur toute sa longueur ; le texte et la lueur attendent que ta menace dépasse celle du tank. En mode tank, le seuil porte sur le poursuivant de ta cible, s'il est affiché ; ailleurs, l'addon suit le signal du jeu."] =
    "On your target, the threshold uses the exact percentage. On other monsters, the game hides that number from addons: at the threshold, only the bar changes color, over its full length; the text and the glow wait until your threat exceeds the tank's. In tank mode, the threshold applies to your target's closest chaser, if shown; elsewhere, the addon follows the game's own signal."
EN["COULEURS  (CLIC POUR CHANGER)"] = "COLORS  (CLICK TO CHANGE)"
EN["Tout va bien"] = "All good"
EN["Attention"] = "Warning"
EN["Problème"] = "Problem"
EN["Autre tank"] = "Other tank"
EN["Pas sur le tank"] = "Not on tank"                     -- même texte que dans enUS_Plates (clé partagée)
EN["Inverser bon / mauvais"] = "Swap good / bad"

-- minimap
EN["Affichage : %s"] = "Display: %s"
EN["Addon désactivé"] = "Addon disabled"
EN["Clic gauche : options"] = "Left click: options"
EN["Clic droit : affichage suivant"] = "Right click: next display"
EN["Glisser : déplacer le bouton"] = "Drag: move the button"

-- commandes
EN["commandes :"] = "commands:"
EN["visuel, chiffres, deux"] = "visual, numeric, both"     -- les mots français marchent aussi, et inversement
EN["groupe, toujours"] = "group, always"
EN["cible"] = "target"
EN["ouvrir les options"] = "open the options"
EN["choisir l'affichage"] = "choose the display"
EN["mode de jeu de ce personnage"] = "play mode of this character"
EN["quand afficher"] = "when to show"
EN["cible seulement, oui ou non"] = "target only, yes or no"
EN["fausses valeurs sur les nameplates, oui ou non"] = "fake values on nameplates, yes or no"
EN["activer ou désactiver"] = "enable or disable"
EN["relevé de test : oui ou non, résumé, effacer"] = "test log: yes or no, summary, clear"
EN["remettre les réglages à zéro"] = "reset the settings"
EN["mode tank pour ce personnage."] = "tank mode for this character."
EN["mode DPS / soigneur pour ce personnage."] = "DPS / healer mode for this character."
EN["affiché toujours, même en solo."] = "always shown, even solo."
EN["affiché en groupe seulement."] = "shown in a group only."
EN["affiché sur ta cible seulement."] = "shown on your target only."
EN["affiché sur tous les ennemis."] = "shown on all enemies."
EN["activé."] = "enabled."
EN["désactivé."] = "disabled."
EN["Les réglages sont dans la fenêtre de l'addon (/nma)."] = "The settings are in the addon's own window (/nma)."
EN["Ouvrir les options"] = "Open the options"
