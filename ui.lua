--------------------------------------------------------------------------------------------------
-- ui.lua - MacroBuilder's in-game editor overlay (click-match editing).
-- Part of MacroBuilder, by Linktri. MIT License.
--
-- Click an action, then click a slot to place it. With nothing selected, click a filled slot to
-- clear it. Right-click (or Shift+click) a slot to pick it up, then click another slot to move/swap.
-- Right-click while holding something cancels. Scroll the action list to page. Everything is undoable.
--------------------------------------------------------------------------------------------------
local texts  = require('texts')
local images = require('images')
local P = require('palette')
local T = require('templates')

local UI_TABS = {'Spells', 'Abilities', 'Weapon Skills', 'Pet', 'Items', 'Templates'}

local UI = {}

-- Layout (pixels, relative to the window's top-left corner)
local PAD, GAP = 8, 4
local LABEL_W = 40
local SLOT_W, SLOT_H = 92, 36
local W = PAD + LABEL_W + 10 * (SLOT_W + GAP) - GAP + PAD
local ROW_H = 22
local Y_TITLE, Y_NAV, Y_GRID = 0, 26, 52
local Y_DETAIL = Y_GRID + 2 * (SLOT_H + GAP)
local Y_TABS = Y_DETAIL + ROW_H + GAP
local Y_LIST = Y_TABS + ROW_H + GAP
local COLS, ROWS = 5, 8
local ENTRY_W = math.floor((W - 2 * PAD - (COLS - 1) * GAP) / COLS)
local ENTRY_H = 20
local Y_HELP = Y_LIST + ROWS * (ENTRY_H + 2) + GAP
local HELP_H = 52
local PER_PAGE = COLS * ROWS

local C = {
	window   = {225, 16, 20, 28},
	bar      = {255, 34, 42, 60},
	button   = {255, 46, 56, 78},
	hover    = {255, 72, 88, 120},
	active   = {255, 74, 96, 140},
	slot     = {255, 28, 34, 46},
	filled   = {255, 40, 52, 72},
	focus    = {255, 62, 82, 112},
	drop     = {255, 70, 110, 60},
	armed    = {255, 150, 118, 36},
	entry    = {255, 34, 42, 58},
	help     = {230, 26, 32, 44},
	disabled = {255, 36, 40, 48},
}

local WHITE, DIM, GOLD = '\\cs(235,235,235)', '\\cs(150,160,180)', '\\cs(255,210,110)'

local ctx            -- {settings, library(), ensure_library(), export(book), backup(), is_dirty(book), learned_ws(), mf, msg}
local widgets = {}   -- every clickable/drawable piece
local by_id = {}
local state = {
	open = false, book = 1, set = 1, focus = nil, armed = nil, tab = 'Spells', page = 1, filter = '',
	lists = nil, undo = {}, hovered = nil, shift = false, drag = nil, pressed = false, templates = {},
}

--------------------------------------------------------------------------------------------------
-- Widgets
--------------------------------------------------------------------------------------------------
local function origin() return ctx.settings.ui.pos.x, ctx.settings.ui.pos.y end

local function text_settings(x, y, size)
	return {
		pos = {x = x, y = y},
		bg = {visible = false},
		flags = {draggable = false},
		text = {font = ctx.settings.ui.font, size = size or ctx.settings.ui.font_size, red = 235, green = 235, blue = 235,
			stroke = {width = 1, alpha = 160, red = 0, green = 0, blue = 0}},
	}
end

local function add(id, x, y, w, h, opts)
	opts = opts or {}
	local ox, oy = origin()
	local wdg = {id = id, x = x, y = y, w = w, h = h, color = opts.color or C.button, on_click = opts.on_click,
		visible = opts.visible, data = opts.data, text_dy = opts.text_dy}
	wdg.box = images.new({pos = {x = ox + x, y = oy + y}, size = {width = w, height = h}, draggable = false,
		color = {alpha = wdg.color[1], red = wdg.color[2], green = wdg.color[3], blue = wdg.color[4]}, texture = {fit = false}})
	if opts.label ~= false then
		wdg.label = texts.new(opts.text or '', text_settings(ox + x + 4, oy + y + (opts.text_dy or 3), opts.size))
	end
	widgets[#widgets + 1] = wdg
	by_id[id] = wdg
	return wdg
end

local function set_color(wdg, c)
	wdg.box:color(c[2], c[3], c[4])
	wdg.box:alpha(c[1])
end

local function place_widgets()
	local ox, oy = origin()
	for _, wdg in ipairs(widgets) do
		wdg.box:pos(ox + wdg.x, oy + wdg.y)
		if wdg.label then wdg.label:pos(ox + wdg.x + 4, oy + wdg.y + (wdg.text_dy or 3)) end
	end
end

local function help_visible() return ctx.settings.ui.show_instructions end

local function window_h() return help_visible() and (Y_HELP + HELP_H + PAD) or (Y_HELP) end

local function is_shown(wdg)
	if wdg.id == 'help' then return help_visible() end
	if wdg.id == 'bg' then return true end
	return wdg.visible ~= false
end

--------------------------------------------------------------------------------------------------
-- Data access
--------------------------------------------------------------------------------------------------
local function lib() return ctx.library() end
local function macro_at(b, s, i) return lib().books[b].sets[s].macros[i] end
local function set_macro(b, s, i, m) lib().books[b].sets[s].macros[i] = m end
local function is_filled(m) return m and (m.title ~= '' or (m.lines and m.lines[1] ~= '')) end
local function slot_key(i) return (i <= 10 and 'Ctrl ' or 'Alt ') .. ((i - 1) % 10 + 1) end

local function copy_macro(m)
	if not m then return nil end
	local c = {title = m.title, lines = {}, entry = m.entry, target = m.target, lead = m.lead, raw = m.raw}
	for j = 1, 6 do c.lines[j] = m.lines and m.lines[j] or '' end
	if m.orig then c.orig = {title = m.orig.title, lines = {unpack(m.orig.lines)}} end
	return c
end

local function empty_macro() return {title = '', lines = {'', '', '', '', '', ''}} end

-- For imported macros: find the action by name so target cycling works on them too.
local function resolve_entry(m)
	if m.entry then return m.entry, m.target end
	local line = m.lines and m.lines[1] or ''
	local cmd, name, target = line:match('^(/%a+)%s+"([^"]+)"%s+(<%a+>)%s*$')
	if not name or not state.lists then return nil end
	for _, tab in ipairs(P.TABS) do
		for _, e in ipairs(state.lists[tab]) do
			if e.name == name then return e, target end
		end
	end
	return nil
end

local function change(b, s, i, new_macro, undo_group)
	local prev = copy_macro(macro_at(b, s, i))
	undo_group[#undo_group + 1] = {b = b, s = s, i = i, prev = prev}
	set_macro(b, s, i, new_macro)
end

local function push_undo(group)
	if #group == 0 then return end
	state.undo[#state.undo + 1] = group
	if #state.undo > 200 then table.remove(state.undo, 1) end
end

local function current_list()
	if state.tab == 'Templates' then return P.filter(state.templates, state.filter) end
	local list = state.lists and state.lists[state.tab] or {}
	return P.filter(list, state.filter)
end

local function page_count() return math.max(1, math.ceil(#current_list() / PER_PAGE)) end

--------------------------------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------------------------------
local render

local function arm(entry)
	if state.armed and state.armed.entry == entry then state.armed = nil else state.armed = {entry = entry} end
	render()
end

local function cancel()
	state.armed = nil
	render()
end

local function click_slot(i)
	local b, s = state.book, state.set
	local m = macro_at(b, s, i)
	state.focus = i

	if state.shift and not state.armed then UI.pick_up(i) return end

	if state.armed and state.armed.move_from then
		local from = state.armed.move_from
		if not (from.b == b and from.s == s and from.i == i) then
			local group = {}
			local a, z = copy_macro(macro_at(from.b, from.s, from.i)), copy_macro(m)
			change(b, s, i, a, group)
			change(from.b, from.s, from.i, z or empty_macro(), group)
			push_undo(group)
		end
		state.armed = nil
	elseif state.armed and state.armed.entry then
		local e = state.armed.entry
		local group = {}
		change(b, s, i, P.make_macro(e, P.default_target(e.targets, ctx.settings.ui.support_target)), group)
		push_undo(group)
		state.armed = nil
	elseif is_filled(m) then
		local group = {}
		change(b, s, i, empty_macro(), group)
		push_undo(group)
	end
	render()
end

function UI.pick_up(i)
	local m = macro_at(state.book, state.set, i)
	state.focus = i
	if is_filled(m) then state.armed = {move_from = {b = state.book, s = state.set, i = i}} end
	render()
end

local function cycle_target()
	local i = state.focus
	if not i then return end
	local m = macro_at(state.book, state.set, i)
	local entry, target = resolve_entry(m)
	if not entry then ctx.msg('This slot\'s action can\'t be target-cycled (custom or auto-translate text).') return end
	local nm = P.make_macro(entry, P.next_target(entry.targets, target))
	nm.title = m.title ~= '' and m.title or nm.title
	for j = 2, 6 do nm.lines[j] = m.lines[j] or '' end
	local group = {}
	change(state.book, state.set, i, nm, group)
	push_undo(group)
	render()
end

local function clear_focus()
	local i = state.focus
	if not i or not is_filled(macro_at(state.book, state.set, i)) then return end
	local group = {}
	change(state.book, state.set, i, empty_macro(), group)
	push_undo(group)
	render()
end

local function apply_template(tpl)
	local b, s_ = state.book, state.set
	local set = lib().books[b].sets[s_]
	local plan, counts = T.plan(tpl, state.lists, set.macros, ctx.settings.ui.support_target)
	local group = {}
	for i = 1, 20 do
		if plan[i] then change(b, s_, i, plan[i], group) end
	end
	push_undo(group)
	state.armed, state.focus = nil, nil
	render()
	ctx.msg(('Applied "%s" to Book %d set %d: %d slot(s) filled. Undo reverses it.'):format(tpl.name, b, s_, counts.filled))
	local short = {}
	for cat, n in pairs(counts.short) do short[#short + 1] = ('%s (%d)'):format(cat, n) end
	if #short > 0 then
		table.sort(short)
		ctx.msg('Not enough actions for: ' .. table.concat(short, ', ') .. ' - those slots were left as they were.')
	end
	for _, w in ipairs(tpl.warnings) do ctx.msg(tpl.file .. ': ' .. w) end
end

function UI.load_templates(report)
	local list, errors = T.load_all()
	state.templates = list
	for _, e in ipairs(errors) do ctx.msg('Template not loaded - ' .. e) end
	if report then
		ctx.msg(#list .. ' template(s):')
		for _, t in ipairs(list) do ctx.msg(('  %-10s %s'):format(t.name, t.description)) end
	end
	if state.open then render() end
end

function UI.apply_template(name)
	if not state.open then ctx.msg('Open the editor (//mb ui) and pick a book and set first.') return end
	local needle = (name or ''):lower()
	for _, t in ipairs(state.templates) do
		if t.name:lower() == needle or t.file:lower() == needle or t.file:lower() == needle .. '.lua' then apply_template(t) return end
	end
	ctx.msg('No template named "' .. tostring(name) .. '". //mb templates lists them.')
end

function UI.undo()
	local group = table.remove(state.undo)
	if not group then ctx.msg('Nothing to undo.') return end
	for k = #group, 1, -1 do
		local u = group[k]
		set_macro(u.b, u.s, u.i, u.prev or empty_macro())
	end
	state.book, state.set = group[1].b, group[1].s
	render()
end

function UI.set_title(text)
	local i = state.focus
	if not state.open or not i then ctx.msg('Open the editor and click a slot first.') return end
	local ok, why = ctx.mf.check_title(text)
	if not ok then ctx.msg(why) return end
	local m = copy_macro(macro_at(state.book, state.set, i))
	m.title = text
	local group = {}
	change(state.book, state.set, i, m, group)
	push_undo(group)
	render()
end

function UI.find(text)
	state.filter = text or ''
	state.page = 1
	if state.open then render() end
	ctx.msg(state.filter == '' and 'Filter cleared.' or ('Filter: ' .. state.filter))
end

local function go_book(delta)
	state.book = (state.book - 1 + delta) % ctx.mf.BOOKS + 1
	state.focus = nil
	render()
end

local function go_page(delta)
	state.page = math.max(1, math.min(page_count(), state.page + delta))
	render()
end

--------------------------------------------------------------------------------------------------
-- Build
--------------------------------------------------------------------------------------------------
local built = false

local function build()
	if built then return end
	built = true
	add('bg', 0, 0, W, 10, {color = C.window, label = false})
	add('title', 0, Y_TITLE, W, ROW_H, {color = C.bar, text = 'MacroBuilder'})
	add('helpbtn', W - 52, Y_TITLE + 2, 22, ROW_H - 4, {text = '?', text_dy = 1, on_click = function()
		ctx.settings.ui.show_instructions = not ctx.settings.ui.show_instructions
		ctx.settings:save(); render() end})
	add('close', W - 26, Y_TITLE + 2, 22, ROW_H - 4, {text = 'X', text_dy = 1, on_click = function() UI.close() end})

	add('bookprev', PAD, Y_NAV, 22, ROW_H, {text = '<', on_click = function() go_book(-1) end})
	add('bookname', PAD + 24, Y_NAV, 200, ROW_H, {color = C.slot})
	add('booknext', PAD + 226, Y_NAV, 22, ROW_H, {text = '>', on_click = function() go_book(1) end})
	add('setlabel', PAD + 256, Y_NAV, 34, ROW_H, {color = C.window, text = 'Set'})
	for s = 1, 10 do
		add('set' .. s, PAD + 292 + (s - 1) * 30, Y_NAV, 28, ROW_H, {text = tostring(s), data = s,
			on_click = function() state.set = s; state.focus = nil; render() end})
	end
	add('backup', W - PAD - 226, Y_NAV, 72, ROW_H, {text = 'Backup', on_click = function() ctx.backup() end})
	add('undo', W - PAD - 150, Y_NAV, 70, ROW_H, {text = 'Undo', on_click = function() UI.undo() end})
	add('export', W - PAD - 76, Y_NAV, 76, ROW_H, {text = 'Export', on_click = function() ctx.export(state.book) end})

	add('ctrl', PAD, Y_GRID, LABEL_W - GAP, SLOT_H, {color = C.window, text = 'Ctrl', text_dy = 10})
	add('alt', PAD, Y_GRID + SLOT_H + GAP, LABEL_W - GAP, SLOT_H, {color = C.window, text = 'Alt', text_dy = 10})
	for i = 1, 20 do
		local row, col = i <= 10 and 0 or 1, (i - 1) % 10
		add('slot' .. i, PAD + LABEL_W + col * (SLOT_W + GAP), Y_GRID + row * (SLOT_H + GAP), SLOT_W, SLOT_H,
			{color = C.slot, data = i, size = ctx.settings.ui.font_size - 1, on_click = function() click_slot(i) end})
	end

	add('detail', PAD, Y_DETAIL, W - 2 * PAD - 190, ROW_H, {color = C.slot})
	add('target', W - PAD - 186, Y_DETAIL, 120, ROW_H, {on_click = cycle_target})
	add('clear', W - PAD - 62, Y_DETAIL, 62, ROW_H, {text = 'Clear', on_click = clear_focus})

	local tx = PAD
	for k, tab in ipairs(UI_TABS) do
		local w = 18 + #tab * 7
		add('tab' .. k, tx, Y_TABS, w, ROW_H, {text = tab, data = tab,
			on_click = function() state.tab = tab; state.page = 1; render() end})
		tx = tx + w + GAP
	end
	add('pageprev', W - PAD - 150, Y_TABS, 22, ROW_H, {text = '<', on_click = function() go_page(-1) end})
	add('pagelabel', W - PAD - 126, Y_TABS, 102, ROW_H, {color = C.window})
	add('pagenext', W - PAD - 22, Y_TABS, 22, ROW_H, {text = '>', on_click = function() go_page(1) end})
	add('filter', tx + 8, Y_TABS, W - PAD - 158 - tx - 8, ROW_H, {color = C.window})

	for r = 0, ROWS - 1 do
		for c = 0, COLS - 1 do
			local n = r * COLS + c + 1
			add('entry' .. n, PAD + c * (ENTRY_W + GAP), Y_LIST + r * (ENTRY_H + 2), ENTRY_W, ENTRY_H,
				{color = C.entry, data = n, text_dy = 2, on_click = function()
					local e = current_list()[(state.page - 1) * PER_PAGE + n]
					if not e then return end
					if state.tab == 'Templates' then apply_template(e) else arm(e) end
				end})
		end
	end

	add('help', PAD, Y_HELP, W - 2 * PAD, HELP_H, {color = C.help, size = ctx.settings.ui.font_size - 1, text =
		DIM .. 'Click an action, then click a slot to place it.  With nothing selected, click a filled slot to clear it.\n' ..
		'Right-click a slot to pick it up, then click another slot to move or swap.  Right-click again cancels.  Scroll the list to page.\n' ..
		'//mb find <text> filters the list   //mb title <text> renames the selected slot   [?] hides this help'})
end

--------------------------------------------------------------------------------------------------
-- Render
--------------------------------------------------------------------------------------------------
local function short(s, n) return #s <= n and s or (s:sub(1, n - 1) .. '~') end

-- How many characters fit on one line of a slot (Consolas is ~0.75 x font size px per char).
local function slot_chars()
	local size = ctx.settings.ui.font_size - 1
	return math.max(8, math.floor((SLOT_W - 6) / (0.75 * size)))
end

local function slot_text(m)
	if not is_filled(m) then return '' end
	local line = ctx.mf.display_line(m.lines[1] or '')
	local action = line:match('"([^"]+)"') or line
	local target = line:match('(<%a+>)%s*$') or ''
	local room = slot_chars() - (#target > 0 and (#target + 1) or 0)
	return WHITE .. m.title .. '\\cr\n' .. DIM .. short(action, math.max(3, room)) .. (#target > 0 and (' ' .. target) or '') .. '\\cr'
end

render = function()
	if not state.open then return end
	local L = lib()
	local book = L.books[state.book]
	local set = book.sets[state.set]
	local list = current_list()
	if state.page > page_count() then state.page = page_count() end

	by_id.bg.box:size(W, window_h())

	local name = L.names[state.book] ~= '' and L.names[state.book] or '(unnamed)'
	by_id.title.label:text(WHITE .. 'MacroBuilder' .. (ctx.is_dirty(state.book) and (GOLD .. '   * unsaved changes in this book (Export to save)') or '') .. '\\cr')
	by_id.bookname.label:text(('Book %d: %s'):format(state.book, name))

	for s = 1, 10 do set_color(by_id['set' .. s], s == state.set and C.active or (state.hovered == 'set' .. s and C.hover or C.button)) end

	local from = state.armed and state.armed.move_from
	for i = 1, 20 do
		local wdg, m = by_id['slot' .. i], set.macros[i]
		wdg.label:text(slot_text(m))
		local c = is_filled(m) and C.filled or C.slot
		if from and from.b == state.book and from.s == state.set and from.i == i then c = C.armed
		elseif state.armed and state.hovered == wdg.id then c = C.drop
		elseif state.focus == i then c = C.focus
		elseif state.hovered == wdg.id then c = C.hover end
		set_color(wdg, c)
	end

	-- Detail strip: what you're placing, or the selected slot.
	local detail, tgt = '', DIM .. 'Target  -'
	local hovered_entry = state.hovered and state.hovered:match('^entry(%d+)$')
	local hovered_tpl = state.tab == 'Templates' and hovered_entry and list[(state.page - 1) * PER_PAGE + tonumber(hovered_entry)]
	if hovered_tpl then
		detail = GOLD .. hovered_tpl.name .. '\\cr  ' .. DIM .. hovered_tpl.description .. '  (click to apply to this set)'
	elseif state.armed and state.armed.entry then
		local e = state.armed.entry
		detail = GOLD .. 'Placing: ' .. e.name .. '\\cr' .. DIM .. (e.gear and ('  (needs ' .. P.GEAR_SPELLS[e.name] .. ' equipped)') or '') .. '  - click a slot. Right-click cancels.'
	elseif from then
		detail = GOLD .. 'Moving ' .. slot_key(from.i) .. '\\cr' .. DIM .. '  - click a slot to move or swap. Right-click cancels.'
	elseif state.focus then
		local m = set.macros[state.focus]
		if is_filled(m) then
			detail = WHITE .. slot_key(state.focus) .. '  ' .. m.title .. '\\cr  ' .. DIM .. ctx.mf.display_line(m.lines[1] or '')
			local e, t = resolve_entry(m)
			if e then tgt = WHITE .. 'Target  ' .. t .. '  >' end
		else
			detail = DIM .. slot_key(state.focus) .. '  (empty)'
		end
	else
		detail = DIM .. 'Pick an action below, then click a slot.'
	end
	by_id.detail.label:text(detail)
	by_id.target.label:text(tgt)
	set_color(by_id.target, state.hovered == 'target' and C.hover or C.button)
	set_color(by_id.clear, state.hovered == 'clear' and C.hover or C.button)

	for k, tab in ipairs(UI_TABS) do
		local n = tab == 'Templates' and #state.templates or (state.lists and #state.lists[tab] or 0)
		local wdg = by_id['tab' .. k]
		wdg.label:text(tab)
		set_color(wdg, tab == state.tab and C.active or (n == 0 and C.disabled or (state.hovered == wdg.id and C.hover or C.button)))
	end
	by_id.pagelabel.label:text(('Page %d / %d'):format(state.page, page_count()))
	local count_text = DIM .. #list .. (state.tab == 'Templates' and ' templates' or ' actions')
	if state.tab == 'Weapon Skills' then count_text = DIM .. #list .. ' weapon skills  (equip other weapons to add theirs)' end
	by_id.filter.label:text(state.filter ~= '' and (DIM .. 'Filter: ' .. WHITE .. state.filter) or count_text)

	for n = 1, PER_PAGE do
		local wdg, e = by_id['entry' .. n], list[(state.page - 1) * PER_PAGE + n]
		wdg.visible = e ~= nil
		if e then
			wdg.label:text(short(e.label or e.name, 26))
			set_color(wdg, (state.armed and state.armed.entry == e) and C.armed or (state.hovered == wdg.id and C.hover or C.entry))
		end
	end

	for _, id in ipairs({'helpbtn', 'close', 'bookprev', 'booknext', 'backup', 'undo', 'export', 'pageprev', 'pagenext'}) do
		set_color(by_id[id], state.hovered == id and C.hover or C.button)
	end

	for _, wdg in ipairs(widgets) do
		if is_shown(wdg) then
			wdg.box:show(); if wdg.label then wdg.label:show() end
		else
			wdg.box:hide(); if wdg.label then wdg.label:hide() end
		end
	end
end

--------------------------------------------------------------------------------------------------
-- Open / close
--------------------------------------------------------------------------------------------------
function UI.init(c) ctx = c end

function UI.refresh_lists()
	state.lists = P.build(ctx.learned_ws())
	if state.open then render() end
end

function UI.open(book)
	if not ctx.ensure_library() then return end
	build()
	state.open = true
	state.lists = P.build(ctx.learned_ws())
	UI.load_templates(false)
	if book then
		state.book = book
	else
		local job = (windower.ffxi.get_player() or {}).main_job
		local b = job and tonumber(ctx.settings.layout[job]) or 0
		state.book = (b and b >= 1 and b <= ctx.mf.BOOKS) and b or state.book
	end
	state.set, state.focus, state.armed = 1, nil, nil
	place_widgets()
	render()
end

function UI.close()
	state.open, state.armed, state.drag = false, nil, nil
	for _, wdg in ipairs(widgets) do
		wdg.box:hide(); if wdg.label then wdg.label:hide() end
	end
end

function UI.toggle() if state.open then UI.close() else UI.open() end end
function UI.is_open() return state.open end
function UI.state() return state end
function UI.rect(id) local w = by_id[id]; local ox, oy = origin(); return w and {ox + w.x + w.w / 2, oy + w.y + w.h / 2} end
function UI.render() render() end
function UI.widget(id) return by_id[id] end   -- for tests
function UI.ctx() return ctx end             -- for tests

--------------------------------------------------------------------------------------------------
-- Input
--------------------------------------------------------------------------------------------------
local function inside_window(x, y)
	local ox, oy = origin()
	return x >= ox and x <= ox + W and y >= oy and y <= oy + window_h()
end

local function widget_at(x, y)
	local ox, oy = origin()
	for k = #widgets, 1, -1 do
		local wdg = widgets[k]
		if wdg.on_click and is_shown(wdg) and x >= ox + wdg.x and x <= ox + wdg.x + wdg.w and y >= oy + wdg.y and y <= oy + wdg.y + wdg.h then
			return wdg
		end
	end
	return nil
end

function UI.mouse(kind, x, y, delta)
	if not state.open then return false end

	if kind == 0 then   -- move
		if state.drag then
			ctx.settings.ui.pos.x, ctx.settings.ui.pos.y = x - state.drag.dx, y - state.drag.dy
			place_widgets()
			return true
		end
		local w = inside_window(x, y) and widget_at(x, y)
		local id = w and w.id or nil
		if id ~= state.hovered then state.hovered = id; render() end
		return false
	end

	if kind == 1 then   -- left down
		if not inside_window(x, y) then return false end
		state.pressed = true
		local ox, oy = origin()
		if y <= oy + ROW_H and not widget_at(x, y) then
			state.drag = {dx = x - ox, dy = y - oy}
		end
		return true
	end

	if kind == 2 then   -- left up
		if not state.pressed then return false end
		state.pressed = false
		if state.drag then
			state.drag = nil
			ctx.settings:save()
			return true
		end
		local w = widget_at(x, y)
		if w then w.on_click() end
		return true
	end

	if kind == 4 or kind == 5 then   -- right down / up
		if not inside_window(x, y) then return false end
		if kind == 4 then
			if state.armed then
				cancel()
			else
				-- Right-click a filled slot = pick it up to move/swap (mouse-only alternative to Shift+click).
				local w = widget_at(x, y)
				local i = w and w.id:match('^slot(%d+)$')
				if i then UI.pick_up(tonumber(i)) end
			end
		end
		return true
	end

	if kind == 10 then   -- wheel
		local ox, oy = origin()
		if inside_window(x, y) and y >= oy + Y_LIST and y < oy + Y_HELP then
			go_page(delta > 0 and -1 or 1)
			return true
		end
	end
	return false
end

function UI.keyboard(dik, down)
	if dik == 42 or dik == 54 then state.shift = down end
end

return UI
