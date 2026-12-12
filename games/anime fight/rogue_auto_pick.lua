--!strict
-- Rogue Like Auto-Pick & Smart Reroll Module
-- PlaceId: 82277367179948

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

local RogueAutoPick = {}
RogueAutoPick.Enabled = false
RogueAutoPick.AutoReroll = true
RogueAutoPick.OnLog = nil :: ((string, boolean?) -> ())?

local RARITY_ORDER: {[string]: number} = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 6,
	Heroic = 7,
	Radiant = 8,
	Divine = 9,
	Celestial = 10,
	Secret = 11,
	Bloodmoon = 12,
	Godly = 13,
	Forbidden = 14,
	Fusion = 15,
}

local TIER_ORDER: {[string]: number} = {
	Common = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
	Mythic = 5,
}

local MUTATION_MULT: {[string]: number} = {
	Silver = 1.3,
	Gold = 1.75,
	Diamond = 2.5,
	Shadow = 3.125,
}

-- Ranking within the same Tier: 1 = Best, 12 = Worst
-- Higher Tier ALWAYS beats lower Tier (tierIdx * 10000).
-- Bottom 3 ranks (10, 11, 12): Blessing (10), Weak/Non-upgrade Recruit (11), Base (12)
local RELIC_RANK: {[string]: {rank: number, sub: number}} = {
	PhoenixFeather = { rank = 5, sub = 50 },
	WarChest = { rank = 5, sub = 45 },
	Momentum = { rank = 5, sub = 40 },
	VeteransBond = { rank = 5, sub = 35 },
	LuckyCoin = { rank = 5, sub = 30 },
	TrainingRegimen = { rank = 8, sub = 25 },
	GamblersDice = { rank = 8, sub = 20 },
	LoneWolf = { rank = 8, sub = 15 },
	GlassCannon = { rank = 8, sub = 10 },
	IronWall = { rank = 8, sub = 5 },
}

local BLESSING_SUB: {[string]: number} = {
	Might = 30,
	Haste = 27,
	Ferocity = 24,
	Focus = 21,
	Vigor = 18,
	Bulwark = 15,
	Leech = 12,
	Evasion = 9,
	Renewal = 6,
	Insight = 3,
}

local function log(msg: string, important: boolean?)
	if RogueAutoPick.OnLog then
		pcall(RogueAutoPick.OnLog, msg, important)
	else
		print("[RogueAutoPick] " .. msg)
	end
end

local function getUnitRarity(unitName: string?, fallbackTier: string?): string
	if unitName then
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local units = assets and assets:FindFirstChild("Units")
		local model = units and units:FindFirstChild(unitName)
		if model then
			local attr = model:GetAttribute("Rarity")
			if type(attr) == "string" and RARITY_ORDER[attr] then
				return attr
			end
		end
	end
	if type(fallbackTier) == "string" and RARITY_ORDER[fallbackTier] then
		return fallbackTier
	end
	return "Common"
end

local function unitPowerScore(unit: {[string]: any}): number
	local rarityIdx = RARITY_ORDER[tostring(unit.rarity or "Common")] or 1
	local stars = tonumber(unit.stars) or 0
	local mutMult = MUTATION_MULT[tostring(unit.mutation or "")] or 1
	local level = tonumber(unit.level) or 1
	return (rarityIdx * 10000) + (stars * 1000) + (mutMult * 200) + level
end

function RogueAutoPick.FindWeakestUnit(roster: {[string]: any}?): ({[string]: any}?, number)
	if type(roster) ~= "table" or type(roster.units) ~= "table" then
		return nil, 0
	end
	local weakest: {[string]: any}? = nil
	local weakestScore = math.huge
	for _, u in ipairs(roster.units) do
		local sc = unitPowerScore(u)
		if sc < weakestScore then
			weakestScore = sc
			weakest = u
		end
	end
	return weakest, weakestScore
end

local function matchSubByTitle(title: string?, tableMap: {[string]: any}): any?
	if type(title) ~= "string" then
		return nil
	end
	local lower = string.lower(title)
	for key, val in pairs(tableMap) do
		if string.find(lower, string.lower(key), 1, true) then
			return val
		end
	end
	return nil
end

function RogueAutoPick.EvaluateOffer(offer: {[string]: any}, roster: {[string]: any}?): {
	offer: {[string]: any},
	rank: number,
	score: number,
	swapUid: string?,
	isBottom3: boolean,
	reason: string,
}
	local kind = tostring(offer.kind or "")
	local tier = tostring(offer.tier or "Common")
	local tierIdx = TIER_ORDER[tier] or 1

	local rank = 12
	local sub = 0
	local swapUid: string? = nil
	local reason = kind .. " (" .. tier .. ")"

	if kind == "Fuse" then
		rank = 1
		sub = 50
	elseif kind == "Ascend" then
		rank = 2
		sub = 45
	elseif kind == "Star" then
		rank = 3
		sub = 40
	elseif kind == "Mutation" then
		rank = 4
		sub = 35
	elseif kind == "Relic" then
		local info = RELIC_RANK[tostring(offer.id or "")] or matchSubByTitle(offer.title, RELIC_RANK)
		if info then
			rank = info.rank
			sub = info.sub
		else
			rank = 8
			sub = 10
		end
	elseif kind == "Grades" then
		rank = 6
		sub = 25
	elseif kind == "Passive" then
		rank = 7
		sub = 20
	elseif kind == "Blessing" then
		rank = 10
		sub = matchSubByTitle(offer.title, BLESSING_SUB) or 10
	elseif kind == "Recruit" then
		local offerRarity = getUnitRarity(offer.unitName, tier)
		local offerRarityIdx = RARITY_ORDER[offerRarity] or 1
		if not offer.full then
			rank = 9
			sub = offerRarityIdx
			reason = string.format("Recruit %s [%s] (ช่องว่าง)", tostring(offer.unitName), offerRarity)
		else
			local weakest = RogueAutoPick.FindWeakestUnit(roster)
			local weakRarityIdx = weakest and (RARITY_ORDER[tostring(weakest.rarity or "Common")] or 1) or 1
			if weakest and offerRarityIdx > weakRarityIdx then
				rank = 9
				sub = offerRarityIdx - weakRarityIdx
				swapUid = tostring(weakest.uid)
				reason = string.format("Recruit %s [%s] > แทน %s [%s]", tostring(offer.unitName), offerRarity, tostring(weakest.name), tostring(weakest.rarity))
			else
				rank = 11
				sub = offerRarityIdx
				swapUid = weakest and tostring(weakest.uid) or nil
				reason = string.format("Recruit %s [%s] (ไม่ดีกว่าทีม)", tostring(offer.unitName), offerRarity)
			end
		end
	elseif kind == "Base" then
		rank = 12
		sub = 0
	end

	-- Tier-first scoring: higher Tier always wins; same Tier sorted by rank (1 -> 12).
	local score = (tierIdx * 10000) + ((13 - rank) * 100) + sub
	local isBottom3 = rank >= 10

	return {
		offer = offer,
		rank = rank,
		score = score,
		swapUid = swapUid,
		isBottom3 = isBottom3,
		reason = reason,
	}
end

function RogueAutoPick.RankOffers(offers: {{[string]: any}}, roster: {[string]: any}?)
	local evaluated = {}
	for _, offer in ipairs(offers or {}) do
		table.insert(evaluated, RogueAutoPick.EvaluateOffer(offer, roster))
	end
	table.sort(evaluated, function(a, b)
		return a.score > b.score
	end)
	return evaluated
end

function RogueAutoPick.ShouldReroll(evaluated: {any}, payload: {[string]: any}): boolean
	if not RogueAutoPick.AutoReroll then
		return false
	end
	if payload.starter then
		return false
	end
	local rerolls = tonumber(payload.roster and payload.roster.rerolls) or 0
	if rerolls <= 0 then
		return false
	end
	if #evaluated == 0 then
		return false
	end
	-- Reroll only when ALL offered cards are in the bottom 3 ranks (9, 10, 11)
	for _, item in ipairs(evaluated) do
		if not item.isBottom3 then
			return false
		end
	end
	return true
end

local _conn: RBXScriptConnection? = nil
local _busy = false
local _waitingReroll = false

local function getRemotes(): (RemoteEvent?, RemoteFunction?)
	local events = ReplicatedStorage:FindFirstChild("Events")
	local animeIdle = events and events:FindFirstChild("AnimeIdle")
	if not animeIdle then
		return nil, nil
	end
	local rogueEvent = animeIdle:FindFirstChild("RogueEvent")
	local roguePick = animeIdle:FindFirstChild("RoguePick")
	if rogueEvent and rogueEvent:IsA("RemoteEvent") and roguePick and roguePick:IsA("RemoteFunction") then
		return rogueEvent, roguePick
	end
	return nil, nil
end

local function handleOffers(payload: {[string]: any}, roguePick: RemoteFunction)
	if _busy then
		return
	end
	_busy = true
	_waitingReroll = false

	local offers = payload.offers
	if type(offers) ~= "table" or #offers == 0 then
		_busy = false
		return
	end

	local ranked = RogueAutoPick.RankOffers(offers, payload.roster)
	local summary = {}
	for i, item in ipairs(ranked) do
		table.insert(summary, string.format("#%d %s (Score=%d)", i, item.reason, item.score))
	end
	log("อันดับการ์ด: " .. table.concat(summary, " | "), false)

	if RogueAutoPick.ShouldReroll(ranked, payload) then
		log(string.format("ทุกช่องอยู่ 3 ลำดับสุดท้าย → รีโรล! (เหลือ %d)", tonumber(payload.roster.rerolls) or 0), true)
		_waitingReroll = true
		_busy = false
		local ok, res, err = pcall(roguePick.InvokeServer, roguePick, "Reroll")
		if not ok or res == false then
			_waitingReroll = false
			log("รีโรลไม่สำเร็จ: " .. tostring(err or res), true)
			-- Fallback: pick best from current
			local best = ranked[1]
			if best then
				pcall(roguePick.InvokeServer, roguePick, best.offer.id, best.swapUid)
			end
		end
		return
	end

	local best = ranked[1]
	if best then
		log(string.format("เลือก: %s", best.reason), true)
		local ok, res, err = pcall(roguePick.InvokeServer, roguePick, best.offer.id, best.swapUid)
		if not ok or res == false then
			log("เลือกการ์ดไม่สำเร็จ: " .. tostring(err or res), true)
		end
	end
	_busy = false
end

function RogueAutoPick.Start()
	RogueAutoPick.Stop()
	RogueAutoPick.Enabled = true

	local rogueEvent, roguePick = getRemotes()
	if not (rogueEvent and roguePick) then
		log("ไม่พบ RogueEvent / RoguePick", true)
		return false
	end

	_conn = rogueEvent.OnClientEvent:Connect(function(payload)
		if not RogueAutoPick.Enabled or type(payload) ~= "table" then
			return
		end
		if payload.t == "offers" then
			task.spawn(handleOffers, payload, roguePick)
		end
	end)

	log("เปิดใช้งาน Auto-Pick & Reroll โหมด Rogue Like แล้ว", true)
	return true
end

function RogueAutoPick.Stop()
	RogueAutoPick.Enabled = false
	_busy = false
	_waitingReroll = false
	if _conn then
		_conn:Disconnect()
		_conn = nil
	end
end

return RogueAutoPick
