--------------------------------------------------------------------------------------------------
-- palette.lua - the actions your character can put in a macro, plus targets and titles.
-- Part of MacroBuilder, by Linktri. MIT License.
--------------------------------------------------------------------------------------------------
local res = require('resources')

local P = {}

P.TABS = {'Spells', 'Abilities', 'Weapon Skills', 'Pet', 'Items'}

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

function P.target_options(targets)
	local out, seen = {}, {}
	local function add(t) if not seen[t] then seen[t] = true; out[#out + 1] = t end end
	local enemy = has(targets, 'Enemy') or has(targets, 'Object')
	if is_support(targets) then
		add('<t>')
		if has(targets, 'Party') then add('<stpt>') end
		if has(targets, 'Ally') then add('<stal>') end
		add('<stpc>')
		if has(targets, 'Self') then add('<me>') end
		-- No enemy targets for support actions: never a Cure on <bt>.
	elseif enemy then
		add('<t>'); add('<bt>'); add('<stnpc>')
		if has(targets, 'Self') then add('<me>') end
	end
	if has(targets, 'Self') then add('<me>') end
	if has(targets, 'NPC') and not enemy then add('<t>'); add('<stnpc>') end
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

function P.next_target(targets, current)
	local opts = P.target_options(targets)
	for i, o in ipairs(opts) do
		if o == current then return opts[i % #opts + 1] end
	end
	return opts[1]
end

--------------------------------------------------------------------------------------------------
-- Titles (8 characters max)
--------------------------------------------------------------------------------------------------
local TIERS = {[' II'] = 'II', [' III'] = 'III', [' IV'] = 'IV', [' V'] = 'V', [' VI'] = 'VI'}

function P.title(name)
	if #name <= 8 then return name end
	local squeezed = name:gsub("[%s'%-:%.]", '')
	if #squeezed <= 8 then return squeezed end
	-- Keep a spell tier on the end: "Thundaga IV" -> "Thundg4"-style is unreadable, so "ThundaIV".
	for suffix, short in pairs(TIERS) do
		if name:sub(-#suffix) == suffix then
			local base = name:sub(1, -#suffix - 1):gsub("[%s'%-:%.]", '')
			return base:sub(1, 8 - #short) .. short
		end
	end
	return squeezed:sub(1, 8)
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
function P.build()
	local lists = {}
	for _, t in ipairs(P.TABS) do lists[t] = {} end
	local p = windower.ffxi.get_player()
	if not p then return lists end

	local known = windower.ffxi.get_spells() or {}
	for id, learned in pairs(known) do
		local s = learned and res.spells[id]
		if s and s.type ~= 'Trust' and s.en and s.en ~= '' and can_cast(s, p) then
			table.insert(lists.Spells, {tab = 'Spells', id = id, name = s.en, targets = s.targets, kind = s.type})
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
	for _, id in ipairs(abil.weapon_skills or {}) do
		local w = res.weapon_skills[id]
		if w and w.en and w.en ~= '' then
			table.insert(lists['Weapon Skills'], {tab = 'Weapon Skills', id = id, name = w.en, targets = w.targets, kind = 'WeaponSkill'})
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
	return lists
end

-- Case-insensitive substring filter.
function P.filter(list, text)
	if not text or text == '' then return list end
	local out, needle = {}, text:lower()
	for _, e in ipairs(list) do
		if e.name:lower():find(needle, 1, true) then out[#out + 1] = e end
	end
	return out
end

return P
