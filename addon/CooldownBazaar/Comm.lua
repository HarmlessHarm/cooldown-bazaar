-- In-game transport.
--
-- Presence: every client joins one hidden custom chat channel. We never send addon messages on it
-- (on WoW Forever those were reported as accepted but not delivered); its member list only tells us
-- who is online with the addon.
-- Data: addon whispers (C_ChatInfo.SendAddonMessage with "WHISPER") to those players.
--
-- Whether the member list and whispers behave like this on Forever is what the Phase 0 gossip test
-- in the Uplink repo checks. Keep this file the only place that touches chat APIs, so the transport
-- can change without touching Market.lua.
local _, ns = ...

local Comm = {}
ns.Comm = Comm

Comm.PREFIX = "CDBazaar" -- max 16 chars
Comm.CHANNEL = "CDBazaarNet" -- the hidden presence channel
Comm.SEND_INTERVAL = 1.1 -- seconds between queued whispers, under the 1/s per-prefix budget

Comm.online = {} -- ["Name-Realm"] = last seen (server time)
Comm.queue = {}
Comm.handlers = {}

-- Market.lua registers one handler per message type: fn(sender, msg).
function Comm.On(msgType, fn)
	Comm.handlers[msgType] = fn
end

function Comm.Send(target, msgType, msg)
	local text, err = ns.Codec.Encode(msgType, msg)
	if not text then
		ns.Debug("not sent: " .. err)
		return false
	end
	Comm.queue[#Comm.queue + 1] = { target = target, text = text }
	return true
end

-- Sends one message to every player currently seen in the presence channel, except ourselves.
function Comm.Broadcast(msgType, msg)
	local me = ns.PlayerKey()
	for who in pairs(Comm.online) do
		if who ~= me then
			Comm.Send(who, msgType, msg)
		end
	end
end

-- Drains one queued message per SEND_INTERVAL. Driven by an OnUpdate frame in Init.lua; it only
-- paces messages the player's own actions or incoming messages produced.
local elapsedSinceSend = 0
function Comm.Pump(elapsed)
	elapsedSinceSend = elapsedSinceSend + elapsed
	if elapsedSinceSend < Comm.SEND_INTERVAL or #Comm.queue == 0 then
		return
	end
	elapsedSinceSend = 0
	local item = table.remove(Comm.queue, 1)
	C_ChatInfo.SendAddonMessage(Comm.PREFIX, item.text, "WHISPER", item.target)
end

function Comm.OnAddonMessage(prefix, text, channel, sender)
	if prefix ~= Comm.PREFIX or channel ~= "WHISPER" then
		return
	end
	local msgType, msg = ns.Codec.Decode(text)
	if not msgType then
		ns.Debug("bad message from " .. tostring(sender) .. ": " .. tostring(msg))
		return
	end
	Comm.online[sender] = ns.Now()
	local handler = Comm.handlers[msgType]
	if handler then
		handler(sender, msg)
	end
end

-- Presence ---------------------------------------------------------------

function Comm.JoinPresence()
	JoinTemporaryChannel(Comm.CHANNEL)
	-- Keep it out of every chat window, so players never see the channel.
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local frame = _G["ChatFrame" .. i]
		if frame and ChatFrame_RemoveChannel then
			ChatFrame_RemoveChannel(frame, Comm.CHANNEL)
		end
	end
end

function Comm.LeavePresence()
	LeaveChannelByName(Comm.CHANNEL)
end

function Comm.MarkOnline(who)
	if who and who ~= "" then
		if not who:find("-", 1, true) then
			who = who .. "-" .. (GetNormalizedRealmName() or "")
		end
		Comm.online[who] = ns.Now()
	end
end

function Comm.MarkOffline(who)
	if who then
		Comm.online[who] = nil
	end
end

-- CHAT_MSG_CHANNEL_JOIN / _LEAVE: arg2 is the player, arg9 the channel name.
function Comm.OnChannelJoin(who, channelName)
	if channelName and channelName:lower() == Comm.CHANNEL:lower() then
		Comm.MarkOnline(who)
	end
end

function Comm.OnChannelLeave(who, channelName)
	if channelName and channelName:lower() == Comm.CHANNEL:lower() then
		Comm.MarkOffline(who)
	end
end
