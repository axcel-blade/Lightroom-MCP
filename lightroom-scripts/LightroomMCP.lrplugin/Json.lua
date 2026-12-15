-- Minimal JSON for Lua 5.1. Arrays carry a metatable so that empty ones encode as [].
local Json = {}

local ARRAY = {}

function Json.array(t)
	return setmetatable(t or {}, ARRAY)
end

local ESCAPES = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }

local function encodeString(s)
	local escaped = s:gsub('[%c"\\]', function(c)
		return ESCAPES[c] or string.format('\\u%04x', c:byte())
	end)
	return '"' .. escaped .. '"'
end

local function encodeNumber(n)
	if n ~= n or n == math.huge or n == -math.huge then return 'null' end
	if n == math.floor(n) and math.abs(n) < 1e15 then return string.format('%.0f', n) end
	-- Guard against locales that use a decimal comma.
	local text = string.format('%.10g', n):gsub(',', '.')
	return text
end

local encode
encode = function(value, depth)
	local kind = type(value)
	if kind == 'nil' then return 'null' end
	if kind == 'boolean' then return tostring(value) end
	if kind == 'number' then return encodeNumber(value) end
	if kind == 'string' then return encodeString(value) end
	if kind ~= 'table' then return encodeString(tostring(value)) end
	if depth > 40 then error('JSON nesting is too deep', 0) end

	local parts = {}
	if getmetatable(value) == ARRAY or #value > 0 then
		for i = 1, #value do parts[i] = encode(value[i], depth + 1) end
		return '[' .. table.concat(parts, ',') .. ']'
	end
	for k, v in pairs(value) do
		parts[#parts + 1] = encodeString(tostring(k)) .. ':' .. encode(v, depth + 1)
	end
	return '{' .. table.concat(parts, ',') .. '}'
end

function Json.encode(value)
	return encode(value, 0)
end

local function utf8Char(code)
	if code < 0x80 then return string.char(code) end
	if code < 0x800 then
		return string.char(0xC0 + math.floor(code / 0x40), 0x80 + code % 0x40)
	end
	if code < 0x10000 then
		return string.char(
			0xE0 + math.floor(code / 0x1000),
			0x80 + math.floor(code / 0x40) % 0x40,
			0x80 + code % 0x40
		)
	end
	return string.char(
		0xF0 + math.floor(code / 0x40000),
		0x80 + math.floor(code / 0x1000) % 0x40,
		0x80 + math.floor(code / 0x40) % 0x40,
		0x80 + code % 0x40
	)
end

local UNESCAPES = { b = '\b', f = '\f', n = '\n', r = '\r', t = '\t', ['"'] = '"', ['\\'] = '\\', ['/'] = '/' }

function Json.decode(text)
	local pos = 1

	local function fail(what)
		error('Invalid JSON at ' .. pos .. ': ' .. what, 0)
	end

	local function skip()
		pos = text:find('[^ \t\r\n]', pos) or #text + 1
	end

	local function parseString()
		local out = {}
		pos = pos + 1
		while true do
			local stop = text:find('["\\]', pos)
			if not stop then fail('unterminated string') end
			out[#out + 1] = text:sub(pos, stop - 1)
			if text:sub(stop, stop) == '"' then
				pos = stop + 1
				return table.concat(out)
			end
			local c = text:sub(stop + 1, stop + 1)
			if c == 'u' then
				local code = tonumber(text:sub(stop + 2, stop + 5), 16)
				if not code then fail('bad unicode escape') end
				pos = stop + 6
				if code >= 0xD800 and code < 0xDC00 and text:sub(pos, pos + 1) == '\\u' then
					local low = tonumber(text:sub(pos + 2, pos + 5), 16)
					if low then
						code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
						pos = pos + 6
					end
				end
				out[#out + 1] = utf8Char(code)
			else
				if not UNESCAPES[c] then fail('bad escape') end
				out[#out + 1] = UNESCAPES[c]
				pos = stop + 2
			end
		end
	end

	local parseValue
	parseValue = function()
		skip()
		local c = text:sub(pos, pos)
		if c == '"' then return parseString() end
		if c == '{' or c == '[' then
			local isArray = c == '['
			local close = isArray and ']' or '}'
			local out = isArray and Json.array() or {}
			local count = 0
			pos = pos + 1
			skip()
			if text:sub(pos, pos) == close then
				pos = pos + 1
				return out
			end
			while true do
				if isArray then
					count = count + 1
					out[count] = parseValue()
				else
					skip()
					if text:sub(pos, pos) ~= '"' then fail('expected a key') end
					local key = parseString()
					skip()
					if text:sub(pos, pos) ~= ':' then fail('expected ":"') end
					pos = pos + 1
					out[key] = parseValue()
				end
				skip()
				local sep = text:sub(pos, pos)
				pos = pos + 1
				if sep == close then return out end
				if sep ~= ',' then fail('expected "," or "' .. close .. '"') end
			end
		end
		if text:sub(pos, pos + 3) == 'true' then
			pos = pos + 4
			return true
		end
		if text:sub(pos, pos + 4) == 'false' then
			pos = pos + 5
			return false
		end
		if text:sub(pos, pos + 3) == 'null' then
			pos = pos + 4
			return nil
		end
		local number = text:match('^-?%d+%.?%d*[eE]?[+-]?%d*', pos)
		if not number or not tonumber(number) then fail('unexpected character') end
		pos = pos + #number
		return tonumber(number)
	end

	local value = parseValue()
	skip()
	if pos <= #text then fail('trailing data') end
	return value
end

return Json
