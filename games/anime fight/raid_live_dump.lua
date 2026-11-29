--!strict
-- Anime Fight — Live Real-Time Raid & Inventory Dumper (Standalone)
-- ดึงข้อมูลสดจาก ReplicatedStorage.Modules.Gameplay และ RequestInventory ทุกครั้งที่รัน
-- รองรับการอัปเดตแพตช์ยูนิต/ไอเทมใหม่ของแมพโดยอัตโนมัติ (Zero Hardcode)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local Gameplay = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Gameplay")
local AssetsUnits = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Units")
local Events = ReplicatedStorage:WaitForChild("Events"):WaitForChild("AnimeIdle")

local function safeRequire(name: string): any
	local inst = Gameplay:FindFirstChild(name)
	if not inst or not inst:IsA("ModuleScript") then return nil end
	local ok, res = pcall(require, inst)
	return ok and res or nil
end

local RaidConfig = safeRequire("RaidConfig")
local DungeonConfig = safeRequire("DungeonConfig")
local UnitAbilities = safeRequire("UnitAbilities")
local ItemConfig = safeRequire("ItemConfig")
local Roles = safeRequire("Roles")

local function fetchLiveInventory(timeoutSec: number): any
	local req = Events:FindFirstChild("RequestInventory")
	local chg = Events:FindFirstChild("InventoryChanged")
	if not (req and chg and req:IsA("RemoteEvent") and chg:IsA("RemoteEvent")) then
		return nil
	end
	local result = nil
	local conn = chg.OnClientEvent:Connect(function(data)
		result = data
	end)
	pcall(function() req:FireServer() end)
	local t0 = os.clock()
	while result == nil and (os.clock() - t0) < timeoutSec do
		task.wait(0.05)
	end
	conn:Disconnect()
	return result
end

local function dumpRaidLive(outputPath: string?): {[string]: any}
	local targetPath = outputPath or "raid_dump.json"
	local liveInv = fetchLiveInventory(5)

	-- 1. RaidConfig plain values
	local raidData: {[string]: any} = {}
	if type(RaidConfig) == "table" then
		for k, v in pairs(RaidConfig) do
			if type(v) ~= "function" then
				raidData[k] = v
			end
		end
	end

	-- 2. Dynamic Level Cap & Full Unit Database (Zero Hardcode)
	local unitDb: {[string]: any} = {}
	local maxLevelCap = 250
	for _, asset in ipairs(AssetsUnits:GetChildren()) do
		local name = asset.Name
		local cap = 250
		if DungeonConfig and type(DungeonConfig.LevelCap) == "function" then
			local okC, c = pcall(DungeonConfig.LevelCap, name)
			if okC and type(c) == "number" then
				cap = c
				if c > maxLevelCap then maxLevelCap = c end
			end
		end
		local simCfg = {
			Stars = 5,
			Mutation = "Diamond",
			Rolls = { Speed = "SSS", Health = "SSS", Damage = "SSS" },
			Items = {},
		}
		local okS, st = pcall(function()
			return DungeonConfig and DungeonConfig.UnitStats(name, cap, simCfg)
		end)
		local okP, pwr = pcall(function()
			return DungeonConfig and DungeonConfig.Power(name, cap, simCfg)
		end)
		local okD, desc = pcall(function()
			return UnitAbilities and UnitAbilities.Describe(name)
		end)
		local ab = UnitAbilities and type(UnitAbilities.Get) == "function" and UnitAbilities.Get(name) or nil

		unitDb[name] = {
			rarity = asset:GetAttribute("Rarity"),
			baseDmg = asset:GetAttribute("Damage"),
			baseHp = asset:GetAttribute("Health"),
			baseSpd = asset:GetAttribute("Speed"),
			levelCap = cap,
			arch = okS and st and st.Arch or nil,
			role = okS and st and st.Role or nil,
			range = okS and st and st.Range or nil,
			hitsAll = okS and st and st.HitsAll or false,
			maxDmg = okS and st and math.floor(st.Damage or 0) or nil,
			maxHp = okS and st and math.floor(st.MaxHealth or 0) or nil,
			maxInt = okS and st and (math.floor((st.Interval or 1) * 1000) / 1000) or nil,
			maxPower = okP and pwr and math.floor(pwr) or nil,
			cast = type(ab) == "table" and ab.Cast or nil,
			every = type(ab) == "table" and ab.Every or nil,
			mult = type(ab) == "table" and ab.Mult or nil,
			radius = type(ab) == "table" and ab.Radius or nil,
			speedAura = type(ab) == "table" and ab.SpeedAura or nil,
			damageAura = type(ab) == "table" and ab.DamageAura or nil,
			desc = okD and desc or nil,
		}
	end

	-- 3. Full Item Database with ItemConfig.Effect
	local itemDb: {[string]: any} = {}
	if type(ItemConfig) == "table" and type(ItemConfig.Items) == "table" then
		for _, def in pairs(ItemConfig.Items) do
			if type(def) == "table" and def.Id then
				local okE, eff = pcall(ItemConfig.Effect, def.Id)
				local okT, effTxt = pcall(ItemConfig.EffectText, def.Id)
				itemDb[def.Id] = {
					name = def.Name,
					slot = def.Slot,
					rarity = def.Rarity,
					source = def.Source,
					effTxt = okT and effTxt or nil,
					fx = okE and type(eff) == "table" and eff.Fx or nil,
				}
			end
		end
	end

	-- 4. Player Units & Top Gear Snapshot
	local rareRank: {[string]: number} = { Godly = 5, Bloodmoon = 4, Secret = 3, Celestial = 2, Mythic = 1 }
	local playerUnits: {any} = {}
	local playerTeam: {[string]: any} = {}
	local playerItemsByDef: {[string]: {any}} = {}
	local maxItemPower = 0

	if type(liveInv) == "table" then
		local uMap: {[string]: any} = {}
		for _, u in pairs(liveInv.units or {}) do
			uMap[u.id] = u
			local asset = AssetsUnits:FindFirstChild(u.name)
			local rar = asset and tostring(asset:GetAttribute("Rarity")) or "Common"
			if (u.level or 1) >= 20 or (rareRank[rar] or 0) >= 4 or (u.stars or 0) >= 3 then
				table.insert(playerUnits, {
					id = u.id,
					name = u.name,
					lv = u.level or 1,
					stars = u.stars or 0,
					mutation = u.mutation or "None",
					rarity = rar,
					rolls = u.rolls,
					equip = u.equip,
				})
			end
		end
		table.sort(playerUnits, function(a, b)
			if a.lv ~= b.lv then return a.lv > b.lv end
			if a.stars ~= b.stars then return a.stars > b.stars end
			return a.name < b.name
		end)
		for slot, t in pairs(liveInv.team or {}) do
			local u = uMap[t.id]
			playerTeam[tostring(slot)] = u and {
				id = u.id, name = u.name, lv = u.level, stars = u.stars,
				mutation = u.mutation, rolls = u.rolls, equip = u.equip,
			} or t
		end
		for _, it in pairs(liveInv.items or {}) do
			local p = it.power or 0
			if p > maxItemPower then maxItemPower = p end
			local dbEntry = itemDb[it.def]
			local hasFx = dbEntry and dbEntry.fx ~= nil
			if p >= 2100 or hasFx then
				playerItemsByDef[it.def] = playerItemsByDef[it.def] or {}
				table.insert(playerItemsByDef[it.def], {
					id = it.id,
					power = p,
					stat = type(it.passive) == "table" and it.passive.Stat or "None",
					value = type(it.passive) == "table" and it.passive.Value or 0,
				})
			end
		end
		for _, list in pairs(playerItemsByDef) do
			table.sort(list, function(a, b)
				if a.power ~= b.power then return a.power > b.power end
				return a.value > b.value
			end)
		end
	end

	local payload: {[string]: any} = {
		meta = {
			exportedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
			placeId = game.PlaceId,
			player = LocalPlayer.Name,
			maxLevelCap = maxLevelCap,
			maxItemPower = maxItemPower,
			totalOwnedUnits = type(liveInv) == "table" and #(liveInv.units or {}) or 0,
			totalOwnedItems = type(liveInv) == "table" and #(liveInv.items or {}) or 0,
		},
		raidConfig = raidData,
		rolesTuning = type(Roles) == "table" and Roles.Tuning or nil,
		playerTeam = playerTeam,
		playerOwnedTopUnits = playerUnits,
		playerItemsByDef = playerItemsByDef,
		unitDatabase = unitDb,
		itemDatabase = itemDb,
	}

	local okEnc, encoded = pcall(HttpService.JSONEncode, HttpService, payload)
	if okEnc and type(writefile) == "function" then
		pcall(writefile, targetPath, encoded)
		print(string.format("[RaidLiveDump] Saved %s (%d bytes | Units: %d | Items: %d)", targetPath, #encoded, #playerUnits, payload.meta.totalOwnedItems))
	elseif okEnc then
		print("[RaidLiveDump] writefile unavailable; returning table only (" .. tostring(#encoded) .. " bytes)")
	end

	return payload
end

return dumpRaidLive()
