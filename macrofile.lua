--------------------------------------------------------------------------------------------------
-- macrofile.lua - reader/writer for FFXI macro files (mcr*.dat, mcr.ttl, mcr_2.ttl)
-- Part of MacroBuilder. Linktri @ Asura.
--
-- File layout (verified against 243 real books, Nov 2026):
--   mcr*.dat  7624 bytes = 24-byte header + 20 macros x 380 bytes. One file = one macro SET.
--     header: uint32 version (1) | 4 bytes (unknown, preserved) | MD5 of bytes 25..7624
--     macro : 4 bytes (always 0) | 6 lines x 61 bytes (60 chars + NUL) | title 10 bytes (8 chars + NUL pad)
--     slots 1-10 = Ctrl 1-0, slots 11-20 = Alt 1-0.
--   File for book B (1-40), set S (1-10): index (B-1)*10 + (S-1); index 0 = 'mcr.dat', else 'mcr<N>.dat'.
--   mcr.ttl / mcr_2.ttl  344 bytes = 24-byte header + 20 book names x 16 bytes (books 1-20 / 21-40).
--   Auto-translate phrases are 6-byte tokens: FD 02 02 <cat> <id> FD. Lines are kept as raw bytes,
--   so anything not edited round-trips byte-for-byte.
--
-- This module never decides WHERE to write; the caller passes the folder. MacroBuilder only ever
-- writes to its own export folder, never the game's USER folder.
--------------------------------------------------------------------------------------------------

local bit = bit or require('bit')
local band, bor, bxor, bnot, lshift, rshift, rol = bit.band, bit.bor, bit.bxor, bit.bnot, bit.lshift, bit.rshift, bit.rol
local char, byte, rep, sub, fmt = string.char, string.byte, string.rep, string.sub, string.format

local M = {}

M.SET_SIZE     = 7624
M.HEADER_SIZE  = 24
M.MACRO_SIZE   = 380
M.LINE_SIZE    = 61
M.MAX_LINE     = 60
M.TITLE_SIZE   = 10
M.MAX_TITLE    = 8
M.LINES        = 6
M.MACROS       = 20
M.BOOKS        = 40
M.SETS         = 10
M.TTL_SIZE     = 344
M.BOOKNAME_SIZE = 16
M.MAX_BOOKNAME = 15

---------------------------------------------------------------------------- MD5 (RFC 1321)
local md5
do
	local K, S = {}, {7,12,17,22,7,12,17,22,7,12,17,22,7,12,17,22,
		5,9,14,20,5,9,14,20,5,9,14,20,5,9,14,20,
		4,11,16,23,4,11,16,23,4,11,16,23,4,11,16,23,
		6,10,15,21,6,10,15,21,6,10,15,21,6,10,15,21}
	for i = 0, 63 do K[i] = bit.tobit(math.floor(math.abs(math.sin(i + 1)) * 2^32) % 2^32) end

	local function le32(n) return char(band(n,255), band(rshift(n,8),255), band(rshift(n,16),255), band(rshift(n,24),255)) end

	md5 = function(msg)
		local len = #msg
		msg = msg .. '\128' .. rep('\0', (55 - len) % 64) .. le32(bit.tobit((len * 8) % 2^32)) .. le32(math.floor(len / 2^29))
		local a0, b0, c0, d0 = bit.tobit(0x67452301), bit.tobit(0xefcdab89), bit.tobit(0x98badcfe), bit.tobit(0x10325476)
		local X = {}
		for chunk = 1, #msg, 64 do
			for i = 0, 15 do
				local p = chunk + i * 4
				local b1, b2, b3, b4 = byte(msg, p, p + 3)
				X[i] = bor(b1, lshift(b2, 8), lshift(b3, 16), lshift(b4, 24))
			end
			local A, B, C, D = a0, b0, c0, d0
			for i = 0, 63 do
				local F, g
				if i < 16 then F = bor(band(B, C), band(bnot(B), D)); g = i
				elseif i < 32 then F = bor(band(D, B), band(bnot(D), C)); g = (5 * i + 1) % 16
				elseif i < 48 then F = bxor(B, C, D); g = (3 * i + 5) % 16
				else F = bxor(C, bor(B, bnot(D))); g = (7 * i) % 16 end
				F = bit.tobit(F + A + K[i] + X[g])
				A, D, C = D, C, B
				B = bit.tobit(B + rol(F, S[i + 1]))
			end
			a0, b0, c0, d0 = bit.tobit(a0 + A), bit.tobit(b0 + B), bit.tobit(c0 + C), bit.tobit(d0 + D)
		end
		return le32(a0) .. le32(b0) .. le32(c0) .. le32(d0)
	end
end
M.md5 = md5

---------------------------------------------------------------------------- helpers
local function pad(s, size) return s .. rep('\0', size - #s) end
local function cstr(s) local z = s:find('\0', 1, true); return z and sub(s, 1, z - 1) or s end

local function read_file(path)
	local f = io.open(path, 'rb')
	if not f then return nil end
	local data = f:read('*a')
	f:close()
	return data
end

local function write_file(path, data)
	local f, err = io.open(path, 'wb')
	if not f then return false, err end
	f:write(data)
	f:close()
	return true
end

-- Book/set -> file name. book 1-40, set 1-10.
function M.set_filename(book, set)
	assert(book >= 1 and book <= M.BOOKS and set >= 1 and set <= M.SETS, 'book 1-40, set 1-10')
	local n = (book - 1) * M.SETS + (set - 1)
	return n == 0 and 'mcr.dat' or ('mcr' .. n .. '.dat')
end

-- Slot helpers: 'ctrl',1..10 / 'alt',1..10 -> 1..20
function M.slot(row, n)
	assert(n >= 1 and n <= 10, 'slot number 1-10')
	return (row == 'alt' and 10 or 0) + n
end

function M.empty_macro() return {title = '', lines = {'', '', '', '', '', ''}} end

function M.empty_set()
	local set = {version = 1, extra = '\0\0\0\0', macros = {}}
	for i = 1, M.MACROS do set.macros[i] = M.empty_macro() end
	return set
end

---------------------------------------------------------------------------- validation
-- Returns true, or false + reason. Lengths are in BYTES (an auto-translate token = 6 bytes).
function M.check_line(s)
	if #s > M.MAX_LINE then return false, 'line is ' .. #s .. ' bytes (max ' .. M.MAX_LINE .. ')' end
	-- Auto-translate tokens may legitimately contain 0x0D etc., so check only the text outside them.
	if s:gsub('\253\2\2..\253', ''):find('[%z\r\n]') then return false, 'line contains NUL or a line break' end
	return true
end

function M.check_title(s)
	if #s > M.MAX_TITLE then return false, 'title is ' .. #s .. ' chars (max ' .. M.MAX_TITLE .. ')' end
	if s:find('%z') then return false, 'title contains NUL' end
	return true
end

---------------------------------------------------------------------------- sets (.dat)
-- Parse raw file bytes. Returns set, or nil + error.
function M.parse_set(data)
	if #data ~= M.SET_SIZE then return nil, 'wrong size ' .. #data .. ' (expected ' .. M.SET_SIZE .. ')' end
	local body = sub(data, M.HEADER_SIZE + 1)
	local set = {
		version = byte(data, 1) + byte(data, 2) * 256 + byte(data, 3) * 65536 + byte(data, 4) * 16777216,
		extra = sub(data, 5, 8),
		checksum_ok = md5(body) == sub(data, 9, 24),
		macros = {},
	}
	for i = 0, M.MACROS - 1 do
		local m = sub(body, i * M.MACRO_SIZE + 1, (i + 1) * M.MACRO_SIZE)
		local mac = {lines = {}, lead = sub(m, 1, 4)}
		for j = 0, M.LINES - 1 do
			mac.lines[j + 1] = cstr(sub(m, 5 + j * M.LINE_SIZE, 4 + (j + 1) * M.LINE_SIZE))
		end
		mac.title = cstr(sub(m, 371, 380))
		-- Keep the exact 380 bytes so an untouched macro is written back byte-for-byte
		-- (the game sometimes leaves stale bytes after a line's NUL; harmless, but preserved).
		mac.raw = m
		mac.orig = {title = mac.title, lines = {unpack(mac.lines)}}
		set.macros[i + 1] = mac
	end
	return set
end

local function unchanged(mac)
	local o = mac.orig
	if not o or o.title ~= mac.title or not mac.lines then return false end
	for j = 1, M.LINES do
		if (o.lines[j] or '') ~= (mac.lines[j] or '') then return false end
	end
	return true
end

-- Build raw file bytes. Errors (with slot/line) if anything is too long.
function M.build_set(set)
	local parts = {}
	for i = 1, M.MACROS do
		local mac = set.macros[i] or M.empty_macro()
		if mac.raw and unchanged(mac) then
			parts[i] = mac.raw   -- untouched: copy the original 380 bytes exactly
		else
			local ok, why = M.check_title(mac.title or '')
			if not ok then error(fmt('macro %d: %s', i, why), 2) end
			local p = {mac.lead or '\0\0\0\0'}
			for j = 1, M.LINES do
				local line = (mac.lines and mac.lines[j]) or ''
				ok, why = M.check_line(line)
				if not ok then error(fmt('macro %d line %d: %s', i, j, why), 2) end
				p[#p + 1] = pad(line, M.LINE_SIZE)
			end
			p[#p + 1] = pad(mac.title or '', M.TITLE_SIZE)
			parts[i] = table.concat(p)
		end
	end
	local body = table.concat(parts)
	local v = set.version or 1
	local header = char(band(v,255), band(rshift(v,8),255), band(rshift(v,16),255), band(rshift(v,24),255))
		.. (set.extra or '\0\0\0\0') .. md5(body)
	return header .. body
end

-- Read one set from a folder. Missing file -> empty set (the game treats it as blank).
function M.read_set(dir, book, set_n)
	local data = read_file(dir .. M.set_filename(book, set_n))
	if not data then return M.empty_set(), 'missing' end
	return M.parse_set(data)
end

function M.write_set(dir, book, set_n, set)
	return write_file(dir .. M.set_filename(book, set_n), M.build_set(set))
end

-- Whole book: returns {sets = {1..10}}
function M.read_book(dir, book)
	local b = {sets = {}}
	for s = 1, M.SETS do
		local set, err = M.read_set(dir, book, s)
		if not set then return nil, fmt('book %d set %d: %s', book, s, err) end
		b.sets[s] = set
	end
	return b
end

function M.write_book(dir, book, b)
	for s = 1, M.SETS do
		local ok, err = M.write_set(dir, book, s, b.sets[s] or M.empty_set())
		if not ok then return false, err end
	end
	return true
end

---------------------------------------------------------------------------- book names (.ttl)
local function parse_ttl(data)
	if not data or #data ~= M.TTL_SIZE then return nil end
	local names = {}
	for i = 0, 19 do names[i + 1] = cstr(sub(data, 25 + i * 16, 24 + (i + 1) * 16)) end
	return names, sub(data, 1, 8)
end

local function build_ttl(names, head8)
	local body = {}
	for i = 1, 20 do
		local n = names[i] or ''
		if #n > M.MAX_BOOKNAME then error(fmt('book name "%s" is longer than %d chars', n, M.MAX_BOOKNAME), 3) end
		body[i] = pad(n, M.BOOKNAME_SIZE)
	end
	body = table.concat(body)
	return (head8 or '\1\0\0\0\0\0\0\0') .. md5(body) .. body
end

-- Returns names[1..40] (empty string for unnamed books) and the two 8-byte heads to preserve.
function M.read_book_names(dir)
	local names, heads = {}, {}
	for k, file in ipairs({'mcr.ttl', 'mcr_2.ttl'}) do
		local part, head = parse_ttl(read_file(dir .. file))
		heads[k] = head
		for i = 1, 20 do names[(k - 1) * 20 + i] = part and part[i] or '' end
	end
	return names, heads
end

function M.write_book_names(dir, names, heads)
	heads = heads or {}
	local first, second = {}, {}
	for i = 1, 20 do first[i] = names[i] or ''; second[i] = names[i + 20] or '' end
	local ok, err = write_file(dir .. 'mcr.ttl', build_ttl(first, heads[1]))
	if not ok then return false, err end
	return write_file(dir .. 'mcr_2.ttl', build_ttl(second, heads[2]))
end

---------------------------------------------------------------------------- display
-- Human-readable version of a raw line: auto-translate tokens shown as {AT:cc:ii}.
function M.display_line(s)
	return (s:gsub('\253\2\2(..)\253', function(t) return fmt('{AT:%02x:%02x}', byte(t, 1), byte(t, 2)) end))
end

-- Does this line contain auto-translate tokens? (UI can mark such slots as "imported, keep as-is".)
function M.has_autotranslate(s) return s:find('\253', 1, true) ~= nil end

return M
