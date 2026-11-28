# Round-trip test for macrofile.lua against a folder of real macro files (read-only).
# Usage: pip install lupa ; python tests/roundtrip.py <folder with mcr*.dat>
# Writes only to a temp folder, deleted at the end.
import sys, glob, os, hashlib, shutil, tempfile
from lupa import luajit21 as LJ
L = LJ.LuaRuntime()
import os.path
MBDIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
L.execute("package.path = '" + MBDIR + "/?.lua;' .. package.path")
MF = L.eval("require('macrofile')")
src = sys.argv[1] + '/'
out = tempfile.mkdtemp() + '/'
# 1. md5 vs python
for s in [b'', b'abc', b'x'*55, b'x'*56, b'x'*64, b'y'*1000]:
    assert L.eval("function(s) local m=require('macrofile').md5(s) return (m:gsub('.', function(c) return string.format('%02x', c:byte()) end)) end")(s) == hashlib.md5(s).hexdigest(), s
print('md5 matches python: OK')
# 2. round-trip every book/set and ttl
rt = L.eval('''function(src, out)
  local M = require('macrofile'); local n, bad, missing = 0, 0, 0
  for b = 1, 40 do for s = 1, 10 do
    local f = io.open(src .. M.set_filename(b, s), 'rb')
    if f then
      local d = f:read('*a'); f:close()
      local set = assert(M.parse_set(d))
      if not set.checksum_ok then bad = bad + 1 end
      M.write_set(out, b, s, set); n = n + 1
    else missing = missing + 1 end
  end end
  local names, heads = M.read_book_names(src)
  M.write_book_names(out, names, heads)
  return n, bad, missing, names[19], names[39]
end''')
n, bad, missing, n19, n39 = rt(src, out)
same = 0; diff = []
for f in glob.glob(src + 'mcr*'):
    name = os.path.basename(f)
    if open(f, 'rb').read() == open(out + name, 'rb').read(): same += 1
    else: diff.append(name)
print(f'round-trip: {n} sets read, {missing} missing, {bad} bad checksums; {same} files byte-identical, diffs={diff}')
print('book 19 =', n19, '| book 39 =', n39)
# 3. edit + rewrite, verify with python
ed = L.eval('''function(out)
  local M = require('macrofile')
  local set = M.read_set(out, 19, 1)
  local mac = set.macros[M.slot('alt', 1)]
  local before = mac.title .. ' | ' .. mac.lines[1]
  mac.title = 'Test'; mac.lines[1] = '/ws "Ruthless Stroke" <stnpc>'
  assert(M.write_set(out, 19, 1, set))
  local again = M.read_set(out, 19, 1)
  return before, again.macros[11].title .. ' | ' .. again.macros[11].lines[1], again.checksum_ok
end''')
print('edit:', ed(out))
d = open(out + 'mcr180.dat', 'rb').read()
print('python checksum of edited file ok:', hashlib.md5(d[24:]).digest() == d[8:24], len(d))
# 4. error cases
errs = L.eval('''function()
  local M = require('macrofile'); local r = {}
  local set = M.empty_set(); set.macros[3].title = 'TooLongTitle'
  r[1] = select(2, pcall(M.build_set, set))
  set = M.empty_set(); set.macros[5].lines[2] = string.rep('a', 61)
  r[2] = select(2, pcall(M.build_set, set))
  r[3] = select(2, M.parse_set('short'))
  local s, why = M.read_set('/nonexistent/', 1, 1); r[4] = why .. ' -> empty set, title="' .. s.macros[1].title .. '"'
  r[5] = M.display_line('\\253\\2\\2\\13\\166\\253 041')
  r[6] = M.set_filename(1,1) .. ',' .. M.set_filename(1,10) .. ',' .. M.set_filename(19,1) .. ',' .. M.set_filename(40,10)
  return r[1], r[2], r[3], r[4], r[5], r[6]
end''')
for e in errs(): print(' ', e)
shutil.rmtree(out)
