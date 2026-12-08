# DemonGrimoire

*Part of [Zul's Toolkit](https://www.curseforge.com/wow/addons/zuls-toolkit), a set of small quality-of-life addons.*

A small addon for **WoW: Forever**, for warlocks: the spells and ranks each of your demons has
learned, all in one list, without having to summon them.

The game only shows a demon's spells while that demon is out. DemonGrimoire writes them down each
time one is: when you summon it, when it learns a grimoire, when you log in with it out. After
that, `/dg` shows every demon you've had out, with each spell and its rank.

- One list for all your demons (Imp, Voidwalker, Succubus, Felhunter...), with each spell's highest
  rank. Hover a spell for its tooltip.
- **What's missing:** open a demon trainer's shop once and the list also shows the ranks you
  haven't bought yet. A spell with a higher rank you can learn now gets a green arrow to it
  ("Rank 3 → 5"); one you can't learn yet shows the next rank's level in grey. Spells a demon
  doesn't know at all show up greyed under it, with the level they need. Hover for every rank and
  its level.
- The demon out now has its name in green; the others show their name in grey.
- A demon you can summon but haven't had out since installing the addon shows up greyed, with a
  reminder to summon it once.
- A line in the chat when a demon learns a new spell or a higher rank.
- Enslaved demons aren't recorded.
- Saved per character.

## Commands

| Command | What it does |
|---|---|
| `/dg` | Open the list |
| `/dg print` | Print the list in the chat |
| `/dg reset` | Forget the recorded demons (summon each one again to record it) |

The list also opens from the game's AddOns menu, by the minimap.

## Install

Extract the `DemonGrimoire` folder into `World of Warcraft\_forever_\Interface\AddOns\`.

## Languages

English and Português (Brasil). Demon and spell names come from the game, in its language.

## License

[MIT](LICENSE)
