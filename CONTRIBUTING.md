# Contributing to DemonGrimoire

Thanks for helping out! Bug reports, ideas and pull requests are all welcome.

## Reporting a bug

Open an issue and include:

- what you did, what you expected, and what happened instead;
- the output of `/dg diag`;
- the full Lua error text, if there was one ([BugSack](https://www.curseforge.com/wow/addons/bugsack) makes this easy).

## Development setup

1. Clone the repository anywhere you like.
2. Link the folder into the game, so `/reload` picks up your changes. From a Command Prompt:

   ```bat
   mklink /J "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\DemonGrimoire" "C:\path\to\your\clone"
   ```

   The link must be called `DemonGrimoire` (the addon's name), whatever your clone's folder is called.

   On macOS, use `ln -s` into `/Applications/World of Warcraft/_forever_/Interface/AddOns/`.

3. Log in, make changes, and type `/reload`.

## Code layout

| File | Purpose |
|---|---|
| `Core.lua` | Everything: translations, reading the pet's spellbook, the saved demons, the `/dg` window, the commands |
| `Media/Icon.tga` | The addon's icon in the game's AddOns list (64×64, 32-bit TGA) |
| `Media/Portrait.tga` | The `/dg` window's portrait (128×128, the logo at 80% on its own background) |

## How it works

- The game only lists a pet's spells while it is out, so the addon reads the pet's spellbook
  (`C_SpellBook` with `Enum.SpellBookSpellBank.Pet`) whenever the pet changes or its spells do
  (`UNIT_PET`, `PET_BAR_UPDATE`, `SPELLS_CHANGED`, entering the world), and saves it per character.
- A demon is saved under its creature family (`UnitCreatureFamily("pet")`, in the client's
  language). The pet bar's commands (Attack, Follow...) are skipped; of a spell's ranks only the
  highest is kept, its rank number taken from the spell's subtext.
- The summoning spell just cast links a family to its summon, which gives the list its order and
  tells which summonable demons were never out: a known summon, or any spell with a cast bar
  (`UNIT_SPELLCAST_START`) that succeeds within a few seconds of the pet changing (an Incubus's
  summon, for one). A demon out before the addon was installed is linked by name ("Summon Imp"
  contains "Imp"). The header's icon is the pet's own (`GetPetIcon`).
- **The trainer's grimoires:** the game can't say which ranks a demon could still learn, so the
  addon reads every merchant's shop (`MERCHANT_SHOW`): a book whose name holds a spell a demon
  knows, or an item whose tooltip names a recorded demon, is a grimoire; its rank is the number in
  its name's brackets and its level the item's required level. The grimoire prefix ("Grimoire of ")
  is learned from the known spells and gives the names of spells no demon knows yet. Saved
  account-wide, per client language (`DemonGrimoireDB.grimoires`).
- A pet made by Enslave Demon, or charmed, is not saved. A family that is secret right now (Midnight
  restrictions) is not read.
- `/dg diag` prints what the addon sees of the pet's spellbook, and the grimoires read.

## Guidelines

- **Indentation:** use tabs in Lua, matching the existing code.
- **Language:** write player-facing text in English in the `L` table at the top of `Core.lua`, and
  add the translation to the `ptBR` block below it.
- **Taint:** the addon only reads; it doesn't touch the spellbook, the pet bar or any other
  Blizzard frame.
- **One change per pull request**, with a short description of what it does and how you tested it
  in game.
- **Changelog:** add a line under *Unreleased* in `CHANGELOG.md`.

## Releasing (maintainers)

1. In the release pull request, move the *Unreleased* changelog entries under a new `## X.Y.Z` heading.
2. Merging it runs `.github/workflows/release.yml`: it builds `DemonGrimoire-vX.Y.Z.zip`
   (without the files listed under `ignore` in `.pkgmeta`, and with `@project-version@` in the `.toc`
   replaced by the version), uploads it to CurseForge and creates the GitHub release `vX.Y.Z`.
   It needs the repository secret `CF_API_KEY` and the `X-Curse-Project-ID` line in the `.toc`.

By contributing, you agree that your contributions are licensed under the project's
[MIT License](LICENSE).
