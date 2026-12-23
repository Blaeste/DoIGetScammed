-- Do I Get Scammed? : traductions anglaises (Alerts, RateMe, Options). Clé = texte français.
-- (Les raisons de « Besoin suspect » sont dans enUS_Core.lua, avec D:SuspectReasons.)
local _, ns = ...
local E = ns.L_EN

-- Options.lua (commandes)
E["/digs : ouvrir/fermer la fenêtre"] = "/digs: open/close the window"
E["/digs test : faux jet de dés pour essayer"] = "/digs test: fake loot roll to try it out"
E["/digs alerte : alerte « Besoin suspect » d'essai (toast + son)"] = "/digs alert: test \"suspicious Need\" alert (toast + sound)"
E["/digs options : panneau d'options"] = "/digs options: options panel"
E["/digs jeu : remettre ou cacher la fenêtre de jet du jeu"] = "/digs game: bring back or hide the game's roll window"
E["/digs lang auto|fr|en  -  /digs scale 0.6-1.5  -  /digs opacity 0-100  -  /digs autohide <secondes> (0 = jamais)  -  /digs reset"] = "/digs lang auto|fr|en  -  /digs scale 0.6-1.5  -  /digs opacity 0-100  -  /digs autohide <seconds> (0 = never)  -  /digs reset"
E["/scam fait la même chose que /digs."] = "/scam does the same as /digs."
E["La fenêtre de jet du jeu est cachée (remplacée par celle-ci)."] = "The game's roll window is hidden (replaced by this one)."
E["La fenêtre de jet du jeu est de retour."] = "The game's roll window is back."
E["Langue enregistrée : tape /reload pour l'appliquer."] = "Language saved: type /reload to apply it."
E["Fermeture automatique : "] = "Auto-close: "
E["jamais"] = "never"
E["Panneau d'options introuvable sur ce client."] = "Options panel not found on this client."

-- Options.lua (panneau)
E["Remplace la fenêtre de jet de dés et montre les choix de tout le groupe."] = "Replaces the loot roll window and shows the whole group's rolls."
E["Fenêtre de jet"] = "Roll window"
E["Remplacer la fenêtre de jet du jeu"] = "Replace the game's roll window"
E["Décoché : la fenêtre du jeu revient (celle-ci reste disponible avec /digs)."] = "Unchecked: the game's window comes back (this one stays available with /digs)."
E["Échelle : "] = "Scale: "
E["Opacité du fond : "] = "Background opacity: "
E["Fermeture auto après la fin : "] = "Auto-close after the end: "
E["Langue (après /reload) : "] = "Language (after /reload): "
E["Automatique (langue du jeu)"] = "Automatic (game language)"
E["Français"] = "Français"
E["English"] = "English"
E["Alerte « Besoin suspect »"] = "\"Suspicious Need\" alert"
E["Afficher un toast"] = "Show a toast"
E["Petit message cliquable au-dessus de la fenêtre (en haut de l'écran si elle est fermée) : clic = voir le jet."] = "Small clickable message above the window (at the top of the screen when it is closed): click = show the roll."
E["Jouer un son discret"] = "Play a subtle sound"
E["Au plus un son toutes les 2 secondes. Aucun réglage de volume du jeu n'est modifié."] = "At most one sound every 2 seconds. No game volume setting is changed."
E["Alerter aussi quand j'ai déjà choisi"] = "Alert even when I've already rolled"
E["Par défaut, l'alerte ne sert qu'à adapter votre choix tant qu'il n'est pas fait."] = "By default the alert is only there to adapt your roll while you haven't made it yet."
E["Canal du son : "] = "Sound channel: "
E["Tester l'alerte"] = "Test the alert"
E["Colonne RateMe (étoiles, tête de mort, clic = Ninja looter)"] = "RateMe column (stars, skull, click = Ninja looter)"
E["Montre la note RateMe de chaque joueur ; un clic sur l'icône le marque ou le retire des Ninja looters."] = "Shows each player's RateMe rating; clicking the icon flags or unflags them as a Ninja looter."
E["RateMe n'est pas installé ou pas activé."] = "RateMe is not installed or not enabled."

-- Alerts.lua (canaux du son, passés tels quels à PlaySound)
E["Général"] = "Master"
E["Effets sonores"] = "Sound effects"
E["Musique"] = "Music"
E["Ambiance"] = "Ambience"
E["Dialogues"] = "Dialog"

-- Alerts.lua
E["%s a choisi Besoin sur %s"] = "%s rolled Need on %s"
E["Clic : voir le jet  -  clic droit : fermer"] = "Click: show the roll  -  right-click: close"
E["Exemple"] = "Example"
E["(alerte d'essai)"] = "(test alert)"
E["Alerte d'essai jouée sur le canal : "] = "Test alert played on channel: "

-- RateMe.lua
E["%s marqué Ninja looter dans RateMe"] = "%s flagged as Ninja looter in RateMe"
E["%s retiré des Ninja looters dans RateMe"] = "%s removed from Ninja looters in RateMe"

-- Minimap.lua + options du bouton (v1.1.1, orchestrateur)
E["Clic gauche : ouvrir/fermer la fenêtre"] = "Left-click: open/close the window"
E["Clic droit : options"] = "Right-click: options"
E["Glisser : déplacer le bouton"] = "Drag: move the button"
E["Bouton sur la minimap"] = "Minimap button"
E["Clic gauche : ouvrir/fermer la fenêtre. Clic droit : options. Glisser pour le déplacer."] = "Left-click: open/close the window. Right-click: options. Drag to move it."
E["/digs minimap : afficher ou cacher le bouton de la minimap"] = "/digs minimap: show or hide the minimap button"
E["Bouton de la minimap affiché."] = "Minimap button shown."
E["Bouton de la minimap caché (/digs minimap pour le remettre)."] = "Minimap button hidden (/digs minimap to bring it back)."

-- fenêtre redimensionnable (v1.1.2, orchestrateur)
E["Position par défaut"] = "Default position"
E["/digs reset : position par défaut de la fenêtre"] = "/digs reset: default window position"
E["/digs clear : effacer la liste des jets (comme le bouton à côté de la croix)"] = "/digs clear: clear the roll list (like the button next to the close button)"
E["Liste effacée : %d jet(s) retiré(s), %d en cours gardé(s)."] = "List cleared: %d roll(s) removed, %d in progress kept."

-- habillage du jeu (v1.2.0)
E["Options"] = "Options"
E["En combat, le jeu bloque les options : elles s'ouvriront à la fin du combat."] = "The game blocks its options in combat: they will open when combat ends."
E["Animations douces"] = "Soft animations"
E["Fondus courts à l'ouverture, au survol et à l'arrivée d'une alerte."] = "Short fades when opening, hovering and when an alert arrives."

-- son au début d'un jet, Besoin inutile
E["Son au début d'un jet"] = "Sound when a roll starts"
E["Un seul son si plusieurs jets démarrent ensemble. Même canal que l'alerte."] = "Only one sound when several rolls start together. Same channel as the alert."
E["Son : "] = "Sound: "
E["Dés"] = "Dice"
E["Doux"] = "Soft"
E["Fort"] = "Loud"
E["Clair"] = "Clear"
E["Carillon"] = "Chime"
E["Étincelle"] = "Sparkle"
E["Cloche"] = "Bell"
E["Grave"] = "Deep"
E["Prévenir avant un Besoin inutile"] = "Warn before a useless Need"
E["Objet que votre classe ne peut pas utiliser : Besoin demande un second clic. Rien n'est jamais choisi à votre place."] = "Item your class cannot use: Need asks for a second click. Nothing is ever chosen for you."
E["Votre classe ne peut pas l'utiliser"] = "Your class can't use this item"
E["Cliquez deux fois sur Besoin pour confirmer."] = "Click Need twice to confirm."
E["Besoin quand même ?"] = "Need anyway?"
E["Recliquez pour confirmer"] = "Click again to confirm"
E["Objet d'essai"] = "Test item"
E["Faux jet sur un objet que votre classe ne peut pas utiliser : cliquez sur Besoin."] = "Fake roll on an item your class can't use: click Need."
E["/digs test besoin : essayer l'avertissement « Besoin inutile »"] = "/digs test need: try the useless Need warning"
