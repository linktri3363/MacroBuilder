--[[
MacroBuilder - build FFXI macro palettes in game.
Copyright (c) 2026 Linktri. MIT License (see LICENSE).

SAFETY: MacroBuilder only READS your game's USER folder. Everything it writes goes to
<Windower>/addons/MacroBuilder/export/<Character>/. Copy those files into your character's
macro folder yourself, while logged out.
]]

_addon.name     = 'MacroBuilder'
_addon.author   = 'Linktri'
_addon.version  = '0.5.0'
_addon.commands = {'macrobuilder', 'mb'}

require('luau')
local config = require('config')
local mf = require('macrofile')
local ui = require('ui')
local blu = require('blubooks')

--------------------------------------------------------------------------------------------------
-- Settings. Saved to data/settings.xml; config gives each character its own section automatically.
--------------------------------------------------------------------------------------------------
local defaults = {
	-- Name of this character's folder inside <FFXI>/USER/ (e.g. "1a2b3c"). Blank = auto-detect.
	user_folder = '',
	-- Where exports go, relative to the addon folder.
	export_folder = 'export',
	-- bluGuide's folder name inside Windower/addons (for //mb blu: one macro book per bluGuide preset).
	bluguide_folder = 'bluguide',
	-- Book layout. mode 'job' = one book per job; the generator/UI use these numbers.
	layout = {
		mode = 'job',
		-- Default: books 1-22 in job-ID order. Change any number to match your own setup.
		WAR = 1, MNK = 2, WHM = 3, BLM = 4, RDM = 5, THF = 6, PLD = 7, DRK = 8, BST = 9, BRD = 10, RNG = 11,
		SAM = 12, NIN = 13, DRG = 14, SMN = 15, BLU = 16, COR = 17, PUP = 18, DNC = 19, SCH = 20, GEO = 21, RUN = 22,
		-- First book used when a job runs out of room (0 = no overflow books).
		overflow_start = 23,
		-- Optional shared book for trusts/items/etc. (0 = none).
		utility_book = 0,
	},
	-- Weapon skills seen on each job (filled in automatically as you equip weapons), e.g. RDM = '42,41'.
	learned_ws = {},
	ui = {
		show_instructions = true,   -- on-screen click instructions (toggle: [?] button or //mb help toggle)
		show_button = true,         -- the gold "Macro" One-Touch Button (toggle: [Btn] in the title bar or //mb button)
		button = {x = -9999, y = -9999},   -- its spot (-9999 = the starting spot, in the row with Hub, EB2...)
		pos = {x = 200, y = 160},   -- editor window position (drag the title bar to move it)
		font = 'Consolas',
		font_size = 10,
		-- Default target for actions you can use on other players (Cure, Haste...): '<stpc>' or '<t>'.
		support_target = '<stpc>',
	},
}

local settings

--------------------------------------------------------------------------------------------------
-- Paths
--------------------------------------------------------------------------------------------------
local function slashes(p) return (p:gsub('\\', '/')) end
local function with_slash(p) p = slashes(p); return p:sub(-1) == '/' and p or p .. '/' end

local function user_root()
	return with_slash(windower.ffxi_path) .. 'USER/'
end

-- export/<Character>-<macro folder>/, e.g. export/Linktri-c0f3d4/, so it's clear which USER folder the files belong in.
local function export_root()
	local name = (windower.ffxi.get_player() or {}).name or 'Unknown'
	local id = settings.user_folder ~= '' and ('-' .. settings.user_folder) or ''
	return with_slash(windower.addon_path) .. with_slash(settings.export_folder) .. name .. id .. '/'
end

-- backup/<Character>-<macro folder>/
local function backup_root()
	local name = (windower.ffxi.get_player() or {}).name or 'Unknown'
	return with_slash(windower.addon_path) .. 'backup/' .. name .. (settings.user_folder ~= '' and ('-' .. settings.user_folder) or '') .. '/'
end

-- Hard guard: never allow a write path inside the game folder.
local function safe_write_dir(dir)
	local d, game = slashes(dir):lower(), with_slash(windower.ffxi_path):lower()
	return d:sub(1, #game) ~= game
end

local function ensure_dir(dir)
	-- Create each level (create_dir isn't recursive everywhere).
	local path = slashes(dir):match('^/') and '/' or ''
	for part in slashes(dir):gmatch('[^/]+') do
		path = path .. part .. '/'
		if not windower.dir_exists(path) then windower.create_dir(path) end
	end
	return windower.dir_exists(dir)
end

--------------------------------------------------------------------------------------------------
-- Character folder detection
--------------------------------------------------------------------------------------------------
local function msg(text, color) windower.add_to_chat(color or 207, '[MacroBuilder] ' .. text) end
local function err(text) msg(text, 167) end

local function is_macro_folder(dir)
	return windower.file_exists(dir .. 'mcr.ttl') or windower.file_exists(dir .. 'mcr.dat')
end

-- All character folders under USER that contain macro files: { {name=, books=preview}, ... }
local function find_character_folders()
	local found = {}
	if not windower.get_dir then return found end
	local ok, entries = pcall(windower.get_dir, user_root())
	if not ok or type(entries) ~= 'table' then return found end
	for _, e in ipairs(entries) do
		local name = slashes(e):gsub('/$', '')
		if name ~= '.' and name ~= '..' and is_macro_folder(user_root() .. name .. '/') then
			local names = mf.read_book_names(user_root() .. name .. '/')
			local preview = {}
			for i = 1, mf.BOOKS do
				if names[i] ~= '' and not names[i]:match('^Book%d+$') then preview[#preview + 1] = names[i] end
				if #preview == 3 then break end
			end
			local count = 0
			for b = 1, mf.BOOKS do
				for st = 1, mf.SETS do
					local f = io.open(user_root() .. name .. '/' .. mf.set_filename(b, st), 'rb')
					if f then
						local set = mf.parse_set(f:read('*a')); f:close()
						if set then for _, m in ipairs(set.macros) do if m.title ~= '' or m.lines[1] ~= '' then count = count + 1 end end end
					end
				end
			end
			found[#found + 1] = {name = name, preview = count .. ' macros' .. (#preview > 0 and ('; ' .. table.concat(preview, ', ')) or '')}
		end
	end
	table.sort(found, function(a, b) return a.name < b.name end)
	return found
end

-- Returns the macro folder path for this character, or nil (and prints what to do).
local function macro_dir(quiet)
	if settings.user_folder ~= '' then
		local dir = user_root() .. settings.user_folder .. '/'
		if is_macro_folder(dir) then return dir end
		if not quiet then err('Saved folder "' .. settings.user_folder .. '" has no macro files. Run //mb folder to pick again.') end
		return nil
	end
	local found = find_character_folders()
	if #found == 1 then
		settings.user_folder = found[1].name
		settings:save()
		if not quiet then msg('Using macro folder USER/' .. found[1].name .. ' (only one found; saved for this character).') end
		return user_root() .. found[1].name .. '/'
	end
	if not quiet then
		if #found == 0 then
			err('No macro folders found in ' .. user_root() .. '. Set yours with //mb folder <name>.')
		else
			msg(#found .. ' characters have macro folders here. Pick yours with //mb folder <number>:')
			msg('(Tip: the macro count and book names below should match what you see in your in-game macro palette.)')
			for i, f in ipairs(found) do msg(('  %d. %s  (%s)'):format(i, f.name, f.preview ~= '' and f.preview or 'no book names')) end
		end
	end
	return nil
end

--------------------------------------------------------------------------------------------------
-- Library (imported books live here; the UI edits this, export writes it out)
--------------------------------------------------------------------------------------------------
local library = nil   -- { names = {1..40}, heads = {...}, books = {1..40 = {sets = {1..10}}}, source = dir }
local baseline = {}   -- [book] = signature of the book as last imported/exported

-- A book is "dirty" when its macros differ from what was imported or last exported
-- (so undoing every edit clears it again).
local function book_sig(b)
	local parts = {}
	for s = 1, mf.SETS do
		for _, m in ipairs(library.books[b].sets[s].macros) do
			parts[#parts + 1] = m.title
			for j = 1, mf.LINES do parts[#parts + 1] = m.lines[j] or '' end
		end
	end
	return table.concat(parts, '\0')
end
local function is_dirty(b) return library ~= nil and book_sig(b) ~= baseline[b] end
local function dirty_any()
	if not library then return false end
	for b = 1, mf.BOOKS do if is_dirty(b) then return true end end
	return false
end

local function import()
	local dir = macro_dir()
	if not dir then return false end
	local names, heads = mf.read_book_names(dir)
	local lib = {names = names, heads = heads, books = {}, source = dir}
	local used, problems = 0, 0
	for b = 1, mf.BOOKS do
		local book = {sets = {}}
		for s = 1, mf.SETS do
			local set, why = mf.read_set(dir, b, s)
			if not set then
				problems = problems + 1
				err(('Book %d set %d unreadable (%s); treated as blank.'):format(b, s, why))
				set = mf.empty_set()
			end
			local in_set = 0
			for _, m in ipairs(set.macros) do
				if m.title ~= '' or m.lines[1] ~= '' then in_set = in_set + 1 end
			end
			used = used + in_set
			-- A stale checksum on an EMPTY set is common and harmless (the game leaves them behind),
			-- so only warn when the set actually has macros. Export always writes a correct checksum.
			if set.checksum_ok == false and in_set > 0 then
				problems = problems + 1
				err(('Book %d set %d has a bad checksum; imported anyway (export will write a correct one).'):format(b, s))
			end
			book.sets[s] = set
		end
		lib.books[b] = book
	end
	library = lib
	baseline = {}
	for b = 1, mf.BOOKS do baseline[b] = book_sig(b) end
	msg(('Imported 40 books (%d macros in use)%s. Nothing in your game folder was changed.')
		:format(used, problems > 0 and (', ' .. problems .. ' warning(s)') or ''))
	return true
end

-- Paths as Windows shows them (for instructions people will follow in File Explorer).
local function win_path(p) return (p:gsub('/', '\\'):gsub('\\$', '')) end

local function user_dir() return user_root() .. settings.user_folder .. '/' end

-- Writes "HOW TO INSTALL.txt" into the export folder, with this player's real paths.
local function write_instructions(root, example_book)
	local ex = root .. example_book .. '/'
	local L = {
		'MacroBuilder - how to install your exported macros',
		'===================================================',
		'',
		'Exported files (this folder):',
		'  ' .. win_path(root),
		'',
		'Your character\'s macro folder (where they go):',
		'  ' .. win_path(user_dir()),
		'',
		'Each "MacroBook## - <name>" folder holds one macro book (10 .dat files).',
		'',
		'STEPS',
		'1. Log out of the game completely (the game can overwrite macro files that change while you are logged in).',
		'2. Back up first: click Backup in the MacroBuilder window (or type //mb backup) while logged in.',
		'   Backups go to: ' .. win_path(backup_root()),
		'3. Open the MacroBook folder you want, for example:',
		'     ' .. win_path(ex),
		'4. Copy all of its .dat files into your macro folder, and choose "Replace the files in the destination".',
		'5. Only if you renamed books: also copy mcr.ttl and mcr_2.ttl from the BookNames folder.',
		'6. Log in and check the book in your macro palette.',
		'',
		'TO UNDO',
		'Log out, open your newest backup folder (in the backup path above), and copy everything in it',
		'back into your macro folder, choosing "Replace the files in the destination".',
		'',
		'This file is rewritten every time you export.',
	}
	if user_dir():lower():find('program files', 1, true) then
		table.insert(L, #L, 'Note: your game is under Program Files, so Windows may ask for administrator permission; click Continue.')
	end
	local f = io.open(root .. 'HOW TO INSTALL.txt', 'wb')
	if not f then return false end
	f:write(table.concat(L, '\r\n') .. '\r\n')
	f:close()
	return true
end

-- Folder for one book: "MacroBook08 - DarkKnight" (number zero-padded so folders sort in order).
local function book_folder(b)
	local name = (library.names[b] or ''):gsub('[^%w%s%-_]', ''):gsub('^%s+', ''):gsub('%s+$', '')
	return ('MacroBook%02d'):format(b) .. (name ~= '' and (' - ' .. name) or '')
end

local function export(which)
	if not library then err('Nothing imported yet. Run //mb import first.') return end
	local root = export_root()
	if not safe_write_dir(root) then err('Export folder is inside the game folder; refusing to write.') return end
	local books = {}
	if type(which) == 'table' then
		books = which
	elseif which == 'all' or not which then
		for b = 1, mf.BOOKS do books[#books + 1] = b end
	else
		local b = tonumber(which)
		if not b or b < 1 or b > mf.BOOKS then err('Usage: //mb export <1-40|all>') return end
		books[1] = b
	end
	for _, b in ipairs(books) do
		local dir = root .. book_folder(b) .. '/'
		if not ensure_dir(dir) then err('Could not create ' .. dir) return end
		local ok, e = mf.write_book(dir, b, library.books[b])
		if not ok then err('Export failed on book ' .. b .. ': ' .. tostring(e)) return end
	end
	-- Book names (mcr.ttl / mcr_2.ttl) cover all 40 books, so they get their own folder.
	local names_dir = root .. 'BookNames/'
	if not ensure_dir(names_dir) then err('Could not create ' .. names_dir) return end
	local ok, e = mf.write_book_names(names_dir, library.names, library.heads)
	if not ok then err('Writing book names failed: ' .. tostring(e)) return end
	for _, b in ipairs(books) do baseline[b] = book_sig(b) end
	if ui.is_open() then ui.render() end
	write_instructions(root, book_folder(books[1]))
	if #books == 1 then
		msg(('Exported Book %d (%s) to: %s'):format(books[1], library.names[books[1]], win_path(root .. book_folder(books[1]))))
	else
		msg(('Exported %d books to: %s'):format(#books, win_path(root)))
	end
	msg('To install: log out, then copy the .dat files into ' .. win_path(user_dir()))
	msg('Full steps (backup, undo): HOW TO INSTALL.txt in the export folder.')
end

--------------------------------------------------------------------------------------------------
-- //mb blu: build a macro book for each bluGuide preset that has a book number, and export them.
--------------------------------------------------------------------------------------------------
local function cmd_blu(args)
	local force = args[#args] and args[#args]:lower() == 'force'
	if force then table.remove(args) end
	local arg = table.concat(args, ' ')
	if not library and not import() then return end
	local dir = with_slash(windower.addon_path) .. '../' .. settings.bluguide_folder .. '/'
	local presets, warnings = blu.read_presets(dir)
	if #presets == 0 then
		err('No bluGuide presets found in ' .. win_path(dir) .. '. Install bluGuide, or set its folder name: //mb bluguide <folder>')
		return
	end
	if arg == '' or arg:lower() == 'list' then
		msg('bluGuide presets and their macro books (//mb blu all builds them all):')
		for _, p in ipairs(presets) do
			msg(('  %-22s %s%s'):format(p.name, p.book and ('book ' .. p.book) or 'no book', p.user and '  (yours)' or ''))
		end
		return
	end
	local learned = windower.ffxi.get_spells() or {}
	local home = blu.home_keys(presets, learned)
	local chosen = {}
	for _, p in ipairs(presets) do
		if p.book and (arg:lower() == 'all' or tostring(p.book) == arg or p.name:lower() == arg:lower()) then chosen[#chosen + 1] = p end
	end
	if #chosen == 0 then err('No preset with a book matches "' .. arg .. '". //mb blu list shows them.') return end

	local your_titles = blu.collect_titles(library)
	local main = library.books[settings.layout.BLU or 16]
	local set10 = main and main.sets[10]
	local built = {}
	for _, p in ipairs(chosen) do
		local b = p.book
		if b < 1 or b > mf.BOOKS then
			err(p.name .. ': book ' .. b .. ' is out of range (1-40).')
		elseif blu.used(library.books[b]) and not (library.names[b] or ''):match('^BLU') and not force then
			err(('Book %d (%s) already has macros that aren\'t a BLU preset book; skipped. "//mb blu %s force" replaces it.')
				:format(b, library.names[b] or '?', p.name))
		else
			local book, info = blu.build(p, home, learned, settings.ui.support_target, set10, warnings, your_titles)
			library.books[b] = book
			library.names[b] = blu.title(p)
			built[#built + 1] = b
			msg(('Built book %d "%s": %d spells%s.'):format(b, library.names[b], info.count,
				#info.overflow > 0 and (', ' .. #info.overflow .. ' left out (no room)') or ''))
		end
	end
	for _, w in ipairs(warnings) do err(w) end
	if #built > 0 then export(built) end
end

-- Copies every macro file from the game's macro folder (READ-ONLY) into a new timestamped folder:
-- backup/<Character>-<macro folder>/<YYYY-MM-DD HHMMSS>/. Byte-for-byte, then verified by reading back.
local function backup()
	local src = macro_dir()
	if not src then return false end
	local dir = backup_root() .. os.date('%Y-%m-%d %H%M%S') .. '/'
	if not safe_write_dir(dir) then err('Backup folder is inside the game folder; refusing to write.') return false end
	if not ensure_dir(dir) then err('Could not create ' .. dir) return false end
	local names = {'mcr.ttl', 'mcr_2.ttl'}
	for b = 1, mf.BOOKS do for st = 1, mf.SETS do names[#names + 1] = mf.set_filename(b, st) end end
	local copied, failed = 0, 0
	for _, n in ipairs(names) do
		local f = io.open(src .. n, 'rb')
		if f then
			local data = f:read('*a'); f:close()
			local out = io.open(dir .. n, 'wb')
			if out then out:write(data); out:close() end
			local chk = io.open(dir .. n, 'rb')
			local back = chk and chk:read('*a'); if chk then chk:close() end
			if back == data then copied = copied + 1 else failed = failed + 1; err('Backup of ' .. n .. ' did not verify.') end
		end
	end
	if failed > 0 then err(('Backup finished with %d problem(s); %d file(s) copied to %s'):format(failed, copied, win_path(dir))) return false end
	msg(('Backed up %d macro files to: %s'):format(copied, win_path(dir)))
	msg('To restore: log out, then copy everything in that folder back into ' .. win_path(user_dir()))
	return true
end

--------------------------------------------------------------------------------------------------
-- Weapon skill learning: the game only lists WS for the weapon in hand, so remember them per job.
--------------------------------------------------------------------------------------------------
local res = require('resources')
local P = require('palette')

local function learned_ids(job)
	local ids = {}
	local str = settings and type(settings.learned_ws) == 'table' and settings.learned_ws[job]
	if type(str) == 'number' then str = tostring(str) end   -- settings.xml turns a lone id into a number
	if type(str) == 'string' then for n in str:gmatch('%d+') do ids[#ids + 1] = tonumber(n) end end
	return ids
end

local function learn_ws(quiet)
	if not settings then return end
	local p = windower.ffxi.get_player()
	local abil = windower.ffxi.get_abilities()
	if not p or not p.main_job or not abil then return end
	local job = p.main_job
	local have = {}
	for _, id in ipairs(learned_ids(job)) do have[id] = true end
	local new, types = 0, {}
	for _, id in ipairs(abil.weapon_skills or {}) do
		if not have[id] and res.weapon_skills[id] then
			have[id] = true
			new = new + 1
			types[P.WEAPON_TYPES[res.weapon_skills[id].skill] or 'Other'] = true
		end
	end
	if new == 0 then return end
	local list = {}
	for id in pairs(have) do list[#list + 1] = id end
	table.sort(list)
	if type(settings.learned_ws) ~= 'table' then settings.learned_ws = {} end
	settings.learned_ws[job] = table.concat(list, ',')
	settings:save()
	if not quiet then
		local t = {}
		for k in pairs(types) do t[#t + 1] = k end
		table.sort(t)
		msg(('Recorded %d weapon skill(s) for %s (%s).'):format(new, job, table.concat(t, ', ')))
	end
	if ui.is_open() then ui.refresh_lists() end
end

local function cmd_ws()
	local p = windower.ffxi.get_player()
	if not p then return end
	local by = {}
	for _, id in ipairs(learned_ids(p.main_job)) do
		local w = res.weapon_skills[id]
		if w then
			local t = P.WEAPON_TYPES[w.skill] or 'Other'
			by[t] = by[t] or {}
			table.insert(by[t], w.en)
		end
	end
	msg('Weapon skills recorded for ' .. p.main_job .. ' (equip other weapons to add theirs):')
	local any = false
	for _, id in ipairs({1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 25, 26}) do
		local t = P.WEAPON_TYPES[id]
		if by[t] then any = true; table.sort(by[t]); msg('  ' .. t .. ': ' .. table.concat(by[t], ', ')) end
	end
	if not any then msg('  none yet') end
end

--------------------------------------------------------------------------------------------------
-- Commands
--------------------------------------------------------------------------------------------------
local function cmd_books()
	if not library then err('Nothing imported yet. Run //mb import first.') return end
	for b = 1, mf.BOOKS do
		local n = 0
		for s = 1, mf.SETS do
			for _, m in ipairs(library.books[b].sets[s].macros) do
				if m.title ~= '' or m.lines[1] ~= '' then n = n + 1 end
			end
		end
		local default_name = library.names[b] == '' or library.names[b]:match('^Book%d+$')
		if n > 0 or not default_name then
			msg(('%2d. %-15s %3d macros'):format(b, library.names[b] ~= '' and library.names[b] or '(unnamed)', n))
		end
	end
end

local function cmd_show(book, set_n)
	if not library then err('Nothing imported yet. Run //mb import first.') return end
	book, set_n = tonumber(book), tonumber(set_n) or 1
	if not book or book < 1 or book > mf.BOOKS or set_n < 1 or set_n > mf.SETS then err('Usage: //mb show <book 1-40> [set 1-10]') return end
	msg(('Book %d (%s), set %d:'):format(book, library.names[book], set_n))
	local set = library.books[book].sets[set_n]
	for i = 1, mf.MACROS do
		local m = set.macros[i]
		if m.title ~= '' or m.lines[1] ~= '' then
			local key = (i <= 10 and 'Ctrl ' or 'Alt ') .. ((i - 1) % 10 + 1)
			msg(('  %-7s %-8s  %s'):format(key, m.title, mf.display_line(m.lines[1])))
		end
	end
end

local function cmd_folder(arg)
	local found = find_character_folders()
	if not arg then
		msg('Current: ' .. (settings.user_folder ~= '' and ('USER/' .. settings.user_folder) or '(not set)'))
		if #found == 0 then msg('No macro folders detected; set one with //mb folder <name>.') end
		for i, f in ipairs(found) do msg(('  %d. %s  (%s)'):format(i, f.name, f.preview ~= '' and f.preview or 'no book names')) end
		return
	end
	local pick = tonumber(arg) and found[tonumber(arg)] and found[tonumber(arg)].name or arg
	if pick:find('[/\\%.]') then err('Folder name only, no paths.') return end
	if not is_macro_folder(user_root() .. pick .. '/') then err('USER/' .. pick .. ' has no macro files.') return end
	settings.user_folder = pick
	settings:save()
	library = nil
	msg('Macro folder set to USER/' .. pick .. ' for this character. Run //mb import.')
end

local function cmd_help(arg)
	if arg == 'toggle' then
		settings.ui.show_instructions = not settings.ui.show_instructions
		settings:save()
		msg('On-screen click instructions: ' .. (settings.ui.show_instructions and 'on' or 'off'))
		return
	end
	msg('MacroBuilder v' .. _addon.version .. ' - commands (//mb or //macrobuilder):')
	msg('  ui                  open/close the editor (opens at your current job\'s book)')
	msg('  button [on|off|reset]  the gold Macro button that opens the editor ([Btn] in the title bar too)')
	msg('  find <text>         filter the editor\'s action list (//mb find to clear)')
	msg('  title <text>        rename the selected slot (8 characters max)')
	msg('  undo                undo the last edit')
	msg('  templates           list layout templates (reloads the templates folder)')
	msg('  ws                  list weapon skills recorded for this job, by weapon type')
	msg('  template <name>     apply a template to the set open in the editor')
	msg('  import              read all your books (read-only)')
	msg('  books               list books and how many macros each has')
	msg('  show <book> [set]   print a set to chat')
	msg('  export <book|all>   write books to the MacroBuilder export folder')
	msg('  blu [list|all|<book>|<preset>]  build + export a BLU book for each bluGuide preset')
	msg('  backup              copy your current macro files into the MacroBuilder backup folder')
	msg('  folder [n|name]     show or choose your character\'s macro folder')
	msg('  help toggle         turn on-screen click instructions on/off')
end

windower.register_event('addon command', function(cmd, ...)
	cmd = cmd and cmd:lower() or 'help'
	local args = {...}
	if not settings then err('Log in to a character first.') return end
	if cmd == 'ui' or cmd == 'open' or cmd == 'edit' then
		if dirty_any() and ui.is_open() then msg('Closing; unexported edits stay in memory until you reload or re-import.') end
		ui.toggle()
	elseif cmd == 'close' then ui.close()
	elseif cmd == 'button' then
		local v = (args[1] or ''):lower()
		if v == 'reset' then ui.button_reset(); msg('Macro button moved back to its starting spot.')
		else
			local on = (v == 'on') or (v ~= 'off' and settings.ui.show_button == false)
			ui.set_button(on)
			msg('Macro button ' .. (on and 'on (click it to open the editor; drag to move it).' or 'off. //mb ui still opens the editor.'))
		end
	elseif cmd == 'backup' then backup()
	elseif cmd == 'templates' then ui.load_templates(true)
	elseif cmd == 'ws' then learn_ws(true); cmd_ws()
	elseif cmd == 'template' then ui.apply_template(table.concat(args, ' '))
	elseif cmd == 'find' then ui.find(table.concat(args, ' '))
	elseif cmd == 'title' then ui.set_title(table.concat(args, ' '))
	elseif cmd == 'undo' then ui.undo()
	elseif cmd == 'import' then
		if dirty_any() and args[1] ~= 'force' then
			err('You have unexported edits. Export them first, or //mb import force to discard them.')
			return
		end
		import()
		if ui.is_open() then ui.open() end
	elseif cmd == 'books' then cmd_books()
	elseif cmd == 'show' then cmd_show(args[1], args[2])
	elseif cmd == 'export' then export(args[1] and args[1]:lower())
	elseif cmd == 'blu' then cmd_blu(args)
	elseif cmd == 'bluguide' then
		if args[1] then settings.bluguide_folder = args[1]; settings:save() end
		msg('bluGuide folder: addons/' .. settings.bluguide_folder)
	elseif cmd == 'folder' then cmd_folder(args[1])
	else cmd_help(args[1] and args[1]:lower()) end
end)

local function on_ready()
	settings = config.load(defaults)
	library, baseline = nil, {}
	ui.init({
		settings = settings,
		mf = mf,
		msg = msg,
		is_dirty = is_dirty,
		library = function() return library end,
		ensure_library = function() return library ~= nil or import() end,
		export = function(book) export(tostring(book)) end,
		backup = function() backup() end,
		learned_ws = function() local p = windower.ffxi.get_player(); return p and learned_ids(p.main_job) or {} end,
	})
	learn_ws(true)
	ui.button_refresh()
end

windower.register_event('mouse', function(kind, x, y, delta, blocked)
	if blocked or not settings then return end
	return ui.mouse(kind, x, y, delta)
end)

windower.register_event('keyboard', function(dik, down)
	if settings then ui.keyboard(dik, down) end
end)

windower.register_event('job change', function()
	if not settings then return end
	coroutine.schedule(function()
		learn_ws(false)
		if ui.is_open() then ui.open() end
	end, 2)
end)

-- 0x0AC = ability list update; it arrives when the usable weapon skills change (e.g. new weapon).
windower.register_event('incoming chunk', function(id)
	if id == 0x0AC and settings then coroutine.schedule(function() learn_ws(false) end, 1) end
end)

windower.register_event('logout', function()
	if settings then ui.close() end
	settings = nil
end)

windower.register_event('load', function()
	if windower.ffxi.get_info().logged_in then on_ready() end
end)
windower.register_event('login', function() coroutine.schedule(on_ready, 2) end)
