-- Wire format for addon messages. One message per 255-byte addon message, plain text:
--   <TYPE>^<v>^field^field^...
-- Fields are escaped so "^" and "~" inside values survive. See docs/protocol.md.
local _, ns = ...

ns.PROTOCOL_VERSION = 1
ns.MAX_MESSAGE = 255

local Codec = {}
ns.Codec = Codec

-- Field order per message type. Adding a field = append it at the end and keep old readers working.
Codec.FIELDS = {
	HELLO = { "cacheHash", "count", "reply" },
	LIST = {
		"owner",
		"cd",
		"price",
		"bundle",
		"nextReady",
		"slotsFree",
		"expires",
		"share",
		"bundlePrice",
		"updated",
	},
	UNLIST = { "cd" },
	-- Deal messages: `mid` is what the receiver acknowledges.
	REQ = { "mid", "booking", "cd", "slots", "price", "note" },
	OFFER = { "mid", "booking", "price", "first" },
	ACCEPT = { "mid", "booking" },
	CANCEL = { "mid", "booking", "reason" },
	MATS = { "mid", "booking" },
	DELIVERED = { "mid", "booking", "slot" },
	RECEIVED = { "mid", "booking" },
	ACK = { "mid" },
}

local NUMERIC = {
	count = true,
	price = true,
	bundle = true,
	bundlePrice = true,
	nextReady = true,
	slotsFree = true,
	expires = true,
	updated = true,
	slots = true,
	first = true,
	slot = true,
}
local BOOLEAN = { share = true, reply = true }

local function escape(s)
	return (tostring(s):gsub("~", "~t"):gsub("%^", "~c"))
end

local function unescape(s)
	return (s:gsub("~c", "^"):gsub("~t", "~"))
end

-- Returns the encoded string, or nil and an error.
function Codec.Encode(msgType, msg)
	local fields = Codec.FIELDS[msgType]
	if not fields then
		return nil, "unknown type " .. tostring(msgType)
	end
	local parts = { msgType, tostring(ns.PROTOCOL_VERSION) }
	for i, name in ipairs(fields) do
		local v = msg[name]
		if v == true then
			v = "1"
		elseif v == false then
			v = "0"
		elseif type(v) == "number" then
			v = string.format("%.0f", v)
		end
		parts[i + 2] = v == nil and "" or escape(v)
	end
	local out = table.concat(parts, "^")
	if #out > ns.MAX_MESSAGE then
		return nil, "message too long (" .. #out .. " bytes)"
	end
	return out
end

-- Returns msgType, msg; or nil and an error. Unknown trailing fields from newer versions are ignored,
-- and a number that isn't a plain whole number is dropped.
function Codec.Decode(text)
	if type(text) ~= "string" then
		return nil, "not a string"
	end
	local parts = {}
	for piece in (text .. "^"):gmatch("([^%^]*)%^") do
		parts[#parts + 1] = piece
	end
	local msgType, version = parts[1], tonumber(parts[2])
	local fields = Codec.FIELDS[msgType]
	if not fields then
		return nil, "unknown type " .. tostring(msgType)
	end
	if not version then
		return nil, "missing version"
	end
	local msg = { v = version }
	for i, name in ipairs(fields) do
		local raw = parts[i + 2]
		if raw ~= nil and raw ~= "" then
			local value = unescape(raw)
			if NUMERIC[name] then
				value = #value <= 15 and value:match("^%d+$") and tonumber(value) or nil
			elseif BOOLEAN[name] then
				value = value == "1"
			end
			msg[name] = value
		end
	end
	return msgType, msg
end

-- Small, stable string hash (djb2) for cache comparison in HELLO. Not for security.
function Codec.Hash(s)
	local h = 5381
	for i = 1, #s do
		h = (h * 33 + s:byte(i)) % 4294967296
	end
	return string.format("%08x", h)
end
