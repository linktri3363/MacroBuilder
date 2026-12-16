-- Clicks through the editor window with Windower mocked out. Run from the repo root: python3 tests/run.py tests/ui_smoke.lua
package.path = './?.lua;' .. package.path
dofile('tests/harness.lua')
package.preload['palette'] = function() return {
  build = function() return {Spells = {{name='Cure', label='Cure'}, {name='Fire', label='Fire'}}, Abilities = {}, ['Weapon Skills'] = {}, Pet = {}, Items = {}} end,
  default_target = function() return '<t>' end,
  make_macro = function(e) return {title = e.name, lines = {'/ma "'..e.name..'" <t>', '', '', '', '', ''}} end,
  GEAR_SPELLS = {}, TABS = {'Spells','Abilities','Weapon Skills','Pet','Items'}, filter = function(l) return l end, next_target = function(t) return t end} end
package.preload['templates'] = function() return {load_all = function() return {}, {} end, load = function() return {} end, list = function() return {} end, plan = function() return {}, {} end} end
windower = {ffxi = {get_player = function() return {main_job = 'WHM'} end, get_info = function() return {logged_in = true} end},
  add_to_chat = function() end, addon_path = '/tmp/mb_addons/MacroBuilder/', get_windower_settings = function() return {ui_y_res = 1080} end}
os.remove('/tmp/mb_addons/linkui_buttons.txt')
local saved = 0
local settings = {ui = {pos = {x = 100, y = 100}, font = 'Consolas', font_size = 10, show_instructions = true, support_target = 'stpc'}, layout = {}}
function settings:save() saved = saved + 1 end
local function empty_book() local b = {sets = {}} for s = 1, 10 do b.sets[s] = {macros = {}} for i = 1, 20 do b.sets[s].macros[i] = {title='', lines={'','','','','',''}} end end return b end
local L = {books = {}, names = {}}
for b = 1, 40 do L.books[b] = empty_book(); L.names[b] = '' end
local ui = require('ui')
ui.init({settings = settings, library = function() return L end, ensure_library = function() return true end,
  export = function() end, backup = function() end, is_dirty = function() return false end, learned_ws = function() return {} end,
  mf = {BOOKS = 40, display_line = function(s) return s end}, msg = function() end})
local fails = 0
local function check(c, w) if not c then fails = fails + 1 print('FAIL: '..w) else print('ok   '..w) end end
local ok, err = pcall(ui.open)
check(ok, 'open: '..tostring(err))
check(ui.is_open() and ui.widget('slot1').box._shown and ui.widget('help').box._shown, 'widgets shown, help visible')
local function click(id) local r = ui.rect(id); ui.mouse(0, r[1], r[2]); ui.mouse(1, r[1], r[2]); ui.mouse(2, r[1], r[2]) end
click('entry1'); check(ui.state().armed ~= nil, 'click action arms it')
click('slot3'); check(L.books[1].sets[1].macros[3].title == 'Cure', 'click slot places it')
local r = ui.rect('slot3'); ui.mouse(0, r[1], r[2]); ui.mouse(4, r[1], r[2]); ui.mouse(5, r[1], r[2])
check(ui.state().armed and ui.state().armed.move_from, 'right-click picks up slot')
ui.mouse(4, r[1], r[2]); check(ui.state().armed == nil, 'right-click again cancels')
click('helpbtn'); check(not settings.ui.show_instructions and not ui.widget('help').box._shown, 'help toggles off')
ui.mouse(1, 150, 105); ui.mouse(0, 170, 125); ui.mouse(2, 170, 125)
check(settings.ui.pos.x == 120 and settings.ui.pos.y == 120 and saved >= 2, 'drag moves and saves')
local e = ui.rect('entry1'); check(ui.mouse(10, e[1], e[2], -1) == true, 'wheel over list is used')
click('close'); check(not ui.is_open() and not ui.widget('slot1').box._shown, 'close hides')

-- One-Touch Button ("Macro") and the [Btn] toggle
do
  local function dock() local f = io.open('/tmp/mb_addons/linkui_buttons.txt'); if not f then return '' end; local t = f:read('*a'); f:close(); return t end
  settings.ui.show_button = true; settings.ui.button = {x = -9999, y = -9999}
  ui.button_refresh()
  local b = ui.button.win:get('b')
  check(ui.button:is_shown() and b.box._shown and b.label._text:find('Macro'), 'Macro button shown')
  check(settings.ui.button.x == 360 and settings.ui.button.y == 740, 'starts at x 360 in the button row')
  check(b.w == 46 and b.h == 20 and b.center, '46x20, centered')
  check(dock():find('\nMacro 360 740 46 20\n'), 'in the button dock')
  if ui.is_open() then ui.close() end
  ui.mouse(0, 370, 750); ui.mouse(1, 370, 750); ui.mouse(2, 370, 750)
  check(ui.is_open(), 'clicking the Macro button opens the editor')
  ui.mouse(1, 370, 750); ui.mouse(2, 370, 750)
  check(not ui.is_open(), 'clicking it again closes it')
  ui.open()
  check(ui.widget('otbtn').label._text:find('Btn') and ui.widget('otbtn').label._text:find('255,215,120'), '[Btn] gold while on')
  click('otbtn')
  check(settings.ui.show_button == false and not ui.button:is_shown() and not dock():find('\nMacro '), '[Btn] turns the button off')
  check(ui.widget('otbtn').label._text:find('150,158,172'), '[Btn] dim while off')
  click('otbtn')
  check(settings.ui.show_button == true and ui.button:is_shown(), '[Btn] turns it back on')
end
print(fails == 0 and 'ALL PASS' or fails..' FAILED')
