-- Do I Get Scammed? : traductions anglaises (Core, Gear). Clé = texte français.
local _, ns = ...
local E = ns.L_EN

-- choix (D.CHOICE_LABEL)
E["Passer"] = "Pass"
E["Besoin"] = "Need"
E["Cupidité"] = "Greed"
E["Désenchantement"] = "Disenchant"

-- Core.lua
E["Erreur de la fenêtre, retour à celle du jeu : "] = "Window error, falling back to the game's roll window: "
E["Erreur dans un module (%s) : "] = "Error in a module (%s): "
E["Jets de test lancés (20 s, 2 objets). Les boutons ne lancent rien de réel."] = "Test rolls started (20 s, 2 items). The buttons don't roll anything for real."
E["Étoffe de lin"] = "Linen Cloth"

-- D:SuspectReasons (clés renvoyées, traduites par l'appelant)
E["Besoin sur un composant ou matériau d'artisanat"] = "Need on a reagent or crafting material"
E["Besoin sur une recette"] = "Need on a recipe"
E["Besoin sur un objet que sa classe ne peut pas utiliser"] = "Need on an item their class can't use"
E["Besoin alors que son équipement actuel est de meilleur niveau"] = "Need although their current gear has a higher item level"
