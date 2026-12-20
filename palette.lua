--------------------------------------------------------------------------------------------------
-- palette.lua - the actions your character can put in a macro, plus targets and titles.
-- Part of MacroBuilder, by Linktri. MIT License.
--------------------------------------------------------------------------------------------------
local res = require('resources')

local P = {}

P.TABS = {'Spells', 'Abilities', 'Weapon Skills', 'Pet', 'Items'}

-- Spells that only exist while specific gear is equipped (BG-Wiki). Shown as "(gear)" and never
-- placed by templates.
P.GEAR_SPELLS = {
	['Impact'] = 'Twilight / Crepuscular Cloak',
	['Dispelga'] = 'Daybreak',
	['Honor March'] = 'Marsyas',
	['Aria of Passion'] = 'Loughnashade',
}

-- Weapon types (resources skill ids), in display order, with short labels.
P.WEAPON_TYPES = {
	[1] = 'H2H', [2] = 'Dagger', [3] = 'Sword', [4] = 'GSword', [5] = 'Axe', [6] = 'GAxe', [7] = 'Scythe',
	[8] = 'Polearm', [9] = 'Katana', [10] = 'GKatana', [11] = 'Club', [12] = 'Staff', [25] = 'Archery', [26] = 'Marksman',
}
local WT_ORDER = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 25, 26}
local WT_RANK = {}
for i, id in ipairs(WT_ORDER) do WT_RANK[id] = i end

-- Command prefix written into the macro line, by tab.
local PREFIX = {Spells = '/ma', Abilities = '/ja', ['Weapon Skills'] = '/ws', Pet = '/pet', Items = '/item'}

local function has(targets, key)
	if type(targets) ~= 'table' then return false end
	if targets[key] then return true end
	for _, v in pairs(targets) do if v == key then return true end end
	return false
end
P.has = has

--------------------------------------------------------------------------------------------------
-- Targets
--------------------------------------------------------------------------------------------------
-- Every target an action can use, in cycle order. Only ones valid for the action are offered.
-- Support (Party/Ally/Player) is checked before Enemy: Cure I-VI, Full Cure and Curing Waltz I-V
-- also carry the Enemy flag (they damage undead) but are support actions.
local function is_support(targets)
	return has(targets, 'Party') or has(targets, 'Ally') or has(targets, 'Player') or has(targets, 'Corpse')
end
P.is_support = is_support

-- Party positions: <p0> is always you, <p1>-<p5> are the other five people on your party list.
local PARTY = {'<p1>', '<p2>', '<p3>', '<p4>', '<p5>'}

function P.target_options(targets)
	local out, seen = {}, {}
	local function add(t) if not seen[t] then seen[t] = true; out[#out + 1] = t end end
	local enemy = has(targets, 'Enemy') or has(targets, 'Object')
	if is_support(targets) then
		add('<t>')
		if has(targets, 'Party') then add('<stpt>') end
		if has(targets, 'Ally') then add('<stal>') end
		add('<stpc>'); add('<st>'); add('<lastst>')
		if has(targets, 'Party') or has(targets, 'Ally') then
			for _, t in ipairs(PARTY) do add(t) end
			add('<ft>')                                  -- your Adventuring Fellow
		end
		add('<r>')                                       -- the last person who sent you a tell
		add('<pet>')
		if has(targets, 'Self') then add('<me>') end
		-- No enemy targets for support actions: never a Cure on <bt>.
	elseif enemy then
		add('<t>'); add('<bt>'); add('<stnpc>'); add('<st>'); add('<lastst>')
		add('<ht>')                                      -- the monster your party called for help on
		add('<scan>')                                    -- what your Wide Scan is tracking
		if has(targets, 'Self') then add('<me>') end
	end
	if has(targets, 'Self') then add('<me>') end
	if has(targets, 'NPC') and not enemy then add('<t>'); add('<stnpc>'); add('<st>'); add('<lastst>') end
	if #out == 0 then add('<me>') end
	return out
end

-- Default target: support -> support_target (e.g. <stpc>); enemies -> <t>; self-only -> <me>.
function P.default_target(targets, support_target)
	local opts = P.target_options(targets)
	if is_support(targets) then
		for _, o in ipairs(opts) do if o == support_target then return o end end
		return '<t>'
	end
	if has(targets, 'Enemy') or has(targets, 'Object') then return '<t>' end
	return opts[1]
end

-- The next target in the cycle (step = -1 goes back one).
function P.next_target(targets, current, step)
	local opts = P.target_options(targets)
	step = step or 1
	for i, o in ipairs(opts) do
		if o == current then return opts[(i - 1 + step) % #opts + 1] end
	end
	return opts[1]
end

--------------------------------------------------------------------------------------------------
-- Titles (8 characters max)
--------------------------------------------------------------------------------------------------
-- Short titles in the style players use: tiers become digits (Drain III -> Drain3); if it's still
-- too long, small words go, then the longest word loses vowels (Weapon -> Wpn) and finally letters.
local TIER = {II = '2', III = '3', IV = '4', V = '5', VI = '6'}
local SMALL = {du = true, of = true, the = true, de = true, la = true, a = true}

function P.title(name)
	local words = {}
	for w in name:gsub("[':%.]", ''):gsub('%-', ' '):gmatch('%S+') do
		words[#words + 1] = TIER[w] or w
	end
	-- Tier digits attach to the word before them.
	for k = #words, 2, -1 do
		if words[k]:match('^%d$') then words[k - 1] = words[k - 1] .. words[k]; table.remove(words, k) end
	end
	local function total() local n = 0 for _, w in ipairs(words) do n = n + #w end return n end
	if total() <= 8 then return table.concat(words) end

	-- One word: cut it, keeping any tier digit, and don't end on a dangling vowel.
	if #words == 1 then
		local core, digit = words[1]:match('^(.-)(%d?)$')
		core = core:sub(1, 8 - #digit)
		if #core > 4 and core:sub(-1):match('[aeiou]') then core = core:sub(1, -2) end
		return core .. digit
	end

	for k = #words, 1, -1 do
		if total() > 8 and #words > 1 and SMALL[words[k]:lower()] then table.remove(words, k) end
	end

	-- Shorten one step: drop the word's last vowel (not its first letter), else cut its last letter.
	local function shorten(k, min)
		local core, digit = words[k]:match('^(.-)(%d?)$')
		if #core <= min then return false end
		local pos
		for c = #core, 2, -1 do if core:sub(c, c):match('[aeiou]') then pos = c; break end end
		if pos then core = core:sub(1, pos - 1) .. core:sub(pos + 1) else core = core:sub(1, -2) end
		words[k] = core .. digit
		return true
	end

	-- Shorten the longest word (first one on ties) a step at a time until it fits.
	local guard = 0
	while total() > 8 and guard < 60 do
		guard = guard + 1
		local li
		for k = 1, #words do
			local core = words[k]:match('^(.-)%d?$')
			if #core > 2 and (not li or #words[k] > #words[li]) then li = k end
		end
		if not (li and shorten(li, 2)) then break end
	end
	return table.concat(words):sub(1, 8)
end

--------------------------------------------------------------------------------------------------
-- Building a macro from an action
--------------------------------------------------------------------------------------------------
function P.line(entry, target)
	return ('%s "%s" %s'):format(PREFIX[entry.tab], entry.name, target)
end

function P.make_macro(entry, target)
	return {title = P.title(entry.name), lines = {P.line(entry, target), '', '', '', '', ''}, entry = entry, target = target}
end

--------------------------------------------------------------------------------------------------
-- What this character can use right now (main job at its level/JP, sub job at its level)
--------------------------------------------------------------------------------------------------
local function can_cast(spell, p)
	local lv = spell.levels or {}
	local main, sub = lv[p.main_job_id], lv[p.sub_job_id]
	if main then
		if main <= (p.main_job_level or 0) then return true end
		if main > 99 then
			local jp = p.job_points and p.job_points[(p.main_job or ''):lower()]
			if jp and (jp.jp_spent or 0) >= main then return true end
		end
	end
	if sub and sub <= (p.sub_job_level or 0) then return true end
	return false
end

local function sort_by_name(list)
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

-- Returns { Spells = {...}, Abilities = {...}, ... }; each entry = {tab, id, name, targets, kind}
function P.build(learned_ws)
	local lists = {}
	for _, t in ipairs(P.TABS) do lists[t] = {} end
	local p = windower.ffxi.get_player()
	if not p then return lists end

	-- Gear-granted spells only count as "known" while the gear is equipped, so include them for any
	-- job that can cast them (by level) whether or not the gear is on right now.
	local known = {}
	for id, learned in pairs(windower.ffxi.get_spells() or {}) do known[id] = learned end
	for id, sp in pairs(res.spells) do
		if sp.en and P.GEAR_SPELLS[sp.en] then known[id] = true end
	end
	for id, learned in pairs(known) do
		local s = learned and res.spells[id]
		if s and s.type ~= 'Trust' and s.en and s.en ~= '' and can_cast(s, p) then
			local gear = P.GEAR_SPELLS[s.en]
			table.insert(lists.Spells, {tab = 'Spells', id = id, name = s.en, targets = s.targets, kind = s.type,
				skill = s.skill, mp = s.mp_cost or 0, level = (s.levels or {})[p.main_job_id] or (s.levels or {})[p.sub_job_id] or 0,
				gear = gear and true or nil, label = gear and (s.en .. ' (gear)') or nil})
		end
	end

	local abil = windower.ffxi.get_abilities() or {}
	for _, id in ipairs(abil.job_abilities or {}) do
		local a = res.job_abilities[id]
		if a and a.en and a.en ~= '' then
			local tab = (a.prefix == '/pet') and 'Pet' or 'Abilities'
			table.insert(lists[tab], {tab = tab, id = id, name = a.en, targets = a.targets, kind = a.type})
		end
	end
	-- Weapon skills: the ones usable with the current weapon, plus every one learned earlier on
	-- this job (MacroBuilder records them as you equip different weapons).
	local current, ws_ids = {}, {}
	for _, id in ipairs(abil.weapon_skills or {}) do current[id] = true; ws_ids[id] = true end
	for _, id in ipairs(learned_ws or {}) do ws_ids[id] = true end
	for id in pairs(ws_ids) do
		local w = res.weapon_skills[id]
		if w and w.en and w.en ~= '' then
			local wt = P.WEAPON_TYPES[w.skill] or 'Other'
			table.insert(lists['Weapon Skills'], {tab = 'Weapon Skills', id = id, name = w.en, targets = w.targets, kind = 'WeaponSkill',
				weapon = w.skill, weapon_rank = WT_RANK[w.skill] or 99, current = current[id] or nil, label = wt .. ': ' .. w.en})
		end
	end

	-- Usable items in inventory and temporary items (the bags /item can use).
	local seen = {}
	for _, bag in ipairs({0, 3}) do
		local items = windower.ffxi.get_items(bag) or {}
		for _, it in ipairs(items) do
			local r = type(it) == 'table' and it.id and it.id > 0 and res.items[it.id]
			if r and not seen[it.id] and r.category == 'Usable' and r.targets and next(r.targets) then
				seen[it.id] = true
				table.insert(lists.Items, {tab = 'Items', id = it.id, name = r.en, targets = r.targets, kind = 'Item'})
			end
		end
	end

	for _, t in ipairs(P.TABS) do sort_by_name(lists[t]) end
	-- Weapon skills grouped by weapon type.
	table.sort(lists['Weapon Skills'], function(a, b)
		if a.weapon_rank ~= b.weapon_rank then return a.weapon_rank < b.weapon_rank end
		return a.name < b.name
	end)
	return lists
end

-- Case-insensitive substring filter.
function P.filter(list, text)
	if not text or text == '' then return list end
	local out, needle = {}, text:lower()
	for _, e in ipairs(list) do
		if (e.label or e.name):lower():find(needle, 1, true) then out[#out + 1] = e end
	end
	return out
end

--------------------------------------------------------------------------------------------------
-- Categories (used by layout templates). Each fills slots with the job's actions, strongest first.
--------------------------------------------------------------------------------------------------
-- Travel spells are never pulled in by templates (they'd sort to the top: they cost a lot of MP).
local function is_travel(name)
	return name:match('^Recall%-') or name:match('^Teleport%-') or name:match('^Warp') or name:match('^Retrace')
		or name == 'Escape' or name == 'Tractor' or name:match('^Gravity') ~= nil and false
end
local function spell_skill(n) return function(e) return e.tab == 'Spells' and e.skill == n and not is_travel(e.name) end end
local function spell_type(t) return function(e) return e.tab == 'Spells' and e.kind == t end end
local function ja_type(...)
	local set = {}
	for _, t in ipairs({...}) do set[t] = true end
	return function(e) return e.tab == 'Abilities' and set[e.kind] == true end
end
local NOT_AOE = {Kaustra = true}
local function aoe(name)
	if NOT_AOE[name] then return nil end
	return name:match('ga%s*[IVX]*$') or name:match('ja$') or name:match('ra%s*[IVX]*$')
end
local function is_cure(name) return (name:match('^Cure') or name:match('^Cura') or name == 'Full Cure') and true or false end
local NA = {Poisona = true, Paralyna = true, Blindna = true, Silena = true, Stona = true, Viruna = true, Cursna = true, Erase = true, Esuna = true, Sacrifice = true}

-- by: 'power' = MP cost (then level) highest first; 'name' = alphabetical.
P.CATEGORIES = {
	ws        = {desc = 'Weapon skills, grouped by weapon type (your current weapon first)', match = function(e) return e.tab == 'Weapon Skills' end, by = 'weapon'},
	ja        = {desc = 'Job abilities (main and sub)', match = function(e) return e.tab == 'Abilities' end, by = 'name'},
	pet       = {desc = 'Pet commands (Ready moves, Blood Pacts, pet orders)', match = function(e) return e.tab == 'Pet' end, by = 'name'},
	item      = {desc = 'Usable items in your inventory', match = function(e) return e.tab == 'Items' end, by = 'name'},
	spell     = {desc = 'Any spell (except travel spells)', match = function(e) return e.tab == 'Spells' and not is_travel(e.name) end, by = 'power'},
	nuke      = {desc = 'Single-target elemental nukes', match = function(e) return e.tab == 'Spells' and e.skill == 36 and has(e.targets, 'Enemy') and not aoe(e.name) end, by = 'power'},
	aoe       = {desc = 'Area elemental nukes (-ga, -ra, -ja)', match = function(e) return e.tab == 'Spells' and e.skill == 36 and aoe(e.name) ~= nil end, by = 'power'},
	cure      = {desc = 'Cures and Curagas', match = function(e) return e.tab == 'Spells' and is_cure(e.name) end, by = 'power'},
	na        = {desc = 'Status removal (-na spells, Erase, Esuna)', match = function(e) return e.tab == 'Spells' and NA[e.name] == true end, by = 'name'},
	healing   = {desc = 'Any healing magic (cures, raises, -na)', match = spell_skill(33), by = 'power'},
	enhancing = {desc = 'Enhancing magic (Haste, Refresh, Protect...)', match = spell_skill(34), by = 'power'},
	enfeeble  = {desc = 'Enfeebling magic', match = spell_skill(35), by = 'power'},
	dark      = {desc = 'Dark magic', match = spell_skill(37), by = 'power'},
	divine    = {desc = 'Divine magic', match = spell_skill(32), by = 'power'},
	song      = {desc = 'Bard songs', match = spell_type('BardSong'), by = 'power'},
	ninjutsu  = {desc = 'Ninjutsu', match = spell_type('Ninjutsu'), by = 'name'},
	blue      = {desc = 'Blue magic', match = spell_type('BlueMagic'), by = 'power'},
	geo       = {desc = 'Geomancy (Indi-/Geo-)', match = spell_type('Geomancy'), by = 'name'},
	summon    = {desc = 'Avatar and spirit summons', match = spell_type('SummonerPact'), by = 'name'},
	roll      = {desc = 'Corsair rolls', match = ja_type('CorsairRoll'), by = 'name'},
	shot      = {desc = 'Quick Draw shots', match = ja_type('CorsairShot'), by = 'name'},
	dance     = {desc = 'Waltzes, Sambas, Jigs, Steps, Flourishes', match = ja_type('Waltz', 'Samba', 'Jig', 'Step', 'Flourish1', 'Flourish2', 'Flourish3'), by = 'name'},
	rune      = {desc = 'Rune enchantments, Wards, Effusions', match = ja_type('Rune', 'Ward', 'Effusion'), by = 'name'},
	stratagem = {desc = 'Scholar stratagems and arts', match = ja_type('Scholar'), by = 'name'},
}

-- Every action in a category, ordered for filling slots.
function P.in_category(lists, cat)
	local def = P.CATEGORIES[cat]
	if not def or not lists then return {} end
	local out = {}
	for _, tab in ipairs(P.TABS) do
		for _, e in ipairs(lists[tab] or {}) do
			if not e.gear and def.match(e) then out[#out + 1] = e end
		end
	end
	if def.by == 'weapon' then
		local cur
		for _, e in ipairs(out) do if e.current then cur = e.weapon break end end
		table.sort(out, function(a, b)
			local ra = a.weapon == cur and 0 or a.weapon_rank
			local rb = b.weapon == cur and 0 or b.weapon_rank
			if ra ~= rb then return ra < rb end
			return a.name < b.name
		end)
	elseif def.by == 'power' then
		table.sort(out, function(a, b)
			if (a.mp or 0) ~= (b.mp or 0) then return (a.mp or 0) > (b.mp or 0) end
			if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
			return a.name < b.name
		end)
	end
	return out
end

return P
