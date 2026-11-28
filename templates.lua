--------------------------------------------------------------------------------------------------
-- templates.lua - layout templates: fill a macro set by category (weapon skills, cures, nukes...).
-- Part of MacroBuilder, by Linktri. MIT License.
--
-- Template files live in MacroBuilder/templates/*.lua and look like:
--   return {
--       name = 'Melee',
--       description = 'Job abilities on Ctrl, weapon skills on Alt',
--       ctrl = {'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja'},
--       alt  = {'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws'},
--   }
-- Each entry is a category name (see palette.lua P.CATEGORIES) or '' to leave that slot alone.
-- Template files are loaded in a sandbox: they can only return data, not run commands or touch files.
--------------------------------------------------------------------------------------------------
local P = require('palette')

local T = {}

local function dir() return windower.addon_path .. 'templates/' end

-- Files shipped with MacroBuilder, used if the folder can't be listed.
local SHIPPED = {'bard.lua', 'caster.lua', 'corsair.lua', 'healer.lua', 'melee.lua', 'pet.lua', 'support.lua'}

local function list_files()
	local files = {}
	if windower.get_dir then
		local ok, entries = pcall(windower.get_dir, dir())
		if ok and type(entries) == 'table' then
			for _, e in ipairs(entries) do
				if e:lower():match('%.lua$') then files[#files + 1] = e end
			end
		end
	end
	if #files == 0 then files = SHIPPED end
	table.sort(files)
	return files
end

local function load_one(file)
	local f = io.open(dir() .. file, 'rb')
	if not f then return nil end
	local src = f:read('*a'); f:close()
	local chunk, perr = loadstring(src, '=' .. file)
	if not chunk then return nil, perr end
	setfenv(chunk, {})   -- sandbox: no globals, no io/os/windower
	local ok, t = pcall(chunk)
	if not ok then return nil, t end
	if type(t) ~= 'table' then return nil, 'does not return a table' end

	local tpl = {file = file, name = tostring(t.name or file:gsub('%.lua$', '')), description = tostring(t.description or ''),
		slots = {}, warnings = {}}
	for row, offset in pairs({ctrl = 0, alt = 10}) do
		local r = t[row]
		if r ~= nil and type(r) ~= 'table' then return nil, row .. ' must be a list' end
		for n = 1, 10 do
			local cat = r and r[n] or ''
			cat = type(cat) == 'string' and cat:lower() or ''
			if cat ~= '' and not P.CATEGORIES[cat] then
				tpl.warnings[#tpl.warnings + 1] = ('%s %d: unknown category "%s" (slot left alone)'):format(row, n, cat)
				cat = ''
			end
			tpl.slots[offset + n] = cat
		end
	end
	return tpl
end

-- Returns templates (sorted by name) and a list of load errors.
function T.load_all()
	local out, errors = {}, {}
	for _, file in ipairs(list_files()) do
		local tpl, e = load_one(file)
		if tpl then out[#out + 1] = tpl elseif e then errors[#errors + 1] = file .. ': ' .. tostring(e) end
	end
	table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
	return out, errors
end

-- Works out what a template would put in each of the 20 slots.
-- Returns plan[i] = macro (or nil = leave alone), and counts {filled, short = {cat = n}}.
-- Slots the template doesn't cover, and slots whose category has run out, are left as they are.
function T.plan(tpl, lists, current_macros, support_target)
	local plan, counts = {}, {filled = 0, short = {}}
	local used = {}
	-- Actions kept in slots the template doesn't touch shouldn't be placed twice.
	for i = 1, 20 do
		if tpl.slots[i] == '' then
			local m = current_macros[i]
			local name = m and m.lines and m.lines[1] and m.lines[1]:match('"([^"]+)"')
			if name then used[name] = true end
		end
	end
	local pools, pos = {}, {}
	for i = 1, 20 do
		local cat = tpl.slots[i]
		if cat ~= '' then
			pools[cat] = pools[cat] or P.in_category(lists, cat)
			pos[cat] = pos[cat] or 1
			local pool, e = pools[cat], nil
			while pos[cat] <= #pool do
				local cand = pool[pos[cat]]
				pos[cat] = pos[cat] + 1
				if not used[cand.name] then e = cand; break end
			end
			if e then
				used[e.name] = true
				plan[i] = P.make_macro(e, P.default_target(e.targets, support_target))
				counts.filled = counts.filled + 1
			else
				counts.short[cat] = (counts.short[cat] or 0) + 1
			end
		end
	end
	return plan, counts
end

return T
