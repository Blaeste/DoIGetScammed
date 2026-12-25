<p align="center">
  <img src="logo-512.png" alt="Do I Get Scammed? logo" width="128" height="128">
</p>

<h1 align="center">Do I Get Scammed?</h1>

<p align="center"><b>Loot Roll Window &amp; Need/Greed Tracker</b></p>

<p align="center"><b>Is that Need legit?</b> A World of Warcraft addon that replaces the group loot roll window and shows your whole group for every item, so you can catch loot scammers before you roll.</p>

<p align="center"><a href="https://www.curseforge.com/wow/addons/do-i-get-scammed-loot-roll-tracker">Download on CurseForge</a></p>

<p align="center">WoW Forever (modern client, Interface 16001, level 60) · English &amp; French · v1.3.1</p>

---

![Live loot rolls with gear comparison](gallery/digs-1-live.png)

*Built-in test mode (`/digs test`): the players in these pictures are made up.*

## Features

- **Replaces the loot roll window** with a compact, discreet window in the game's own style: Need, Greed, Disenchant and Pass buttons built in. The game's roll frame is hidden and comes back if you close DIGS while a roll is still waiting for you. The Bind on Pickup confirmation is kept.
- **Your whole group for every item**: class, a check or cross for *"can their class use it?"*, the item they have equipped in that slot (both slots for rings, trinkets and one-hand weapons) and the item-level difference with the drop.
- **Gear from inspect or from other DIGS users**: group members in range are inspected automatically, and DIGS users share their gear with the group.
- **Live rolls**: each player's choice, the dice result and the winner (highlighted in gold), sorted Need, Greed, Disenchant, Pass, waiting.
- **Suspicious Need alert**: Need on a crafting material, a recipe, an item their class can't use, or while their current gear is already better. Orange row, warning icon, clickable toast, subtle sound and a highlighted item tab, all configurable.
- **Useless Need warning**: Need on an item your own class can't use asks for a second click. DIGS never rolls for you, and you can turn it off.
- **Roll start sound**: a short sound when a roll starts, with 8 sounds to choose from (or none). One sound only when several items drop together.
- **Item tabs** (up to 10): finished rolls greyed out, your own choice badged; a **Clear** button removes finished rolls.
- **Auto open / auto close** (15 s after the last roll by default, configurable).
- **Optional [RateMe](https://www.curseforge.com/wow/addons/rateme-blacklist-player-notes) column**: stars or skull for each player, and one click flags a Ninja looter in your RateMe logbook.
- Minimap button, addon compartment entry, options panel (gear button), scale, background opacity, test mode.

## Installation

1. Download the latest release zip.
2. Extract it so that the `DoIGetScammed` folder ends up in `World of Warcraft/_forever_/Interface/AddOns/`.
3. Restart the game or type `/reload`, and check that *Do I Get Scammed?* is enabled in the AddOns list.
4. Type `/digs test` to try it with fake rolls.

## Commands

`/scam` and `/doigetscammed` work like `/digs`.

| Command | What it does |
|---|---|
| `/digs` | Open or close the window |
| `/digs test` | Fake loot rolls to try it out (20 s, 2 items) |
| `/digs test need` | Fake roll on an item your class can't use, to try the warning |
| `/digs alert` | Test "suspicious Need" alert (toast + sound) |
| `/digs options` | Open the options panel |
| `/digs game` | Bring back or hide the game's own roll window |
| `/digs minimap` | Show or hide the minimap button |
| `/digs clear` | Clear finished rolls from the list |
| `/digs reset` | Default window position |
| `/digs scale 0.6-1.5` | Window scale |
| `/digs opacity 0-100` | Background opacity, in percent |
| `/digs autohide <seconds>` | Auto-close delay after the last roll (0 = never) |
| `/digs lang auto\|fr\|en` | Interface language (after `/reload`) |

## Privacy

DIGS only communicates with your current group (party, raid or instance) through the addon channel `DIGS`. It shares your **equipped items only** (item ID and item level per slot) and asks other DIGS users for theirs. Nothing is sent when you are solo, and nothing goes to guild, whisper or public channels.

## Screenshots

| Result and winner | Suspicious Need alert | Options |
|---|---|---|
| ![Result: every roll, and who won](gallery/digs-2-results.png) | ![Suspicious Need alert](gallery/digs-3-suspicious.png) | ![Options](gallery/digs-4-options.png) |

## More addons from the same author

- [Bag Rat](https://github.com/Blaeste/BagRat): bags, bank and inventory sorting, with quest items marked keep or toss.

## License

MIT © Blaeste
