# MacroBuilder
UI-Interface tool that allows users in game to quickly build full macro palettes.

By Linktri @ Asura.

## Status
Early development. Done so far:

- **macrofile.lua** — reader/writer for FFXI macro files (`mcr*.dat` sets, `mcr.ttl` / `mcr_2.ttl` book names).
  Lossless: macros you don't touch are written back byte-for-byte. Verified against 243 real macro sets.

Planned (v1):

- Import your existing books (read-only from your FFXI `USER` folder)
- In-game overlay that mirrors the macro palette (Ctrl/Alt 1–0, sets 1–10, books)
- Click-match editing: click an action, then click a slot; on-screen click instructions with a toggle
- Action palette filtered to what your character can use (spells, JAs, WSs, pet commands, items)
- Target cycling with only valid targets (`<t>`, `<me>`, `<stpc>`, `<stnpc>`, ...)
- Layout templates and a configurable book layout
- Single-action macros only in v1

## Install
1. Clone or download this repo into `Windower/addons/MacroBuilder/` (the folder must be named `MacroBuilder`).
2. In game: `//lua load MacroBuilder`
3. `//mb import`. If you have only one character's macros on this PC, it finds your folder automatically.
   If several characters share the PC, it lists their folders with macro counts and book names; pick yours with `//mb folder <number>`.
   The choice is saved per character in `data/settings.xml`.

## Commands (`//mb` or `//macrobuilder`)
| Command | What it does |
|---|---|
| `import` | Read all 40 books from your macro folder (read-only) |
| `books` | List books and how many macros each has |
| `show <book> [set]` | Print a set to chat |
| `export <book\|all>` | Write books to `addons/MacroBuilder/export/<Character>/` |
| `folder [n\|name]` | Show or choose your character's macro folder |
| `help toggle` | Turn on-screen click instructions on/off |

## Book layout
`data/settings.xml` (created on first load) has a `layout` section: one book number per job
(default: job-ID order, WAR = 1 ... RUN = 22), `overflow_start` (first book used when a job runs out of room;
0 = none) and `utility_book` (0 = none). Change them to match how you organize your books.

## Safety
MacroBuilder never writes to your game's `USER` folder. It exports to its own folder;
copy the files into your character's macro folder **while logged out**.

## Macro file format (reference)
- `mcr*.dat`: 7624 bytes = 24-byte header (version, 4 unknown bytes, MD5 of the rest) + 20 macros × 380 bytes.
  Macro = 4 bytes + 6 lines × 61 bytes (60 chars + NUL) + 10-byte title (8 chars max).
  Slots 1–10 = Ctrl 1–0, 11–20 = Alt 1–0.
- Book B (1–40), set S (1–10) → file index `(B-1)*10 + (S-1)`; index 0 is `mcr.dat`, otherwise `mcr<N>.dat`.
- `mcr.ttl` / `mcr_2.ttl`: 344 bytes = 24-byte header + 20 book names × 16 bytes (books 1–20 / 21–40).
- Auto-translate phrases are 6-byte tokens: `FD 02 02 <cat> <id> FD`.

## Tests
`pip install lupa` then `python tests/roundtrip.py <folder with your mcr*.dat files>` (reads only; writes to a temp folder).
