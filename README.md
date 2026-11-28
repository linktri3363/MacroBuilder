# MacroBuilder
UI-Interface tool that allows users in game to quickly build full macro palettes.

By Linktri.

## Status
Early development (v0.4). Working:

- Import your existing books, read-only, from your FFXI `USER` folder
- In-game editor that mirrors the macro palette (Ctrl/Alt 1–0, sets 1–10, all 40 books)
- Click-match editing with on-screen instructions (toggle with the **?** button)
- Action list filtered to what your character can use right now: spells (main job level/JP, sub job level),
  job abilities, weapon skills for every weapon you've used on the job (grouped by weapon type), pet commands,
  usable items in inventory
- Target cycling that only offers valid targets (`<t>`, `<stpt>`, `<stal>`, `<stpc>`, `<me>`, `<bt>`, `<stnpc>`)
- Layout templates: fill a set by category (weapon skills, cures, nukes...) for any job
- Auto titles in player style (8 characters: `Drain3`, `DivnSeal`), undo, export, backup
- `macrofile.lua`: lossless reader/writer; untouched macros are written back byte-for-byte

Planned: multi-line macros, more import/export options.

## Using the editor
`//mb ui` opens the editor at your current job's book (see Book layout).

- **Click an action**, then **click a slot** to place it.
- With nothing selected, **click a filled slot** to clear it.
- **Right-click** a filled slot to pick it up, then click another slot to move or swap (works across sets and books).
  Shift+click also works on setups where Windower reports the Shift key.
- **Right-click** while holding something cancels. **Scroll** the action list to change pages.
- Click **Target** in the detail bar to cycle the selected slot's target.
- `//mb find <text>` filters the action list; `//mb title <text>` renames the selected slot; `//mb undo` undoes.
- Drag the title bar to move the window. **Export** writes the current book to the export folder.

Actions you can use on others (Cure, Haste...) default to `<stpc>`; change `support_target` in
`data/settings.xml` to `<t>` if you prefer.

## Install
1. Clone or download this repo into `Windower/addons/MacroBuilder/` (the folder must be named `MacroBuilder`).
2. In game: `//lua load MacroBuilder`
3. `//mb import`. If you have only one character's macros on this PC, it finds your folder automatically.
   If several characters share the PC, it lists their folders with macro counts and book names; pick yours with `//mb folder <number>`.
   The choice is saved per character in `data/settings.xml`.

## Commands (`//mb` or `//macrobuilder`)
| Command | What it does |
|---|---|
| `ui` | Open/close the editor |
| `backup` | Copy your current macro files into `backup/<Character>-<folder>/<date time>/` (also the **Backup** button) |
| `find <text>` | Filter the editor's action list (`//mb find` clears) |
| `title <text>` | Rename the selected slot (8 characters max) |
| `undo` | Undo the last edit |
| `templates` | List layout templates (reloads the `templates` folder) |
| `ws` | List the weapon skills recorded for your current job, by weapon type |
| `template <name>` | Apply a template to the set open in the editor |
| `import [force]` | Read all 40 books from your macro folder (read-only); `force` discards unexported edits |
| `books` | List books and how many macros each has |
| `show <book> [set]` | Print a set to chat |
| `export <book\|all>` | Write each book to its own `export/<Character>-<macro folder>/MacroBook## - <name>/` folder |
| `folder [n\|name]` | Show or choose your character's macro folder |
| `help toggle` | Turn on-screen click instructions on/off |

## Layout templates
The **Templates** tab lists every file in `MacroBuilder/templates/`. Hover one to see what it does; click it
to fill the **current set**. Each slot gets the next action from its category that your job can use right
now (strongest first for spells). Slots a template covers are overwritten; slots it leaves blank, and slots
whose category runs out, stay as they were. One **Undo** reverses the whole template.

Starter templates: **Melee, Caster, Healer, Support, Pet, Bard, Corsair**.

Make your own by copying one and editing it. A template is a small Lua file:

```lua
return {
    name = 'Melee',
    description = 'Job abilities on Ctrl, weapon skills on Alt',
    ctrl = {'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja'},
    alt  = {'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws'},
}
```

Use `''` to leave a slot alone. Categories:

| Category | Fills with |
|---|---|
| `ws` | Weapon skills, grouped by weapon type, your current weapon's first |
| `ja` | Job abilities (main and sub) |
| `pet` | Pet commands (Ready moves, Blood Pacts, pet orders) |
| `item` | Usable items in your inventory |
| `spell` | Any spell (except travel spells) |
| `nuke` / `aoe` | Single-target / area elemental nukes |
| `cure` / `na` / `healing` | Cures and Curagas / status removal / any healing magic |
| `enhancing` / `enfeeble` / `dark` / `divine` | Those magic skills (travel spells excluded) |
| `song` / `ninjutsu` / `blue` / `geo` / `summon` | Bard songs / ninjutsu / blue magic / geomancy / summons |
| `roll` / `shot` / `dance` / `rune` / `stratagem` | COR rolls / Quick Draw / DNC dances / RUN runes, wards, effusions / SCH stratagems |

Template files run in a sandbox: they can only describe a layout, not run commands or touch files,
so shared templates are safe to drop in.

## Weapon skills
FFXI only tells addons which weapon skills work with the weapon you're holding. MacroBuilder remembers them:
every time you equip a weapon, the weapon skills it offers are recorded for that job (saved per character).
**Equip each weapon type once on a job** and the Weapon Skills tab lists all of them, grouped by weapon type
(`Dagger: Evisceration`, `Sword: Savage Blade`, ...). This also picks up relic, mythic, empyrean and aeonic
weapon skills, and only the ones you've actually unlocked. `//mb ws` shows what's recorded.

## Gear-granted spells
Some spells only exist while specific gear is equipped: **Impact** (Twilight / Crepuscular Cloak),
**Dispelga** (Daybreak), **Honor March** (Marsyas), **Aria of Passion** (Loughnashade). They're shown as
`(gear)` in the Spells tab so you can place them yourself, and templates never place them.

## Book layout
`data/settings.xml` (created on first load) has a `layout` section: one book number per job
(default: job-ID order, WAR = 1 ... RUN = 22), `overflow_start` (first book used when a job runs out of room;
0 = none) and `utility_book` (0 = none). Change them to match how you organize your books.

## Exporting
Each book is exported to its own folder:

```
addons/MacroBuilder/export/<Character>-<macro folder>/     e.g. export/Linktri-c0f3d4/
    MacroBook08 - DarkKnight/   mcr70.dat ... mcr79.dat   (the book's 10 sets)
    MacroBook19 - Dancer/       mcr180.dat ... mcr189.dat
    BookNames/                  mcr.ttl, mcr_2.ttl         (names of all 40 books)
```

Every export also writes **`HOW TO INSTALL.txt`** into your export folder with your own exact paths
(where the files are, and which `USER` folder they go in), and the chat message after export shows both paths.

In short: click **Backup** (or `//mb backup`), **log out**, then copy the `.dat` files from the MacroBook folder
into your character's `USER/<folder>`. You only need `BookNames` if you changed book names.

## Backups
**Backup** copies every macro file from your character's macro folder, byte-for-byte and verified, into a new
timestamped folder, so older backups are never overwritten:

```
addons/MacroBuilder/backup/<Character>-<macro folder>/2026-11-28 172244/
```

To restore: log out and copy everything in a backup folder back into your character's `USER/<folder>`.
Backups only read your game folder.

## Safety
MacroBuilder never writes to your game's `USER` folder. It only exports to its own folder;
you copy the files in yourself **while logged out**.

## Macro file format (reference)
- `mcr*.dat`: 7624 bytes = 24-byte header (version, 4 unknown bytes, MD5 of the rest) + 20 macros × 380 bytes.
  Macro = 4 bytes + 6 lines × 61 bytes (60 chars + NUL) + 10-byte title (8 chars max).
  Slots 1–10 = Ctrl 1–0, 11–20 = Alt 1–0.
- Book B (1–40), set S (1–10) → file index `(B-1)*10 + (S-1)`; index 0 is `mcr.dat`, otherwise `mcr<N>.dat`.
- `mcr.ttl` / `mcr_2.ttl`: 344 bytes = 24-byte header + 20 book names × 16 bytes (books 1–20 / 21–40).
- Auto-translate phrases are 6-byte tokens: `FD 02 02 <cat> <id> FD`.

## Tests
`pip install lupa` then `python tests/roundtrip.py <folder with your mcr*.dat files>` (reads only; writes to a temp folder).
