-- Standalone Real-Time Chest & Unit Drop Dumper (does NOT modify main.lua)
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gameplay = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Gameplay")
local ConveyorConfig = require(Gameplay:WaitForChild("ConveyorConfig"))
local AnimeIdleConfig = require(Gameplay:WaitForChild("AnimeIdleConfig"))
local MonetizationConfig = require(Gameplay:WaitForChild("MonetizationConfig"))

local Assets = ReplicatedStorage:WaitForChild("Assets")
local UnitsFolder = Assets:WaitForChild("Units")
local ChestsFolder = Assets:WaitForChild("Chests")

local function sanitize(val)
	local t = typeof(val)
	if t == "table" then
		local out = {}
		for k, v in pairs(val) do
			out[tostring(k)] = sanitize(v)
		end
		return out
	elseif t == "Color3" or t == "EnumItem" then
		return tostring(val)
	elseif t == "number" or t == "string" or t == "boolean" then
		return val
	end
	return tostring(val)
end

local chestList = {}
for _, c in ipairs(ChestsFolder:GetChildren()) do
	table.insert(chestList, {
		Name = c:GetAttribute("ChestName") or c.Name,
		Tier = c:GetAttribute("Tier"),
		Rarity = c:GetAttribute("Rarity"),
	})
end
table.sort(chestList, function(a, b)
	return (tonumber(a.Tier) or 0) < (tonumber(b.Tier) or 0)
end)

local unitsByChest = {}
for _, u in ipairs(UnitsFolder:GetChildren()) do
	local ch = u:GetAttribute("Chest")
	local dc = tonumber(u:GetAttribute("DropChance")) or 0
	if type(ch) == "string" and dc > 0 then
		unitsByChest[ch] = unitsByChest[ch] or {}
		table.insert(unitsByChest[ch], {
			Name = u.Name,
			Rarity = u:GetAttribute("Rarity"),
			DropChance = dc,
			OneIn = u:GetAttribute("OneIn"),
		})
	end
end
for _, list in pairs(unitsByChest) do
	table.sort(list, function(a, b)
		return a.DropChance > b.DropChance
	end)
end

local payload = {
	placeId = game.PlaceId,
	placeVersion = game.PlaceVersion,
	dumpedAtUnix = os.time(),
	luckConfig = {
		LuckRareWeight = MonetizationConfig.LuckRareWeight,
		LuckMutation = MonetizationConfig.LuckMutation,
		VIPChestLuck = MonetizationConfig.VIPChestLuck,
	},
	conveyor = {
		PityAfter = ConveyorConfig.PityAfter,
		FirstBeltPityAfter = ConveyorConfig.FirstBeltPityAfter,
		FirstBeltPityTier = ConveyorConfig.FirstBeltPityTier,
		SpawnInterval = ConveyorConfig.SpawnInterval,
		MaxChestsOnBelt = ConveyorConfig.MaxChestsOnBelt,
		MinChestShare = ConveyorConfig.MinChestShare,
		BeltTiers = sanitize(ConveyorConfig.BeltTiers),
	},
	animeIdle = {
		RarityOrder = AnimeIdleConfig.RarityOrder,
		ChestPrices = AnimeIdleConfig.ChestPrices,
		OpenSeconds = AnimeIdleConfig.OpenSeconds,
		ChestDisplayChance = AnimeIdleConfig.ChestDisplayChance,
		Mutations = sanitize(AnimeIdleConfig.Mutations),
	},
	chests = chestList,
	unitsByChest = unitsByChest,
}

local json = HttpService:JSONEncode(payload)
if type(makefolder) == "function" then
	pcall(makefolder, "kuykuy_hub")
end
if type(writefile) == "function" then
	writefile("kuykuy_hub/LIVE_CHEST_UNIT_DUMP.json", json)
	print("[Dumper] Saved kuykuy_hub/LIVE_CHEST_UNIT_DUMP.json (PlaceVersion " .. tostring(game.PlaceVersion) .. ")")
else
	print(json)
end
