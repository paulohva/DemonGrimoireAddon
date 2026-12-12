# Changelog

All notable changes to DemonGrimoire are listed here.

## 1.1.1

- In the game's AddOns list, with Zul's Toolkit installed, it's listed inside Zul's Toolkit (as Spoken's
  modules are). It still works on its own: without the toolkit it's listed by itself.

## 1.1.0

- **What's missing:** open a demon trainer's shop once and the list shows the ranks your demons
  haven't learned yet. A spell with a higher rank you can learn now gets a green arrow to it
  ("Rank 3 → 5"); one you can't learn yet shows the next rank's level in grey. Spells a demon
  doesn't know at all show up greyed under it, with the level they need. Hover a spell for every
  rank and its level.
- The demon out now shows its name in green (it used to say "out now" instead of the name).
- Each demon's icon is its own: an Incubus no longer shows a spell's icon, and its summon is
  recognised (summon it once more to fix one already recorded).
- The line under the title only shows until the trainer's grimoires are read, to say how.

## 1.0.3

- Zul's Toolkit's mark on the icon is bigger, the same as on CurseForge.
- The game's AddOns menu by the minimap keeps the plain icon, without the mark.

## 1.0.2

- The icon (in the game's AddOns list and in Zul's Toolkit's window) carries Zul's Toolkit's mark
  in the bottom-right corner, as on CurseForge.

## 1.0.1

- Part of [Zul's Toolkit](https://www.curseforge.com/wow/addons/zuls-toolkit), a set of small
  quality-of-life addons: in the game's AddOns list it's now under "Zul's Toolkit", and on
  CurseForge the toolkit shows up as an optional dependency. The addon works as before without it.

## 1.0.0

- First release: the spells and ranks each of your demons has learned, all in one list (`/dg`),
  without summoning them. A demon's spells are recorded each time it is out.
- Demons you can summon but haven't had out yet show up greyed, with a reminder to summon them once.
- A line in the chat when a demon learns a new spell or rank.
- `/dg print` prints the list in the chat; `/dg reset` forgets the recorded demons.
- English and Português (Brasil).
