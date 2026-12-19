-- Base64 for EncodingService, on buffers so the game's big picture strings decode quickly.
local CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local Base64 = {}

local VALUE = {}
local CHAR = {}
for i = 1, 64 do
	VALUE[string.byte(CHARS, i)] = i - 1
	CHAR[i - 1] = string.byte(CHARS, i)
end

function Base64.encode(data: string): string
	local n = #data
	local out = buffer.create(math.ceil(n / 3) * 4)
	local o = 0
	for i = 1, n, 3 do
		local a, b, c = string.byte(data, i, i + 2)
		local v = a * 65536 + (b or 0) * 256 + (c or 0)
		buffer.writeu8(out, o, CHAR[bit32.extract(v, 18, 6)])
		buffer.writeu8(out, o + 1, CHAR[bit32.extract(v, 12, 6)])
		buffer.writeu8(out, o + 2, if b then CHAR[bit32.extract(v, 6, 6)] else 61)
		buffer.writeu8(out, o + 3, if c then CHAR[bit32.extract(v, 0, 6)] else 61)
		o += 4
	end
	return buffer.tostring(out)
end

function Base64.decode(data: string): string
	local src = buffer.fromstring(data)
	local n = buffer.len(src)
	local out = buffer.create(math.floor(n * 3 / 4) + 3)
	local o, acc, bits = 0, 0, 0
	for i = 0, n - 1 do
		local v = VALUE[buffer.readu8(src, i)]
		if v then -- skips "=", line breaks and anything else that isn't a Base64 digit
			acc = bit32.bor(bit32.lshift(bit32.band(acc, 0xFFFF), 6), v)
			bits += 6
			if bits >= 8 then
				bits -= 8
				buffer.writeu8(out, o, bit32.band(bit32.rshift(acc, bits), 0xFF))
				o += 1
			end
		end
	end
	return buffer.readstring(out, 0, o)
end

return Base64
