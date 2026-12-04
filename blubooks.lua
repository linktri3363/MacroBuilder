--------------------------------------------------------------------------------------------------
-- blubooks.lua - one macro book per bluGuide preset, for Blue Mage.
-- Part of MacroBuilder, by Linktri. MIT License.
--
-- Reads bluGuide's presets (its presets/ and data/presets/ folders) and builds a book for each one
-- that names a book number (book = 24 in the preset file):
--   Set 1  Ctrl: BLU job abilities          Alt: spells 1-10
--   Set 2  Ctrl: Unbridled spells           Alt: spells 11-20
--   Set 3  Ctrl: /WAR                       Alt: /SAM
--   Set 4  /NIN (both rows)
--   Set 5  /DNC (both rows)
--   Set 6  Ctrl: /RDM                       Alt: /WHM
--   Set 7  Ctrl: /SCH                       Alt: /BLM
--   Set 8  Ctrl: /THF                       Alt: /DRK
--   Set 9  Weapon skills (sword on Ctrl, high-end sword and club on Alt)
--   Set 10 Copied from your main BLU book's set 10 (items, warps), if it has one
-- Subjob and weapon skill keys match the standard positions used on every other job's book.
--
-- "Home keys": a spell that appears in more than one built-in preset gets the same key in every
-- book, so switching presets doesn't move it. Everything here is the game's own commands
-- (/ja, /ma, /ws, /item, /wait) - no Windower commands in any macro.
--------------------------------------------------------------------------------------------------
local res = require('resources')
local P = require('palette')
local mf = require('macrofile')

local B = {}

-- One entry per key: {command, name, target, title (optional)}
local function ja(name, target, title) return {'/ja', name, target or '<me>', title} end
local function ma(name, target, title) return {'/ma', name, target or '<me>', title} end
local function ws(name, title) return {'/ws', name, '<t>', title} end

local BLU_JA = {
	ja('Azure Lore'), ja('Chain Affinity'), ja('Burst Affinity'), ja('Convergence'), ja('Diffusion'),
	ja('Efflux'), ja('Unbridled Learning'), ja('Unbridled Wisdom'),
}

-- Unbridled spells: each macro uses Unbridled Learning first (a wasted /ja is harmless if it's up).
local UNBRIDLED = {'Mighty Guard', 'Carcharian Verve', 'Harden Shell', 'Pyric Bulwark', 'Tourbillion',
	'Bilgestorm', 'Bloodrake', 'Cesspool', 'Tearing Gust', 'Cruel Joke'}

local PAGES = {
	[3] = {
		ctrl = {ja('Provoke', '<t>'), ja('Berserk'), ja('Defender'), ja('Warcry'), ja('Aggressor', '<me>', 'Aggressr')},
		alt = {ja('Meditate'), ja('Hasso'), ja('Third Eye'), ja('Seigan'), nil, nil, nil, ja('Warding Circle', '<me>', 'WardCirc'), ja('Sekkanoki', '<me>', 'Sekkanok')},
	},
	[4] = {
		ctrl = {ma('Utsusemi: Ichi', '<me>', 'UtsIchi'), ma('Utsusemi: Ni', '<me>', 'UtsNi'), ja('Yonin'), ja('Innin'),
			ma('Kurayami: Ni', '<t>', 'KuraNi'), ma('Hojo: Ni', '<t>', 'HojoNi'), ma('Jubaku: Ichi', '<t>', 'JubaIchi'),
			ma('Dokumori: Ichi', '<t>', 'DokuIchi'), ma('Tonko: Ni', '<me>', 'TonkoNi'), ma('Monomi: Ichi', '<me>', 'Monomi')},
		alt = {ma('Katon: Ni', '<t>', 'KatonNi'), ma('Suiton: Ni', '<t>', 'SuitonNi'), ma('Doton: Ni', '<t>', 'DotonNi'),
			ma('Hyoton: Ni', '<t>', 'HyotonNi'), ma('Huton: Ni', '<t>', 'HutonNi'), ma('Raiton: Ni', '<t>', 'RaitonNi'),
			ma('Tonko: Ichi', '<me>', 'TonkoIch'), ma('Kurayami: Ichi', '<t>', 'KuraIchi'), ma('Hojo: Ichi', '<t>', 'HojoIchi')},
	},
	[5] = {
		ctrl = {ja('Violent Flourish', '<t>', 'Violent'), ja('Quickstep', '<t>', 'Quickstp'), ja('Box Step', '<t>', 'BoxStep'),
			ja('Stutter Step', '<t>', 'StutStep'), ja('Animated Flourish', '<t>', 'Animated'), ja('Desperate Flourish', '<t>', 'Desperat'),
			ja('Reverse Flourish', '<me>', 'Reverse'), ja('Drain Samba II', '<me>', 'DrainSm2'), ja('Haste Samba', '<me>', 'HasteSmb'),
			ja('Aspir Samba', '<me>', 'AspirSmb')},
		alt = {ja('Contradance', '<me>', 'Contra'), ja('Building Flourish', '<me>', 'Building'), ja('Chocobo Jig', '<me>', 'ChocoJig'),
			ja('Curing Waltz III', '<stpc>', 'CWaltz3'), ja('Curing Waltz II', '<stpc>', 'CWaltz2'), ja('Curing Waltz', '<stpc>', 'CWaltz'),
			nil, ja('Divine Waltz', '<me>', 'DivWaltz'), ja('Healing Waltz', '<stpc>', 'HealWltz'), ja('Spectral Jig', '<me>', 'SpecJig')},
	},
	[6] = {
		ctrl = {ma('Refresh', '<stpc>'), ma('Phalanx'), ja('Convert'), ma('Dispel', '<t>'), ma('Dia II', '<t>', 'Dia2'),
			ma('Slow', '<t>'), ma('Paralyze', '<t>'), ma('Gravity', '<t>'), ma('Bind', '<t>')},
		alt = {ma('Cure IV', '<stpc>', 'Cure4'), ma('Cure III', '<stpc>', 'Cure3'), ma('Curaga II', '<stpc>', 'Curaga2'),
			ma('Haste', '<stpc>'), ma('Erase', '<stpc>'), ma('Stoneskin', '<me>', 'Stonskin'), ma('Blink'), ma('Aquaveil'),
			ma('Raise', '<stpc>'), ma('Paralyna', '<stpc>')},
	},
	[7] = {
		ctrl = {ja('Light Arts', '<me>', 'LghtArts'), ja('Addendum: White', '<me>', 'AddWhite'), ja('Accession', '<me>', 'Accessn'),
			ja('Penury'), ja('Celerity'), ja('Sublimation', '<me>', 'Sublimat'), ja('Dark Arts', '<me>', 'DarkArts'),
			ja('Addendum: Black', '<me>', 'AddBlack'), ja('Manifestation', '<me>', 'Manifest'), ja('Alacrity')},
		alt = {ja('Elemental Seal', '<me>', 'ElemSeal'), ma('Stun', '<t>'), ma('Sleepga', '<t>'), ma('Sleepga II', '<t>', 'Sleepga2'),
			ma('Sleep II', '<t>', 'Sleep2'), ma('Aspir', '<t>'), ma('Drain', '<t>'), ma('Aero III', '<t>', 'Aero3'),
			ma('Escape'), ma('Warp')},
	},
	[8] = {
		ctrl = {ja('Sneak Attack', '<me>', 'SneakAtk'), ja('Trick Attack', '<me>', 'TrickAtk'), ja('Steal', '<t>'), ja('Mug', '<t>'),
			ja('Flee'), ja('Hide')},
		alt = {ja('Arcane Circle', '<me>', 'ArcCircl'), ja('Last Resort', '<me>', 'LastRes'), ja('Weapon Bash', '<t>', 'WpnBash'),
			ja('Souleater', '<me>', 'Souleatr'), ja('Consume Mana', '<me>', 'ConsMana'), ma('Stun', '<t>'), ma('Absorb-TP', '<t>', 'AbsorbTP'),
			ma('Poisonga', '<t>'), ma('Bio II', '<t>', 'Bio2')},
	},
	[9] = {
		ctrl = {ws('Fast Blade', 'FastBl'), ws('Burning Blade', 'BurningB'), ws('Red Lotus Blade', 'RedLotus'), ws('Flat Blade', 'FlatBl'),
			ws('Shining Blade', 'ShiningB'), ws('Seraph Blade', 'SeraphB'), ws('Circle Blade', 'CircleBl'), ws('Spirits Within', 'SpiritsW'),
			ws('Vorpal Blade', 'VorpalBl'), ws('Swift Blade', 'SwiftBl')},
		alt = {ws('Savage Blade', 'SavageB'), ws('Sanguine Blade', 'Sanguine'), ws('Requiescat', 'Requiesc'), ws('Expiacion', 'Expiacn'),
			nil, ws('Chant du Cygne', 'ChantdC'), nil, ws('Black Halo', 'BlkHalo'), ws('Realmrazer', 'Realmrzr'), ws('Judgment', 'Judgmnt')},
	},
}

local ITEMS = {{'/item', 'Holy Water', '<me>', 'HolyWatr'}, {'/item', 'Echo Drops', '<me>', 'EchoDrop'},
	{'/item', 'Panacea', '<me>', 'Panacea'}, {'/item', 'Remedy', '<me>', 'Remedy'}}

--------------------------------------------------------------------------------------------------
-- Reading bluGuide's presets
--------------------------------------------------------------------------------------------------
-- The game's names for these spells are short forms; these are the long ones people type.
local ALIASES = {
	naturesmeditation = 'natmeditation', windsofpromyvion = 'windsofpromy', everyonesgrudge = 'evryonegrudge',
	tempestuousupheaval = 'temupheaval', quadruplecontinuum = 'quadcontinuum', quadrupedcontinuum = 'quadcontinuum',
	atramentouslibations = 'atralibations', orcishcounterstance = 'ocounterstance', blindingfulmination = 'blindingfulgor',
}
local function norm(s) return (s:lower():gsub('[^%w]', '')) end

local blue
local function blue_id(name)
	if not blue then
		blue = {}
		for id, s in pairs(res.spells) do
			if s.type == 'BlueMagic' and s.en then blue[norm(s.en)] = id end
		end
	end
	local n = norm(name)
	return blue[ALIASES[n] or n]
end
B.blue_id = blue_id

local function read(path)
	local f = io.open(path, 'rb')
	if not f then return nil end
	local s = f:read('*a'); f:close()
	return s
end

local function load_dir(dir, user, out, warnings)
	local ok, files = pcall(windower.get_dir, dir)
	if not ok or type(files) ~= 'table' then return end
	table.sort(files)
	for _, file in ipairs(files) do
		if file:lower():match('%.lua$') then
			local src = read(dir .. file)
			local chunk, e = src and loadstring(src, '=' .. file)
			if chunk then
				setfenv(chunk, {})   -- sandbox: a preset can only return data
				local ok2, t = pcall(chunk)
				if ok2 and type(t) == 'table' and type(t.name) == 'string' and type(t.spells) == 'table' then
					local p = {name = t.name, file = file, user = user, book = tonumber(t.book), book_title = t.book_title, entries = {}}
					for k, e2 in ipairs(t.spells) do
						local names = type(e2) == 'string' and {e2} or (type(e2) == 'table' and e2 or {})
						local ids = {}
						for _, n in ipairs(names) do
							if type(n) == 'string' then
								local id = blue_id(n)
								if id then ids[#ids + 1] = id
								else warnings[#warnings + 1] = ('%s, entry %d: unknown spell "%s"'):format(file, k, n) end
							end
						end
						if #ids > 0 then p.entries[#p.entries + 1] = ids end
					end
					out[#out + 1] = p
				else
					warnings[#warnings + 1] = file .. ': not a preset (' .. tostring(ok2 and 'needs name and spells' or t) .. ')'
				end
			elseif src then
				warnings[#warnings + 1] = file .. ': ' .. tostring(e)
			end
		end
	end
end

-- All presets: built-in (bluGuide/presets) then yours (bluGuide/data/presets). Returns list, warnings.
function B.read_presets(bluguide_dir)
	local out, warnings = {}, {}
	load_dir(bluguide_dir .. 'presets/', false, out, warnings)
	load_dir(bluguide_dir .. 'data/presets/', true, out, warnings)
	return out, warnings
end

--------------------------------------------------------------------------------------------------
-- Home keys
--------------------------------------------------------------------------------------------------
-- The spell an entry uses: first choice you've learned (or the first choice).
local function pick(ids, learned, taken)
	for _, id in ipairs(ids) do if learned[id] and not taken[id] then return id end end
	for _, id in ipairs(ids) do if not taken[id] then return id end end
end

local function spells_of(p, learned)
	local list, taken = {}, {}
	for _, ids in ipairs(p.entries) do
		local id = pick(ids, learned, taken)
		if id then list[#list + 1], taken[id] = id, true end
	end
	return list
end

-- Spell id -> key 1-20, from the built-in presets only (so your own presets never move them).
-- Spells in the most presets choose first; two spells that share a preset never share a key.
function B.home_keys(presets, learned)
	local count, together = {}, {}
	for _, p in ipairs(presets) do
		if not p.user then
			local list = spells_of(p, learned)
			for _, a in ipairs(list) do
				count[a] = (count[a] or 0) + 1
				together[a] = together[a] or {}
				for _, b in ipairs(list) do if a ~= b then together[a][b] = true end end
			end
		end
	end
	local order = {}
	for id, n in pairs(count) do if n >= 2 then order[#order + 1] = id end end
	table.sort(order, function(a, b)
		if count[a] ~= count[b] then return count[a] > count[b] end
		return res.spells[a].en < res.spells[b].en
	end)
	local home, used_by = {}, {}
	for _, id in ipairs(order) do
		for key = 1, 20 do
			local clash = false
			for other in pairs(used_by[key] or {}) do if together[id][other] then clash = true break end end
			if not clash then
				home[id] = key
				used_by[key] = used_by[key] or {}
				used_by[key][id] = true
				break
			end
		end
	end
	return home
end

--------------------------------------------------------------------------------------------------
-- Building a book
--------------------------------------------------------------------------------------------------
local function lookup(cmd, name)
	if cmd == '/ma' then return res.spells:with('en', name)
	elseif cmd == '/ja' then return res.job_abilities:with('en', name)
	elseif cmd == '/ws' then return res.weapon_skills:with('en', name)
	elseif cmd == '/item' then return res.items:with('en', name) end
end

-- True if `title` is a shortened form of `name`: same first letter, and its letters appear in the
-- name in order (digits are ignored, so Cure4 counts for Cure IV). "SuddnLng" counts for Sudden Lunge;
-- a nickname like "Stun" on Tail Slap or "Haste" on Erratic Flutter doesn't.
local function abbreviates(title, name)
	local t = title:lower():gsub('[^%a]', '')
	local n = name:lower():gsub('[^%a]', '')
	if t == '' or t:sub(1, 1) ~= n:sub(1, 1) then return false end
	local pos = 1
	for i = 1, #t do
		pos = n:find(t:sub(i, i), pos, true)
		if not pos then return false end
		pos = pos + 1
	end
	return true
end
B.abbreviates = abbreviates

-- Titles you already use: "<command> <name>" -> title, collected from your imported books.
-- Generated macros reuse your title for the same action, so the BLU books read like your others,
-- but only when it's a short form of the real name (nicknames get a title made from the name).
function B.collect_titles(library)
	local titles, count = {}, {}
	for b = 1, mf.BOOKS do
		for _, set in ipairs(library.books[b] and library.books[b].sets or {}) do
			for _, m in ipairs(set.macros) do
				local cmd, name = (m.lines[1] or ''):match('^(/%a+) "([^"]+)"')
				if cmd and m.title ~= '' and abbreviates(m.title, name) then
					cmd = ({['/magic'] = '/ma', ['/jobability'] = '/ja', ['/weaponskill'] = '/ws'})[cmd] or cmd
					local key = cmd .. ' ' .. name:lower()
					count[key] = count[key] or {}
					count[key][m.title] = (count[key][m.title] or 0) + 1
				end
			end
		end
	end
	for key, c in pairs(count) do
		local best, n = nil, 0
		for t, k in pairs(c) do if k > n or (k == n and t < best) then best, n = t, k end end
		titles[key] = best
	end
	return titles
end

local titles = {}
local function title_for(cmd, name, given)
	return titles[cmd .. ' ' .. name:lower()] or given or P.title(name)
end

local function macro(entry, warnings)
	local cmd, name, target, title = entry[1], entry[2], entry[3], entry[4]
	if not lookup(cmd, name) then warnings[#warnings + 1] = 'unknown ' .. cmd .. ' "' .. name .. '" (left blank)' return mf.empty_macro() end
	return {title = title_for(cmd, name, title), lines = {('%s "%s" %s'):format(cmd, name, target), '', '', '', '', ''}}
end

local function fill(set, row, list, warnings)
	for n = 1, 10 do
		if list[n] then set.macros[mf.slot(row, n)] = macro(list[n], warnings) end
	end
end

-- Builds the 10 sets for one preset. `set10` = a set to copy as set 10 (or nil).
-- Returns book, info {placed = {id -> key}, overflow = {ids}}.
function B.build(preset, home, learned, support_target, set10, warnings, your_titles)
	titles = your_titles or {}
	local book = {sets = {}}
	for s = 1, mf.SETS do book.sets[s] = mf.empty_set() end

	-- Set 1 Ctrl: BLU job abilities
	fill(book.sets[1], 'ctrl', BLU_JA, warnings)

	-- Spells on Alt of sets 1-2: home keys first, then the rest in the preset's order.
	local list = spells_of(preset, learned)
	local key_of, taken = {}, {}
	for _, id in ipairs(list) do
		local k = home[id]
		if k and not taken[k] then key_of[id], taken[k] = k, true end
	end
	local overflow = {}
	for _, id in ipairs(list) do
		if not key_of[id] then
			for k = 1, 20 do if not taken[k] then key_of[id], taken[k] = k, true break end end
			if not key_of[id] then overflow[#overflow + 1] = id end
		end
	end
	for id, k in pairs(key_of) do
		local s = res.spells[id]
		local target = P.default_target(s.targets, support_target)
		local set = k <= 10 and book.sets[1] or book.sets[2]
		set.macros[mf.slot('alt', (k - 1) % 10 + 1)] = {title = title_for('/ma', s.en), lines = {('/ma "%s" %s'):format(s.en, target), '', '', '', '', ''}}
	end

	-- Set 2 Ctrl: Unbridled spells (Unbridled Learning, a short wait, then the spell)
	for n, name in ipairs(UNBRIDLED) do
		local s = res.spells:with('en', name)
		if s then
			local target = P.default_target(s.targets, support_target)
			book.sets[2].macros[mf.slot('ctrl', n)] = {title = title_for('/ma', name),
				lines = {'/ja "Unbridled Learning" <me>', '/wait 1', ('/ma "%s" %s'):format(name, target), '', '', ''}}
		else
			warnings[#warnings + 1] = 'unknown Unbridled spell "' .. name .. '" (left blank)'
		end
	end

	-- Sets 3-9: subjobs and weapon skills
	for s = 3, 9 do
		fill(book.sets[s], 'ctrl', PAGES[s].ctrl or {}, warnings)
		fill(book.sets[s], 'alt', PAGES[s].alt or {}, warnings)
	end

	-- Set 10: copy of your BLU book's set 10, or a few status-removal items
	local copied = false
	if set10 then
		for i, m in ipairs(set10.macros) do
			if m.title ~= '' or (m.lines[1] or '') ~= '' then copied = true end
			book.sets[10].macros[i] = {title = m.title, lines = {unpack(m.lines)}}
		end
	end
	if not copied then fill(book.sets[10], 'alt', ITEMS, warnings) end

	return book, {placed = key_of, overflow = overflow, count = #list}
end

function B.title(preset)
	local t = preset.book_title or ('BLU-' .. preset.name)
	return t:sub(1, mf.MAX_BOOKNAME)
end

-- True if the book has any macro in it.
function B.used(book)
	for _, set in ipairs(book.sets) do
		for _, m in ipairs(set.macros) do
			if m.title ~= '' or (m.lines[1] or '') ~= '' then return true end
		end
	end
	return false
end

return B
