-- In-game transport. The only file that touches chat APIs.
--
-- Presence: every client joins one hidden custom chat channel. Its member list, joins and leaves tell us
-- who is online with the addon. No data goes over it: addon messages do arrive there on Forever, but they
-- are throttled hard and sometimes refused.
-- Data: addon whispers, one at a time from a queue. Proven between two players (Uplink docs/gossip-test.md).
local _, ns = ...

local Comm = {}
ns.Comm = Comm

Comm.PREFIX = "CDBazaar" -- max 16 chars
Comm.CHANNEL = "CDBazaarNet" -- the hidden presence channel
Comm.SEND_INTERVAL = 1.1 -- seconds between whispers, under the 1/s per-prefix budget
Comm.MAX_QUEUE = 400
Comm.BROADCAST_MAX = 40 -- players told directly about a changed listing; gossip does the rest

Comm.online = {} -- ["First Last"] = last seen (server time)
Comm.urgent = {} -- deal messages, sent before listings
Comm.queue = {}
Comm.handlers = {}

-- Enum.SendAddonMessageResult
local THROTTLED = { [3] = true, [8] = true, [11] = true }
local TARGET_OFFLINE = 12

local wait = 0 -- seconds until the next send
local listingUntil = 0 -- our own member list request is being answered until then
local whispered = {} -- name -> when we last whispered it, to hide the game's "not playing" line

-- One handler per message type: fn(sender, msg).
function Comm.On(msgType, fn)
	Comm.handlers[msgType] = fn
end

-- Queues one message. `urgent` puts it ahead of listings.
function Comm.Send(target, msgType, msg, urgent)
	local text, err = ns.Codec.Encode(msgType, msg)
	if not text then
		ns.Debug("not sent: " .. err)
		return false
	end
	local queue = urgent and Comm.urgent or Comm.queue
	for _, item in ipairs(queue) do
		if item.target == target and item.text == text then
			return true
		end
	end
	if #queue >= Comm.MAX_QUEUE then
		ns.Debug("not sent: queue full")
		return false
	end
	queue[#queue + 1] = { target = target, text = text }
	return true
end

-- Everyone online with the addon except ourselves, in random order, at most `max`.
function Comm.Peers(max)
	local me, out = ns.PlayerKey(), {}
	for who in pairs(Comm.online) do
		if who ~= me then
			out[#out + 1] = who
		end
	end
	for i = #out, 2, -1 do
		local j = math.random(i)
		out[i], out[j] = out[j], out[i]
	end
	for i = #out, (max or #out) + 1, -1 do
		out[i] = nil
	end
	return out
end

function Comm.Broadcast(msgType, msg)
	for _, who in ipairs(Comm.Peers(Comm.BROADCAST_MAX)) do
		Comm.Send(who, msgType, msg)
	end
end

-- Sends one queued message when its turn comes. Driven by OnUpdate in Init.lua; it only paces messages
-- that the player's own actions or other clients' messages produced.
function Comm.Pump(elapsed)
	wait = wait - elapsed
	if wait > 0 then
		return
	end
	local queue = #Comm.urgent > 0 and Comm.urgent or Comm.queue
	local item = queue[1]
	if not item then
		return
	end
	wait = Comm.SEND_INTERVAL
	whispered[item.target] = GetTime()
	local result = C_ChatInfo.SendAddonMessage(Comm.PREFIX, item.text, "WHISPER", item.target)
	if THROTTLED[result] then
		wait = 10 -- keep it first in line
		return
	end
	table.remove(queue, 1)
	if result == TARGET_OFFLINE then
		Comm.MarkOffline(item.target)
	elseif type(result) == "number" and result ~= 0 then
		ns.Debug("send refused, code " .. result)
	end
end

function Comm.OnAddonMessage(prefix, text, channel, sender)
	if ns.Plain(prefix) ~= Comm.PREFIX or ns.Plain(channel) ~= "WHISPER" then
		return
	end
	sender = ns.FullName(sender)
	if not sender or sender == ns.PlayerKey() then
		return
	end
	local msgType, msg = ns.Codec.Decode(ns.Plain(text))
	if not msgType then
		ns.Debug("bad message from " .. sender .. ": " .. tostring(msg))
		return
	end
	Comm.MarkOnline(sender)
	local handler = Comm.handlers[msgType]
	if handler then
		handler(sender, msg)
	end
end

-- Presence ---------------------------------------------------------------

function Comm.IsConnected()
	return (GetChannelName(Comm.CHANNEL) or 0) > 0
end

-- Takes the channel out of every chat window, so players never see it.
local function hideChannel()
	local remove = ChatFrame_RemoveChannel or (ChatFrameUtil and ChatFrameUtil.RemoveChannel)
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local frame = _G["ChatFrame" .. i]
		if frame and remove then
			pcall(remove, frame, Comm.CHANNEL)
		end
	end
end

function Comm.JoinPresence()
	if not Comm.IsConnected() then
		JoinTemporaryChannel(Comm.CHANNEL)
	end
	hideChannel()
	C_Timer.After(1, hideChannel)
	C_Timer.After(5, hideChannel)
end

-- Asks the game who is in the channel; the answer comes as CHAT_MSG_CHANNEL_LIST.
function Comm.AskWho()
	if Comm.IsConnected() then
		listingUntil = GetTime() + 4
		ListChannelByName(Comm.CHANNEL)
	end
end

function Comm.MarkOnline(who)
	who = ns.FullName(who)
	if not who or who == ns.PlayerKey() then
		return
	end
	local new = not Comm.online[who]
	Comm.online[who] = ns.Now()
	if new then
		if Comm.onArrival then
			Comm.onArrival(who)
		end
		ns.Changed()
	end
end

function Comm.MarkOffline(who)
	who = ns.FullName(who)
	if not who then
		return
	end
	Comm.online[who] = nil
	for _, queue in ipairs({ Comm.urgent, Comm.queue }) do
		for i = #queue, 1, -1 do
			if queue[i].target == who then
				table.remove(queue, i)
			end
		end
	end
	ns.Changed()
end

function Comm.CountOnline()
	local n = 0
	for _ in pairs(Comm.online) do
		n = n + 1
	end
	return n
end

local function isOurs(channelString, channelName)
	for _, name in ipairs({ ns.Plain(channelName) or "", ns.Plain(channelString) or "" }) do
		if name:lower():find(Comm.CHANNEL:lower(), 1, true) then
			return true
		end
	end
	return false
end

-- For the channel events, arg2 is the player, arg4 the channel with its number, arg9 its bare name.
function Comm.OnChannelJoin(_, who, _, channelString, _, _, _, _, channelName)
	if isOurs(channelString, channelName) then
		Comm.MarkOnline(who)
	end
end

function Comm.OnChannelLeave(_, who, _, channelString, _, _, _, _, channelName)
	if isOurs(channelString, channelName) then
		Comm.MarkOffline(who)
	end
end

function Comm.OnChannelList(names, _, _, channelString, _, _, _, _, channelName)
	if isOurs(channelString, channelName) then
		for who in (ns.Plain(names) or ""):gmatch("[^,]+") do
			Comm.MarkOnline(ns.Clean(who, 80))
		end
	end
end

-- "No player named X is currently playing.": the name, when it is someone we just whispered.
local notFound = tostring(ERR_CHAT_PLAYER_NOT_FOUND_S or "No player named '%s' is currently playing.")
	:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
	:gsub("%%s", "(.+)", 1)
local function missingPlayer(text)
	text = ns.Plain(text)
	local who = text and ns.FullName(text:match(notFound))
	if who and whispered[who] and GetTime() - whispered[who] < 10 then
		return who
	end
end

function Comm.OnSystem(text)
	local who = missingPlayer(text)
	if who then
		Comm.MarkOffline(who)
	end
end

-- Keeps the lines our own channel and whispers cause out of the player's chat.
function Comm.InstallFilters()
	local add = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
	if not add then
		return
	end
	local function ours(_, _, _, _, _, channelString, _, _, _, _, channelName)
		return isOurs(channelString, channelName)
	end
	for _, event in ipairs({ "NOTICE", "NOTICE_USER", "JOIN", "LEAVE" }) do
		add("CHAT_MSG_CHANNEL_" .. event, ours)
	end
	add("CHAT_MSG_CHANNEL_LIST", function(...)
		return GetTime() < listingUntil and ours(...)
	end)
	add("CHAT_MSG_SYSTEM", function(_, _, text)
		return missingPlayer(text) ~= nil
	end)
end

-- Chat the player starts with a button press ---------------------------------

function Comm.OpenWhisper(who)
	local tell = ChatFrame_SendTell or (ChatFrameUtil and ChatFrameUtil.SendTell)
	if tell then
		tell(who)
	end
end

-- Posts one line to Trade chat. Returns false when this character isn't in that channel.
function Comm.PostToTrade(line)
	local list = { GetChannelList() }
	for i = 1, #list, 3 do
		local name = ns.Plain(list[i + 1])
		if name and name:lower():find("^" .. (TRADE or "Trade"):lower()) then
			local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
			send(line, "CHANNEL", nil, list[i])
			return true
		end
	end
	return false
end
