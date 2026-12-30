> [!CAUTION]
> # 🛑 DO NOT CONTACT ME IN GAME ABOUT THIRD-PARTY CONTENT OR ADD-ONS 🛑
> **This means no tells, no party chat, no linkshell chat. Do not bring it up in game at all.**

# MacroBuilder
UI-Interface tool that allows users in game to quickly build full macro palettes.

By Linktri.

## Install
You need [Windower 4](https://www.windower.net/).

**Option A: download a zip (no git needed)**
1. On this page, click the green **Code** button, then **Download ZIP**.
2. Extract it. You'll get a folder called **`MacroBuilder-main`**.
3. **Rename it to `MacroBuilder`.** The name has to be exactly that, or Windower won't find the addon's files.
4. Move it into your Windower `addons` folder, e.g. `C:\Program Files (x86)\Windower\addons\MacroBuilder\`.
   Inside it you should see `MacroBuilder.lua`, `macrofile.lua`, `palette.lua`, `templates.lua`, `ui.lua`,
   `linkui.lua` and a `templates` folder.

**Option B: git / GitHub Desktop**
Clone this repo straight into `Windower\addons\MacroBuilder` (same folder name rule).

**Then, in game:**
1. `//lua load MacroBuilder`
2. `//mb import`. If only one character's macros are on this PC, it finds your macro folder automatically.
   If several characters share the PC, it lists their folders with macro counts and book names;
   pick yours with `//mb folder <number>`. The choice is saved per character.
3. `//mb ui` opens the editor.

To load it automatically every time, add this line to `Windower\scripts\init.txt`:

```
lua load MacroBuilder
```

## Updating
- **Zip:** download the new zip and copy its files **over** your existing `MacroBuilder` folder, replacing
  the old files. Don't delete the folder first: it holds your settings (`data`), your `backup` and
  `export` folders, and any templates you made.
- **git / GitHub Desktop:** pull.

Then in game: `//lua reload MacroBuilder`.

## Status
Early development (v0.5.0). Working:

- Import your existing books, read-only, from your FFXI `USER` folder
- In-game editor that mirrors the macro palette (Ctrl/Alt 1–0, sets 1–10, all 40 books)
- Click-match editing with on-screen instructions (toggle with the **?** button)
- Action list filtered to what your character can use right now: spells (main job level/JP, sub job level),
  job abilities, weapon skills for every weapon you've used on the job (grouped by weapon type), pet commands,
  usable items in inventory
- Target cycling that only offers valid targets: `<t>`, `<stpt>`, `<stal>`, `<stpc>`, `<st>`, `<lastst>`,
  `<p1>`-`<p5>`, `<ft>`, `<r>`, `<pet>` and `<me>` for actions you use on others; `<t>`, `<bt>`, `<stnpc>`,
  `<st>`, `<lastst>`, `<ht>` and `<scan>` for actions on enemies
- Layout templates: fill a set by category (weapon skills, cures, nukes...) for any job
- Auto titles in player style (8 characters: `Drain3`, `DivnSeal`), undo, export, backup
- `macrofile.lua`: lossless reader/writer; untouched macros are written back byte-for-byte

Planned: multi-line macros, more import/export options.

## Using the editor
`//mb ui` opens the editor at your current job's book (see Book layout). Or click the gold **Macro** One-Touch Button (bottom-left, in the row with the Hub, EB2, SB, Trust and DI buttons). Drag it anywhere; drop it near another of those buttons and it snaps flush beside, above or below it. **[Btn]** in the editor's title bar turns it on or off.

- **Click an action**, then **click a slot** to place it.
- With nothing selected, **click a filled slot** to clear it.
- **Right-click** a filled slot to pick it up, then click another slot to move or swap (works across sets and books).
  Shift+click also works on setups where Windower reports the Shift key.
- **Right-click** while holding something cancels. **Scroll** the action list to change pages.
- Click **Target** in the detail bar to cycle the selected slot's target (right-click goes back one).
- `//mb find <text>` filters the action list; `//mb title <text>` renames the selected slot; `//mb undo` undoes.
- Drag the title bar to move the window. **Export** writes the current book to the export folder.

Actions you can use on others (Cure, Haste...) default to `<stpc>`; change `support_target` in
`data/settings.xml` to `<t>` if you prefer.

## Commands (`//mb` or `//macrobuilder`)
| Command | What it does |
|---|---|
| `ui` | Open/close the editor |
| `button [on\|off\|reset]` | The gold Macro One-Touch Button: turn it on/off, or put it back at its starting spot |
| `backup` | Copy your current macro files into `backup/<Character>-<folder>/<date time>/` (also the **Backup** button) |
| `find <text>` | Filter the editor's action list (`//mb find` clears) |
| `title <text>` | Rename the selected slot (8 characters max) |
| `undo` | Undo the last edit |
| `templates` | List layout templates (reloads the `templates` folder) |
| `ws` | List the weapon skills recorded for your current job, by weapon type |
| `template <name>` | Apply a template to the set open in the editor |
| `import [force]` | Read all 40 books from your macro folder (read-only); `force` discards unexported edits |
| `close` | Close the editor |
| `books` | List books and how many macros each has |
| `show <book> [set]` | Print a set to chat |
| `export <book\|all>` | Write each book to its own `export/<Character>-<macro folder>/MacroBook## - <name>/` folder |
| `folder [n\|name]` | Show or choose your character's macro folder |
| `help toggle` | Turn on-screen click instructions on/off |


## Blue Mage: one macro book per bluGuide preset
If you use [bluGuide](https://github.com/linktri3363/BluGuide), `//mb blu all` builds a macro book for every
bluGuide preset that has a book number (the built-in presets use books 24-30; presets you save in bluGuide get
31-38 automatically), and exports them like any other book. Copy them in at your next logout.
When you load a preset in bluGuide, it switches to that preset's book for you.

| Set | Ctrl | Alt |
|---|---|---|
| 1 | BLU job abilities | Spells 1-10 |
| 2 | Unbridled spells (Unbridled Learning, `/wait 1`, the spell) | Spells 11-20 |
| 3 | /WAR | /SAM |
| 4 | /NIN | /NIN |
| 5 | /DNC | /DNC |
| 6 | /RDM | /WHM |
| 7 | /SCH | /BLM |
| 8 | /THF | /DRK |
| 9 | Sword weapon skills | Sword and club weapon skills |
| 10 | A copy of set 10 from your main BLU book (items, warps) | |

- **Home keys:** a spell in more than one built-in preset sits on the same key in every book, so switching
  presets never moves it. A preset without that spell leaves the key blank.
- **Your titles:** macro titles reuse the ones you already gave the same spell or ability in your books.
- Every macro uses only the game's own commands (`/ja`, `/ma`, `/ws`, `/item`, `/wait`).
- MacroBuilder won't overwrite a book that has other macros in it (anything not titled `BLU...`) unless you add
  `force`.

| Command | What it does |
|---|---|
| `blu list` | Show bluGuide's presets and their books |
| `blu all` | Build and export every preset's book |
| `blu <book or preset name>` | Build and export one |
| `bluguide <folder>` | bluGuide's folder name in `addons` (default `bluguide`) |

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

## Troubleshooting
| What you see | What to do |
|---|---|
| `//lua load MacroBuilder` says the addon isn't found | The folder must be named exactly `MacroBuilder` (a zip extracts as `MacroBuilder-main`) and sit directly in `Windower\addons\`. |
| `Lua runtime error ... module 'palette' not found` (or `ui`, `templates`, `macrofile`) | Some files are missing. Re-download and copy all files into the `MacroBuilder` folder. |
| `//mb ui` just prints the command list | You're running an old copy. Update, then `//lua reload MacroBuilder`. |
| `No macro folders found` | Your macros are in your FFXI install's `USER` folder, e.g. `C:\Program Files (x86)\PlayOnline\SquareEnix\FINAL FANTASY XI\USER\`. Each character has a folder with a short code name (like `1a2b3c`). Set yours with `//mb folder 1a2b3c`. |
| It picked the wrong character | `//mb folder` lists every character's folder with its macro count and first book names; choose with `//mb folder <number>`. |
| A spell or ability is missing | The list shows what your **current** job can use (main job level and job points, sub job level). Change jobs to build another job's book. Gear-only spells are marked `(gear)`. |
| Weapon skills are missing | Equip each weapon type once on that job; MacroBuilder records the weapon skills as you do. `//mb ws` shows what's recorded. |
| The window is off screen or too big | Close it, then edit `pos` (x, y) and `font_size` in `MacroBuilder\data\settings.xml`, and `//lua reload MacroBuilder`. |
| Windows asks for permission when copying files into the game folder | Normal when the game is under Program Files; click Continue. |
| My macros didn't change after copying | Copy only while **logged out**, into the folder named in the export folder (`export\<Character>-<folder>\`). The game can overwrite macro files that change while you're logged in. |
| `Book N set N has a bad checksum` | That set has macros and a damaged checksum. It's imported anyway, and exporting writes a correct one. |
| Undo everything I copied in | Log out and copy your newest backup (`backup\<Character>-<folder>\<date time>\`) back into your macro folder. |

## Known limitations
- One action per macro (one line). Multi-line macros you already have are imported and kept, but the editor
  only builds single-line ones.
- The action list follows your current job, not the book you're viewing. FFXI only tells addons about the
  current job's abilities.
- Weapon skills are learned by equipping each weapon type once per job.
- Book names can't be edited in the editor yet.
- Export writes files; copying them into the game folder is up to you (by design, for safety).

## Reporting a problem
Open an issue on this repo with:
- the MacroBuilder version (`//mb help` shows it),
- the exact red text from chat, if any,
- your screen resolution and a screenshot of the editor if it's a display problem,
- whether you installed by zip or git.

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
`linkui.lua` is a copy of the shared LinkUI window toolkit (shared by all the [LinkUI](https://github.com/linktri3363/LinkUI) addons).
Its version is at the top of the file.

`pip install lupa` then `python tests/roundtrip.py <folder with your mcr*.dat files>` (reads only; writes to a temp folder).
