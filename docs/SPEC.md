# Do I Get Scammed? — spec v1.0

Petite fenêtre qui **remplace la fenêtre de jet de dés du jeu** (Besoin / Cupidité / Désenchantement / Passer)
et montre, pour chaque objet en jeu, tout le groupe : classe, équipement actuel dans l'emplacement concerné,
choix de chacun, puis résultat du dé et gagnant. Serveur Forever (client moderne, `## Interface: 16001, 120105, 120107`).

## Choix de l'utilisateur (2026-12-06)
- **Remplacer** la fenêtre du jeu (nos boutons ; celle du jeu cachée, option pour la remettre).
- Équipement des autres : **partage entre addons + inspection automatique** à portée, mis en cache.
- Infos gear : **icône + nom**, **niveau d'objet + écart** avec l'objet en jeu, **« peut le porter ? »** selon la classe.
- Raid : **liste compacte défilante**, triée Besoin → Cupidité → Désench. → Passer → en attente.
- Nom : garder l'idée « do i get scam » → `DoIGetScammed`, commande `/digs`.

## Fichiers
| Fichier | Rôle |
|---|---|
| `DoIGetScammed.toc` | `SavedVariables: DoIGetScammedDB`, `AddonCompartmentFunc` |
| `Locale.lua` | même système que RateMe : clés = texte français, `ns.L`, langue auto selon `GetLocale()` |
| `Locales\enUS.lua` | traductions anglaises |
| `Core.lua` | `ns.D` : base, liste du groupe, jets (`START_LOOT_ROLL`, `CANCEL_LOOT_ROLL`, `CONFIRM_LOOT_ROLL`), lecture du chat de butin, fenêtre du jeu cachée/rendue, mode test, commandes |
| `Gear.lua` | `ns.G` : emplacements, niveau d'objet, « peut porter », cache d'équipement, file d'inspection, messages d'addon (préfixe `DIGS`) |
| `UI.lua` | `ns.UI` : la fenêtre |

## Données
- `D.rolls` (ordre d'arrivée, 10 max, les terminés les plus vieux partent en premier), `D.byID[rollID]`.
- roll = `{ id, link, itemID, icon, name, quality, count, bop, can={[0..3]}, reasons, rollTime(ms), startTime,
  slots, equipLoc, players={[nom]=p}, order={noms}, myChoice, confirming, done, endTime, winner, allPassed, test }`
- p = `{ name, class, guid, choice (0 passer,1 besoin,2 cupidité,3 désench.), roll, winner }`.
- `DoIGetScammedDB.gear[nom] = { t, src = "inspect"|"addon", addon, class, slots = {[slot] = {id, link, ilvl}} }`
  (`id = 0` = emplacement vide ; pas d'entrée = inconnu). Entrées de plus de 2 jours purgées au chargement.
- Noms = nom court sans royaume.

## Choix des autres : chat de butin
Motifs construits au chargement depuis les chaînes globales (`LOOT_ROLL_NEED`, `_GREED`, `_DISENCHANT`, `_PASSED`,
`_PASSED_AUTO(_FEMALE)`, versions `_SELF`, `LOOT_ROLL_ROLLED_NEED/GREED/DE`, `LOOT_ROLL_WON`, `LOOT_ROLL_YOU_WON`,
`LOOT_ROLL_ALL_PASSED`), gère `%s`, `%d`, `%1$s`. Testés du plus long au plus court (« X a passé
automatiquement » avant « X a passé »). Dans les captures : l'objet = celle qui contient `|Hitem:`, le dé = le dernier
`%d`, le joueur = l'autre `%s` (absent → moi). L'objet est rattaché au jet du même itemID encore ouvert (ou fini depuis
moins de 2 min) où ce joueur n'a pas encore cette info (gère deux objets identiques).

## Remplacement de la fenêtre du jeu
`GroupLootFrame1..4` : `HookScript("OnShow")` → `Hide()` si l'option est active et que le jet n'a pas été « rendu ».
Rendu (fenêtre du jeu réaffichée via `GroupLootFrame_OpenNewFrame`) pour les jets en attente quand : on ferme notre
fenêtre, on désactive l'option, ou notre fenêtre plante à l'ouverture. Objet lié quand ramassé : la confirmation du jeu
(`CONFIRM_LOOT_ROLL`) reste ; si elle n'apparaît pas, la nôtre la remplace ; si on l'annule, le choix est annulé.

## Équipement
- Moi : direct. Test : faux joueurs. Autres : cache.
- Addon : à l'entrée dans un groupe on envoie tout son équipement (`G;slot=id:ilvl;...`, découpé < 240 car.) + `R`
  (demande) ; on renvoie au début de chaque jet et quand on change d'équipement (3 s mini entre deux envois).
- Inspection : au début d'un jet et quand le groupe change, file des membres sans info récente (10 min ; 30 min si
  via addon). 1 inspection/s, abandon après 3 s, 2 min max dans la file. Pas d'inspection si la fenêtre
  d'inspection du jeu est ouverte. Toutes les `INSPECT_READY` (même d'autres addons) remplissent le cache.
- « Peut porter » : armure tissu/cuir/mailles/plaques, boucliers, reliques, types d'armes par classe (classes
  classiques ; autre classe → pas d'avis).

## Fenêtre
Titre + fermer ; bandeau d'icônes des objets (grisé = terminé, petite icône = mon choix) ; en-tête : objet, emplacement,
niveau, lié, barre de temps, 4 boutons (grisés + raison si impossible), statut (choix, confirmation, gagnant) ; liste :
icône de classe, nom couleur de classe, ✓/✗ peut porter, icône(s) de l'équipement (infobulle), « niv (écart) »,
nom de l'objet, ⚠ suspect, icône du choix, dé. Gagnant surligné or ; suspect surligné orange.
**Suspect** = Besoin alors que sa classe ne peut pas le porter, ou que son équipement actuel a un meilleur niveau.
Après mon choix, sélection du jet suivant en attente. Fermeture auto `autoHide` s (15) après la fin de tous les jets,
seulement si la fenêtre s'était ouverte toute seule, repoussée tant que la souris est dessus.

## Commandes
`/digs` ouvrir/fermer · `/digs test` faux jet (20 s, 4 faux joueurs) · `/digs jeu` remettre/cacher la fenêtre du
jeu · `/digs lang auto|fr|en` (après /reload) · `/digs scale 0.6-1.5` · `/digs autohide <s>` (0 = jamais) ·
`/digs reset` position.

---

# v1.1 — passage en team (2026-12-06) : interfaces FIGÉES

Nouvelles demandes de l'utilisateur : **passerelle RateMe** (étoiles, tête de mort, clic « Ninja looter ») et
**alerte Besoin suspect** (son discret + toast) pour pouvoir adapter son propre choix tant que le sien n'est pas fait.
La v1.0 ci-dessus est le code de départ ; chaque codeur reprend et étend SES fichiers.

## Répartition (fichiers disjoints — ne touche à aucun autre fichier)
| Codeur | Fichiers | Traductions |
|---|---|---|
| 1 — données | `Core.lua`, `Gear.lua` | `Locales\enUS_Core.lua` |
| 2 — fenêtre | `UI.lua` | `Locales\enUS_UI.lua` |
| 3 — extras | `Alerts.lua`, `RateMe.lua`, `Options.lua` | `Locales\enUS_Extras.lua` |
`.toc`, `Locale.lua`, `SPEC.md` : orchestrateur seulement. Ordre de chargement : Locale, Locales x3, Core, Gear, RateMe,
Alerts, UI, Options. Les modules s'appellent **à l'exécution** (jamais au chargement) et testent `ns.X and ns.X.f`.

## Réglages `D.db.settings` (défauts dans `Core.lua`, `D.DEFAULTS`)
`replace=true`, `lang="auto"`, `autoHide=15`, `scale=1`, `point=nil`,
`alertToast=true`, `alertSound=true`, `alertAfterChoice=false` (alerter aussi quand j'ai déjà choisi),
`soundChannel="SFX"` (`"Master"|"SFX"|"Music"|"Ambience"|"Dialog"` : passé à `PlaySound`, aucune CVar modifiée),
`rateme=true` (colonne RateMe si RateMe est chargé).

## API Codeur 1 (`ns.D`, `ns.G`) — existante + nouveautés
Existant (inchangé) : `D.PASS/NEED/GREED/DE`, `D.CHOICE_LABEL`, `D.clean`, `D.Print`, `D.Short`, `D:Roster()`,
`D:UnitFor(name) -> unit, rosterEntry`, `D.rolls`, `D.byID`, `D:HasRoll`, `D:NextPendingRoll`, `D:AnyOpen`,
`D:TimeLeft`, `D:Roll(roll, choice)`, `D:ReleaseBlizzard`, `D:StartTest`, `D:Changed()`, `D.me`, `D.db` ;
`G.ItemSlots`, `G.ItemLevel`, `G.CanUse`, `G:GetEquipped`, `G.GetItemInfo`, `G.GetItemInfoInstant`, `G.fake`.

Nouveau :
- `D:On(event, fn)` / `D:Fire(event, ...)` — rappels internes, chacun dans un `pcall` (une erreur d'un module ne casse
  pas les autres ; message une seule fois par session). Événements :
  - `"ROLL_START", roll` — après `AddRoll` (vrai jet et test).
  - `"CHOICE", roll, p` — dès qu'un joueur a un choix (chat, test, mon clic), **une fois** par joueur et par jet.
  - `"ROLL_RESULT", roll, p` — dé connu. `"WINNER", roll, p` — gagnant connu. `"ROLL_END", roll` — jet fini.
- `G.ItemCategory(item) -> "gear"|"mat"|"recipe"|"other"` : gear = équipable ; mat = classID 7 (artisanat) ou 5
  (composant) ; recipe = classID 9 ; sinon other.
- `D:SuspectReasons(roll, p) -> { clé, ... }` (liste vide si rien ; clés françaises à traduire avec `L[]` par
  l'appelant). Seulement si `p.choice == D.NEED`, pour tout le monde moi compris (l'UI marque
  tout le monde ; c'est Alerts qui m'exclut). Raisons (clés exactes, dans enUS_Core) :
  - `"Besoin sur un composant ou matériau d'artisanat"` (catégorie mat)
  - `"Besoin sur une recette"` (catégorie recipe)
  - `"Besoin sur un objet que sa classe ne peut pas utiliser"` (gear, `G.CanUse == false`)
  - `"Besoin alors que son équipement actuel est de meilleur niveau"` (gear, niveau connu, objet < le plus faible des
    emplacements remplis)
  Le calcul est retiré de `UI.lua` (Codeur 2 appelle `D:SuspectReasons`).
- `/digs test` : le faux jet doit déclencher les événements ; ajouter un **2e objet de test** = un matériau
  (ex. `item:2589` Étoffe de lin, lien construit si non en cache) où un faux joueur fait Besoin vers 4 s, pour tester
  l'alerte. Les deux objets s'ouvrent ensemble.

## API Codeur 2 (`ns.UI`)
Existant : `UI:Build`, `UI:Refresh`, `UI:Show(auto)`, `UI:Close`, `UI:Toggle`, `UI:OnRollStart(roll)`,
`UI:AfterMyRoll(roll)`, `UI:CheckAutoHide`, `UI:ApplySettings`, `UI.selected`.
Nouveau :
- `UI:Select(roll)` — ouvre la fenêtre (si fermée, comme `Show(false)`) et sélectionne ce jet.
- `UI:Flash(roll)` — met en évidence l'onglet du jet (bordure rouge clignotante ~5 s, ou jusqu'à sélection).
- Colonne/bouton **RateMe** (seulement si `D.db.settings.rateme` et `ns.RM:Available()`) : icône 16 px par joueur
  (tête de mort si `info.avoid` ou `info.bad`, sinon étoile + note, sinon rien) ; infobulle = `info` ; **clic** =
  `ns.RM:ToggleNinja(name)` puis rafraîchir. Pas de bouton pour moi. Fenêtre élargissable jusqu'à 540 px.
- Utiliser `D:SuspectReasons` pour le ⚠ et le surlignage orange.

## API Codeur 3
`ns.RM` (RateMe.lua) — RateMe = `_G.RateMe` (table `R`) :
- `RM:Available() -> bool` (RateMe chargé, `R.db` prêt).
- `RM:Key(name) -> "Nom-Royaume"|nil` (par l'unité du groupe `R:UnitKey(unit)`, sinon `R:FullName(name)`).
- `RM:Info(name) -> nil | { rating=n|nil, stars="|T..|t"(R:Stars), avoid=bool, bad=bool (R:HasBadFlag),
  ninja=bool, flags=string (R:FlagsText), note=string|nil }` — nil si pas de fiche.
- `RM:IsNinja(name)`, `RM:ToggleNinja(name) -> nouvel état` via `R:SetFlag(key, "ninja", on)` (vérifier que la clé
  `ninja` existe dans `R.FLAGS`). Message dans le chat « X marqué Ninja looter dans RateMe » / « retiré ».
`ns.A` (Alerts.lua) : s'abonne à `"CHOICE"` ; si `p.name ~= D.me`, raisons non vides, jet pas fini, et
(`roll.myChoice == nil` ou `alertAfterChoice`) → **toast** (si `alertToast`) « X a choisi Besoin sur [objet] » + raison,
icône de l'objet, couleur de classe ; empilés (3 max), 6 s, clic = `ns.UI:Select(roll)` ; **son** (si `alertSound`)
`PlaySound(SOUNDKIT.MAP_PING or 3175, D.db.settings.soundChannel)`, au plus un toutes les 2 s ; et `ns.UI:Flash(roll)`.
`A:Test()` pour un toast d'essai.
`Options.lua` : commandes existantes + `/scam` + `/digs options` ; panneau d'options du jeu
(`Settings.RegisterCanvasLayoutCategory`+`RegisterAddOnCategory`, sinon `InterfaceOptions_AddCategory`) avec :
remplacer la fenêtre du jeu, toast, son, alerter après mon choix, canal du son (bouton qui fait défiler les 5 canaux +
bouton « tester l'alerte »), colonne RateMe (grisée si RateMe absent), échelle, fermeture auto, langue.

## Vérification
Pas d'interpréteur Lua : `python -I luacheck.py <fichiers>` (vérificateur statique maison)
(« top-level global? » dans des tables = faux positifs). Toute clé `L["..."]` ajoutée a sa traduction dans le
`enUS_*.lua` de son codeur. Lua 5.1, valeurs « secrètes » passées par `D.clean`.

## v1.1 — état (2026-12-06)
Codé par la team, relu (7 bugs du reviewer corrigés : fenêtre du jeu cachée seulement pour les jets connus + reprise des jets en cours après /reload, mon choix rattaché au bon jet quand deux objets sont identiques, infos secrètes -> fenêtre du jeu laissée, pas de RateMe sur les faux joueurs du test, royaume par guid). Rapport : notes `digs-reviewer.md`. À tester en jeu.

## v1.1.2 — fenêtre redimensionnable (2026-12-06)
Poignée en bas à droite (`StartSizing("BOTTOMRIGHT")`), bornes 480×270 – 1000×900 (`SetResizeBounds`, sinon
`SetMinResize`/`SetMaxResize`). Taille dans `settings.size = {w, h}` (nil = 500/540×430 selon la colonne RateMe),
position mise à jour après redimensionnement. `UI:Relayout()` (appelée par `OnSizeChanged`, ne change jamais la
taille) recalcule les colonnes : nom (80-170 px) et objet se partagent la place libre, le reste est fixe ; nombre
d'onglets visibles selon la largeur ; plus de lignes visibles en hauteur (défilement sinon). `/digs reset` et le
bouton « Taille et position par défaut » effacent `point` et `size`. v1.1.1 : bouton de minimap (`Minimap.lua`,
`settings.minimap`, `settings.minimapAngle`, `/digs minimap`).

## v1.1.4 — plus compacte + bouton Reset (2026-12-06)
Tout réduit d'environ 20 % (`UI.lua`) : fenêtre 410×350 (442 avec RateMe), lignes 18 px, onglets 26 px, icône d'objet
32 px, boutons de choix 26 px, nom de l'objet en `GameFontNormal`. Bornes 390×220 – 820×740 ; colonnes vérifiées sans
débordement aux deux extrêmes, avec et sans RateMe. Migration : `settings.layoutVersion = 2`, l'ancienne
`settings.size` est oubliée une fois. Bouton Reset (icône « rafraîchir ») à gauche de la croix :
**efface la liste des jets** (`UI:ClearList()` → `D:ClearRolls()`, aussi `/digs clear`) : retire les jets terminés, garde
ceux encore en cours. La taille/position par défaut reste sur `/digs reset` et dans les options. Sécurités de glisser de la 1.1.3 inchangées.

## v1.1.5 / v1.1.6 — patchs du leader général (2026-12-06) — FONT FOI sur les sections précédentes
- **1.1.5** : on ne fait **jamais** `:Hide()` sur un `GroupLootFrame` (cadre du conteneur géré du bas → taint : barre
  d'incantation, caméra au clic droit bloquée). Le cadre du jeu est rendu muet (`SetAlpha(0)` + `EnableMouse(false)`
  récursif, helpers `Mute`/`Unmute`/`Sync` dans `Core.lua`) ; `ReleaseBlizzard` fait `Unmute` avant `Show`.
- **1.1.6** : **redimensionnement retiré** (plus de poignée, de `SetResizable`, de bornes ni de `LAYOUT_VERSION`) :
  les mentions de la poignée et de `settings.size` dans les sections v1.1.2 et v1.1.4 sont caduques. Taille fixe
  410×350 (442 avec RateMe), `settings.size` effacée. Fond un peu transparent (`BG_ALPHA = 0.72`). Options : bouton
  « Position par défaut » ; `/digs reset` = position seulement. Le bouton à côté de la croix efface toujours la liste
  des jets terminés (`/digs clear`). Ne pas remettre de redimensionnement.

## v1.1.7 — style MiniMeter (visuel seulement)
- Fenêtre : plus de BackdropTemplate ; fond texture 0.03/0.03/0.04/0.72 (BG_ALPHA), bande de titre 20 px (0.08/0.08/0.09).
- Polices `DoIGetScammedFont` (ARIALN 11, ombre 1,-1) + variantes Large 13 / Small 10 / Dim 10 gris ; plus aucune GameFont*.
- Boutons plats (0.14/0.14/0.16, survol blanc 0.15, h 14) : « x » (fermer) et « Vider » (efface la liste) dans la bande ; titre coupé avant eux.
- Onglets : cadre 1 px couleur de qualité alpha 0.8, trait blanc sous l'onglet choisi, survol 0.15. Boutons de choix : carrés plats 26 px avec l'icône du choix.
- Lignes : fond blanc 0.05 (gagnant / suspect gardent leurs couleurs), icône de classe carrée 17 px à gauche + trait couleur de classe alpha 0.8 ; icônes d'objet rognées (CROP 0.08). Barre de temps WHITE8X8 alpha 0.8.
- Toasts : fond 0.03/0.72, polices DIGS, survol 0.15, icône rognée.
- Inchangé : taille fixe 410×350 (+32), pas de resize, UI.dragging / EndDrag, comportements et L[].

## v1.1.9 — nouveau logo (dé masqué)
- `Logo.tga` (carré, 64 px) : `## IconTexture` et infobulle du bouton de minimap. `LogoRound.tga` (rond, 64 px) : bouton de
  minimap, 21 px, sans `SetTexCoord`. `b.icon` est gardé : MiniDock y lit la texture et le recadrage.
- Logo carré 18 px aussi dans la bande de titre de la fenêtre et en tête des options (chemin : `ns.LOGO`, dans `UI.lua`).
- Un fichier image ajouté n'est vu qu'après un redémarrage complet du jeu (pas `/reload`).

## Son de début de jet et Besoin inutile (après la 1.2.1)
- `rollSound` (activé), `rollSoundKit` = dice | soft | clear | chime | sparkle | bell | deep | loud : sons du jeu, sur le canal `soundChannel`, un seul par seconde (`A:PlayRollSound`, événement `ROLL_START`).
- `warnNeed` (activé) : si `G.CanIUse` renvoie false (ligne « Classes : » rouge, ou table des classes non contredite par l'infobulle), Besoin est cerclé d'orange et demande un second clic (0,4 à 6 s après le premier). Aucun jet n'est jamais lancé tout seul, aucune popup du jeu.
- Niveau trop bas ou type d'arme pas encore appris : rien (rouge provisoire).
- `/digs test besoin` (ou `need`) : faux jet pour essayer.
