--!nonstrict
-- =====================================================================
-- KUYKUY HUB - Anime Fight (Anime Idle) | PlaceId 110387159727292
-- Feature 1: Auto Buy Chest (Min Price + Multi-Select Mutation Tiers)
-- =====================================================================

local function main()
	local Players = game:GetService("Players")
	local Workspace = game:GetService("Workspace")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local HttpService = game:GetService("HttpService")
	local UserInputService = game:GetService("UserInputService")
	local RunService = game:GetService("RunService")
	local Lighting = game:GetService("Lighting")
	local StatsService = game:GetService("Stats")

	local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
	local PlaceId = game.PlaceId
	local ENV = (getgenv and getgenv()) or _G

	-- kill previous instance
	if ENV.__KUYKUY_ANIMEFIGHT and ENV.__KUYKUY_ANIMEFIGHT.Destroy then
		pcall(ENV.__KUYKUY_ANIMEFIGHT.Destroy, ENV.__KUYKUY_ANIMEFIGHT)
	end

	-- =================================================================
	-- 1. CORE
	-- =================================================================
	local Core = {
		Flags = {},
		Busy = false,
		_conns = {},
		_loops = {},
		_alive = true,
		_transitionUntil = 0,
		_syncQueuedAt = 0,
		_hooked = setmetatable({}, { __mode = "k" }),
	}
	ENV.__KUYKUY_ANIMEFIGHT = Core

	function Core:MarkTransition(sec: number?)
		local untilAt = os.clock() + (sec or 2.0)
		if untilAt > (self._transitionUntil or 0) then
			self._transitionUntil = untilAt
		end
	end

	function Core:InTransition(): boolean
		return os.clock() < (self._transitionUntil or 0)
	end

	function Core:PruneConns()
		local conns = self._conns
		local writeIdx = 1
		for i = 1, #conns do
			local c = conns[i]
			if c and c.Connected then
				conns[writeIdx] = c
				writeIdx += 1
			end
		end
		for i = writeIdx, #conns do
			conns[i] = nil
		end
	end

	function Core:Connect(signal, fn)
		local c = signal:Connect(fn)
		table.insert(self._conns, c)
		return c
	end

	function Core:Loop(name, flag, interval, fn)
		if self._loops[name] then pcall(task.cancel, self._loops[name]) end
		self._loops[name] = task.spawn(function()
			while self._alive and self.Flags[flag] do
				local ok, err = pcall(fn)
				if not ok then warn(string.format("[%s Loop Error]: %s", name, tostring(err))) end
				task.wait(interval)
			end
			self._loops[name] = nil
		end)
	end

	function Core:Destroy()
		self._alive = false
		if self._onDestroy then pcall(self._onDestroy) end
		for _, c in ipairs(self._conns) do pcall(function() c:Disconnect() end) end
		for _, th in pairs(self._loops) do pcall(task.cancel, th) end
		table.clear(self._conns)
		table.clear(self._loops)
		if self._gui then pcall(function() self._gui:Destroy() end) end
	end

	-- =================================================================
	-- 2. STATS / LOGS (Circular Buffer)
	-- =================================================================
	local Stats = {
		logs = {},
		bought = 0,
		spent = 0,
		opened = 0,
		shopBought = 0,
		storyRuns = 0,
		dungeonRuns = 0,
		raidRuns = 0,
		bossRuns = 0,
		pvpRuns = 0,
		ascended = 0,
		soldUnits = 0,
		startedAt = os.time(),
		startCash = nil,
		_logVersion = 0,
	}
	local function logAction(cat, msg, ok)
		local text = tostring(msg)
		if ok == true then
			if cat == "OPEN" then
				Stats.opened += 1
			elseif cat == "SHOP" and text:find("ซื้อ", 1, true) then
				Stats.shopBought += 1
			elseif cat == "STORY" and (text:find("เริ่มด่าน", 1, true) or text:find("เล่นซ้ำ", 1, true)) then
				Stats.storyRuns += 1
			elseif cat == "DUNGEON" and text:find("เริ่มลงดันเจียน", 1, true) then
				Stats.dungeonRuns += 1
			elseif cat == "RAID" and (text:find("กดเริ่ม", 1, true) or text:find("กด Play", 1, true) or text:find("READY", 1, true)) then
				Stats.raidRuns += 1
			elseif cat == "BOSS" and (text:find("กดเริ่ม", 1, true) or text:find("กด Play", 1, true) or text:find("READY", 1, true) or text:find("สู้บอสซ้ำ", 1, true)) then
				Stats.bossRuns += 1
			elseif cat == "PVP" and (text:find("เข้าคิว", 1, true) or text:find("เล่น PvP ซ้ำ", 1, true)) then
				Stats.pvpRuns += 1
			elseif cat == "ASCEND" then
				Stats.ascended += 1
			end
		end
		table.insert(Stats.logs, 1, { time = os.date("%H:%M:%S"), cat = cat, msg = text, ok = ok })
		if #Stats.logs > 80 then table.remove(Stats.logs) end
		Stats._logVersion = (Stats._logVersion or 0) + 1
		if Core._updateLogUI then pcall(Core._updateLogUI, false) end
	end
	Stats.log = logAction

	-- =================================================================
	-- 3. CONFIG PERSISTENCE
	-- =================================================================
	local Config = {
		Folder = "kuykuy_hub",
		File = string.format("kuykuy_hub/animefight_%s.json", tostring(PlaceId)),
		Defaults = {
			AutoBuyChest = false,
			AutoBuyFreeChest = true,
			MinPrice = 0,
			Tiers = { Normal = true },
			ChestRarities = {},
			TeleportToBelt = true,
			ReturnAfterBuy = true,
			AutoPlaceChest = true,
			AutoOpenChest = false,
			AutoReplay = false,
			AutoNextStage = false,
			AutoStory = false,
			AutoSwapMaxUnits = false,
			LockedTeamUnits = {},
			StoryWorld = "World_1",
			StoryAct = 1,
			StoryWorlds = { World_1 = true },
			StoryActs = { ["1"] = true },
			StoryDifficulty = "Easy",
			AutoUpgradeSkill = false,
			AutoGoHome = true,
			AutoDungeon = false,
			DungeonId = "ShrineGrounds",
			DungeonStartFloor = 1,
			DungeonEndFloor = 10,
			AutoTravelRaid = false,
			AutoRaid = false,
			RaidDifficulty = "Easy",
			RaidPartySize = 4,
			RaidFriendsOnly = false,
			RaidStartNow = true,
			AutoRaidReplay = true,
			AutoRaidReturn = false,
			RaidEndWave = 0,
			AutoBuyRaidShop = false,
			RaidShopTarget = "All",
			RaidOptimizerMode = "Push",
			SmartGearMode = "Raid_Push",
			SmartGearPreset = "AutoMeta",
			SmartGearScope = "EquipTeamOnly",
			AutoTravelPvp = false,
			AutoPvp = false,
			AutoPvpDraft = true,
			AutoPvpReplay = true,
			AutoBuyPvpShop = false,
			AutoTravelBoss = false,
			AutoBoss = false,
			BossDifficulty = "Easy",
			BossPartySize = 4,
			BossFriendsOnly = false,
			BossStartNow = true,
			AutoBossReplay = true,
			AutoBossReturn = false,
			AutoBuyBossShop = false,
			BossShopTarget = "All",
			AutoBuyShop = false,
			ShopBuyAll = false,
			ShopFilterKind = "All",
			ShopMinRarity = "All",
			ShopTargets = {},
			AutoAscendUnit = false,
			AutoRoguePick = false,
			AutoRogueReroll = true,
			AutoSellUnits = false,
			SellUnitMaxRarity = "Epic",
			AutoClaimBattlePass = false,
			AutoClaimWeekly = false,
			AntiAfk = true,
			FpsBoost = false,
			FpsBoost3DOff = true,
			FpsBoostCap = "0",
			UIWidth = 340,
			UIHeight = 450,
			UIExpanded = false,
			ActiveTab = "Chest",
		},
	}

	function Config.Save()
		local ok, encoded = pcall(function() return HttpService:JSONEncode(Core.Flags) end)
		if not ok then return false end
		ENV.__KUYKUY_ANIMEFIGHT_CACHE = encoded
		if writefile then
			pcall(function()
				if isfolder and makefolder and not isfolder(Config.Folder) then makefolder(Config.Folder) end
				writefile(Config.File, encoded)
			end)
		end
		return true
	end

	function Config.Load()
		for k, v in pairs(Config.Defaults) do
			if type(v) == "table" then
				local t = {}
				for kk, vv in pairs(v) do t[kk] = vv end
				Core.Flags[k] = t
			else
				Core.Flags[k] = v
			end
		end
		local content
		if readfile and isfile then
			local okF, exists = pcall(isfile, Config.File)
			if okF and exists then
				local okR, data = pcall(readfile, Config.File)
				if okR then content = data end
			end
		end
		content = content or ENV.__KUYKUY_ANIMEFIGHT_CACHE
		if type(content) ~= "string" or content == "" then return false end
		local okD, decoded = pcall(function() return HttpService:JSONDecode(content) end)
		if not okD or type(decoded) ~= "table" then return false end
		for k, v in pairs(decoded) do
			if Config.Defaults[k] ~= nil and type(v) == type(Config.Defaults[k]) then
				Core.Flags[k] = v
			end
		end
		return true
	end

	function Config.Set(key, value)
		Core.Flags[key] = value
		Config.Save()
	end

	-- =================================================================
	-- 4. NET (Timeout Guard - reserved for future Remote calls)
	-- =================================================================
	local Net = {}
	function Net.Invoke(inst, ...)
		if not Core._alive or not inst or not inst:IsA("RemoteFunction") then return false, "INVALID_REMOTE" end
		local args = table.pack(...)
		local done, results = false, nil
		task.spawn(function()
			results = table.pack(pcall(function() return inst:InvokeServer(table.unpack(args, 1, args.n)) end))
			done = true
		end)
		local t0 = os.clock()
		while not done and os.clock() - t0 < 3.5 and Core._alive do task.wait(0.03) end
		if not done then return false, "TIMEOUT" end
		if not results[1] then return false, results[2] end
		return true, table.unpack(results, 2, results.n)
	end

	-- ReplicatedStorage.Events.AnimeIdle.<name> (cached, recursive fallback on map restructure)
	Net._cache = {}
	function Net.Remote(name: string)
		local c = Net._cache[name]
		if c and c.Parent then return c end
		local ev = ReplicatedStorage:FindFirstChild("Events")
		local ai = ev and ev:FindFirstChild("AnimeIdle")
		local r = ai and ai:FindFirstChild(name)
		if not r and ev then r = ev:FindFirstChild(name, true) end
		if not r then r = ReplicatedStorage:FindFirstChild(name, true) end
		Net._cache[name] = r
		return r
	end

	-- =================================================================
	-- 5. HELPERS
	-- =================================================================
	local Helpers = {
		_plot = nil,
		_mods = {},
		_modInsts = {},
		_chestTemplates = {},
		DungeonList = {},
		StoryWorlds = {},
		StoryActsByWorld = {},
		StoryDifficulties = {},
		_storySig = "",
		TeamLockOptions = {},
		_teamSig = "",
		TierList = { "Normal" },
		ChestRarityList = {},
		RaidDifficulties = {},
		RaidShopItems = {},
		RaidQueueState = nil,
		BossDifficulties = {},
		BossShopItems = {},
		BossToday = nil,
		RarityOrder = {},
		AscensionPaths = {},
		Inventory = nil,
		PvpShopItems = {},
		PvpMeta = { hasQueue = false, hasShop = false, hasConfig = false },
		ShopOffers = {},
		ShopRotation = -1,
		ShopOptions = {},
		ShopKinds = { { id = "All", name = "ทั้งหมด (All)" } },
		_shopSig = "",
		SkillTree = {},
		_skillSynced = false,
	}

	function Helpers.RequireModule(key: string, ...: string)
		local inst = Helpers._modInsts[key]
		if inst and inst.Parent and Helpers._mods[key] ~= nil then
			return Helpers._mods[key]
		end
		Helpers._mods[key] = nil
		Helpers._modInsts[key] = nil
		local cur: Instance? = ReplicatedStorage
		for i = 1, select("#", ...) do
			if not cur then break end
			local part = select(i, ...)
			cur = cur:FindFirstChild(part) or cur:WaitForChild(part, 1.5)
		end
		if cur and cur:IsA("ModuleScript") then
			local ok, mod = pcall(require, cur)
			if ok and type(mod) == "table" then
				Helpers._modInsts[key] = cur
				Helpers._mods[key] = mod
				return mod
			end
		end
		return nil
	end

	function Helpers.SafeMountGui(gui: ScreenGui)
		local candidates = {}
		local okH, hui = pcall(function() return gethui and gethui() end)
		if okH and hui then table.insert(candidates, hui) end
		local okC, cg = pcall(function() return game:GetService("CoreGui") end)
		if okC and cg then table.insert(candidates, cg) end
		local pg = LocalPlayer:WaitForChild("PlayerGui")
		table.insert(candidates, pg)

		for _, parentGui in ipairs(candidates) do
			local ok = pcall(function()
				gui.Parent = parentGui
				local probe = Instance.new("Folder")
				probe.Name = "_kuykuy_probe"
				probe.Parent = gui
				local _ = probe.Name
				probe:Destroy()
			end)
			if ok and gui.Parent == parentGui then
				return parentGui
			end
		end
		gui.Parent = pg
		return pg
	end

	function Helpers.InvalidateModules()
		table.clear(Helpers._mods)
		table.clear(Helpers._modInsts)
		table.clear(Helpers._chestTemplates)
	end

	function Helpers.RefreshDungeons(): boolean
		local list, seen = {}, {}
		local cfg = Helpers.RequireModule("DungeonConfig", "Modules", "Gameplay", "DungeonConfig")
		if cfg and type(cfg.Dungeons) == "table" then
			for _, d in ipairs(cfg.Dungeons) do
				if type(d) == "table" and d.Id then
					local id = tostring(d.Id)
					if not seen[id] then
						seen[id] = true
						table.insert(list, { id = id, name = tostring(d.Name or d.Id) })
					end
				end
			end
		end
		local arenas = Workspace:FindFirstChild("Arenas")
		if arenas then
			for _, a in ipairs(arenas:GetChildren()) do
				local da = a:GetAttribute("DungeonArena")
				if type(da) == "string" and da ~= "" and not seen[da] then
					seen[da] = true
					table.insert(list, { id = da, name = da })
				end
			end
		end
		if #list == 0 then
			list = { { id = "ShrineGrounds", name = "Shrine Grounds" } }
		end
		local changed = #list ~= #Helpers.DungeonList
		if not changed then
			for i, v in ipairs(list) do
				if not Helpers.DungeonList[i] or Helpers.DungeonList[i].id ~= v.id or Helpers.DungeonList[i].name ~= v.name then
					changed = true
					break
				end
			end
		end
		Helpers.DungeonList = list
		return changed
	end

	function Helpers.GetDungeons()
		if #Helpers.DungeonList == 0 then Helpers.RefreshDungeons() end
		return Helpers.DungeonList
	end

	function Helpers.GetStoryConfig()
		return Helpers.RequireModule("StoryConfig", "Modules", "Gameplay", "StoryConfig")
	end

	function Helpers.RefreshStory(): boolean
		local cfg = Helpers.GetStoryConfig()
		local worlds, seenW, actsByWorld = {}, {}, {}
		local sigParts = {}

		if cfg and type(cfg.Worlds) == "table" then
			for i, w in ipairs(cfg.Worlds) do
				if type(w) == "table" and w.Id then
					local id = tostring(w.Id)
					if not seenW[id] then
						seenW[id] = true
						local order = tonumber(w.Order) or i
						local wName = tostring(w.Name or id)
						local acts = {}
						if type(w.Levels) == "table" then
							for li, lv in ipairs(w.Levels) do
								local lvName = (type(lv) == "table" and lv.Name) and tostring(lv.Name) or ("Act " .. tostring(li))
								table.insert(acts, {
									id = tostring(li),
									num = li,
									name = string.format("Act %d: %s", li, lvName),
								})
								table.insert(sigParts, string.format("%s:%d:%s", id, li, lvName))
							end
						end
						if #acts == 0 then
							for li = 1, 8 do
								table.insert(acts, { id = tostring(li), num = li, name = "Act " .. tostring(li) })
							end
						end
						actsByWorld[id] = acts
						table.insert(worlds, {
							id = id,
							order = order,
							name = string.format("W%d: %s", order, wName),
						})
						table.insert(sigParts, string.format("W:%s:%d:%s", id, order, wName))
					end
				end
			end
		end

		local storyFolder = Workspace:FindFirstChild("Story_Mode")
		if storyFolder then
			local extra = {}
			for _, ch in ipairs(storyFolder:GetChildren()) do
				local wid = ch:GetAttribute("World")
				local id = (type(wid) == "string" and wid ~= "") and wid or (ch.Name:match("^World_%d+$") and ch.Name or nil)
				if id and not seenW[id] then
					seenW[id] = true
					local num = tonumber(id:match("(%d+)$")) or (#worlds + 1)
					table.insert(extra, { inst = ch, id = id, order = num })
				end
			end
			table.sort(extra, function(a, b) return a.order < b.order end)
			for _, item in ipairs(extra) do
				local acts, seenA = {}, {}
				for _, child in ipairs(item.inst:GetChildren()) do
					local lv = tonumber(child:GetAttribute("Level")) or tonumber(child.Name:match("^Level_(%d+)$"))
					if lv and not seenA[lv] then
						seenA[lv] = true
						local tag = (child:GetAttribute("Boss") == true or child.Name == "Boss_Pad") and " (Boss)" or ""
						table.insert(acts, { id = tostring(lv), num = lv, name = string.format("Act %d%s", lv, tag) })
					end
				end
				table.sort(acts, function(a, b) return a.num < b.num end)
				if #acts == 0 then
					for li = 1, 8 do
						table.insert(acts, { id = tostring(li), num = li, name = "Act " .. tostring(li) })
					end
				end
				actsByWorld[item.id] = acts
				table.insert(worlds, {
					id = item.id,
					order = item.order,
					name = string.format("W%d: %s", item.order, item.id),
				})
				table.insert(sigParts, string.format("WS:%s:%d:%d", item.id, item.order, #acts))
			end
		end

		if #worlds == 0 then
			if #Helpers.StoryWorlds > 0 then return false end
			for wi = 1, 7 do
				local id = "World_" .. tostring(wi)
				local acts = {}
				for li = 1, 8 do
					table.insert(acts, { id = tostring(li), num = li, name = "Act " .. tostring(li) })
				end
				actsByWorld[id] = acts
				table.insert(worlds, { id = id, order = wi, name = "World " .. tostring(wi) })
			end
		end

		local diffs, seenD = {}, {}
		if cfg and type(cfg.Difficulties) == "table" then
			for _, d in ipairs(cfg.Difficulties) do
				if type(d) == "table" and d.Id then
					local did = tostring(d.Id)
					if not seenD[did] then
						seenD[did] = true
						local dName = tostring(d.Name or did)
						table.insert(diffs, { id = did, name = dName })
						table.insert(sigParts, "D:" .. did .. ":" .. dName)
					end
				end
			end
		end
		if #diffs == 0 then
			diffs = {
				{ id = "Easy", name = "EASY" },
				{ id = "Hard", name = "HARD" },
				{ id = "Impossible", name = "IMPOSSIBLE" },
			}
		end

		local sig = table.concat(sigParts, "|")
		local changed = (sig ~= Helpers._storySig) or (#worlds ~= #Helpers.StoryWorlds) or (#diffs ~= #Helpers.StoryDifficulties)
		Helpers.StoryWorlds = worlds
		Helpers.StoryActsByWorld = actsByWorld
		Helpers.StoryDifficulties = diffs
		Helpers._storySig = sig
		return changed
	end

	function Helpers.GetStoryWorlds()
		if #Helpers.StoryWorlds == 0 then Helpers.RefreshStory() end
		return Helpers.StoryWorlds
	end

	function Helpers.GetStoryActs(worldId: string?)
		if #Helpers.StoryWorlds == 0 then Helpers.RefreshStory() end
		local wid = tostring(worldId or Core.Flags.StoryWorld or "World_1")
		local acts = Helpers.StoryActsByWorld[wid]
		if not acts or #acts == 0 then
			local first = Helpers.StoryWorlds[1]
			acts = first and Helpers.StoryActsByWorld[first.id] or { { id = "1", num = 1, name = "Act 1" } }
		end
		return acts
	end

	function Helpers.GetStoryDifficulties()
		if #Helpers.StoryDifficulties == 0 then Helpers.RefreshStory() end
		return Helpers.StoryDifficulties
	end

	function Helpers.GetAllStoryActOptions()
		local worlds = Helpers.GetStoryWorlds()
		local maxAct = 8
		for _, w in ipairs(worlds) do
			local acts = Helpers.GetStoryActs(w.id)
			if #acts > maxAct then maxAct = #acts end
		end
		local list = {}
		for i = 1, maxAct do
			local label = (i == maxAct) and string.format("Act %d (Boss)", i) or ("Act " .. tostring(i))
			table.insert(list, { id = tostring(i), num = i, name = label })
		end
		return list
	end

	function Helpers.BuildStoryQueue()
		local worlds = Helpers.GetStoryWorlds()
		local selW = type(Core.Flags.StoryWorlds) == "table" and Core.Flags.StoryWorlds or {}
		local selA = type(Core.Flags.StoryActs) == "table" and Core.Flags.StoryActs or {}
		local diffId = tostring(Core.Flags.StoryDifficulty or "Easy")

		local hasW, hasA = false, false
		for _, on in pairs(selW) do if on == true then hasW = true; break end end
		for _, on in pairs(selA) do if on == true then hasA = true; break end end

		local queue = {}
		for _, w in ipairs(worlds) do
			local wMatch = hasW and (selW[w.id] == true) or (not hasW and w.id == tostring(Core.Flags.StoryWorld or "World_1"))
			if wMatch then
				for _, act in ipairs(Helpers.GetStoryActs(w.id)) do
					local aKey = tostring(act.num)
					local aMatch = hasA and (selA[aKey] == true or selA[act.num] == true)
						or (not hasA and act.num == math.max(1, math.floor(tonumber(Core.Flags.StoryAct) or 1)))
					if aMatch then
						table.insert(queue, {
							world = w.id,
							level = act.num,
							difficulty = diffId,
						})
					end
				end
			end
		end

		if #queue == 0 then
			table.insert(queue, {
				world = tostring(Core.Flags.StoryWorld or "World_1"),
				level = math.max(1, math.floor(tonumber(Core.Flags.StoryAct) or 1)),
				difficulty = diffId,
			})
		end
		return queue
	end

	function Helpers.ResolveStoryTarget(worldId: string, actNum: number, diffId: string)
		local storyCfg = Helpers.GetStoryConfig()
		local inv = Helpers.Inventory
		local cleared = (type(inv) == "table" and type(inv.story) == "table" and type(inv.story.cleared) == "table") and inv.story.cleared or nil
		if not (storyCfg and type(storyCfg.CanPlay) == "function" and cleared) then
			return { world = worldId, level = actNum, difficulty = diffId, autoUnlock = false }
		end

		local okPlay, canPlay, reason = pcall(storyCfg.CanPlay, cleared, worldId, actNum, diffId)
		if not okPlay or canPlay ~= false then
			return { world = worldId, level = actNum, difficulty = diffId, autoUnlock = false }
		end

		-- 1) Impossible locked -> clear this act on Hard first
		if diffId == "Impossible" then
			local okH, canHard = pcall(storyCfg.CanPlay, cleared, worldId, actNum, "Hard")
			if okH and canHard == true then
				return {
					world = worldId,
					level = actNum,
					difficulty = "Hard",
					autoUnlock = true,
					reason = string.format("ลง %s Act %d (Hard) เพื่อปลดล็อก Impossible", worldId, actNum),
				}
			end
		end

		-- 2) Act locked in unlocked world -> clear earliest uncleared act in this world on Easy
		local okWU, worldUnlocked = pcall(storyCfg.WorldUnlocked, cleared, worldId)
		if okWU and worldUnlocked == true then
			for k = 1, actNum do
				local okCl, isCl = pcall(storyCfg.IsCleared, cleared, worldId, k)
				if okCl and not isCl then
					local okE, canEasy = pcall(storyCfg.CanPlay, cleared, worldId, k, "Easy")
					if okE and canEasy == true then
						return {
							world = worldId,
							level = k,
							difficulty = "Easy",
							autoUnlock = true,
							reason = string.format("ปลดล็อก %s Act %d (Easy) ก่อน", worldId, k),
						}
					end
				end
			end
		end

		-- 3) World locked -> clear earliest uncleared act in highest unlocked prerequisite world
		if type(storyCfg.Worlds) == "table" then
			for _, w in ipairs(storyCfg.Worlds) do
				if type(w) == "table" and w.Id then
					local okU, u = pcall(storyCfg.WorldUnlocked, cleared, w.Id)
					if okU and u == true and type(w.Levels) == "table" then
						for k = 1, #w.Levels do
							local okCl, isCl = pcall(storyCfg.IsCleared, cleared, w.Id, k)
							if okCl and not isCl then
								local okE, canEasy = pcall(storyCfg.CanPlay, cleared, w.Id, k, "Easy")
								if okE and canEasy == true then
									return {
										world = tostring(w.Id),
										level = k,
										difficulty = "Easy",
										autoUnlock = true,
										reason = string.format("ปลดล็อก %s Act %d (Easy) เพื่อเปิด %s", tostring(w.Id), k, worldId),
									}
								end
							end
						end
					end
				end
			end
		end

		return { world = worldId, level = actNum, difficulty = diffId, autoUnlock = false, lockedReason = tostring(reason or "Locked") }
	end

	function Helpers.CloseResultsUI()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		if not results then return end
		local hide = results:FindFirstChild("Hide")
		if hide and hide:IsA("BindableEvent") then
			pcall(function() hide:Fire() end)
		end
	end

	function Helpers.IsStoryVictory(endScreen): boolean
		if not endScreen then return false end
		local titleBar = endScreen:FindFirstChild("Title_Bar")
		local titleLbl = (titleBar and titleBar:FindFirstChild("Title")) or endScreen:FindFirstChild("Title")
		if titleLbl and titleLbl:IsA("TextLabel") then
			local txt = tostring(titleLbl.Text or ""):gsub("<[^>]+>", ""):upper()
			if txt:find("VICTORY", 1, true) ~= nil then
				return true
			end
			if txt:find("DEFEAT", 1, true) ~= nil or txt:find("FAIL", 1, true) ~= nil or txt:find("LOSE", 1, true) ~= nil or txt:find("TIME UP", 1, true) ~= nil then
				return false
			end
		end
		local left = endScreen:FindFirstChild("Left")
		local buttons = left and left:FindFirstChild("Buttons")
		local nextBtn = buttons and buttons:FindFirstChild("Next")
		if nextBtn and nextBtn:IsA("GuiObject") and nextBtn.Visible then
			return true
		end
		return false
	end

	function Helpers.FindNextStoryWorld(endScreen)
		local storyCfg = Helpers.GetStoryConfig()
		if not (storyCfg and type(storyCfg.Worlds) == "table") then return nil end
		local left = endScreen and endScreen:FindFirstChild("Left")
		local mapFrame = (left and left:FindFirstChild("Map")) or (endScreen and endScreen:FindFirstChild("Map", true))
		local worldLbl = mapFrame and mapFrame:FindFirstChild("WorldName")
		local diffLbl = mapFrame and mapFrame:FindFirstChild("Difficulty")
		local curWorldRaw = (worldLbl and worldLbl:IsA("TextLabel")) and tostring(worldLbl.Text or "") or ""
		local curWorldName = curWorldRaw:gsub("<[^>]+>", ""):match("^%s*(.-)%s*$") or ""
		local curWorldLower = curWorldName:lower()
		local curDiffRaw = (diffLbl and diffLbl:IsA("TextLabel")) and tostring(diffLbl.Text or "") or "EASY"
		local curDiffText = curDiffRaw:gsub("<[^>]+>", ""):upper()

		local orderedWorlds = {}
		for i, w in ipairs(storyCfg.Worlds) do
			if type(w) == "table" and w.Id then
				table.insert(orderedWorlds, { world = w, order = tonumber(w.Order) or i, idx = i })
			end
		end
		table.sort(orderedWorlds, function(a, b)
			if a.order ~= b.order then return a.order < b.order end
			return a.idx < b.idx
		end)

		local curIdx = nil
		for i, entry in ipairs(orderedWorlds) do
			local w = entry.world
			local wName = tostring(w.Name or ""):lower()
			local wId = tostring(w.Id or ""):lower()
			if curWorldLower ~= "" and (wName == curWorldLower or wId == curWorldLower) then
				curIdx = i
				break
			end
		end
		if not curIdx then return nil end
		local nextEntry = orderedWorlds[curIdx + 1]
		local nextWorld = nextEntry and nextEntry.world
		if not (type(nextWorld) == "table" and nextWorld.Id) then return nil end

		local diffId = tostring(Core.Flags.StoryDifficulty or "Easy")
		local matchedDiff = nil
		for _, d in ipairs(Helpers.GetStoryDifficulties()) do
			local did = tostring(d.id or "")
			local dname = tostring(d.name or did):upper()
			if did ~= "" and (curDiffText:find(did:upper(), 1, true) or curDiffText:find(dname, 1, true)) then
				matchedDiff = did
				break
			end
		end
		if matchedDiff then
			diffId = matchedDiff
		elseif curDiffText:find("GODLY", 1, true) then
			diffId = "Godly"
		elseif curDiffText:find("IMPOSSIBLE", 1, true) then
			diffId = "Impossible"
		elseif curDiffText:find("HARD", 1, true) then
			diffId = "Hard"
		elseif curDiffText:find("EASY", 1, true) then
			diffId = "Easy"
		end
		return { world = tostring(nextWorld.Id), level = 1, difficulty = diffId }
	end

	function Helpers.GetDungeonConfig()
		return Helpers.RequireModule("DungeonConfig", "Modules", "Gameplay", "DungeonConfig")
	end

	function Helpers.GetUnitLevelCap(unitName: string?): number
		local dc = Helpers.GetDungeonConfig()
		if dc and type(dc.LevelCap) == "function" then
			local ok, cap = pcall(dc.LevelCap, unitName)
			if ok and type(cap) == "number" and cap > 0 then
				return cap
			end
		end
		return (dc and tonumber(dc.MaxLevel)) or 250
	end

	function Helpers.GetUnitPower(unit, inv): number
		local dc = Helpers.GetDungeonConfig()
		if not (dc and type(dc.Power) == "function" and type(unit) == "table" and unit.name) then
			return 0
		end
		local items = {}
		if type(unit.equip) == "table" and type(inv) == "table" and type(inv.items) == "table" then
			for _, eqId in pairs(unit.equip) do
				for _, it in ipairs(inv.items) do
					if type(it) == "table" and it.id == eqId then
						table.insert(items, { Def = it.def, Power = it.power, Passive = it.passive })
					end
				end
			end
		end
		local mods = {
			Mutation = unit.mutation,
			Items = items,
			Stars = tonumber(unit.stars) or 0,
			Rolls = unit.rolls,
		}
		local ok, p = pcall(dc.Power, unit.name, tonumber(unit.level) or 1, mods)
		return (ok and type(p) == "number") and p or 0
	end

	function Helpers.GetTeamSlotCount(inv): number
		local dc = Helpers.GetDungeonConfig()
		local maxCap = (dc and tonumber(dc.TeamSize)) or 5
		local unlocked = (type(inv) == "table" and tonumber(inv.teamSlots)) or 1
		return math.max(1, math.min(unlocked, maxCap))
	end

	function Helpers.RefreshTeamLockOptions(): boolean
		local inv = Helpers.Inventory
		local list = {}
		local sigParts = {}
		if type(inv) == "table" then
			local unitById = {}
			if type(inv.units) == "table" then
				for _, u in pairs(inv.units) do
					if type(u) == "table" and u.id and u.name then
						unitById[tostring(u.id)] = u
					end
				end
			end
			local maxSlots = Helpers.GetTeamSlotCount(inv)
			local team = type(inv.team) == "table" and inv.team or {}
			for s = 1, maxSlots do
				local entry = team[tostring(s)] or team[s]
				if entry ~= nil then
					local uid = tostring(type(entry) == "table" and entry.id or entry)
					local u = unitById[uid] or (type(entry) == "table" and entry or nil)
					local uName = (type(u) == "table" and u.name) and tostring(u.name) or uid
					local lv = (type(u) == "table" and tonumber(u.level)) or 1
					table.insert(list, {
						id = uid,
						name = string.format("[S%d] %s Lv.%d", s, uName, lv),
						shortName = uName,
					})
					table.insert(sigParts, string.format("%d:%s:%s:%d", s, uid, uName, lv))
				end
			end
		end
		local sig = table.concat(sigParts, "|")
		local changed = (sig ~= Helpers._teamSig) or (#list ~= #Helpers.TeamLockOptions)
		Helpers.TeamLockOptions = list
		Helpers._teamSig = sig
		return changed
	end

	function Helpers.GetEquippedTeamOptions()
		Helpers.RefreshTeamLockOptions()
		return Helpers.TeamLockOptions
	end

	function Helpers.HasMaxLevelTeamUnit(inv): (boolean, string?, boolean)
		if type(inv) ~= "table" or type(inv.units) ~= "table" then
			return false, nil, false
		end
		local unitById = {}
		for _, u in pairs(inv.units) do
			if type(u) == "table" and u.id and u.name then
				unitById[tostring(u.id)] = u
			end
		end

		local locked = type(Core.Flags.LockedTeamUnits) == "table" and Core.Flags.LockedTeamUnits or {}
		local maxSlots = Helpers.GetTeamSlotCount(inv)
		local team = type(inv.team) == "table" and inv.team or {}
		local equipped = {}
		local equippedSet = {}
		local carrySet = {}
		for s = 1, maxSlots do
			local entry = team[tostring(s)] or team[s]
			if entry ~= nil then
				local uid = tostring(type(entry) == "table" and entry.id or entry)
				local u = unitById[uid] or (type(entry) == "table" and entry or nil)
				if type(u) == "table" and u.name then
					equippedSet[uid] = true
					if locked[uid] == true then
						carrySet[uid] = true
					end
					table.insert(equipped, {
						slot = s,
						id = uid,
						name = tostring(u.name),
						level = tonumber(u.level) or 1,
						cap = Helpers.GetUnitLevelCap(tostring(u.name)),
					})
				end
			end
		end

		local maxedName = nil
		for _, eq in ipairs(equipped) do
			if not carrySet[eq.id] and eq.level >= eq.cap then
				maxedName = string.format("%s Lv.%d", eq.name, eq.level)
				break
			end
		end
		if not maxedName then
			return false, nil, false
		end

		local hasReplacement = false
		for uid, u in pairs(unitById) do
			if not carrySet[uid] and not equippedSet[uid] then
				local lv = tonumber(u.level) or 1
				if lv < Helpers.GetUnitLevelCap(tostring(u.name)) then
					hasReplacement = true
					break
				end
			end
		end
		return true, maxedName, hasReplacement
	end

	function Helpers.SwapMaxLevelTeamUnits(): boolean
		local inv = Helpers.Inventory
		if type(inv) ~= "table" or type(inv.units) ~= "table" then return false end
		local setSlot = Net.Remote("SetTeamSlot")
		if not (setSlot and setSlot:IsA("RemoteFunction")) then return false end

		local unitById = {}
		for _, u in pairs(inv.units) do
			if type(u) == "table" and u.id and u.name then
				unitById[tostring(u.id)] = u
			end
		end

		local locked = type(Core.Flags.LockedTeamUnits) == "table" and Core.Flags.LockedTeamUnits or {}
		local maxSlots = Helpers.GetTeamSlotCount(inv)
		local team = type(inv.team) == "table" and inv.team or {}
		local equippedSet = {}
		local swapSlots = {}

		for s = 1, maxSlots do
			local entry = team[tostring(s)] or team[s]
			if entry == nil then
				table.insert(swapSlots, s)
			else
				local uid = tostring(type(entry) == "table" and entry.id or entry)
				equippedSet[uid] = true
				local u = unitById[uid] or (type(entry) == "table" and entry or nil)
				local lv = (type(u) == "table" and tonumber(u.level)) or 1
				local cap = (type(u) == "table" and u.name) and Helpers.GetUnitLevelCap(tostring(u.name)) or 250
				if locked[uid] ~= true and lv >= cap then
					table.insert(swapSlots, s)
				end
			end
		end

		if #swapSlots == 0 then
			return false
		end

		local candidates = {}
		for uid, u in pairs(unitById) do
			if not equippedSet[uid] then
				local lv = tonumber(u.level) or 1
				local cap = Helpers.GetUnitLevelCap(tostring(u.name))
				if lv < cap then
					table.insert(candidates, {
						id = uid,
						name = tostring(u.name),
						level = lv,
						power = Helpers.GetUnitPower(u, inv),
					})
				end
			end
		end

		if #candidates == 0 then
			return false
		end

		table.sort(candidates, function(a, b)
			if a.power ~= b.power then return a.power > b.power end
			return a.level > b.level
		end)

		local changed = false
		local swappedNames = {}
		local candIdx = 1
		for _, slot in ipairs(swapSlots) do
			local cand = candidates[candIdx]
			if not cand then break end
			candIdx += 1
			local okE, resE = Net.Invoke(setSlot, slot, cand.id)
			if okE and resE ~= false then
				changed = true
				table.insert(swappedNames, string.format("[S%d] %s(Lv.%d)", slot, cand.name, cand.level))
				task.wait(0.08)
			end
		end

		local reqInv = Net.Remote("RequestInventory")
		if reqInv and reqInv:IsA("RemoteEvent") then
			pcall(function() reqInv:FireServer() end)
		end

		if changed then
			logAction("STORY", string.format("เปลี่ยนเฉพาะช่องเวลตัน (%d ช่อง): %s", #swappedNames, table.concat(swappedNames, ", ")), true)
		end
		return changed
	end

	function Helpers.GetConfig()
		return Helpers.RequireModule("AnimeIdleConfig", "Modules", "Gameplay", "AnimeIdleConfig")
	end

	function Helpers.GetUpgradeDefs()
		return Helpers.RequireModule("UpgradeDefinitions", "Modules", "UI", "UpgradeTreeController", "UpgradeDefinitions")
	end

	function Helpers.GetRaidConfig()
		return Helpers.RequireModule("RaidConfig", "Modules", "Gameplay", "RaidConfig")
	end

	function Helpers.GetBossConfig()
		return Helpers.RequireModule("BossConfig", "Modules", "Gameplay", "BossConfig")
	end

	function Helpers.GetAscensionConfig()
		return Helpers.RequireModule("AscensionConfig", "Modules", "Gameplay", "AscensionConfig")
	end

	function Helpers.GetBattlePassConfig()
		return Helpers.RequireModule("BattlePassConfig", "Modules", "Gameplay", "BattlePassConfig")
	end

	function Helpers.IsBossPlace(): boolean
		local cfg = Helpers.GetBossConfig()
		local bossPlaceId = (cfg and (tonumber(cfg.PlaceId) or tonumber(cfg.BossPlaceId))) or 91808906335958
		if PlaceId == bossPlaceId then return true end
		local rCfg = Helpers.GetRaidConfig()
		local raidPlaceId = (rCfg and tonumber(rCfg.RaidPlaceId)) or 72834116419513
		if PlaceId == raidPlaceId then return false end
		return LocalPlayer:GetAttribute("BattleKind") == "Boss"
	end

	function Helpers.IsRaidPlace(): boolean
		local cfg = Helpers.GetRaidConfig()
		local raidPlaceId = (cfg and tonumber(cfg.RaidPlaceId)) or 72834116419513
		if PlaceId == raidPlaceId then return true end
		if Helpers.IsBossPlace() then return false end
		return LocalPlayer:GetAttribute("BattleKind") == "Raid"
	end

	function Helpers.GetProfileConfig()
		return Helpers.RequireModule("ProfileConfig", "Modules", "Gameplay", "ProfileConfig")
	end

	function Helpers.GetItemConfig()
		return Helpers.RequireModule("ItemConfig", "Modules", "Gameplay", "ItemConfig")
	end

	function Helpers.GetShopConfig()
		return Helpers.RequireModule("ShopConfig", "Modules", "Gameplay", "ShopConfig")
	end

	function Helpers.GetShopOfferName(offer): string
		if type(offer) ~= "table" then return "?" end
		local ref = tostring(offer.ref or offer.id or "?")
		if offer.kind == "Unit" then return ref end
		local itemCfg = Helpers.GetItemConfig()
		if itemCfg and type(itemCfg.Get) == "function" then
			local ok, def = pcall(itemCfg.Get, ref)
			if ok and type(def) == "table" and def.Name then
				return tostring(def.Name)
			end
		end
		return ref
	end

	function Helpers.GetShopRemaining(offer, rot: number?): number
		if type(offer) ~= "table" then return 0 end
		local stock = tonumber(offer.stock) or 0
		if stock <= 0 then return 0 end
		local inv = Helpers.Inventory
		local shopData = type(inv) == "table" and inv.shop or nil
		local curRot = rot or Helpers.ShopRotation
		local used = 0
		if type(shopData) == "table" and shopData.Rotation == curRot and type(shopData.Used) == "table" then
			used = tonumber(shopData.Used[offer.id]) or 0
		end
		return math.max(0, stock - used)
	end

	function Helpers.RefreshShop(): boolean
		local shopCfg = Helpers.GetShopConfig()
		local rot = -1
		local offers = {}
		if shopCfg and type(shopCfg.Rotation) == "function" and type(shopCfg.Offers) == "function" then
			local okT, now = pcall(function() return Workspace:GetServerTimeNow() end)
			local t = (okT and type(now) == "number") and now or os.time()
			local okR, r = pcall(shopCfg.Rotation, t)
			if okR and type(r) == "number" then
				rot = r
				local okO, list = pcall(shopCfg.Offers, rot)
				if okO and type(list) == "table" then
					offers = list
				end
			end
		end
		if #offers == 0 then
			local nowQ = os.clock()
			if not Helpers._lastShopQueryAt or (nowQ - Helpers._lastShopQueryAt >= 15) then
				Helpers._lastShopQueryAt = nowQ
				local qRemote = Net.Remote("ShopQuery")
				if qRemote and qRemote:IsA("RemoteFunction") then
					local okQ, resQ = Net.Invoke(qRemote)
					if okQ and type(resQ) == "table" then
						if type(resQ.offers) == "table" then offers = resQ.offers
						elseif type(resQ.Offers) == "table" then offers = resQ.Offers
						elseif #resQ > 0 then offers = resQ end
						if type(resQ.rotation) == "number" then rot = resQ.rotation
						elseif type(resQ.Rotation) == "number" then rot = resQ.Rotation end
					end
				end
			else
				return false
			end
		end

		local kindLabels = { Unit = "ยูนิต (Unit)", Equip = "อุปกรณ์ (Equip)", Material = "ไอเทม (Material)" }
		local kinds, seenK = { { id = "All", name = "ทุกหมวด (All)" } }, { All = true }
		for _, baseK in ipairs({ "Unit", "Equip", "Material" }) do
			seenK[baseK] = true
			table.insert(kinds, { id = baseK, name = kindLabels[baseK] or baseK })
		end

		local opts, sigParts = {}, { tostring(rot) }
		for _, offer in ipairs(offers) do
			if type(offer) == "table" and offer.id then
				local kind = tostring(offer.kind or "Item")
				if not seenK[kind] then
					seenK[kind] = true
					table.insert(kinds, { id = kind, name = kindLabels[kind] or kind })
				end
				local ref = tostring(offer.ref or offer.id)
				local name = Helpers.GetShopOfferName(offer)
				local rem = Helpers.GetShopRemaining(offer, rot)
				local stock = tonumber(offer.stock) or 0
				local price = tonumber(offer.price) or 0
				local rarity = tostring(offer.rarity or "Common")
				table.insert(opts, {
					id = tostring(offer.id),
					ref = ref,
					name = name,
					kind = kind,
					rarity = rarity,
					price = price,
					stock = stock,
					remaining = rem,
					amount = tonumber(offer.amount) or 1,
					inRotation = true,
				})
				table.insert(sigParts, string.format("%s:%s:%s:%d:%d", tostring(offer.id), ref, rarity, price, rem))
			end
		end

		local sig = table.concat(sigParts, "|")
		local kindsChanged = (#kinds ~= #Helpers.ShopKinds)
		if not kindsChanged then
			for i, v in ipairs(kinds) do
				local cur = Helpers.ShopKinds[i]
				if not cur or cur.id ~= v.id or cur.name ~= v.name then
					kindsChanged = true
					break
				end
			end
		end
		local changed = (sig ~= Helpers._shopSig) or (rot ~= Helpers.ShopRotation) or kindsChanged
		Helpers.ShopOffers = offers
		Helpers.ShopRotation = rot
		Helpers.ShopOptions = opts
		Helpers.ShopKinds = kinds
		Helpers._shopSig = sig
		return changed
	end

	function Helpers.GetShopKindOptions()
		if #Helpers.ShopKinds <= 1 then Helpers.RefreshShop() end
		return Helpers.ShopKinds
	end

	function Helpers.GetShopRarityOptions()
		if #Helpers.RarityOrder == 0 then Helpers.RefreshRaritiesAndAscension() end
		local list, seen = { { id = "All", name = "ทุกระดับ (All)" } }, { All = true }
		for _, r in ipairs(Helpers.RarityOrder) do
			if not seen[r] then
				seen[r] = true
				table.insert(list, { id = r, name = r .. "+" })
			end
		end
		for _, offer in ipairs(Helpers.ShopOffers) do
			local r = type(offer) == "table" and offer.rarity
			if type(r) == "string" and r ~= "" and not seen[r] then
				seen[r] = true
				table.insert(list, { id = r, name = r .. "+" })
			end
		end
		return list
	end

	function Helpers.GetUnitSellRarityOptions()
		if #Helpers.RarityOrder == 0 then Helpers.RefreshRaritiesAndAscension() end
		local list, seen = {}, {}
		for _, r in ipairs(Helpers.RarityOrder) do
			if type(r) == "string" and r ~= "" and not seen[r] then
				seen[r] = true
				table.insert(list, { id = r, name = r .. " ลงมา" })
			end
		end
		if #list == 0 then
			for _, r in ipairs({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }) do
				table.insert(list, { id = r, name = r .. " ลงมา" })
			end
		end
		return list
	end

	function Helpers.GetUnitRarity(unit): string
		if type(unit) ~= "table" then return "Common" end
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local unitsFolder = assets and assets:FindFirstChild("Units")
		local unitModel = unitsFolder and unit.name and unitsFolder:FindFirstChild(tostring(unit.name))
		local attrRarity = unitModel and unitModel:GetAttribute("Rarity")
		if type(attrRarity) == "string" and attrRarity ~= "" then
			return attrRarity
		end
		if type(unit.rarity) == "string" and unit.rarity ~= "" then
			return unit.rarity
		end
		return "Common"
	end

	function Helpers.GetPvpConfig()
		local mods = ReplicatedStorage:FindFirstChild("Modules")
		local gp = mods and mods:FindFirstChild("Gameplay")
		if gp then
			for _, m in ipairs(gp:GetChildren()) do
				if m:IsA("ModuleScript") then
					local lower = m.Name:lower()
					if lower:find("pvp", 1, true) then
						return Helpers.RequireModule(m.Name, "Modules", "Gameplay", m.Name)
					end
				end
			end
		end
		return nil
	end

	local function listEqual(a, b)
		if #a ~= #b then return false end
		for i, v in ipairs(a) do
			if not b[i] or b[i].id ~= v.id or b[i].name ~= v.name then return false end
		end
		return true
	end

	function Helpers.RefreshRaids(): boolean
		local cfg = Helpers.GetRaidConfig()
		local diffs, seenD = {}, {}
		if cfg and type(cfg.Difficulties) == "table" then
			for _, d in ipairs(cfg.Difficulties) do
				if type(d) == "table" and d.Id and not seenD[d.Id] then
					seenD[d.Id] = true
					table.insert(diffs, { id = tostring(d.Id), name = tostring(d.Name or d.Id), minWorld = tonumber(d.MinWorld) or 1 })
				end
			end
		end
		if #diffs == 0 then
			diffs = {
				{ id = "Easy", name = "EASY", minWorld = 2 },
				{ id = "Hard", name = "HARD", minWorld = 4 },
				{ id = "Impossible", name = "IMPOSSIBLE", minWorld = 6 },
			}
		end

		local shopOpts, seenS = { { id = "All", name = "ทั้งหมด (All)" } }, { All = true }
		if cfg and type(cfg.Merchant) == "table" then
			for _, item in ipairs(cfg.Merchant) do
				if type(item) == "table" and item.id and not seenS[item.id] then
					seenS[item.id] = true
					table.insert(shopOpts, {
						id = tostring(item.id),
						name = string.format("%s (%s)", tostring(item.ref or item.id), Helpers.Format(tonumber(item.price) or 0)),
						price = tonumber(item.price) or 0,
					})
				end
			end
		end

		local changed = not listEqual(diffs, Helpers.RaidDifficulties) or not listEqual(shopOpts, Helpers.RaidShopItems)
		Helpers.RaidDifficulties = diffs
		Helpers.RaidShopItems = shopOpts
		return changed
	end

	function Helpers.GetRaidDifficulties()
		if #Helpers.RaidDifficulties == 0 then Helpers.RefreshRaids() end
		return Helpers.RaidDifficulties
	end

	function Helpers.GetRaidShopOptions()
		if #Helpers.RaidShopItems == 0 then Helpers.RefreshRaids() end
		return Helpers.RaidShopItems
	end

	function Helpers.RefreshBoss(): boolean
		local cfg = Helpers.GetBossConfig()
		local diffs, seenD = {}, {}
		if cfg and type(cfg.Difficulties) == "table" then
			for _, d in ipairs(cfg.Difficulties) do
				if type(d) == "table" and d.Id and not seenD[d.Id] then
					seenD[d.Id] = true
					table.insert(diffs, {
						id = tostring(d.Id),
						name = string.format("%s (%s)", tostring(d.Name or d.Id), tostring(d.Expect or "")),
					})
				end
			end
		end
		if #diffs == 0 then
			diffs = {
				{ id = "Easy", name = "EASY (1M+ Power)" },
				{ id = "Hard", name = "HARD (3M+ Power)" },
				{ id = "Impossible", name = "IMPOSSIBLE (6M+ Power)" },
			}
		end

		local shopOpts, seenS = { { id = "All", name = "ทั้งหมด (All)" } }, { All = true }
		if cfg and type(cfg.Merchant) == "table" then
			for _, item in ipairs(cfg.Merchant) do
				if type(item) == "table" and item.id and not seenS[item.id] then
					seenS[item.id] = true
					table.insert(shopOpts, {
						id = tostring(item.id),
						name = string.format("%s (¥%s)", tostring(item.ref or item.id), Helpers.Format(tonumber(item.price) or 0)),
						price = tonumber(item.price) or 0,
					})
				end
			end
		end

		local todayName = nil
		if cfg and type(cfg.Today) == "function" then
			local okT, today = pcall(cfg.Today)
			if okT and type(today) == "table" then
				todayName = tostring(today.Name or today.Id or "")
			end
		end

		local changed = (Helpers.BossToday ~= todayName) or (not listEqual(diffs, Helpers.BossDifficulties)) or (not listEqual(shopOpts, Helpers.BossShopItems))
		Helpers.BossToday = todayName
		Helpers.BossDifficulties = diffs
		Helpers.BossShopItems = shopOpts
		return changed
	end

	function Helpers.GetBossDifficulties()
		if #Helpers.BossDifficulties == 0 then Helpers.RefreshBoss() end
		return Helpers.BossDifficulties
	end

	function Helpers.GetBossShopOptions()
		if #Helpers.BossShopItems == 0 then Helpers.RefreshBoss() end
		return Helpers.BossShopItems
	end

	function Helpers.RefreshRaritiesAndAscension(): boolean
		local rarities = {}
		local cfg = Helpers.GetConfig()
		if cfg and type(cfg.RarityOrder) == "table" then
			for _, r in ipairs(cfg.RarityOrder) do
				if type(r) == "string" then table.insert(rarities, r) end
			end
		end
		local paths = {}
		local asc = Helpers.GetAscensionConfig()
		if asc and type(asc.Paths) == "table" then
			for _, p in ipairs(asc.Paths) do
				if type(p) == "table" and p.From and p.To then
					table.insert(paths, { id = tostring(p.From), name = tostring(p.To) })
				end
			end
		end
		local changed = (#rarities ~= #Helpers.RarityOrder) or (not listEqual(paths, Helpers.AscensionPaths))
		if not changed then
			for i, v in ipairs(rarities) do
				if Helpers.RarityOrder[i] ~= v then changed = true; break end
			end
		end
		Helpers.RarityOrder = rarities
		Helpers.AscensionPaths = paths
		return changed
	end

	function Helpers.FindItemCount(inv, itemId: string): number
		if type(inv) ~= "table" or type(itemId) ~= "string" then return 0 end
		local total = 0
		for _, bucketName in ipairs({ "materials", "items" }) do
			local bucket = inv[bucketName]
			if type(bucket) == "table" then
				local direct = bucket[itemId]
				if type(direct) == "number" then
					total += direct
				elseif type(direct) == "table" then
					total += tonumber(direct.count or direct.amount or direct.qty) or 1
				end
				for k, entry in pairs(bucket) do
					if k ~= itemId and type(entry) == "table" then
						local eid = entry.id or entry.Id or entry.item or entry.name or entry.Name
						if tostring(eid) == itemId then
							total += tonumber(entry.count or entry.amount or entry.qty) or 1
						end
					end
				end
			end
		end
		return total
	end

	function Helpers.RefreshPvp(): boolean
		local items, seen = {}, {}
		local itemCfg = Helpers.GetItemConfig()
		if itemCfg and type(itemCfg.Items) == "table" then
			for _, it in ipairs(itemCfg.Items) do
				if type(it) == "table" and it.Source == "PvpShop" and it.Id and not seen[it.Id] then
					seen[it.Id] = true
					table.insert(items, { id = tostring(it.Id), name = tostring(it.Name or it.Id) })
				end
			end
		end
		local pvpCfg = Helpers.GetPvpConfig()
		local hasQueue = Net.Remote("PvpQueue") ~= nil or Net.Remote("PvpMatch") ~= nil or Net.Remote("PvpRequest") ~= nil
		local hasShop = Net.Remote("PvpShop") ~= nil or Net.Remote("PvpMerchant") ~= nil
		local hasConfig = pvpCfg ~= nil
		local metaChanged = (Helpers.PvpMeta.hasQueue ~= hasQueue) or (Helpers.PvpMeta.hasShop ~= hasShop) or (Helpers.PvpMeta.hasConfig ~= hasConfig)
		local changed = metaChanged or not listEqual(items, Helpers.PvpShopItems)
		Helpers.PvpShopItems = items
		Helpers.PvpMeta = { hasQueue = hasQueue, hasShop = hasShop, hasConfig = hasConfig }
		return changed
	end

	function Helpers.TriggerAreaPrompt(areaName: string, promptName: string?): boolean
		if not Helpers.IsAlive() then return false end
		local root = Helpers.GetRoot()
		local lobby = Workspace:FindFirstChild("Lobby")
		local areas = lobby and lobby:FindFirstChild("Areas")
		local area = areas and areas:FindFirstChild(areaName)
		if not (root and area) then return false end
		local prompt = promptName and area:FindFirstChild(promptName, true) or area:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not (prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled) then return false end
		local targetPos = (prompt.Parent and prompt.Parent:IsA("BasePart")) and prompt.Parent.Position or area:GetPivot().Position
		if (root.Position - targetPos).Magnitude > (prompt.MaxActivationDistance or 12) - 2 then
			root.CFrame = CFrame.new(targetPos + Vector3.new(0, 3, 0))
			task.wait(0.15)
		end
		if fireproximityprompt then
			local ok = pcall(fireproximityprompt, prompt)
			return ok
		end
		return false
	end

	function Helpers.GetRoot()
		local c = LocalPlayer.Character
		return c and c:FindFirstChild("HumanoidRootPart")
	end

	function Helpers.IsAlive()
		local c = LocalPlayer.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		return h ~= nil and h.Health > 0 and c:FindFirstChild("HumanoidRootPart") ~= nil
	end

	function Helpers.GetCash(): number
		return tonumber(LocalPlayer:GetAttribute("Cash")) or 0
	end

	-- auto find & cache LocalPlayer plot (no hardcode)
	function Helpers.GetPlot()
		local cached = Helpers._plot
		if cached and cached.Parent and cached:GetAttribute("OwnerUserId") == LocalPlayer.UserId then return cached end
		Helpers._plot = nil
		local lobby = Workspace:FindFirstChild("Lobby")
		local plots = lobby and lobby:FindFirstChild("Plots")
		if not plots then return nil end
		local pid = LocalPlayer:GetAttribute("PlotId")
		local byId = pid and plots:FindFirstChild(tostring(pid))
		if byId and byId:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
			Helpers._plot = byId
			return byId
		end
		for _, p in ipairs(plots:GetChildren()) do
			if p:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
				Helpers._plot = p
				return p
			end
		end
		return nil
	end

	-- "1.5M" / "250k" / "1,000" -> number
	function Helpers.ParseAmount(text: string): number?
		if type(text) ~= "string" then return nil end
		local s = text:gsub("[,%s¥]", ""):upper()
		local num, suf = s:match("^([%d%.]+)([KMBTQ]?)$")
		local n = tonumber(num)
		if not n then return nil end
		local mult = ({ K = 1e3, M = 1e6, B = 1e9, T = 1e12, Q = 1e15 })[suf] or 1
		return math.floor(n * mult + 0.5)
	end

	function Helpers.Format(n: number): string
		local cfg = Helpers.GetConfig()
		if cfg and type(cfg.FormatShort) == "function" then
			local ok, s = pcall(cfg.FormatShort, n)
			if ok and s then return tostring(s) end
		end
		return tostring(n)
	end

	-- tier key of a chest: "Normal" or mutation name (Silver/Gold/Diamond/...)
	function Helpers.ChestTier(chest): string
		local m = chest:GetAttribute("Mutation")
		if type(m) == "string" and m ~= "" then return m end
		return "Normal"
	end

	function Helpers.ChestPrice(chest): number
		local attr = tonumber(chest:GetAttribute("Price"))
		if attr ~= nil then return attr end
		local cfg = Helpers.GetConfig()
		local tier = tonumber(chest:GetAttribute("Tier"))
		if cfg and tier and type(cfg.ChestPrice) == "function" then
			local mut = chest:GetAttribute("Mutation")
			local ok, p = pcall(cfg.ChestPrice, tier, (type(mut) == "string" and mut ~= "") and mut or nil)
			if ok and tonumber(p) then return tonumber(p) end
		end
		return 0
	end

	-- BeltAnchor (Part + BUY prompt) pairs with chest model by XZ position
	-- Note: for mutated chests (Silver/Gold/Diamond/...), the game sets prompt's Rarity attribute to the Mutation name
	function Helpers.FindAnchor(folder, chest)
		local pivot = chest:GetPivot().Position
		local rarity = chest:GetAttribute("Rarity")
		local mutation = chest:GetAttribute("Mutation")
		local hasMut = type(mutation) == "string" and mutation ~= ""
		local expectedObj = Helpers.ChestRarity(chest)
		local best, bestD, bestObjMatch = nil, 6, false
		for _, a in ipairs(folder:GetChildren()) do
			if a:IsA("BasePart") then
				local pr = a:FindFirstChildOfClass("ProximityPrompt")
				if pr and pr.Enabled then
					local prTag = pr:GetAttribute("Rarity")
					local tagOk = (prTag == nil)
						or (hasMut and prTag == mutation)
						or (rarity ~= nil and prTag == rarity)
						or (rarity == nil and not hasMut)
					if tagOk then
						local objText = pr.ObjectText
						local objMatch = expectedObj ~= nil and type(objText) == "string" and objText ~= "" and objText == expectedObj
						local objConflict = expectedObj ~= nil and type(objText) == "string" and objText ~= "" and objText ~= expectedObj
						if not objConflict then
							local d = Vector3.new(a.Position.X - pivot.X, 0, a.Position.Z - pivot.Z).Magnitude
							if d < 6 and ((objMatch and not bestObjMatch) or (objMatch == bestObjMatch and d < bestD)) then
								best, bestD, bestObjMatch = pr, d, objMatch
							end
						end
					end
				end
			end
		end
		return best
	end

	-- dynamic tier list (Normal + AnimeIdleConfig.MutationOrder + any Mutation seen on map/assets)
	function Helpers.RefreshTiers(): boolean
		local list, seen = { "Normal" }, { Normal = true }
		local cfg = Helpers.GetConfig()
		if cfg and type(cfg.MutationOrder) == "table" then
			for _, m in ipairs(cfg.MutationOrder) do
				if type(m) == "string" and not seen[m] then seen[m] = true; table.insert(list, m) end
			end
		end
		if cfg and type(cfg.Mutations) == "table" then
			for m in pairs(cfg.Mutations) do
				if type(m) == "string" and not seen[m] then seen[m] = true; table.insert(list, m) end
			end
		end
		local lobby = Workspace:FindFirstChild("Lobby")
		local plots = lobby and lobby:FindFirstChild("Plots")
		if plots then
			for _, p in ipairs(plots:GetChildren()) do
				for _, folderName in ipairs({ "ActiveChests", "PlacedChests" }) do
					local ac = p:FindFirstChild(folderName)
					if ac then
						for _, c in ipairs(ac:GetChildren()) do
							if c:IsA("Model") then
								local t = Helpers.ChestTier(c)
								if not seen[t] then seen[t] = true; table.insert(list, t) end
							end
						end
					end
				end
			end
		elseif #Helpers.TierList > 1 then
			for _, prev in ipairs(Helpers.TierList) do
				if type(prev) == "string" and not seen[prev] then
					seen[prev] = true
					table.insert(list, prev)
				end
			end
		end
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local chests = assets and assets:FindFirstChild("Chests")
		if chests then
			for _, c in ipairs(chests:GetChildren()) do
				local t = Helpers.ChestTier(c)
				if not seen[t] then seen[t] = true; table.insert(list, t) end
			end
		end
		local changed = #list ~= #Helpers.TierList
		if not changed then
			for i, v in ipairs(list) do if Helpers.TierList[i] ~= v then changed = true break end end
		end
		Helpers.TierList = list
		return changed
	end

	-- chest label/key (Common..Bloodmoon, Astral, Solar, and future tiers via AnimeIdleConfig.ChestLabel)
	function Helpers.ChestRarity(chest): string?
		if not chest then return nil end
		local cfg = Helpers.GetConfig()
		if cfg and type(cfg.ChestLabel) == "function" then
			local ok, lbl = pcall(cfg.ChestLabel, chest)
			if ok and type(lbl) == "string" and lbl ~= "" then
				return lbl
			end
		end
		local cname = chest:GetAttribute("ChestName")
		if type(cname) == "string" and cname ~= "" then
			local stripped = cname:gsub("%s*[Cc]hest$", "")
			if stripped ~= "" then return stripped end
		end
		local r = chest:GetAttribute("Rarity") or chest:GetAttribute("ChestRarity")
		if type(r) == "string" and r ~= "" then return r end
		return nil
	end

	-- dynamic chest list (Assets.Chests sorted by Tier + live map ActiveChests/PlacedChests Models)
	function Helpers.RefreshChestRarities(): boolean
		local list, seen = {}, {}
		local mutationSet = {}
		local cfg = Helpers.GetConfig()
		if cfg then
			if type(cfg.MutationOrder) == "table" then
				for _, m in ipairs(cfg.MutationOrder) do
					if type(m) == "string" and m ~= "" then mutationSet[m] = true end
				end
			end
			if type(cfg.Mutations) == "table" then
				for m in pairs(cfg.Mutations) do
					if type(m) == "string" and m ~= "" then mutationSet[m] = true end
				end
			end
		end
		for _, t in ipairs(Helpers.TierList) do
			if type(t) == "string" and t ~= "" and t ~= "Normal" then
				mutationSet[t] = true
			end
		end
		if type(Core.Flags.ChestRarities) == "table" then
			for m in pairs(mutationSet) do
				if Core.Flags.ChestRarities[m] ~= nil then
					Core.Flags.ChestRarities[m] = nil
				end
			end
		end

		local function addRarity(val)
			if type(val) ~= "string" then return end
			local clean = val:match("^%s*(.-)%s*$")
			if clean == "" then return end
			clean = clean:gsub("%s*[Cc]hest$", "")
			if clean ~= "" and not mutationSet[clean] and not seen[clean] then
				seen[clean] = true
				table.insert(list, clean)
			end
		end

		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local chests = assets and assets:FindFirstChild("Chests")
		if chests then
			local templates = {}
			for _, c in ipairs(chests:GetChildren()) do
				table.insert(templates, { inst = c, tier = tonumber(c:GetAttribute("Tier")) or math.huge })
			end
			table.sort(templates, function(a, b) return a.tier < b.tier end)
			for _, item in ipairs(templates) do
				addRarity(Helpers.ChestRarity(item.inst))
			end
		end

		local lobby = Workspace:FindFirstChild("Lobby")
		local plots = lobby and lobby:FindFirstChild("Plots")
		if plots then
			for _, p in ipairs(plots:GetChildren()) do
				for _, folderName in ipairs({ "ActiveChests", "PlacedChests" }) do
					local ac = p:FindFirstChild(folderName)
					if ac then
						for _, c in ipairs(ac:GetChildren()) do
							if c:IsA("Model") then
								addRarity(Helpers.ChestRarity(c))
							end
						end
					end
				end
			end
		end

		if #list == 0 and cfg and type(cfg.RarityOrder) == "table" then
			for _, r in ipairs(cfg.RarityOrder) do addRarity(r) end
		end

		local changed = #list ~= #Helpers.ChestRarityList
		if not changed then
			for i, v in ipairs(list) do
				if Helpers.ChestRarityList[i] ~= v then changed = true; break end
			end
		end
		Helpers.ChestRarityList = list
		return changed
	end

	function Helpers.TriggerPrompt(prompt): boolean
		if fireproximityprompt then
			local ok = pcall(fireproximityprompt, prompt)
			if ok then return true end
		end
		local ok = pcall(function()
			prompt:InputHoldBegin()
			task.wait((prompt.HoldDuration or 0) + 0.05)
			prompt:InputHoldEnd()
		end)
		return ok
	end

	function Helpers.GetChestTemplate(tier: number)
		local cached = Helpers._chestTemplates[tier]
		if cached and cached.Parent then return cached end
		table.clear(Helpers._chestTemplates)
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local chests = assets and assets:FindFirstChild("Chests")
		if chests then
			for _, c in ipairs(chests:GetChildren()) do
				local t = c:GetAttribute("Tier")
				if type(t) == "number" then Helpers._chestTemplates[t] = c end
			end
		end
		return Helpers._chestTemplates[tier]
	end

	function Helpers.FindFreeSpot(plot, tier: number, skipCount: number?)
		local build = plot and plot:FindFirstChild("Build")
		local cfg = Helpers.GetConfig()
		local tmpl = Helpers.GetChestTemplate(tier)
		if not (build and cfg and tmpl) then return nil, nil end

		local hx, hz = cfg.Footprint(tmpl, 0)
		local maxX, maxZLim = cfg.BuildLimits(build, hx, hz)
		local maxZ = cfg.BuildMaxZ(hz, maxZLim)

		local placed = {}
		local folder = plot:FindFirstChild("PlacedChests")
		if folder then
			for _, child in ipairs(folder:GetChildren()) do
				local lx, lz, ptier = child:GetAttribute("LX"), child:GetAttribute("LZ"), child:GetAttribute("Tier")
				if lx and lz and ptier and not child:GetAttribute("Opening") then
					local pt = Helpers.GetChestTemplate(ptier)
					if pt then
						local phx, phz = cfg.Footprint(pt, child:GetAttribute("Rot"))
						table.insert(placed, { x = lx, z = lz, hx = phx, hz = phz })
					end
				end
			end
		end

		local skip = math.max(0, math.floor(tonumber(skipCount) or 0))
		local firstX, firstZ = nil, nil
		local stepX = math.max(1.5, hx * 2 + 0.4)
		local stepZ = math.max(1.5, hz * 2 + 0.4)
		local x = -maxX
		while x <= maxX + 0.001 do
			local z = -maxZLim
			while z <= maxZ + 0.001 do
				if cfg.FitsBuild(build, x, z, hx, hz) then
					local overlap = false
					for _, v in ipairs(placed) do
						if cfg.Overlaps(x, z, hx, hz, v.x, v.z, v.hx, v.hz) then
							overlap = true
							break
						end
					end
					if not overlap then
						if not firstX then firstX, firstZ = x, z end
						if skip == 0 then return x, z end
						skip -= 1
					end
				end
				z += stepZ
			end
			x += stepX
		end
		return firstX, firstZ
	end

	-- =================================================================
	-- 6. LOOPS
	-- =================================================================
	local Loops = { attempts = setmetatable({}, { __mode = "k" }), backoffUntil = 0, lastBuyAt = 0, lastReplayAt = 0, lastNextAt = 0, lastStoryAt = 0, lastStoryWarnAt = 0, lastSwapAt = 0, lastSwapWarnAt = 0, _lastStory = nil, _storyQueueIdx = 1, lastDungeonAt = 0, lastRaidAt = 0, lastRaidQuitAt = 0, raidBattleStartedAt = 0, raidTargetWaveAt = 0, raidWaveArmed = false, raidQuitTriggered = false, lastRaidShopAt = 0, raidSetupBusy = false, raidQueueState = nil, raidQueueStateAt = 0, raidStartSentAt = 0, raidEndScreenAt = 0, raidRevealAt = 0, raidReplayMine = false, raidReplayState = nil, raidReplaySentAt = 0, raidReplayTries = 0, lastBossAt = 0, lastBossShopAt = 0, bossSetupBusy = false, bossQueueState = nil, bossQueueStateAt = 0, bossStartSentAt = 0, bossEndScreenAt = 0, bossRevealAt = 0, bossReplayMine = false, bossReplayState = nil, bossReplaySentAt = 0, bossReplayTries = 0, lastAscendAt = 0, lastSellAt = 0, lastBpAt = 0, lastBpResetAt = 0, bpBusy = false, lastWeeklyAt = 0, lastPvpAt = 0, lastPvpShopAt = 0, lastShopAt = 0, lastTravelAt = 0 }

	function Loops.SelectTargets()
		local plot = Helpers.GetPlot()
		local folder = plot and plot:FindFirstChild("ActiveChests")
		if not folder then return nil, nil end
		local minPrice = tonumber(Core.Flags.MinPrice) or 0
		local tiers = Core.Flags.Tiers or {}
		local rarities = type(Core.Flags.ChestRarities) == "table" and Core.Flags.ChestRarities or {}
		local hasRarityFilter = false
		for _, v in pairs(rarities) do
			if v == true then hasRarityFilter = true; break end
		end
		local cash = Helpers.GetCash()
		local buyFree = Core.Flags.AutoBuyFreeChest == true
		local list = {}
		for _, chest in ipairs(folder:GetChildren()) do
			if chest:IsA("Model") and (Loops.attempts[chest] or 0) < 3 then
				local price = Helpers.ChestPrice(chest)
				local tier = Helpers.ChestTier(chest)
				local rarity = Helpers.ChestRarity(chest)
				local rawRarity = chest:GetAttribute("Rarity")
				local isFree = price == 0 and buyFree
				local rarityOk = (not hasRarityFilter)
					or (rarity ~= nil and rarities[rarity] == true)
					or (type(rawRarity) == "string" and rarities[rawRarity] == true)
				if isFree or (tiers[tier] == true and rarityOk and price >= minPrice and price <= cash) then
					table.insert(list, { chest = chest, price = price, tier = tier, rarity = rarity })
				end
			end
		end
		table.sort(list, function(a, b)
			if (a.price == 0) ~= (b.price == 0) then return a.price == 0 end
			return a.price > b.price
		end)
		return list, folder
	end

	function Loops.BuyChest(entry, folder): boolean
		local chest = entry.chest
		local price = tonumber(entry.price) or 0
		if price > 0 and Helpers.GetCash() < price then return false end

		local inv = Helpers.Inventory
		if type(inv) ~= "table" then
			local now = os.clock()
			if now - (Loops._lastInvReq or 0) >= 2 then
				Loops._lastInvReq = now
				local req = Net.Remote("RequestInventory")
				if req and req:IsA("RemoteEvent") then pcall(function() req:FireServer() end) end
			end
			return false
		end

		local chestLimit = tonumber(inv.chestLimit)
		local chestCount = tonumber(inv.chestCount)
		if chestLimit and chestCount and chestCount >= chestLimit then
			Loops._buyFullUntil = os.clock() + 1.2
			return false
		end

		local tierNum = tonumber(chest:GetAttribute("Tier"))
		if Core.Flags.AutoPlaceChest then
			local plot = Helpers.GetPlot()
			if plot then
				if chestLimit then
					local placedFolder = plot:FindFirstChild("PlacedChests")
					if placedFolder then
						local placedCount = 0
						for _, ch in ipairs(placedFolder:GetChildren()) do
							if ch:IsA("Model") and not ch:GetAttribute("Opening") then
								placedCount += 1
							end
						end
						if placedCount >= chestLimit then
							Loops._buyFullUntil = os.clock() + 1.2
							return false
						end
					end
				end
				if tierNum then
					local lx, lz = Helpers.FindFreeSpot(plot, tierNum)
					if not (lx and lz) then
						Loops._buyFullUntil = os.clock() + 1.2
						return false
					end
				end
			end
		end

		local prompt = Helpers.FindAnchor(folder, chest)
		if not prompt then return false end
		local anchor = prompt.Parent
		local hrp = Helpers.GetRoot()
		if not (hrp and Helpers.IsAlive() and anchor and anchor:IsA("BasePart")) then return false end

		Loops.attempts[chest] = (Loops.attempts[chest] or 0) + 1
		local origin = hrp.CFrame
		local moved = false
		local reach = math.max(4, (prompt.MaxActivationDistance or 12) - 2)
		local function snapToAnchor()
			if not (hrp and hrp.Parent and anchor and anchor:IsA("BasePart")) then return false end
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			hrp.CFrame = CFrame.new(anchor.Position + Vector3.new(0, 2, 0))
			moved = true
			return true
		end

		if (hrp.Position - anchor.Position).Magnitude > reach then
			if not Core.Flags.TeleportToBelt then return false end
			snapToAnchor()
			task.wait(0.22)
		end

		local cashBefore = Helpers.GetCash()
		local invSeqBefore = Helpers._invSeq or 0
		local mutAttr = chest:GetAttribute("Mutation")
		local mutArg = (type(mutAttr) == "string" and mutAttr ~= "") and mutAttr or nil
		local priceLabel = entry.price == 0 and "FREE" or ("¥" .. Helpers.Format(entry.price))
		local label = string.format("%s %s (%s)", entry.tier ~= "Normal" and entry.tier or "", tostring(chest:GetAttribute("ChestName") or chest.Name), priceLabel)

		local t0, ok, fired = os.clock(), false, false
		local lastFire = 0
		while os.clock() - t0 < 1.8 and Core._alive and Helpers.IsAlive() do
			local invUpdated = (Helpers._invSeq or 0) > invSeqBefore
			if invUpdated or (price > 0 and (not chest.Parent or Helpers.GetCash() < cashBefore)) or (price == 0 and fired and not chest.Parent) then
				ok = true
				break
			end
			if os.clock() < Loops.backoffUntil or Core:InTransition() or Loops.battleBusy then break end

			if not (anchor and anchor.Parent and prompt and prompt.Parent and prompt.Enabled) then
				prompt = Helpers.FindAnchor(folder, chest)
				anchor = prompt and prompt.Parent or nil
			end
			if prompt and anchor and anchor:IsA("BasePart") then
				hrp = Helpers.GetRoot()
				if not hrp then break end
				if (hrp.Position - anchor.Position).Magnitude > math.max(3, reach * 0.65) then
					if not Core.Flags.TeleportToBelt then break end
					snapToAnchor()
					task.wait(0.15)
					local invUpdatedAfter = (Helpers._invSeq or 0) > invSeqBefore
					if invUpdatedAfter or (price > 0 and (not chest.Parent or Helpers.GetCash() < cashBefore)) or (price == 0 and fired and not chest.Parent) then
						ok = true
						break
					end
				end
				if os.clock() - lastFire >= 0.28 then
					if Helpers.TriggerPrompt(prompt) then fired = true end
					lastFire = os.clock()
					Loops.lastBuyAt = lastFire
				end
			end
			task.wait(0.05)
		end

		if moved and Core.Flags.ReturnAfterBuy and not Core:InTransition() then
			local r = Helpers.GetRoot()
			if r then
				r.AssemblyLinearVelocity = Vector3.zero
				r.AssemblyAngularVelocity = Vector3.zero
				r.CFrame = origin
			end
		end

		if ok then
			Stats.bought += 1
			Stats.spent += math.max(0, cashBefore - Helpers.GetCash())
			if type(Helpers.Inventory) == "table" and tonumber(Helpers.Inventory.chestCount) then
				Helpers.Inventory.chestCount = tonumber(Helpers.Inventory.chestCount) + 1
			end
			logAction("BUY", "ซื้อสำเร็จ: " .. label, true)
			if Core.Flags.AutoPlaceChest and tierNum then
				-- wait briefly for server InventoryChanged sync (important on high-latency devices like UGPhone)
				local syncStart = os.clock()
				while (Helpers._invSeq or 0) <= invSeqBefore and os.clock() - syncStart < 0.65 and Core._alive do
					task.wait(0.05)
				end
				task.wait(0.1)
				Loops.PlaceChest(tierNum, mutArg)
			end
		else
			logAction("BUY", (fired and "ไม่สำเร็จ: " or "Trigger ล้มเหลว: ") .. label, false)
		end
		return ok
	end

	function Loops.PlaceChest(tier: number, mutation: string?, silent: boolean?): (boolean, string?)
		if Helpers.IsRaidPlace() or Helpers.IsBossPlace() then return false, "WRONG_PLACE" end
		local plot = Helpers.GetPlot()
		local remote = Net.Remote("PlaceChest")
		if not (plot and remote) then return false, "NO_REMOTE" end
		local lastErr = nil
		for attempt = 1, 3 do
			local lx, lz = Helpers.FindFreeSpot(plot, tier, attempt - 1)
			if not (lx and lz) then
				if not silent then
					logAction("PLACE", "พื้นที่ฐานเต็ม ไม่สามารถวางกล่องได้", false)
				end
				return false, "NO_SPOT"
			end
			local ok, res, err = Net.Invoke(remote, tier, lx, lz, mutation, 0)
			if ok and res then
				logAction("PLACE", string.format("วางกล่องที่ฐานสำเร็จ (Tier %d)", tier), true)
				local now = os.clock()
				if now - (Loops._lastInvReq or 0) >= 1.5 then
					Loops._lastInvReq = now
					local req = Net.Remote("RequestInventory")
					if req and req:IsA("RemoteEvent") then pcall(function() req:FireServer() end) end
				end
				return true, nil
			end
			lastErr = tostring(err or res)
			if attempt < 3 then
				task.wait(0.35 * attempt)
			elseif not silent then
				logAction("PLACE", "วางกล่องไม่สำเร็จ: " .. lastErr, false)
			end
		end
		return false, lastErr
	end

	function Loops.AutoPlaceTick()
		local now = os.clock()
		if Core.Busy or Loops.battleBusy or Core:InTransition() or now < (Loops._placeCooldownUntil or 0) or Helpers.IsRaidPlace() or Helpers.IsBossPlace() then return end
		if not Helpers.IsAlive() then return end
		local inv = Helpers.Inventory
		if type(inv) ~= "table" or type(inv.chests) ~= "table" then return end
		local plot = Helpers.GetPlot()
		if not plot then return end

		local chestLimit = tonumber(inv.chestLimit)
		if chestLimit then
			local placedFolder = plot:FindFirstChild("PlacedChests")
			if placedFolder then
				local placedCount = 0
				for _, ch in ipairs(placedFolder:GetChildren()) do
					if ch:IsA("Model") and not ch:GetAttribute("Opening") then
						placedCount += 1
					end
				end
				if placedCount >= chestLimit then
					Loops._placeCooldownUntil = now + 1.5
					return
				end
			end
		end

		local targetKey, targetTier, targetMut = nil, nil, nil
		for k, item in pairs(inv.chests) do
			if type(item) == "table" then
				local t = tonumber(item.tier or item.Tier)
				if t then
					local m = item.mutation or item.Mutation or item.mut
					targetKey = k
					targetTier = t
					targetMut = (type(m) == "string" and m ~= "") and m or nil
					break
				end
			end
		end
		if not targetTier then return end

		Core.Busy = true
		local okCall, placed, reason = pcall(Loops.PlaceChest, targetTier, targetMut, true)
		Core.Busy = false
		if not okCall then
			Loops._placeCooldownUntil = os.clock() + 1.5
			logAction("ERR", placed, false)
		elseif placed then
			if type(Helpers.Inventory) == "table" and type(Helpers.Inventory.chests) == "table" then
				Helpers.Inventory.chests[targetKey] = nil
			end
			Loops._placeCooldownUntil = os.clock() + 0.3
		else
			Loops._placeCooldownUntil = os.clock() + (reason == "NO_SPOT" and 2.0 or 1.5)
		end
	end

	function Loops.StartAutoPlace()
		if Core.Flags.AutoPlaceChest then
			Core:Loop("AutoPlaceChest", "AutoPlaceChest", 0.8, Loops.AutoPlaceTick)
		end
	end

	function Loops.AutoOpenTick()
		if Core.Busy or Loops.battleBusy or Core:InTransition() or Helpers.IsRaidPlace() or Helpers.IsBossPlace() then return end
		if not Helpers.IsAlive() then return end
		local plot = Helpers.GetPlot()
		local placed = plot and plot:FindFirstChild("PlacedChests")
		if not placed then return end
		local now = Workspace:GetServerTimeNow()
		local target, prompt
		for _, chest in ipairs(placed:GetChildren()) do
			if chest:IsA("Model") and not chest:GetAttribute("Opening") then
				local readyAt = tonumber(chest:GetAttribute("ReadyAt"))
				if readyAt and readyAt <= now then
					local p = chest:FindFirstChild("OpenPrompt", true)
					if p and p:IsA("ProximityPrompt") and p.Enabled then
						target, prompt = chest, p
						break
					end
				end
			end
		end
		if not (target and prompt) then return end

		local hrp = Helpers.GetRoot()
		local part = prompt.Parent
		local pos = (part and part:IsA("BasePart")) and part.Position or target:GetPivot().Position
		if not hrp then return end

		Core.Busy = true
		local fired, opened = false, false
		local okOpen, errOpen = pcall(function()
			local origin = hrp.CFrame
			local moved = false
			local reach = (prompt.MaxActivationDistance or 12) - 2
			if (hrp.Position - pos).Magnitude > reach then
				hrp.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
				moved = true
				task.wait(0.12)
			end

			fired = Helpers.TriggerPrompt(prompt)
			local t0 = os.clock()
			while os.clock() - t0 < 1.5 and Core._alive do
				if not target.Parent or target:GetAttribute("Opening") or not prompt.Enabled then
					opened = true
					break
				end
				if Core:InTransition() or Loops.battleBusy then break end
				task.wait(0.05)
			end

			if moved and Core.Flags.ReturnAfterBuy and not Core:InTransition() then
				local r = Helpers.GetRoot()
				if r then r.CFrame = origin end
			end
		end)
		Core.Busy = false

		if not okOpen then
			logAction("ERR", "AutoOpen: " .. tostring(errOpen), false)
		elseif opened then
			logAction("OPEN", "เปิดกล่องสำเร็จ: " .. target.Name, true)
		elseif fired then
			logAction("OPEN", "รอเปิดกล่อง: " .. target.Name, false)
		end
	end

	function Loops.StartAutoOpen()
		if Core.Flags.AutoOpenChest then
			Core:Loop("AutoOpenChest", "AutoOpenChest", 0.5, Loops.AutoOpenTick)
		end
	end

	function Loops.GoHome(tag: string)
		if Core.Flags.AutoGoHome == false then return end
		local goHome = Net.Remote("GoHome")
		if not (goHome and goHome:IsA("RemoteEvent")) then return end
		Loops._goHomeGen = (Loops._goHomeGen or 0) + 1
		local myGen = Loops._goHomeGen
		task.delay(1, function()
			if not Core._alive or Core.Flags.AutoGoHome == false or myGen ~= Loops._goHomeGen then return end
			local waitStart = os.clock()
			while (Core.Busy or Loops.battleBusy) and os.clock() - waitStart < 2.5 and Core._alive do
				if myGen ~= Loops._goHomeGen or Core.Flags.AutoGoHome == false then return end
				task.wait(0.1)
			end
			if not Core._alive or Core.Flags.AutoGoHome == false or myGen ~= Loops._goHomeGen or Core.Busy or Loops.battleBusy then return end
			local ok = pcall(function()
				goHome:FireServer()
			end)
			if ok then
				Core:MarkTransition(1.5)
				logAction(tag, "กลับมายืนที่บ้าน (GoHome) สำเร็จ", true)
			end
		end)
	end

	function Loops.AutoReplayTick()
		local now = os.clock()
		if Core.Busy or Loops.battleBusy or Core:InTransition() or now < (Loops.battleCooldownUntil or 0) then return end
		local bk = LocalPlayer:GetAttribute("BattleKind")
		local isStoryMode = not Helpers.IsRaidPlace() and not Helpers.IsBossPlace() and bk ~= "Dungeon" and bk ~= "Pvp"
		if Core.Flags.AutoDungeon or (Core.Flags.AutoStory and isStoryMode) or ((Core.Flags.AutoRaid or Core.Flags.AutoRaidReplay or Core.Flags.AutoRaidReturn) and (bk == "Raid" or Helpers.IsRaidPlace())) or ((Core.Flags.AutoBoss or Core.Flags.AutoBossReplay or Core.Flags.AutoBossReturn) and (bk == "Boss" or Helpers.IsBossPlace())) or ((Core.Flags.AutoPvp or Core.Flags.AutoPvpReplay) and (bk == "Pvp" or LocalPlayer:GetAttribute("PvpSide") ~= nil)) then return end
		if Core.Flags.AutoSwapMaxUnits and isStoryMode and type(Helpers.Inventory) == "table" then
			local hasMax, _, canReplace = Helpers.HasMaxLevelTeamUnit(Helpers.Inventory)
			if hasMax and canReplace then return end
		end
		if os.clock() - Loops.lastReplayAt < 3 then return end
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		local endScreen = results and results:FindFirstChild("EndScreen")
		if not (endScreen and endScreen:IsA("GuiObject") and endScreen.Visible) then return end

		if Core.Flags.AutoNextStage then
			local left = endScreen:FindFirstChild("Left")
			local buttons = left and left:FindFirstChild("Buttons")
			local nextBtn = buttons and buttons:FindFirstChild("Next")
			if nextBtn and nextBtn:IsA("GuiObject") and nextBtn.Visible then return end
			if Helpers.IsStoryVictory(endScreen) and Helpers.FindNextStoryWorld(endScreen) ~= nil then return end
		end

		local remote = Net.Remote("BattleRequest")
		if not remote then return end
		Loops.lastReplayAt = os.clock()
		local ok, res, err = Net.Invoke(remote, "Replay")
		if ok and res ~= false then
			Helpers.CloseResultsUI()
			logAction("REPLAY", "ส่งคำสั่งเล่นซ้ำ (Replay) สำเร็จ", true)
			Loops.GoHome("REPLAY")
		else
			logAction("REPLAY", "เล่นซ้ำไม่สำเร็จ: " .. tostring(err or res), false)
		end
	end

	function Loops.StartAutoReplay()
		if Core.Flags.AutoReplay then
			Core:Loop("AutoReplay", "AutoReplay", 0.8, Loops.AutoReplayTick)
		end
	end

	function Loops.AutoNextStageTick()
		local now = os.clock()
		if Core.Busy or Loops.battleBusy or Core:InTransition() or now < (Loops.battleCooldownUntil or 0) then return end
		local bk = LocalPlayer:GetAttribute("BattleKind")
		if Core.Flags.AutoStory or Core.Flags.AutoDungeon or ((Core.Flags.AutoRaid or Core.Flags.AutoRaidReplay or Core.Flags.AutoRaidReturn) and (bk == "Raid" or Helpers.IsRaidPlace())) or ((Core.Flags.AutoBoss or Core.Flags.AutoBossReplay or Core.Flags.AutoBossReturn) and (bk == "Boss" or Helpers.IsBossPlace())) or ((Core.Flags.AutoPvp or Core.Flags.AutoPvpReplay) and (bk == "Pvp" or LocalPlayer:GetAttribute("PvpSide") ~= nil)) then return end
		if Core.Flags.AutoSwapMaxUnits and bk == "Story" and type(Helpers.Inventory) == "table" then
			local hasMax, _, canReplace = Helpers.HasMaxLevelTeamUnit(Helpers.Inventory)
			if hasMax and canReplace then return end
		end
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		local endScreen = results and results:FindFirstChild("EndScreen")
		if not (endScreen and endScreen:IsA("GuiObject") and endScreen.Visible) then
			Loops._nextEndHandled = false
			return
		end
		if Loops._nextEndHandled then return end
		if os.clock() - Loops.lastNextAt < 1.5 then return end

		local remote = Net.Remote("BattleRequest")
		if not remote then return end

		local isVictory = Helpers.IsStoryVictory(endScreen)
		local left = endScreen:FindFirstChild("Left")
		local buttons = left and left:FindFirstChild("Buttons")
		local nextBtn = buttons and buttons:FindFirstChild("Next")
		local mapFrame = left and left:FindFirstChild("Map")
		local actLbl = mapFrame and mapFrame:FindFirstChild("Act")
		local actText = (actLbl and actLbl:IsA("TextLabel")) and tostring(actLbl.Text or "") or ""
		local worldLbl = mapFrame and mapFrame:FindFirstChild("WorldName")
		local worldText = (worldLbl and worldLbl:IsA("TextLabel")) and tostring(worldLbl.Text or "") or ""
		local isClanWar = worldText == "Clan War" or actText:sub(1, 3) == "vs "
		local isEndless = actText:find("Endless", 1, true) ~= nil
		local isStoryScreen = (bk == "Story") or (not isClanWar and not isEndless and not Helpers.IsRaidPlace() and not Helpers.IsBossPlace() and bk ~= "Dungeon" and bk ~= "Pvp" and actText:match("^Act%s+%d+") ~= nil)

		-- Defeat -> replay stage immediately
		if not isVictory and not isClanWar then
			Loops.lastNextAt = os.clock()
			local okR, resR, errR = Net.Invoke(remote, "Replay")
			if okR and resR ~= false then
				Loops._nextEndHandled = true
				Helpers.CloseResultsUI()
				logAction("NEXT", "แพ้ -> เล่นด่านซ้ำ (Replay) ทันที", true)
				Loops.GoHome("NEXT")
			else
				logAction("NEXT", "เล่นซ้ำไม่สำเร็จ: " .. tostring(errR or resR), false)
			end
			return
		end

		if isVictory and nextBtn and nextBtn:IsA("GuiObject") and nextBtn.Visible then
			Loops.lastNextAt = os.clock()
			local ok, res, err = Net.Invoke(remote, "NextAct")
			if ok and res ~= false then
				Loops._nextEndHandled = true
				Helpers.CloseResultsUI()
				logAction("NEXT", "ส่งคำสั่งเล่นด่านถัดไป (NextAct) สำเร็จ", true)
				Loops.GoHome("NEXT")
			else
				logAction("NEXT", "ไปด่านถัดไปไม่สำเร็จ: " .. tostring(err or res), false)
			end
			return
		end

		-- End of world (Act 8 Victory): advance to next World Act 1
		if isStoryScreen and isVictory then
			local nextWorldTarget = Helpers.FindNextStoryWorld(endScreen)
			if nextWorldTarget then
				Loops.lastNextAt = os.clock()
				local okQ, resQ, errQ = Net.Invoke(remote, "Quit")
				if okQ and resQ ~= false then
					Loops._nextEndHandled = true
					Helpers.CloseResultsUI()
					task.wait(0.25)
					local waitUntil = os.clock() + 2.5
					while LocalPlayer:GetAttribute("InBattle") == true and os.clock() < waitUntil do
						task.wait(0.15)
					end
					local okS, resS, errS = Net.Invoke(remote, "StartStory", nextWorldTarget)
					if not okS or resS == false then
						task.wait(0.5)
						okS, resS, errS = Net.Invoke(remote, "StartStory", nextWorldTarget)
					end
					if okS and resS ~= false then
						logAction("NEXT", string.format("จบ Act 8 แล้ว -> ข้ามไป %s Act %d (%s)", nextWorldTarget.world, nextWorldTarget.level, nextWorldTarget.difficulty), true)
						Loops.GoHome("NEXT")
					else
						logAction("NEXT", "ข้ามโลกถัดไปไม่สำเร็จ: " .. tostring(errS or resS), false)
					end
				else
					logAction("NEXT", "ออกจากด่านเพื่อข้ามโลกไม่สำเร็จ: " .. tostring(errQ or resQ), false)
				end
			end
		end
	end

	function Loops.StartAutoNextStage()
		if Core.Flags.AutoNextStage then
			Core:Loop("AutoNextStage", "AutoNextStage", 0.5, Loops.AutoNextStageTick)
		end
	end

	function Loops.AutoStoryTick()
		local now = os.clock()
		if Core.Flags.AutoDungeon or Core.Busy or Loops.battleBusy or Core:InTransition() or now < (Loops.battleCooldownUntil or 0) then return end
		if Helpers.IsRaidPlace() or Helpers.IsBossPlace() then return end
		local battleReq = Net.Remote("BattleRequest")
		if not battleReq then return end

		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		local endScreen = results and results:FindFirstChild("EndScreen")
		local endVisible = endScreen and endScreen:IsA("GuiObject") and endScreen.Visible
		if not endVisible then
			Loops._storyEndHandled = false
			Loops._storyInvRequested = false
		end

		if now - Loops.lastStoryAt < 2 then return end

		if Helpers.Inventory == nil or (endVisible and not Loops._storyInvRequested) then
			if endVisible then Loops._storyInvRequested = true end
			local reqInv = Net.Remote("RequestInventory")
			if reqInv and reqInv:IsA("RemoteEvent") then
				pcall(function() reqInv:FireServer() end)
			end
		end

		local queue = Helpers.BuildStoryQueue()
		local qIdx = math.clamp(math.floor(tonumber(Loops._storyQueueIdx) or 1), 1, #queue)
		Loops._storyQueueIdx = qIdx
		local curStage = queue[qIdx]
		local worldId = curStage.world
		local actNum = curStage.level
		local diffId = curStage.difficulty

		local target = Helpers.ResolveStoryTarget(worldId, actNum, diffId)

		if Core.Flags.AutoSwapMaxUnits and type(Helpers.Inventory) == "table" then
			local hasMax, maxName, canReplace = Helpers.HasMaxLevelTeamUnit(Helpers.Inventory)
			if hasMax then
				if not canReplace then
					if os.clock() - Loops.lastSwapWarnAt >= 30 then
						Loops.lastSwapWarnAt = os.clock()
						logAction("STORY", string.format("ตัวละครเวลตัน (%s) แต่ไม่มีตัวที่ยังไม่ตันเหลือในคลัง (คงทีมเดิม)", tostring(maxName)), false)
					end
				elseif endVisible then
					Loops.lastStoryAt = os.clock()
					local okQ, resQ = Net.Invoke(battleReq, "Quit")
					if okQ and resQ ~= false then
						Loops._storyEndHandled = true
						Helpers.CloseResultsUI()
						logAction("STORY", string.format("พบตัวละครเวลตัน (%s) -> ออกจากด่านเพื่อเปลี่ยนตัว", tostring(maxName)), true)
					end
					return
				elseif LocalPlayer:GetAttribute("InBattle") == true and LocalPlayer:GetAttribute("BattleKind") == "Story" then
					Loops.lastStoryAt = os.clock()
					local okQ, resQ = Net.Invoke(battleReq, "Quit")
					if okQ and resQ ~= false then
						logAction("STORY", string.format("พบตัวละครเวลตัน (%s) -> หยุดลงด่านเพื่อออกมาเปลี่ยนตัว", tostring(maxName)), true)
					end
					return
				elseif LocalPlayer:GetAttribute("InBattle") ~= true and os.clock() - Loops.lastSwapAt >= 2 then
					Loops.lastSwapAt = os.clock()
					Loops.lastStoryAt = os.clock()
					Helpers.SwapMaxLevelTeamUnits()
					return
				end
			end
		end

		if endVisible then
			if Loops._storyEndHandled then return end
			Loops.lastStoryAt = os.clock()
			local isVictory = Helpers.IsStoryVictory(endScreen)
			local lastWasUnlock = type(Loops._lastStory) == "table" and Loops._lastStory.autoUnlock == true

			if Core.Flags.AutoNextStage and isVictory and not lastWasUnlock and not target.autoUnlock then
				local nextIdx = qIdx + 1
				if nextIdx <= #queue then
					local nextStage = queue[nextIdx]
					local left = endScreen:FindFirstChild("Left")
					local buttons = left and left:FindFirstChild("Buttons")
					local nextBtn = buttons and buttons:FindFirstChild("Next")
					local curMatches = type(Loops._lastStory) ~= "table"
						or (Loops._lastStory.world == curStage.world
							and Loops._lastStory.level == curStage.level
							and Loops._lastStory.difficulty == curStage.difficulty)
					local canFastNext = curMatches
						and nextBtn and nextBtn:IsA("GuiObject") and nextBtn.Visible
						and nextStage.world == curStage.world
						and nextStage.level == (curStage.level + 1)
						and nextStage.difficulty == curStage.difficulty
					if canFastNext then
						local ok, res, err = Net.Invoke(battleReq, "NextAct")
						if ok and res ~= false then
							Loops._storyQueueIdx = nextIdx
							Loops._storyEndHandled = true
							Helpers.CloseResultsUI()
							Loops._lastStory = { world = nextStage.world, level = nextStage.level, difficulty = nextStage.difficulty, autoUnlock = false }
							logAction("STORY", string.format("ด่านถัดไป (%d/%d): %s Act %d (%s)", nextIdx, #queue, nextStage.world, nextStage.level, nextStage.difficulty), true)
							Loops.GoHome("STORY")
						else
							logAction("STORY", "ไปด่านถัดไปไม่สำเร็จ: " .. tostring(err or res), false)
						end
					else
						local ok, res, err = Net.Invoke(battleReq, "Quit")
						if ok and res ~= false then
							Loops._storyQueueIdx = nextIdx
							Loops._storyEndHandled = true
							Helpers.CloseResultsUI()
							logAction("STORY", string.format("เปลี่ยนไปด่านถัดไป (%d/%d): %s Act %d (%s)", nextIdx, #queue, nextStage.world, nextStage.level, nextStage.difficulty), true)
						else
							logAction("STORY", "ออกจากหน้าสรุปผลไม่สำเร็จ: " .. tostring(err or res), false)
						end
					end
				else
					local ok, res, err = Net.Invoke(battleReq, "Quit")
					if ok and res ~= false then
						Loops._storyEndHandled = true
						Helpers.CloseResultsUI()
						if Core.Flags.AutoReplay then
							Loops._storyQueueIdx = 1
							logAction("STORY", string.format("ลงครบ %d ด่านแล้ว -> วนกลับด่านแรกใหม่", #queue), true)
						else
							Loops._storyQueueIdx = 1
							Config.Set("AutoStory", false)
							if Core._syncToggle then pcall(Core._syncToggle, "AutoStory") end
							logAction("STORY", string.format("ลงครบทุกด่านในคิวแล้ว (%d ด่าน) -> หยุด Auto Story", #queue), true)
						end
					else
						logAction("STORY", "ออกจากหน้าสรุปผลไม่สำเร็จ: " .. tostring(err or res), false)
					end
				end
				return
			end

			local isStoryKind = LocalPlayer:GetAttribute("BattleKind") == "Story"
			local lastMatchesTarget = type(Loops._lastStory) == "table"
				and Loops._lastStory.world == target.world
				and Loops._lastStory.level == target.level
				and Loops._lastStory.difficulty == target.difficulty
			local canReplayDefeat = (not isVictory) and isStoryKind and (Loops._lastStory == nil or lastMatchesTarget)
			local sameStage = isStoryKind
				and lastMatchesTarget
				and not lastWasUnlock
				and not target.autoUnlock

			if canReplayDefeat or sameStage then
				local ok, res, err = Net.Invoke(battleReq, "Replay")
				if ok and res ~= false then
					Loops._storyEndHandled = true
					Helpers.CloseResultsUI()
					if not isVictory then
						logAction("STORY", string.format("เล่นไม่ผ่าน -> เล่นซ้ำ (%d/%d) %s Act %d (%s)", qIdx, #queue, target.world, target.level, target.difficulty), true)
					else
						logAction("STORY", string.format("เล่นซ้ำ (%d/%d) %s Act %d (%s)", qIdx, #queue, target.world, target.level, target.difficulty), true)
					end
					Loops.GoHome("STORY")
				else
					logAction("STORY", "เล่นซ้ำด่านเนื้อเรื่องไม่สำเร็จ: " .. tostring(err or res), false)
				end
			else
				local ok, res, err = Net.Invoke(battleReq, "Quit")
				if ok and res ~= false then
					Loops._storyEndHandled = true
					Helpers.CloseResultsUI()
					logAction("STORY", "ออกจากหน้าสรุปผลเพื่อเข้าด่านเป้าหมายถัดไป", true)
				else
					logAction("STORY", "ออกจากหน้าสรุปผลไม่สำเร็จ: " .. tostring(err or res), false)
				end
			end
			return
		end

		if LocalPlayer:GetAttribute("InBattle") == true then return end

		if target.lockedReason then
			if os.clock() - Loops.lastStoryWarnAt >= 10 then
				Loops.lastStoryWarnAt = os.clock()
				logAction("STORY", string.format("ยังไม่ปลดล็อก %s Act %d (%s): %s", worldId, actNum, diffId, target.lockedReason), false)
			end
			return
		end

		Loops.lastStoryAt = os.clock()
		local payload = { world = target.world, level = target.level, difficulty = target.difficulty }
		local ok, res, err = Net.Invoke(battleReq, "StartStory", payload)
		if (not ok or res == false) and target.difficulty == "Impossible" and tostring(err or res):lower():find("hard", 1, true) then
			payload.difficulty = "Hard"
			target.autoUnlock = true
			target.reason = string.format("ลง %s Act %d (Hard) เพื่อปลดล็อก Impossible", target.world, target.level)
			ok, res, err = Net.Invoke(battleReq, "StartStory", payload)
		end

		if ok and res ~= false then
			Loops._lastStory = { world = payload.world, level = payload.level, difficulty = payload.difficulty, autoUnlock = target.autoUnlock }
			if target.autoUnlock and target.reason then
				logAction("STORY", target.reason, true)
			else
				logAction("STORY", string.format("เริ่มด่าน (%d/%d) %s Act %d (%s)", qIdx, #queue, payload.world, payload.level, payload.difficulty), true)
			end
			Loops.GoHome("STORY")
		else
			logAction("STORY", string.format("เข้าด่าน %s Act %d (%s) ไม่สำเร็จ: %s", payload.world, payload.level, payload.difficulty, tostring(err or res)), false)
		end
	end

	function Loops.StartAutoStory()
		if Core.Flags.AutoStory then
			Loops._storyQueueIdx = 1
			Core:Loop("AutoStory", "AutoStory", 0.8, Loops.AutoStoryTick)
		end
	end

	function Loops.AutoSwapMaxUnitsTick()
		if Core.Flags.AutoStory then return end
		if Helpers.IsRaidPlace() or Helpers.IsBossPlace() then return end
		if os.clock() - Loops.lastSwapAt < 2 then return end
		if type(Helpers.Inventory) ~= "table" then
			local reqInv = Net.Remote("RequestInventory")
			if reqInv and reqInv:IsA("RemoteEvent") then
				pcall(function() reqInv:FireServer() end)
			end
			return
		end
		local hasMax, maxName, canReplace = Helpers.HasMaxLevelTeamUnit(Helpers.Inventory)
		if not hasMax then return end
		if not canReplace then
			if os.clock() - Loops.lastSwapWarnAt >= 30 then
				Loops.lastSwapWarnAt = os.clock()
				logAction("STORY", string.format("ตัวละครเวลตัน (%s) แต่ไม่มีตัวที่ยังไม่ตันเหลือในคลัง (คงทีมเดิม)", tostring(maxName)), false)
			end
			return
		end
		local battleReq = Net.Remote("BattleRequest")
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		local endScreen = results and results:FindFirstChild("EndScreen")
		local endVisible = endScreen and endScreen:IsA("GuiObject") and endScreen.Visible
		if endVisible or (LocalPlayer:GetAttribute("InBattle") == true and LocalPlayer:GetAttribute("BattleKind") == "Story") then
			if battleReq then
				Loops.lastSwapAt = os.clock()
				local okQ, resQ = Net.Invoke(battleReq, "Quit")
				if okQ and resQ ~= false then
					Helpers.CloseResultsUI()
					logAction("STORY", string.format("พบตัวละครเวลตัน (%s) -> ออกจากด่านเพื่อเปลี่ยนตัว", tostring(maxName)), true)
				end
			end
			return
		end
		if LocalPlayer:GetAttribute("InBattle") ~= true then
			Loops.lastSwapAt = os.clock()
			Helpers.SwapMaxLevelTeamUnits()
		end
	end

	function Loops.StartAutoSwapMaxUnits()
		if Core.Flags.AutoSwapMaxUnits then
			Core:Loop("AutoSwapMaxUnits", "AutoSwapMaxUnits", 1.2, Loops.AutoSwapMaxUnitsTick)
		end
	end

	function Loops.AutoDungeonTick()
		local now = os.clock()
		if Core.Busy or Loops.battleBusy or Core:InTransition() or now < (Loops.battleCooldownUntil or 0) then return end
		if now - Loops.lastDungeonAt < 2 then return end
		if Helpers.IsRaidPlace() or Helpers.IsBossPlace() then return end
		local battleReq = Net.Remote("BattleRequest")
		if not battleReq then return end

		local dungeonId = tostring(Core.Flags.DungeonId or "ShrineGrounds")
		local startFloor = math.max(1, math.floor(tonumber(Core.Flags.DungeonStartFloor) or 1))
		local endFloor = math.max(startFloor, math.floor(tonumber(Core.Flags.DungeonEndFloor) or 10))

		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		local endScreen = results and results:FindFirstChild("EndScreen")
		if endScreen and endScreen:IsA("GuiObject") and endScreen.Visible then
			Loops.battleBusy = true
			Loops._goHomeGen = (Loops._goHomeGen or 0) + 1
			Loops.lastDungeonAt = os.clock() + 1.5
			local ok, res, err = Net.Invoke(battleReq, "Quit")
			Loops.battleBusy = false
			if ok and res ~= false then
				Helpers.CloseResultsUI()
				Core:MarkTransition(2.5)
				Loops.battleCooldownUntil = os.clock() + 1.5
				logAction("DUNGEON", "จบการต่อสู้ -> ออกจากหน้าสรุปผลเพื่อเริ่มใหม่", true)
			else
				Loops.battleCooldownUntil = os.clock() + 1.5
				logAction("DUNGEON", "ออกจากหน้าสรุปผลไม่สำเร็จ: " .. tostring(err or res), false)
			end
			return
		end

		if LocalPlayer:GetAttribute("InBattle") == true then
			if LocalPlayer:GetAttribute("BattleKind") == "Dungeon" then
				local floor = tonumber(LocalPlayer:GetAttribute("BattleFloor")) or 0
				if floor > endFloor then
					Loops.battleBusy = true
					Loops._goHomeGen = (Loops._goHomeGen or 0) + 1
					Loops.lastDungeonAt = os.clock() + 1.5
					local ok, res, err = Net.Invoke(battleReq, "Quit")
					Loops.battleBusy = false
					if ok and res ~= false then
						Helpers.CloseResultsUI()
						Core:MarkTransition(2.5)
						Loops.battleCooldownUntil = os.clock() + 1.5
						logAction("DUNGEON", string.format("จบชั้น %d แล้ว -> ออกจากดันเจียน (%s)", endFloor, dungeonId), true)
					else
						Loops.battleCooldownUntil = os.clock() + 1.5
						logAction("DUNGEON", "ออกจากดันเจียนไม่สำเร็จ: " .. tostring(err or res), false)
					end
				end
			end
			return
		end

		Loops.battleBusy = true
		Loops.lastDungeonAt = os.clock() + 1.5
		local ok, res, err = Net.Invoke(battleReq, "Start", dungeonId, startFloor)
		Loops.battleBusy = false
		if ok and res ~= false then
			Core:MarkTransition(2.5)
			Loops.battleCooldownUntil = os.clock() + 1.5
			logAction("DUNGEON", string.format("เริ่มลงดันเจียน %s (ชั้น %d -> %d)", dungeonId, startFloor, endFloor), true)
			Loops.GoHome("DUNGEON")
		else
			Loops.battleCooldownUntil = os.clock() + 1.5
			logAction("DUNGEON", "เข้าดันเจียนไม่สำเร็จ: " .. tostring(err or res), false)
		end
	end

	function Loops.StartAutoDungeon()
		if Core.Flags.AutoDungeon then
			Core:Loop("AutoDungeon", "AutoDungeon", 0.8, Loops.AutoDungeonTick)
		end
	end

	function Loops.AutoTravelRaidTick()
		if os.clock() - Loops.lastTravelAt < 5 then return end
		local cfg = Helpers.GetRaidConfig()
		local raidPlaceId = (cfg and tonumber(cfg.RaidPlaceId)) or 72834116419513
		if PlaceId == raidPlaceId then return end
		if LocalPlayer:GetAttribute("RaidLocked") == true or LocalPlayer:GetAttribute("InBattle") == true then return end
		Loops.lastTravelAt = os.clock()
		if Helpers.TriggerAreaPrompt("Raids", "RaidTravelPrompt") then
			logAction("RAID", "วาร์ปเข้าโซน Raid อัตโนมัติ", true)
		end
	end

	function Loops.StartAutoTravelRaid()
		if Core.Flags.AutoTravelRaid then
			Core:Loop("AutoTravelRaid", "AutoTravelRaid", 1.5, Loops.AutoTravelRaidTick)
		end
	end

	function Loops.ApplyRaidSetup(state)
		if Loops.raidSetupBusy then return end
		local raidQueue = Net.Remote("RaidQueue")
		if not (raidQueue and raidQueue:IsA("RemoteEvent") and type(state) == "table" and state.leader) then return end
		if LocalPlayer:GetAttribute("InRaid") == true or LocalPlayer:GetAttribute("InBattle") == true then return end
		Loops.raidSetupBusy = true
		local function stillBuilding()
			if not (Core._alive and Core.Flags.AutoRaid and Helpers.IsRaidPlace()) then return false end
			if LocalPlayer:GetAttribute("InRaid") == true or LocalPlayer:GetAttribute("InBattle") == true then return false end
			local cur = Helpers.RaidQueueState
			return type(cur) == "table" and cur.leader and cur.state == "building"
		end
		pcall(function()
			local diff = tostring(Core.Flags.RaidDifficulty or "Easy")
			local size = math.clamp(math.floor(tonumber(Core.Flags.RaidPartySize) or 4), 1, 4)
			local friends = Core.Flags.RaidFriendsOnly == true
			task.wait(0.1)
			if not stillBuilding() then return end
			local cur = Helpers.RaidQueueState or state
			if cur.difficulty ~= diff then
				pcall(function() raidQueue:FireServer("Difficulty", diff) end)
				task.wait(0.1)
				if not stillBuilding() then return end
			end
			cur = Helpers.RaidQueueState or cur
			if tonumber(cur.size) ~= size then
				pcall(function() raidQueue:FireServer("Size", size) end)
				task.wait(0.1)
				if not stillBuilding() then return end
			end
			cur = Helpers.RaidQueueState or cur
			if (cur.friendsOnly == true) ~= friends then
				pcall(function() raidQueue:FireServer("Friends") end)
				task.wait(0.1)
				if not stillBuilding() then return end
			end
			task.wait(0.1)
			if not stillBuilding() then return end
			Loops.lastRaidAt = os.clock()
			pcall(function() raidQueue:FireServer("Play") end)
			logAction("RAID", string.format("ตั้งค่าคิว Raid (%s | %d คน) และกด Play", diff, size), true)
		end)
		Loops.raidSetupBusy = false
	end

	function Loops.ResetRaidReplayState()
		Loops.raidEndScreenAt = 0
		Loops.raidRevealAt = 0
		Loops.raidReplayMine = false
		Loops.raidReplayState = nil
		Loops.raidReplaySentAt = 0
		Loops.raidReplayTries = 0
	end

	function Loops.FindEmptyRaidPad(queues: Instance, myPos: Vector3?)
		local bestFree, bestFreeScore = nil, -math.huge
		local bestFallback, bestFallbackDist = nil, -1
		local otherPositions = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer then
				local ch = plr.Character
				local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					table.insert(otherPositions, hrp.Position)
				end
			end
		end
		for _, pad in ipairs(queues:GetChildren()) do
			local blocked = pad:GetAttribute("Blocked") == true
			local leaderId = tonumber(pad:GetAttribute("LeaderId")) or 0
			local isOtherLeader = leaderId ~= 0 and leaderId ~= LocalPlayer.UserId
			local count = tonumber(pad:GetAttribute("Count") or pad:GetAttribute("Players") or pad:GetAttribute("Members")) or 0
			local stateAttr = tostring(pad:GetAttribute("State") or ""):lower()
			local busyState = stateAttr ~= "" and stateAttr ~= "idle" and stateAttr ~= "open" and stateAttr ~= "empty"
			if not blocked and not isOtherLeader and (count == 0 or leaderId == LocalPlayer.UserId) and (not busyState or leaderId == LocalPlayer.UserId) then
				local hitbox = pad:FindFirstChild("Hitbox") or pad:FindFirstChildWhichIsA("BasePart")
				if hitbox and hitbox:IsA("BasePart") then
					local uiOccupied = false
					if leaderId ~= LocalPlayer.UserId then
						for _, d in ipairs(pad:GetDescendants()) do
							if d:IsA("TextLabel") then
								local n = tonumber(tostring(d.Text or ""):match("^(%d+)%s*/%s*%d+"))
								if n and n > 0 then
									uiOccupied = true
									break
								end
							end
						end
					end
					if not uiOccupied then
						local pos = hitbox.Position
						local minOtherDist = math.huge
						for _, opos in ipairs(otherPositions) do
							local d = (opos - pos).Magnitude
							if d < minOtherDist then minOtherDist = d end
						end
						local radius = math.max(hitbox.Size.X, hitbox.Size.Z) * 0.65 + 10
						if minOtherDist > radius then
							local myDist = myPos and (myPos - pos).Magnitude or 0
							local score = -myDist
							if score > bestFreeScore then
								bestFreeScore = score
								bestFree = { pad = pad, hitbox = hitbox }
							end
						elseif minOtherDist > bestFallbackDist then
							bestFallbackDist = minOtherDist
							bestFallback = { pad = pad, hitbox = hitbox }
						end
					end
				end
			end
		end
		return bestFree or bestFallback
	end

	function Loops.TryRaidEndWave(): boolean
		if not (Core.Flags.AutoRaid and Helpers.IsRaidPlace()) then return false end
		local endWave = math.floor(tonumber(Core.Flags.RaidEndWave) or 0)
		if endWave <= 0 then return false end
		if LocalPlayer:GetAttribute("InBattle") ~= true then
			Loops.raidBattleStartedAt = 0
			Loops.raidTargetWaveAt = 0
			Loops.raidWaveArmed = false
			Loops.raidQuitTriggered = false
			return false
		end
		if LocalPlayer:GetAttribute("BattleKind") ~= "Raid" and LocalPlayer:GetAttribute("InRaid") ~= true then return false end
		local now = os.clock()
		if Loops.raidBattleStartedAt == 0 then
			Loops.raidBattleStartedAt = now
			Loops.raidTargetWaveAt = 0
			Loops.raidWaveArmed = false
			Loops.raidQuitTriggered = false
		end
		local floor = tonumber(LocalPlayer:GetAttribute("BattleFloor")) or 0
		-- กัน BattleFloor ค้างจากรอบก่อน: ต้องเห็นเวฟรีเซ็ตต่ำกว่า endWave ก่อนจึงจะอนุญาตให้ออก
		if endWave > 1 then
			if floor > 0 and floor < endWave then
				Loops.raidWaveArmed = true
			end
			if not Loops.raidWaveArmed then return false end
		else
			if floor == 1 and (now - Loops.raidBattleStartedAt >= 2.0) then
				Loops.raidWaveArmed = true
			end
			if not Loops.raidWaveArmed then return false end
		end
		if floor < endWave then
			Loops.raidTargetWaveAt = 0
			return false
		end
		if now - Loops.raidBattleStartedAt < 1.2 then return false end
		-- รอ 0.45s ให้ packet เริ่มเวฟมาถึง client เสร็จก่อนกด Quit ป้องกัน UI WAVE/QUIT เด้งค้างทับ Lobby
		if Loops.raidTargetWaveAt == 0 then
			Loops.raidTargetWaveAt = now
			return true
		end
		if now - Loops.raidTargetWaveAt < 0.45 then return true end
		if Loops.raidQuitTriggered and (now - (Loops.lastRaidQuitAt or 0) < 2.5) then return true end
		if now - (Loops.lastRaidQuitAt or 0) < 1.5 then return true end

		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local battleGui = pg and pg:FindFirstChild("Battle")
		local playFrame = battleGui and battleGui:FindFirstChild("Play")
		if playFrame and playFrame:IsA("GuiObject") and not playFrame.Visible then return false end

		Loops.lastRaidQuitAt = now
		Loops.raidQuitTriggered = true
		local buttons = playFrame and playFrame:FindFirstChild("Buttons")
		local quitBtn = buttons and buttons:FindFirstChild("Quit")
		local usedUi = false
		if quitBtn and quitBtn:IsA("GuiButton") and firesignal then
			usedUi = pcall(firesignal, quitBtn.Activated)
			logAction("RAID", string.format("ถึงเวฟ %d -> ออกเข้าใหม่ (Quit UI)", floor), true)
		end
		if not usedUi then
			local battleReq = Net.Remote("BattleRequest")
			if battleReq then
				local ok, res = Net.Invoke(battleReq, "Quit")
				if ok and res ~= false then
					logAction("RAID", string.format("ถึงเวฟ %d -> ออกเข้าใหม่ (Quit)", floor), true)
				end
			end
		end
		task.delay(0.5, function()
			if not Core._alive then return end
			if LocalPlayer:GetAttribute("InBattle") ~= true and LocalPlayer:GetAttribute("InRaid") ~= true then
				local pgi = LocalPlayer:FindFirstChild("PlayerGui")
				local bg = pgi and pgi:FindFirstChild("Battle")
				local pf = bg and bg:FindFirstChild("Play")
				if pf and pf:IsA("GuiObject") and pf.Visible then
					pcall(function() pf.Visible = false end)
				end
			end
		end)
		return true
	end

	function Loops.TryRaidReplay(fromEvent: boolean?): boolean
		if not (Core.Flags.AutoRaidReplay and Helpers.IsRaidPlace()) then return false end
		local now = os.clock()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		local reveal = results and results:FindFirstChild("Reveal")
		local endScreen = results and results:FindFirstChild("EndScreen")
		local endVisible = endScreen and endScreen:IsA("GuiObject") and endScreen.Visible

		if reveal and reveal:IsA("GuiObject") and reveal.Visible and not endVisible then
			if Loops.raidRevealAt == 0 then
				Loops.raidRevealAt = now
			end
			if now - Loops.raidRevealAt >= 0.15 then
				if firesignal and reveal:IsA("GuiButton") then
					pcall(firesignal, reveal.Activated)
				end
				if now - Loops.raidRevealAt >= 0.3 and reveal.Visible then
					pcall(function() reveal.Visible = false end)
				end
			end
			return true
		else
			Loops.raidRevealAt = 0
		end

		if not endVisible then
			Loops.ResetRaidReplayState()
			return false
		end

		-- กด READY แล้ว (เซิร์ฟยืนยัน mine) -> ห้ามกดซ้ำ (กดซ้ำ = ยกเลิก Ready)
		if Loops.raidReplayMine then return true end

		local replayBtn = nil
		local left = endScreen:FindFirstChild("Left")
		local buttons = left and left:FindFirstChild("Buttons")
		local btn = buttons and buttons:FindFirstChild("Replay")
		if btn and btn:IsA("GuiButton") and btn.Visible then
			replayBtn = btn
			local title = btn:FindFirstChild("Title")
			if title and title:IsA("TextLabel") then
				-- ยืนยัน READY จากข้อความปุ่มเฉพาะหลังส่งคำสั่งในรอบนี้แล้ว ป้องกันข้อความค้างจากรอบก่อน
				local txt = tostring(title.Text or ""):upper()
				if Loops.raidReplaySentAt > 0 and txt:sub(1, 5) == "READY" then
					Loops.raidReplayMine = true
					return true
				end
			end
		end

		if Loops.raidEndScreenAt == 0 then
			Loops.raidEndScreenAt = now
		end
		-- ส่งไปแล้ว รอยืนยัน 0.7s ก่อนลองใหม่ (เฉพาะกรณีเซิร์ฟยังไม่ตอบ mine=true)
		if Loops.raidReplaySentAt > 0 and (now - Loops.raidReplaySentAt < 0.7) then return true end
		local tries = tonumber(Loops.raidReplayTries) or 0
		if tries >= 12 then return true end

		local raidQueue = Net.Remote("RaidQueue")
		if raidQueue and raidQueue:IsA("RemoteEvent") then
			Loops.raidReplayTries = tries + 1
			Loops.raidReplaySentAt = now
			Loops.lastRaidAt = now
			if Loops.raidReplayState == nil then
				pcall(function() raidQueue:FireServer("ResultsOpen") end)
			end
			pcall(function() raidQueue:FireServer("Again") end)
			logAction("RAID", string.format("กด READY เล่น Raid ซ้ำทันที (Again) #%d", tries + 1), true)
			return true
		elseif replayBtn and firesignal then
			Loops.raidReplayTries = tries + 1
			Loops.raidReplaySentAt = now
			Loops.lastRaidAt = now
			pcall(firesignal, replayBtn.Activated)
			logAction("RAID", string.format("กดปุ่ม READY เล่น Raid ซ้ำทันที (UI) #%d", tries + 1), true)
			return true
		end
		return false
	end

	function Loops.TryRaidReturn(): boolean
		if not (Core.Flags.AutoRaidReturn and Helpers.IsRaidPlace()) then return false end
		if Core.Flags.AutoRaidReplay then return false end
		local now = os.clock()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		local reveal = results and results:FindFirstChild("Reveal")
		local endScreen = results and results:FindFirstChild("EndScreen")
		local endVisible = endScreen and endScreen:IsA("GuiObject") and endScreen.Visible
		if reveal and reveal:IsA("GuiObject") and reveal.Visible and not endVisible then
			if Loops.raidRevealAt == 0 then
				Loops.raidRevealAt = now
				return true
			end
			if now - Loops.raidRevealAt >= 0.4 then
				if firesignal and reveal:IsA("GuiButton") then
					pcall(firesignal, reveal.Activated)
				end
				if now - Loops.raidRevealAt >= 0.8 and reveal.Visible then
					pcall(function() reveal.Visible = false end)
				end
			end
			return true
		else
			Loops.raidRevealAt = 0
		end
		if not endVisible then
			Loops.raidEndScreenAt = 0
			return false
		end
		if Loops.raidEndScreenAt == 0 then
			Loops.raidEndScreenAt = now
			return true
		end
		if now - Loops.raidEndScreenAt < 0.35 or now - Loops.lastRaidAt < 1.5 then return true end
		local raidQueue = Net.Remote("RaidQueue")
		if raidQueue and raidQueue:IsA("RemoteEvent") then
			Loops.lastRaidAt = now
			pcall(function() raidQueue:FireServer("Return") end)
			logAction("RAID", "ออกจาก Raid กลับล็อบบี้ (Return)", true)
			return true
		end
		return false
	end

	function Loops.TryRaidStartNow(): boolean
		if not (Core.Flags.RaidStartNow and Helpers.IsRaidPlace()) then return false end
		if LocalPlayer:GetAttribute("InRaid") == true or LocalPlayer:GetAttribute("InBattle") == true then return false end
		local qState = Helpers.RaidQueueState
		if not (type(qState) == "table" and qState.leader and qState.state == "queued") then return false end
		local now = os.clock()
		if now - Loops.raidQueueStateAt < 0.2 then return true end
		-- ยิง StartNow แค่ 1 ครั้งต่อ 1 รอบคิว เพื่อไม่ให้ยิงซ้ำจนขึ้นแจ้งเตือน
		if Loops.raidStartSentAt >= Loops.raidQueueStateAt then return true end
		local raidQueue = Net.Remote("RaidQueue")
		if raidQueue and raidQueue:IsA("RemoteEvent") then
			Loops.lastRaidAt = now
			Loops.raidStartSentAt = now
			pcall(function() raidQueue:FireServer("StartNow") end)
			logAction("RAID", "กดเริ่ม Raid ทันที (StartNow)", true)
			return true
		end
		return false
	end

	function Loops.AutoRaidTick()
		if not Helpers.IsRaidPlace() then return end
		if Loops.raidSetupBusy then return end
		local now = os.clock()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		local reveal = results and results:FindFirstChild("Reveal")
		local endScreen = results and results:FindFirstChild("EndScreen")
		local endVisible = endScreen and endScreen:IsA("GuiObject") and endScreen.Visible
		local revealVisible = reveal and reveal:IsA("GuiObject") and reveal.Visible
		if endVisible or revealVisible then
			Loops.raidBattleStartedAt = 0
			Loops.raidWaveArmed = false
			Loops.raidQuitTriggered = false
			if Core.Flags.AutoRaidReplay then
				Loops.TryRaidReplay(false)
				return
			end
			if Core.Flags.AutoRaidReturn then
				Loops.TryRaidReturn()
			end
			return
		else
			Loops.ResetRaidReplayState()
		end

		local battleGui = pg and pg:FindFirstChild("Battle")
		local playFrame = battleGui and battleGui:FindFirstChild("Play")
		if LocalPlayer:GetAttribute("InRaid") == true or LocalPlayer:GetAttribute("InBattle") == true then
			Helpers.RaidQueueState = nil
			Loops.raidQueueState = nil
			Loops.raidStartSentAt = 0
			Loops.ResetRaidReplayState()
			Loops.TryRaidEndWave()
			return
		end

		if playFrame and playFrame:IsA("GuiObject") and playFrame.Visible then
			pcall(function() playFrame.Visible = false end)
		end

		Loops.raidBattleStartedAt = 0
		Loops.raidTargetWaveAt = 0
		Loops.raidWaveArmed = false
		Loops.raidQuitTriggered = false

		local qState = Helpers.RaidQueueState
		if type(qState) == "table" then
			if qState.leader then
				if qState.state == "building" then
					if now - Loops.raidQueueStateAt < 0.1 then return end
					Loops.ApplyRaidSetup(qState)
					return
				elseif qState.state == "queued" then
					Loops.TryRaidStartNow()
					return
				end
			end
			return
		end

		if now - (Loops.lastRaidQuitAt or 0) < 1.2 then return end
		if now - Loops.lastRaidAt < 1.2 then return end

		local lobby = Workspace:FindFirstChild("Lobby")
		local queues = lobby and lobby:FindFirstChild("Queues")
		if not (queues and Helpers.IsAlive()) then return end
		local root = Helpers.GetRoot()
		if not root then return end
		local picked = Loops.FindEmptyRaidPad(queues, root.Position)
		if picked and picked.hitbox then
			-- ถ้ายืนอยู่ในแท่นคิวแล้ว รอเซิร์ฟตอบ building ก่อน ไม่วาร์ปซ้ำ
			if (root.Position - picked.hitbox.Position).Magnitude <= 8 and (now - Loops.lastRaidAt < 2.5) then
				return
			end
			Loops.lastRaidAt = now
			root.CFrame = picked.hitbox.CFrame + Vector3.new(0, 3, 0)
			logAction("RAID", "เข้าประตู Raid ว่าง: " .. picked.pad.Name, true)
			return
		end
	end

	function Loops.StartAutoRaid()
		if Core.Flags.AutoRaid then
			Core:Loop("AutoRaid", "AutoRaid", 0.35, Loops.AutoRaidTick)
		end
	end

	function Loops.AutoRaidReplayTick()
		Loops.TryRaidReplay(false)
	end

	function Loops.StartAutoRaidReplay()
		if Core.Flags.AutoRaidReplay then
			Loops.ResetRaidReplayState()
			Core:Loop("AutoRaidReplay", "AutoRaidReplay", 0.3, Loops.AutoRaidReplayTick)
		end
	end

	function Loops.AutoRaidReturnTick()
		Loops.TryRaidReturn()
	end

	function Loops.StartAutoRaidReturn()
		if Core.Flags.AutoRaidReturn then
			Core:Loop("AutoRaidReturn", "AutoRaidReturn", 0.5, Loops.AutoRaidReturnTick)
		end
	end

	function Loops.RaidStartNowTick()
		Loops.TryRaidStartNow()
	end

	function Loops.StartRaidStartNow()
		if Core.Flags.RaidStartNow then
			Core:Loop("RaidStartNow", "RaidStartNow", 0.4, Loops.RaidStartNowTick)
		end
	end

	function Loops.AutoBuyRaidShopTick()
		if Helpers.IsBossPlace() then return end
		if os.clock() - Loops.lastRaidShopAt < 3 then return end
		local raidShop = Net.Remote("RaidShop")
		if not (raidShop and raidShop:IsA("RemoteFunction")) then return end
		local coins = tonumber(LocalPlayer:GetAttribute("RaidCoins")) or 0
		if coins <= 0 then return end
		Loops.lastRaidShopAt = os.clock()
		local okC, okRes, catalog = Net.Invoke(raidShop, "Catalog")
		local items = (okC and okRes and type(catalog) == "table") and (type(catalog.offers) == "table" and catalog.offers or catalog) or nil
		if not items then
			local cfg = Helpers.GetRaidConfig()
			items = cfg and cfg.Merchant
		end
		if type(items) ~= "table" then return end
		local target = tostring(Core.Flags.RaidShopTarget or "All")
		for _, item in ipairs(items) do
			if type(item) == "table" and item.id then
				local matchTarget = (target == "All") or (tostring(item.id) == target)
				local price = tonumber(item.price) or math.huge
				local stock = item.stock or item.remaining
				local inStock = (stock == nil) or (tonumber(stock) or 0) > 0
				if matchTarget and inStock and coins >= price then
					local okB, resB, errB = Net.Invoke(raidShop, "Buy", item.id, 1)
					if okB and resB ~= false then
						coins -= price
						logAction("RAIDSHOP", string.format("ซื้อ %s (-%s Tokens)", tostring(item.ref or item.id), Helpers.Format(price)), true)
					elseif errB then
						logAction("RAIDSHOP", "ซื้อไม่สำเร็จ: " .. tostring(errB), false)
					end
				end
			end
		end
	end

	function Loops.StartAutoBuyRaidShop()
		if Core.Flags.AutoBuyRaidShop then
			Core:Loop("AutoBuyRaidShop", "AutoBuyRaidShop", 1.5, Loops.AutoBuyRaidShopTick)
		end
	end

	function Helpers.GetRaidOptimizerModes()
		return {
			{ id = "Push", name = "Push (ดันเวฟไกลสุด Solo/All)" },
			{ id = "Party4", name = "Party 4 (เน้นตี้ 4 คน)" },
			{ id = "SpeedFarm", name = "Speed Farm (เคลียร์เวฟไวสุด)" },
		}
	end

	function Helpers.DumpRaidLiveToFile()
		local raidCfg = Helpers.RequireModule("RaidConfig", "Modules", "Gameplay", "RaidConfig")
		local dungeonCfg = Helpers.RequireModule("DungeonConfig", "Modules", "Gameplay", "DungeonConfig")
		local unitAb = Helpers.RequireModule("UnitAbilities", "Modules", "Gameplay", "UnitAbilities")
		local itemCfg = Helpers.RequireModule("ItemConfig", "Modules", "Gameplay", "ItemConfig")
		local inv = Helpers.Inventory
		if type(inv) ~= "table" then
			local req = Net.Remote("RequestInventory")
			if req then pcall(function() req:FireServer() end) end
			task.wait(0.8)
			inv = Helpers.Inventory
		end
		local assetsUnits = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Units")
		local unitDb = {}
		if assetsUnits then
			for _, asset in ipairs(assetsUnits:GetChildren()) do
				local n = asset.Name
				local cap = 250
				if dungeonCfg and type(dungeonCfg.LevelCap) == "function" then
					local okC, c = pcall(dungeonCfg.LevelCap, n)
					if okC and type(c) == "number" then cap = c end
				end
				local ab = unitAb and type(unitAb.Get) == "function" and unitAb.Get(n) or nil
				unitDb[n] = {
					rarity = asset:GetAttribute("Rarity"),
					levelCap = cap,
					cast = type(ab) == "table" and ab.Cast or nil,
					hitsAll = type(ab) == "table" and ab.HitsAll == true or false,
					speedAura = type(ab) == "table" and ab.SpeedAura or nil,
					damageAura = type(ab) == "table" and ab.DamageAura or nil,
				}
			end
		end
		local itemDb = {}
		if type(itemCfg) == "table" and type(itemCfg.Items) == "table" then
			for _, def in pairs(itemCfg.Items) do
				if type(def) == "table" and def.Id then
					local okE, eff = pcall(itemCfg.Effect, def.Id)
					if okE and type(eff) == "table" and type(eff.Fx) == "table" then
						itemDb[def.Id] = { name = def.Name, slot = def.Slot, rarity = def.Rarity, fx = eff.Fx }
					end
				end
			end
		end
		local raidData = {}
		if type(raidCfg) == "table" then
			for k, v in pairs(raidCfg) do
				if type(v) ~= "function" then raidData[k] = v end
			end
		end
		local payload = {
			exportedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
			placeId = game.PlaceId,
			player = LocalPlayer.Name,
			raidConfig = raidData,
			unitDatabase = unitDb,
			itemDatabase = itemDb,
			team = type(inv) == "table" and inv.team or {},
			unitCount = type(inv) == "table" and #(inv.units or {}) or 0,
			itemCount = type(inv) == "table" and #(inv.items or {}) or 0,
		}
		local okEnc, encoded = pcall(HttpService.JSONEncode, HttpService, payload)
		if okEnc and type(writefile) == "function" then
			local path = (Config.Folder or "KuykuyHub") .. "/raid_live_dump.json"
			if isfolder and makefolder and Config.Folder and not isfolder(Config.Folder) then
				pcall(makefolder, Config.Folder)
			end
			local okW = pcall(writefile, path, encoded)
			logAction("RAID", okW and ("ดัมพ์ข้อมูล Raid ล่าสุดลง " .. path .. " สำเร็จ") or "เขียนไฟล์ raid_live_dump.json ไม่สำเร็จ", okW)
		else
			logAction("RAID", "ไม่สามารถบันทึกไฟล์ JSON (writefile ไม่พร้อมใช้งาน)", false)
		end
	end

	function Helpers.ApplyDynamicRaidMeta()
		if LocalPlayer:GetAttribute("InBattle") == true then
			logAction("RAID", "ไม่สามารถเปลี่ยนทีมระหว่างสู้ได้ กรุณารอจบรอบก่อน", false)
			return
		end
		local inv = Helpers.Inventory
		if type(inv) ~= "table" or type(inv.units) ~= "table" or type(inv.items) ~= "table" then
			local req = Net.Remote("RequestInventory")
			if req then pcall(function() req:FireServer() end) end
			task.wait(0.8)
			inv = Helpers.Inventory
		end
		if type(inv) ~= "table" then
			logAction("RAID", "ไม่พบข้อมูลคลังผู้เล่น", false)
			return
		end
		local dungeonCfg = Helpers.RequireModule("DungeonConfig", "Modules", "Gameplay", "DungeonConfig")
		local unitAb = Helpers.RequireModule("UnitAbilities", "Modules", "Gameplay", "UnitAbilities")
		local itemCfg = Helpers.RequireModule("ItemConfig", "Modules", "Gameplay", "ItemConfig")
		local setSlotRem = Net.Remote("SetTeamSlot")
		local equipRem = Net.Remote("EquipItem")
		if not (dungeonCfg and unitAb and itemCfg and setSlotRem and equipRem) then
			logAction("RAID", "โหลดโมดูลหรือ Remote จัดทีมไม่ครบ", false)
			return
		end

		local mode = tostring(Core.Flags.RaidOptimizerMode or "Push")
		local scoredUnits = {}
		for _, u in pairs(inv.units) do
			local okP, pwr = pcall(dungeonCfg.Power, u.name, u.level or 1, {
				Stars = u.stars or 0, Mutation = u.mutation, Rolls = u.rolls, Items = {}
			})
			local basePwr = (okP and type(pwr) == "number") and pwr or 0
			local ab = type(unitAb.Get) == "function" and unitAb.Get(u.name) or nil
			local cast = type(ab) == "table" and ab.Cast or ""
			local hitsAll = type(ab) == "table" and (ab.HitsAll == true or cast == "HitAll")
			local isHealer = type(ab) == "table" and (cast == "SlugHeal" or cast == "HealAll" or ab.Role == "Healer")
			local isFrontline = type(ab) == "table" and (ab.Arch == "Bruiser" or ab.Arch == "Tank")
			local hasSpeedAura = type(ab) == "table" and (tonumber(ab.SpeedAura) or 0) > 0
			local score = basePwr
			if mode == "SpeedFarm" then
				if hitsAll then score = score * 2.2 end
				if hasSpeedAura then score = score * 1.9 end
				if isFrontline then score = score * 0.55 end
			else
				if hitsAll then score = score * 1.65 end
				if cast == "FreezeAll" then score = score * 1.55 end
				if mode == "Party4" and isHealer then score = score * 2.0 end
			end
			table.insert(scoredUnits, {
				u = u, score = score, basePwr = basePwr,
				hitsAll = hitsAll, isHealer = isHealer, isFrontline = isFrontline,
			})
		end
		table.sort(scoredUnits, function(a, b) return a.score > b.score end)

		local chosen = {}
		local usedUnit = {}
		local function pickOne(pred)
			for _, entry in ipairs(scoredUnits) do
				if not usedUnit[entry.u.id] and pred(entry) then
					usedUnit[entry.u.id] = true
					table.insert(chosen, entry)
					return true
				end
			end
			return false
		end

		if mode == "Push" or mode == "Party4" then
			pickOne(function(e) return e.isHealer and (e.u.level or 1) >= 150 end)
			pickOne(function(e) return e.isFrontline and (e.u.level or 1) >= 150 end)
		end
		while #chosen < 5 do
			if not pickOne(function() return true end) then break end
		end
		if #chosen == 0 then
			logAction("RAID", "ไม่พบยูนิตสำหรับจัดทีม", false)
			return
		end

		-- Pre-score items dynamically from ItemConfig.Effect
		local bySlot = { Weapon = {}, Hat = {}, Clothing = {} }
		for _, it in pairs(inv.items) do
			local def = type(itemCfg.Get) == "function" and itemCfg.Get(it.def) or nil
			local sl = def and def.Slot
			if sl and bySlot[sl] then
				local okE, eff = pcall(itemCfg.Effect, it.def)
				local fx = (okE and type(eff) == "table" and type(eff.Fx) == "table") and eff.Fx or {}
				local pv = type(it.passive) == "table" and (tonumber(it.passive.Value) or 0) or 0
				local ps = type(it.passive) == "table" and tostring(it.passive.Stat or "") or ""
				local pwr = tonumber(it.power) or 0
				table.insert(bySlot[sl], { it = it, fx = fx, pv = pv, ps = ps, pwr = pwr })
			end
		end

		local usedItem = {}
		local function pickItem(slot, scoreFn)
			local best, bestScore = nil, -1e9
			for _, cand in ipairs(bySlot[slot]) do
				if not usedItem[cand.it.id] then
					local sc = scoreFn(cand)
					if sc > bestScore then
						bestScore = sc
						best = cand
					end
				end
			end
			if best then usedItem[best.it.id] = true end
			return best and best.it.id or nil
		end

		-- Unequip current team + chosen units to avoid item-in-use conflicts
		local toClear = {}
		for _, t in pairs(inv.team or {}) do
			if type(t) == "table" and t.id then toClear[t.id] = true end
		end
		for _, e in ipairs(chosen) do toClear[e.u.id] = true end
		for uid in pairs(toClear) do
			for _, sl in ipairs({ "Weapon", "Hat", "Clothing" }) do
				Net.Invoke(equipRem, uid, sl, nil)
				task.wait(0.03)
			end
		end

		local hasSoulGem = false
		local summaryNames = {}
		for idx, entry in ipairs(chosen) do
			local uid = entry.u.id
			table.insert(summaryNames, entry.u.name)
			Net.Invoke(setSlotRem, idx, uid)
			task.wait(0.05)

			local wId = pickItem("Weapon", function(c)
				local sc = c.pwr
				if entry.isHealer then
					if c.fx.ArrowOfHope then sc += 8000 end
					if c.fx.DamageAura then sc += 4000 end
					if c.ps == "AttackSpeed" then sc += c.pv * 40 end
				else
					if c.fx.Sunder and c.fx.Crit then sc += 7500 end
					if c.fx.DoubleStrike then sc += 6200 end
					if c.fx.DamageAura and mode == "SpeedFarm" then sc += 7000 end
					if c.ps == "AttackSpeed" or c.ps == "DamagePct" then sc += c.pv * 35 end
				end
				return sc
			end)
			local hId = pickItem("Hat", function(c)
				local sc = c.pwr
				if c.fx.SpeedAura and c.fx.DamageAura then sc += 9000 + (c.fx.SpeedAura * 20000) end
				if c.fx.DamageAura and not c.fx.SpeedAura then sc += 4000 end
				if c.ps == "DamagePct" or c.ps == "ManaGain" or c.ps == "HealthPct" then sc += c.pv * 15 end
				return sc
			end)
			local cId = pickItem("Clothing", function(c)
				local sc = c.pwr
				if entry.isHealer and not hasSoulGem and c.fx.SoulGem then
					sc += 9500
				elseif c.fx.Ramp then
					sc += 8000
				elseif c.fx.CastShield then
					sc += 5500
				end
				if c.ps == "HealthPct" or c.ps == "Armor" then sc += c.pv * 25 end
				return sc
			end)
			if entry.isHealer and cId then hasSoulGem = true end

			if wId then Net.Invoke(equipRem, uid, "Weapon", wId); task.wait(0.04) end
			if hId then Net.Invoke(equipRem, uid, "Hat", hId); task.wait(0.04) end
			if cId then Net.Invoke(equipRem, uid, "Clothing", cId); task.wait(0.04) end
		end

		logAction("RAID", "จัดทีม Meta [" .. mode .. "] สำเร็จ: " .. table.concat(summaryNames, ", "), true)
	end

	Helpers._smartGearState = { attempt = 0, lastMode = "", lastSignature = "", boosts = {} }

	function Helpers.GetSmartGearModes()
		local list = {
			{ id = "Raid_Push", name = "Raid: Push (ดันเวฟไกลสุด)" },
			{ id = "Raid_Party4", name = "Raid: Party 4 (ตี้ 4 คน)" },
			{ id = "Raid_SpeedFarm", name = "Raid: Speed Farm (ฟาร์มไว)" },
			{ id = "Boss_All", name = "Boss: ทั่วไป (บาลานซ์ทุกบอส)" },
			{ id = "Boss_DIO", name = "Boss: DIO (กันหยุดเวลา+ตัดฮีล)" },
			{ id = "Boss_SungJinwoo", name = "Boss: Sung Jinwoo (ห้ามตาย+AoE)" },
			{ id = "Boss_DarkWing", name = "Boss: Dark Wing (AoE เปิดเกราะ)" },
			{ id = "Boss_AdultGon", name = "Boss: Adult Gon (กัน Rock+เบิร์ส)" },
			{ id = "Boss_SaberAlter", name = "Boss: Saber Alter (NoRevive+ทะลุเกราะ)" },
			{ id = "Boss_ChainsawMan", name = "Boss: Chainsaw Man (ตัดฮีล50%+ห้ามตาย)" },
			{ id = "Story_Fast", name = "Story / Dungeon (ฟาร์มไวสุด)" },
			{ id = "PvP", name = "PvP Arena (Anti-CC / Burst)" },
		}
		-- Real-time append any newly patched bosses from BossConfig
		local bossCfg = Helpers.RequireModule("BossConfig", "Modules", "Gameplay", "BossConfig")
		if type(bossCfg) == "table" and type(bossCfg.Bosses) == "table" then
			local known = {}
			for _, item in ipairs(list) do known[item.id] = true end
			for bKey, bData in pairs(bossCfg.Bosses) do
				local id = "Boss_" .. tostring(bKey)
				if not known[id] then
					local bName = (type(bData) == "table" and bData.Name) or tostring(bKey)
					table.insert(list, { id = id, name = "Boss: " .. tostring(bName) .. " (แพตช์ใหม่)" })
					known[id] = true
				end
			end
		end
		return list
	end

	function Helpers.GetSmartGearPresets()
		return {
			{ id = "AutoMeta", name = "Auto Meta (จัดตามโหมด/ด่านอัตโนมัติ)" },
			{ id = "Wave30Push", name = "ดันเวฟ 30+ (HitAll + Tsunade อึด + SoulGem แยกตัว)" },
			{ id = "CarryLeveling", name = "ทีมแบกเก็บเวล (ตัวแบกดาเมจ + ตัวเวลบัฟ/กันตาย)" },
			{ id = "TankReflect", name = "ถึก + ดูดเลือด + เกราะสะท้อน + กันตาย" },
			{ id = "ManaBurst", name = "เจนมานา/เริ่มเวฟสกิลเลย (70% Mana + คืนมานา)" },
			{ id = "MaxAtkSpeed", name = "ตีเร็วสุดขีด (Max Attack Speed + Ramp + ASPD Aura)" },
			{ id = "BossMelt", name = "Boss Melt (Sunder + ซ้อน Anti-Boss +80%)" },
			{ id = "ArmorBreak", name = "เจาะเกราะ/ทะลุโล่ (Kabutowari + Zaku + Sunder)" },
			{ id = "CritStack", name = "Full Crit/ASPD (Scissor + StarPlatinum + Godspeed)" },
			{ id = "SustainCounter", name = "Sustain & Counter (ตัดฮีล 50% + โล่/Parry/กัน One-Shot)" },
			{ id = "SkillSpamCC", name = "Skill Spam & CC (ManaGain + ตีเบิ้ล/พาราไลซ์)" },
		}
	end

	function Helpers.GetSmartGearScopes()
		return {
			{ id = "EquipTeamOnly", name = "ใส่ของให้ทีมปัจจุบันเท่านั้น (ไม่เปลี่ยนตัว)" },
			{ id = "TeamAndGear", name = "จัดทั้งทีม 5 ตัว + ใส่ของให้ครบ" },
		}
	end

	function Helpers.ApplySmartGear(isReanalyze)
		local function setStatus(msg, ok)
			logAction("SMART", msg, ok)
			if Core._setSmartGearStatus then
				pcall(Core._setSmartGearStatus, msg, ok)
			end
		end

		if Helpers._smartGearBusy then
			setStatus("⏳ กำลังจัดของอยู่ กรุณารอสักครู่...", false)
			return
		end
		Helpers._smartGearBusy = true
		local okRun, errRun = pcall(function()
			Helpers._applySmartGearInner(isReanalyze, setStatus)
		end)
		Helpers._smartGearBusy = false
		if not okRun then
			setStatus("❌ เกิดข้อผิดพลาด: " .. tostring(errRun), false)
		end
	end

	function Helpers._applySmartGearInner(isReanalyze, setStatus)

		if LocalPlayer:GetAttribute("InBattle") == true then
			setStatus("⚠️ กำลังอยู่ในฉากต่อสู้ — กรุณากลับล็อบบี้หรือรอจบรอบก่อนกดเปลี่ยนของ", false)
			return
		end

		setStatus(isReanalyze and "🔍 กำลังซิงค์คลังล่าสุดและวิเคราะห์ชุดใหม่..." or "⚡ กำลังซิงค์คลังล่าสุดและคำนวณของตามสาย...", true)

		-- Refresh live inventory reliably via InventoryChanged (2.5s timeout)
		local req = Net.Remote("RequestInventory")
		local chg = Net.Remote("InventoryChanged")
		local liveInv = nil
		if req and chg and chg:IsA("RemoteEvent") then
			local conn = chg.OnClientEvent:Connect(function(data)
				if type(data) == "table" and type(data.units) == "table" and type(data.items) == "table" then
					liveInv = data
				end
			end)
			pcall(function() req:FireServer() end)
			local t0 = os.clock()
			while liveInv == nil and os.clock() - t0 < 2.5 and Core._alive do
				task.wait(0.05)
			end
			pcall(function() conn:Disconnect() end)
		elseif req then
			pcall(function() req:FireServer() end)
			task.wait(0.8)
		end
		if liveInv then
			Helpers.Inventory = liveInv
		elseif type(Helpers.Inventory) == "table" then
			logAction("SMART", "⚠️ เซิร์ฟเวอร์ส่งคลังช้าเกิน 2.5 วิ — ใช้ข้อมูลคลังล่าสุดที่แคชไว้", false)
		end
		local inv = liveInv or Helpers.Inventory
		if type(inv) ~= "table" or type(inv.units) ~= "table" or type(inv.items) ~= "table" then
			setStatus("ไม่พบข้อมูลคลังผู้เล่น กรุณาลองใหม่อีกครั้ง", false)
			return
		end

		-- Load live game modules (100% Real-Time)
		local dungeonCfg = Helpers.RequireModule("DungeonConfig", "Modules", "Gameplay", "DungeonConfig")
		local unitAb = Helpers.RequireModule("UnitAbilities", "Modules", "Gameplay", "UnitAbilities")
		local itemCfg = Helpers.RequireModule("ItemConfig", "Modules", "Gameplay", "ItemConfig")
		local setSlotRem = Net.Remote("SetTeamSlot")
		local equipRem = Net.Remote("EquipItem")
		if not (dungeonCfg and unitAb and itemCfg and equipRem) then
			setStatus("โหลดโมดูลเกมหรือ Remote EquipItem ไม่ครบ", false)
			return
		end

		local mode = tostring(Core.Flags.SmartGearMode or "Raid_Push")
		local scope = tostring(Core.Flags.SmartGearScope or "EquipTeamOnly")
		local stState = Helpers._smartGearState
		if not isReanalyze then
			stState.attempt = 0
			stState.lastMode = mode
			stState.boosts = {}
		else
			if stState.lastMode ~= mode then
				stState.attempt = 1
				stState.lastMode = mode
				stState.boosts = {}
			else
				stState.attempt = (stState.attempt or 0) + 1
			end
		end

		local isBossMode = mode:sub(1, 5) == "Boss_"
		local isRaidMode = mode:sub(1, 5) == "Raid_"
		local isPvpMode = mode == "PvP"
		local isStoryFast = mode == "Story_Fast" or mode == "Raid_SpeedFarm"
		local needNoDeath = (mode == "Raid_Push" or mode == "Raid_Party4" or mode == "Boss_SungJinwoo" or mode == "Boss_AdultGon" or mode == "Boss_ChainsawMan" or isPvpMode)
		local needAntiHeal = (mode == "Boss_ChainsawMan" or mode == "Boss_DIO" or mode == "Raid_Push" or mode == "Raid_Party4" or isPvpMode)
		local needAntiCC = (mode == "Boss_DIO" or isPvpMode)
		local noReviveMode = (mode == "Boss_SaberAlter")
		local needArmorPierce = (mode == "Boss_SaberAlter" or isPvpMode)

		-- Real-time gimmick detection for newly patched bosses in BossConfig
		if isBossMode and mode ~= "Boss_All" then
			local bKey = mode:sub(6)
			local bossCfg = Helpers.RequireModule("BossConfig", "Modules", "Gameplay", "BossConfig")
			local bData = type(bossCfg) == "table" and type(bossCfg.Bosses) == "table" and bossCfg.Bosses[bKey] or nil
			if type(bData) == "table" then
				local okJ, jTxt = pcall(HttpService.JSONEncode, HttpService, bData)
				local bTxt = string.lower(okJ and tostring(jTxt) or "")
				if bTxt:find("lifesteal", 1, true) or bTxt:find("bloodfeast", 1, true) or bTxt:find("heal", 1, true) then needAntiHeal = true end
				if bTxt:find("freeze", 1, true) or bTxt:find("stun", 1, true) or bTxt:find("timestop", 1, true) then needAntiCC = true end
				if bTxt:find("norevive", 1, true) or bTxt:find("no_revive", 1, true) then noReviveMode = true end
				if bTxt:find("reduction", 1, true) or bTxt:find("guard", 1, true) or bTxt:find("shield", 1, true) then needArmorPierce = true end
				if bTxt:find("arise", 1, true) or bTxt:find("onkill", 1, true) or bTxt:find("killheal", 1, true) then needNoDeath = true end
			end
		end

		-- Build live unit metadata map
		local unitById = {}
		local function profileUnit(u)
			local okP, pwr = pcall(dungeonCfg.Power, u.name, u.level or 1, {
				Stars = u.stars or 0, Mutation = u.mutation, Rolls = u.rolls, Items = {},
			})
			local basePwr = (okP and type(pwr) == "number") and pwr or 0
			local ab = type(unitAb.Get) == "function" and unitAb.Get(u.name) or nil
			local okA, resA = false, nil
			if type(unitAb.Arch) == "function" then okA, resA = pcall(unitAb.Arch, u.name) end
			local arch = (okA and resA ~= nil and resA) or (type(ab) == "table" and ab.Arch) or "Bruiser"
			local cast = type(ab) == "table" and tostring(ab.Cast or "") or ""
			local okD, resD = false, nil
			if type(unitAb.Describe) == "function" then okD, resD = pcall(unitAb.Describe, u.name) end
			local desc = (okD and type(resD) == "string") and resD or ""
			local descL = string.lower(tostring(desc))
			local hitsAll = (type(ab) == "table" and (ab.HitsAll == true or cast == "HitAll")) or descL:find("all enemies", 1, true) ~= nil
			local hasExecute = descL:find("execute", 1, true) ~= nil or descL:find("below 10% hp", 1, true) ~= nil
			local isHealer = (arch == "Support") or (cast == "SlugHeal" or cast == "HealAll") or (type(ab) == "table" and ab.Role == "Healer") or descL:find("heals all", 1, true) ~= nil
			local isFrontline = (arch == "Tank" or arch == "Bruiser")
			local usesMana = (type(ab) == "table" and ab.Mana ~= nil) or arch == "Caster" or descL:find("mana", 1, true) ~= nil
			local hasBurnOrPoison = descL:find("burn", 1, true) ~= nil or descL:find("poison", 1, true) ~= nil
			return {
				u = u,
				basePwr = basePwr,
				arch = tostring(arch),
				cast = cast,
				hitsAll = hitsAll,
				isHealer = isHealer,
				isFrontline = isFrontline,
				usesMana = usesMana,
				hasBurnOrPoison = hasBurnOrPoison,
				hasExecute = hasExecute,
			}
		end

		for _, u in pairs(inv.units) do
			if type(u) == "table" and u.id then
				unitById[u.id] = u
			end
		end

		-- Resolve target team (current 5 units OR auto-pick 5 best units for mode)
		local targetEntries = {}
		if scope == "EquipTeamOnly" then
			local slots = {}
			for k, t in pairs(inv.team or {}) do
				local uid = type(t) == "table" and t.id or t
				if uid and unitById[uid] then
					table.insert(slots, { idx = tonumber(k) or 99, u = unitById[uid] })
				end
			end
			table.sort(slots, function(a, b) return a.idx < b.idx end)
			for _, s in ipairs(slots) do
				table.insert(targetEntries, profileUnit(s.u))
			end
		end

		local pvpStd = Helpers.RequireModule("PvpStandard", "Modules", "Gameplay", "PvpStandard")
		local fusionMax = (type(pvpStd) == "table" and type(pvpStd.FusionMax) == "function" and tonumber(pvpStd.FusionMax())) or 1
		local function isFusionUnit(uname)
			if type(pvpStd) == "table" and type(pvpStd.IsFusion) == "function" then
				local okF, resF = pcall(pvpStd.IsFusion, uname)
				if okF then return resF == true end
			end
			local unitsFolder = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Units")
			local m = unitsFolder and unitsFolder:FindFirstChild(tostring(uname))
			return m ~= nil and tostring(m:GetAttribute("Rarity")) == "Fusion"
		end

		if #targetEntries == 0 and isPvpMode and type(Helpers.PvpMetaTeams) == "table" then
			local pvpCfg = Helpers.RequireModule("PvpConfig", "Modules", "Gameplay", "PvpConfig")
			local maxBudget = (type(pvpCfg) == "table" and tonumber(pvpCfg.Budget)) or 100
			local scoredByName = {}
			for _, u in pairs(inv.units) do
				if type(u) == "table" and u.id and u.name then
					local p = profileUnit(u)
					local eqCnt = 0
					if type(u.equip) == "table" then
						for _ in pairs(u.equip) do eqCnt += 1 end
					end
					p.teamScore = p.basePwr + ((tonumber(u.level) or 1) * 1000) + ((tonumber(u.stars) or 0) * 5000) + (eqCnt * 2000)
					scoredByName[u.name] = scoredByName[u.name] or {}
					table.insert(scoredByName[u.name], p)
				end
			end
			for _, list in pairs(scoredByName) do
				table.sort(list, function(a, b) return a.teamScore > b.teamScore end)
			end
			for _, preset in ipairs(Helpers.PvpMetaTeams) do
				local picked, usedIds, usedCost, fusionCnt, okPreset = {}, {}, 0, 0, true
				for _, uname in ipairs(preset.units or {}) do
					local cost = Helpers.GetPvpUnitCost(uname, pvpCfg)
					local isFus = isFusionUnit(uname)
					local cand = nil
					for _, p in ipairs(scoredByName[uname] or {}) do
						if not usedIds[p.u.id] then
							cand = p
							break
						end
					end
					if not cand or (usedCost + cost) > maxBudget or (isFus and fusionCnt >= fusionMax) then
						okPreset = false
						break
					end
					usedIds[cand.u.id] = true
					usedCost += cost
					if isFus then fusionCnt += 1 end
					table.insert(picked, cand)
				end
				if okPreset and #picked > 0 then
					targetEntries = picked
					break
				end
			end
		end

		if #targetEntries == 0 then
			local scored = {}
			for _, u in pairs(inv.units) do
				if type(u) == "table" and u.id then
					local p = profileUnit(u)
					local sc = p.basePwr
					if isStoryFast then
						if p.hitsAll then sc *= 2.2 end
						if p.hasExecute then sc *= 1.35 end
						if p.isFrontline then sc *= 0.65 end
					elseif mode == "Boss_DarkWing" or isRaidMode then
						if p.hitsAll then sc *= 1.75 end
						if p.hasExecute then sc *= 1.35 end
						if mode == "Raid_Party4" and p.isHealer then sc *= 2.0 end
					elseif isBossMode then
						if p.arch == "Bruiser" or p.arch == "Assassin" then sc *= 1.35 end
						if p.hitsAll then sc *= 1.2 end
					end
					p.teamScore = sc
					table.insert(scored, p)
				end
			end
			table.sort(scored, function(a, b) return a.teamScore > b.teamScore end)
			local usedU, fusionCnt = {}, 0
			local function pickU(pred)
				for _, e in ipairs(scored) do
					local isFus = isFusionUnit(e.u.name)
					if not usedU[e.u.id] and (not isFus or fusionCnt < fusionMax) and pred(e) then
						usedU[e.u.id] = true
						if isFus then fusionCnt += 1 end
						table.insert(targetEntries, e)
						return true
					end
				end
				return false
			end
			local selectedPresetNow = tostring(Core.Flags.SmartGearPreset or "AutoMeta")
			if (not isStoryFast) or selectedPresetNow == "Wave30Push" or selectedPresetNow == "TankReflect" or selectedPresetNow == "SustainCounter" then
				pickU(function(e) return e.isHealer and (e.u.level or 1) >= 120 end)
				if needNoDeath or isRaidMode or selectedPresetNow == "Wave30Push" or selectedPresetNow == "TankReflect" then
					pickU(function(e) return e.isFrontline and (e.u.level or 1) >= 120 end)
				end
			end
			while #targetEntries < 5 do
				if not pickU(function() return true end) then break end
			end
		end

		if #targetEntries == 0 then
			logAction("SMART", "ไม่พบยูนิตในทีมหรือในคลังสำหรับจัดของ", false)
			return
		end

		-- Index all items in inventory with real-time ItemConfig stats & parsed effect flags
		local bySlot = { Weapon = {}, Hat = {}, Clothing = {} }
		local itemById = {}
		local hasInBag = { soulGem = false, antiHeal50 = false, antiCC = false, teamAuraHat = 0 }

		for _, it in pairs(inv.items) do
			if type(it) == "table" and it.id and it.def then
				local def = type(itemCfg.Get) == "function" and itemCfg.Get(it.def) or nil
				local sl = def and def.Slot
				if sl and bySlot[sl] then
					local okE, eff = pcall(itemCfg.Effect, it.def)
					local okT, effTxt = pcall(itemCfg.EffectText, it.def)
					local okM, ms = pcall(itemCfg.MainStats, it.def, tonumber(it.power) or 0)
					local fx = (okE and type(eff) == "table" and type(eff.Fx) == "table") and eff.Fx or {}
					local txtL = string.lower(tostring(okT and effTxt or ""))
					local pv = type(it.passive) == "table" and (tonumber(it.passive.Value) or 0) or 0
					local ps = type(it.passive) == "table" and tostring(it.passive.Stat or "") or ""
					local pwr = tonumber(it.power) or 0
					local mainScore = 0
					if okM and type(ms) == "table" then
						mainScore = (tonumber(ms.Damage) or 0) + ((tonumber(ms.Health) or 0) / 6)
					else
						local okRm, resRm = false, nil
						if type(itemCfg.RarityMultiplier) == "function" then okRm, resRm = pcall(itemCfg.RarityMultiplier, def.Rarity) end
						local mult = (okRm and tonumber(resRm)) or 1
						mainScore = pwr * mult
					end

					local flags = {
						soulGem = fx.SoulGem ~= nil or txtL:find("stay at 1 hp", 1, true) ~= nil,
						antiHeal50 = txtL:find("50% less", 1, true) ~= nil and (txtL:find("heal", 1, true) ~= nil or txtL:find("lifesteal", 1, true) ~= nil),
						antiHealAny = txtL:find("wound", 1, true) ~= nil or txtL:find("less healing", 1, true) ~= nil or txtL:find("heal or lifesteal", 1, true) ~= nil,
						antiCC = txtL:find("can't be stunned", 1, true) ~= nil or txtL:find("stun / freeze immunity", 1, true) ~= nil,
						revive = txtL:find("revives once", 1, true) ~= nil,
						sunder = fx.Sunder ~= nil or txtL:find("sunder", 1, true) ~= nil,
						crit = fx.Crit ~= nil or txtL:find("crit chance", 1, true) ~= nil,
						teamAura = (fx.SpeedAura ~= nil or fx.DamageAura ~= nil or fx.ManaAura ~= nil or txtL:find("all allies", 1, true) ~= nil),
						speedAura = fx.SpeedAura ~= nil or (txtL:find("all allies", 1, true) ~= nil and txtL:find("attack speed", 1, true) ~= nil),
						manaAura = fx.ManaAura ~= nil or (txtL:find("all allies gain", 1, true) ~= nil and txtL:find("mana gain", 1, true) ~= nil),
						arrowOfHope = fx.ArrowOfHope ~= nil or txtL:find("arrow of hope", 1, true) ~= nil,
						ramp = fx.Ramp ~= nil or txtL:find("every second in a fight", 1, true) ~= nil,
						dodge = txtL:find("dodge", 1, true) ~= nil,
						shield = fx.CastShield ~= nil or txtL:find("shield", 1, true) ~= nil,
						lifesteal = txtL:find("heals for", 1, true) ~= nil and txtL:find("damage dealt", 1, true) ~= nil,
						bossDmg = txtL:find("bosses and elites", 1, true) ~= nil,
						armorPierce = txtL:find("ignore shields", 1, true) ~= nil or txtL:find("damage reduction", 1, true) ~= nil,
						armorMelt = txtL:find("armor is gone", 1, true) ~= nil,
						burnOrPoison = txtL:find("burns", 1, true) ~= nil or txtL:find("poison", 1, true) ~= nil,
						mana = txtL:find("mana", 1, true) ~= nil,
						execute = txtL:find("executes below", 1, true) ~= nil or txtL:find("below 25% hp", 1, true) ~= nil,
						antiOneShot = txtL:find("no single hit", 1, true) ~= nil or txtL:find("invincible for", 1, true) ~= nil or txtL:find("drops below 30% hp", 1, true) ~= nil,
						parry = txtL:find("parried", 1, true) ~= nil or txtL:find("countered", 1, true) ~= nil or txtL:find("blocks one hit", 1, true) ~= nil,
						healBoost = txtL:find("heals on this unit's team", 1, true) ~= nil,
						skillEcho = txtL:find("abilities also", 1, true) ~= nil,
						manaVeil = txtL:find("paid from mana", 1, true) ~= nil or txtL:find("starts each floor with", 1, true) ~= nil,
						manaStart = txtL:find("starts each floor with", 1, true) ~= nil,
						manaAfterSkill = txtL:find("mana after every ability", 1, true) ~= nil,
						manaOnKill = txtL:find("gives 5 mana", 1, true) ~= nil or txtL:find("mana fills instantly", 1, true) ~= nil,
						manaGain = txtL:find("mana gain", 1, true) ~= nil,
						aspdBoost = txtL:find("attack speed", 1, true) ~= nil,
						reflect = txtL:find("reflects", 1, true) ~= nil,
						dmgReduce = txtL:find("less damage", 1, true) ~= nil,
						regen = txtL:find("regenerates", 1, true) ~= nil,
						teamDeathBuff = txtL:find("ally falls", 1, true) ~= nil,
						stunOrParalyze = txtL:find("stun", 1, true) ~= nil or txtL:find("paralyz", 1, true) ~= nil,
						killStack = txtL:find("dies near this unit", 1, true) ~= nil or txtL:find("every kill heals", 1, true) ~= nil,
					}

					if flags.soulGem then hasInBag.soulGem = true end
					if flags.antiHeal50 then hasInBag.antiHeal50 = true end
					if flags.antiCC then hasInBag.antiCC = true end
					if sl == "Hat" and flags.teamAura then hasInBag.teamAuraHat += 1 end

					local cand = {
						it = it,
						def = def,
						slot = sl,
						fx = fx,
						flags = flags,
						pv = pv,
						ps = ps,
						pwr = pwr,
						mainScore = mainScore,
					}
					table.insert(bySlot[sl], cand)
					itemById[it.id] = cand
				end
			end
		end

		-- Compute current equipped signature from live inv.team for strict change detection
		local curSigParts = {}
		local curTeamDefCounts = {}
		local auditUnits = {}
		for _, t in pairs(inv.team or {}) do
			local uid = type(t) == "table" and t.id or t
			if uid and unitById[uid] then
				table.insert(auditUnits, unitById[uid])
			end
		end
		if #auditUnits == 0 then
			for _, e in ipairs(targetEntries) do table.insert(auditUnits, e.u) end
		end
		for _, au in ipairs(auditUnits) do
			local eq = type(au.equip) == "table" and au.equip or {}
			table.insert(curSigParts, au.id .. ":" .. tostring(eq.Weapon) .. "," .. tostring(eq.Hat) .. "," .. tostring(eq.Clothing))
			for _, sl in ipairs({ "Weapon", "Hat", "Clothing" }) do
				local iid = eq[sl]
				local c = iid and itemById[iid] or nil
				if c and c.def and c.def.Id then
					curTeamDefCounts[c.def.Id] = (curTeamDefCounts[c.def.Id] or 0) + 1
				end
			end
		end
		table.sort(curSigParts)
		local curTeamSig = table.concat(curSigParts, "|")

		-- Weakness Audit (Button 2: Always audit currently equipped inv.team)
		-- Tag Carry vs Leveling units in target team based on relative Power
		local maxTeamPwr = 0
		local teamHasHealer = false
		for _, e in ipairs(targetEntries) do
			if e.basePwr > maxTeamPwr then maxTeamPwr = e.basePwr end
			if e.isHealer then teamHasHealer = true end
		end
		local levelingCount = 0
		for _, e in ipairs(targetEntries) do
			e.isCarry = (maxTeamPwr <= 0) or (e.basePwr >= maxTeamPwr * 0.6)
			e.isLeveling = (not e.isCarry) and (not e.isHealer)
			if e.isLeveling then levelingCount += 1 end
		end

		local auditReasons = {}
		if isReanalyze then
			local curSoulGem, curAntiHeal, curAntiHeal50, curRevive, curAntiCC, curAuraHat, curSunder, curBossDmg, curShield = 0, 0, 0, 0, 0, 0, 0, 0, 0
			local emptySlots = 0
			for _, au in ipairs(auditUnits) do
				local eq = type(au.equip) == "table" and au.equip or {}
				for _, sl in ipairs({ "Weapon", "Hat", "Clothing" }) do
					local iid = eq[sl]
					local c = iid and itemById[iid] or nil
					if not c then
						emptySlots += 1
					else
						if c.flags.soulGem then curSoulGem += 1 end
						if c.flags.antiHealAny then curAntiHeal += 1 end
						if c.flags.antiHeal50 then curAntiHeal50 += 1 end
						if c.flags.revive then curRevive += 1 end
						if c.flags.antiCC then curAntiCC += 1 end
						if c.flags.sunder then curSunder += 1 end
						if c.flags.bossDmg then curBossDmg += 1 end
						if c.flags.shield then curShield += 1 end
						if sl == "Hat" and c.flags.teamAura then curAuraHat += 1 end
					end
				end
			end

			if levelingCount > 0 then table.insert(auditReasons, "ทีมมีตัวเก็บเวล " .. levelingCount .. " ตัว (Power < 60% ตัวแบก)") end
			if not teamHasHealer and (needNoDeath or isBossMode or isRaidMode) then table.insert(auditReasons, "ทีมไม่มีตัวฮีล") end
			if emptySlots > 0 then table.insert(auditReasons, "ช่องว่าง " .. emptySlots .. " ช่อง") end
			if curSoulGem > 1 then table.insert(auditReasons, "SoulGem ซ้ำ " .. curSoulGem .. " ชิ้น") end
			if curSoulGem == 0 and (needNoDeath or levelingCount > 0) and hasInBag.soulGem then table.insert(auditReasons, "ขาด SoulGem กันตาย") end
			if curAntiHeal50 == 0 and needAntiHeal and hasInBag.antiHeal50 then table.insert(auditReasons, "ขาดตัดฮีล 50%") end
			if noReviveMode and curRevive > 0 then table.insert(auditReasons, "ใส่ Revive ในด่าน NoRevive") end
			if needAntiCC and curAntiCC == 0 and hasInBag.antiCC then table.insert(auditReasons, "ขาดกัน Stun/Freeze") end
			if isBossMode and curBossDmg == 0 and curSunder >= 3 then table.insert(auditReasons, "ใส่ Sunder ซ้ำ " .. curSunder .. " ชิ้นแต่ขาดอาวุธ +80% Boss Dmg") end
			if curShield == 0 and (needNoDeath or isBossMode or levelingCount > 0) then table.insert(auditReasons, "ขาดเสื้อโล่/กัน One-Shot") end
		end

		-- Assign support/healer and leveling units first so unique team-save/buff items (RoseprismBow, SoulGem) land on them
		local assignOrder = {}
		for i, e in ipairs(targetEntries) do
			table.insert(assignOrder, { slotIdx = i, entry = e })
		end
		table.sort(assignOrder, function(a, b)
			if a.entry.isHealer ~= b.entry.isHealer then return a.entry.isHealer end
			return a.entry.basePwr > b.entry.basePwr
		end)

		local STRATEGIES = {
			{ id = "Wave30Push", label = "ดันเวฟ 30+ (HitAll + Tsunade อึด + SoulGem แยกตัว)" },
			{ id = "CarryLeveling", label = "ทีมแบกเก็บเวล (ตัวแบกดาเมจ + ตัวเวลบัฟ/กันตาย)" },
			{ id = "TankReflect", label = "ถึก + ดูดเลือด + เกราะสะท้อน + กันตาย" },
			{ id = "ManaBurst", label = "เจนมานา/เริ่มเวฟสกิลเลย (70% Mana + คืนมานา)" },
			{ id = "MaxAtkSpeed", label = "ตีเร็วสุดขีด (Max Attack Speed + Ramp + ASPD Aura)" },
			{ id = "BossMelt", label = "Boss Melt (Sunder + ซ้อน Anti-Boss +80%)" },
			{ id = "ArmorBreak", label = "เจาะเกราะ/ทะลุโล่ (Kabutowari + Zaku + Sunder)" },
			{ id = "SustainCounter", label = "Sustain & Counter (ตัดฮีล 50% + โล่/Parry/กัน One-Shot)" },
			{ id = "CritStack", label = "Full Crit/ASPD (Scissor + StarPlatinum + Godspeed)" },
			{ id = "SkillSpamCC", label = "Skill Spam & CC (ManaGain + ตีเบิ้ล/พาราไลซ์)" },
		}

		local function buildPlanForStrategy(stratId, penalizeCurSet)
			local usedItem = {}
			local teamHas = { soulGem = false, antiHeal50 = false, roseprism = false, sunderCount = 0, ponzuHat = false, psygerArmor = false, leorioCount = 0 }

			local function scoreCandidate(c, entry)
				local sc = c.mainScore * 1.15
				local f = c.flags
				local idName = tostring(c.def and c.def.Id or "")

				-- Hard Non-Stack & Mode Guards
				if f.soulGem and teamHas.soulGem then sc -= 18000 end
				if f.antiHeal50 and teamHas.antiHeal50 then sc -= 9000 end
				if f.arrowOfHope and teamHas.roseprism then sc -= 15000 end
				if noReviveMode and f.revive then sc -= 15000 end

				-- Strong penalty on currently worn repeated items when forcing a visibly different set
				if penalizeCurSet and not entry.isHealer and (curTeamDefCounts[idName] or 0) >= 2 then
					sc -= 12000
				end

				local isUnderleveled = entry.isLeveling or (entry.u.level or 1) < 200

				if c.slot == "Weapon" then
					if entry.isHealer then
						if f.arrowOfHope and not teamHas.roseprism then sc += 16000
						elseif needAntiHeal and not teamHas.antiHeal50 and f.antiHeal50 then sc += 15500
						elseif f.teamAura then sc += 11000
						elseif f.shield or f.dmgReduce then sc += 9500 end
						if c.ps == "AttackSpeed" then sc += c.pv * 60
						elseif c.ps == "HealthPct" then sc += c.pv * 45 end
					elseif stratId == "CarryLeveling" then
						if entry.isLeveling then
							-- Leveling units carry team-heal/buff/CC weapons so the Carry stays alive and hits harder
							if f.arrowOfHope and not teamHas.roseprism then sc += 17000
							elseif f.shield or f.dmgReduce then sc += 14000
							elseif f.stunOrParalyze or c.fx.DoubleStrike then sc += 13000
							elseif f.teamAura then sc += 12000
							elseif f.sunder then sc += 10000 end
							if c.ps == "AttackSpeed" then sc += c.pv * 65 end
						else
							-- Carry units get maximum damage + sustain
							if teamHas.sunderCount == 0 and f.sunder and f.crit then sc += 15500
							elseif f.killStack then sc += 15000
							elseif isBossMode and f.bossDmg then sc += 14800
							elseif f.sunder and f.crit then sc += 13500
							elseif c.fx.DoubleStrike then sc += 12000
							elseif f.lifesteal then sc += 11000 end
							if c.ps == "DamagePct" or c.ps == "AttackSpeed" or c.ps == "CritChance" then sc += c.pv * 65 end
						end
					elseif stratId == "TankReflect" then
						-- Lifesteal + Shield + Survivability weapons
						if f.arrowOfHope and not teamHas.roseprism and (entry.isLeveling or entry.isHealer) then sc += 16000
						elseif f.lifesteal and f.antiHeal50 then sc += 16500
						elseif f.lifesteal then sc += 15000
						elseif f.shield then sc += 14000
						elseif c.fx.DoubleStrike then sc += 11000
						elseif teamHas.sunderCount == 0 and f.sunder then sc += 10500 end
						if c.ps == "AttackSpeed" or c.ps == "DamagePct" then sc += c.pv * 55 end
					elseif stratId == "BossMelt" then
						if teamHas.sunderCount == 0 and f.sunder and f.crit then
							sc += 14500
						elseif f.bossDmg then
							sc += 14000
						elseif needArmorPierce and f.armorPierce then
							sc += 13500
						elseif f.sunder and f.crit then
							sc += 10500
						elseif c.fx.DoubleStrike then
							sc += 9500
						end
						if c.ps == "DamagePct" or c.ps == "AttackSpeed" then sc += c.pv * 65 end
					elseif stratId == "ArmorBreak" then
						-- Pierce shields/DR (Kabutowari) + Melt armor (ZakuHeatHawk) + 1x Sunder (ScissorBlade)
						if teamHas.sunderCount == 0 and f.sunder and f.crit then sc += 16200
						elseif f.armorPierce then sc += 16500
						elseif f.armorMelt then sc += 15800
						elseif f.bossDmg then sc += 13500
						elseif f.sunder then sc += 12000 end
						if c.ps == "AttackSpeed" or c.ps == "DamagePct" or c.ps == "CritChance" then sc += c.pv * 65 end
					elseif stratId == "CritStack" then
						if f.sunder and f.crit then sc += 15000 end
						if f.bossDmg and isBossMode then sc += 11000 end
						if c.fx.DoubleStrike then sc += 9500 end
						if isStoryFast and (f.execute or f.teamAura) then sc += 11000 end
						if c.ps == "AttackSpeed" or c.ps == "CritChance" or c.ps == "DamagePct" then sc += c.pv * 65 end
					elseif stratId == "SustainCounter" then
						if f.armorPierce and needArmorPierce then sc += 14000 end
						if f.bossDmg and isBossMode then sc += 12500 end
						if f.lifesteal then sc += 11500 end
						if f.shield then sc += 10500 end
						if c.fx.DoubleStrike then sc += 10000 end
						if teamHas.sunderCount == 0 and f.sunder then sc += 12000 end
						if needAntiHeal and not teamHas.antiHeal50 and f.antiHeal50 then sc += 12000 end
						if c.ps == "AttackSpeed" or c.ps == "DamagePct" then sc += c.pv * 55 end
					elseif stratId == "ManaBurst" then
						-- Instant wave skill / fast mana generation weapons
						if f.manaOnKill then sc += 16500
						elseif f.skillEcho then sc += 15000
						elseif c.fx.DoubleStrike then sc += 14000
						elseif teamHas.sunderCount == 0 and f.sunder then sc += 12000 end
						if c.ps == "AttackSpeed" then sc += c.pv * 80 end
					elseif stratId == "MaxAtkSpeed" then
						-- Maximum attack speed + double strike + ASPD passive weapons
						if f.ramp then sc += 16000
						elseif c.fx.DoubleStrike then sc += 15500
						elseif f.sunder and f.crit then sc += 13000
						elseif f.bossDmg then sc += 12000 end
						if c.ps == "AttackSpeed" then sc += c.pv * 140
						elseif c.ps == "DamagePct" or c.ps == "CritChance" then sc += c.pv * 45 end
					elseif stratId == "Wave30Push" then
						if teamHas.sunderCount == 0 and f.sunder and f.crit then sc += 15500
						elseif f.killStack then sc += 14800
						elseif f.sunder and f.crit then sc += 14000
						elseif f.bossDmg then sc += 13500
						elseif c.fx.DoubleStrike then sc += 11000 end
						if c.ps == "AttackSpeed" or c.ps == "DamagePct" or c.ps == "CritChance" then sc += c.pv * 60 end
					elseif stratId == "SkillSpamCC" then
						if c.fx.DoubleStrike then sc += 14500 end
						if f.mana then sc += 12500 end
						if f.skillEcho then sc += 12000 end
						if teamHas.sunderCount == 0 and f.sunder then sc += 11500 end
						if c.ps == "AttackSpeed" or c.ps == "CritChance" then sc += c.pv * 60 end
					else
						-- AutoMeta (Button 1 default): Real-time archetype-aware scoring for selected mode
						if entry.isLeveling then
							if f.arrowOfHope and not teamHas.roseprism then sc += 16500
							elseif needAntiHeal and not teamHas.antiHeal50 and f.antiHeal50 then sc += 15500
							elseif f.shield or f.dmgReduce then sc += 13500
							elseif f.stunOrParalyze or c.fx.DoubleStrike then sc += 12500
							elseif f.teamAura then sc += 12000
							elseif teamHas.sunderCount == 0 and f.sunder then sc += 10500 end
							if c.ps == "AttackSpeed" then sc += c.pv * 65 end
						elseif entry.isFrontline then
							if needAntiHeal and not teamHas.antiHeal50 and f.antiHeal50 then sc += 15000
							elseif teamHas.sunderCount == 0 and f.sunder and f.crit then sc += 14500
							elseif isBossMode and needArmorPierce and f.armorPierce then sc += 14000
							elseif f.lifesteal then sc += 13800
							elseif f.shield then sc += 13200
							elseif isBossMode and f.bossDmg then sc += 13000
							elseif c.fx.DoubleStrike then sc += 10500 end
							if c.ps == "AttackSpeed" or c.ps == "DamagePct" then sc += c.pv * 55
							elseif c.ps == "HealthPct" then sc += c.pv * 45 end
						elseif entry.usesMana then
							if f.skillEcho then sc += 14800
							elseif f.manaOnKill then sc += 14500
							elseif teamHas.sunderCount == 0 and f.sunder and f.crit then sc += 14200
							elseif isBossMode and f.bossDmg then sc += 13500
							elseif f.mana then sc += 12800
							elseif c.fx.DoubleStrike then sc += 11500 end
							if c.ps == "AttackSpeed" or c.ps == "DamagePct" or c.ps == "CritChance" then sc += c.pv * 60 end
						elseif isBossMode then
							if teamHas.sunderCount == 0 and f.sunder and f.crit then
								sc += 14800
							elseif needArmorPierce and f.armorPierce then
								sc += 14200
							elseif f.armorMelt then
								sc += 13600
							elseif f.bossDmg then
								sc += 13500
							elseif f.sunder and f.crit then
								sc += 11800
							elseif f.ramp then
								sc += 11000
							elseif c.fx.DoubleStrike then
								sc += 9800
							end
							if c.ps == "AttackSpeed" or c.ps == "DamagePct" or c.ps == "CritChance" then sc += c.pv * 60 end
						elseif isPvpMode and entry.arch == "Assassin" then
							if f.stunOrParalyze or c.fx.DoubleStrike then sc += 16800
							elseif f.sunder and f.crit then sc += 16200
							elseif f.armorPierce then sc += 15500
							elseif f.lifesteal then sc += 14500 end
							if c.ps == "DamagePct" or c.ps == "AttackSpeed" or c.ps == "CritChance" then sc += c.pv * 95 end
						elseif isPvpMode then
							if teamHas.sunderCount == 0 and f.sunder and f.crit then sc += 15500
							elseif f.armorPierce then sc += 16000
							elseif f.stunOrParalyze or c.fx.DoubleStrike then sc += 15200
							elseif f.lifesteal then sc += 14000
							elseif f.arrowOfHope and not teamHas.roseprism then sc += 13500
							elseif f.sunder and f.crit then sc += 12800
							elseif f.killStack then sc += 12000 end
							if c.ps == "AttackSpeed" or c.ps == "DamagePct" or c.ps == "CritChance" then sc += c.pv * 65 end
						else
							if teamHas.sunderCount == 0 and f.sunder and f.crit then sc += 14500
							elseif isStoryFast and (f.execute or f.teamAura) then sc += 13800
							elseif f.killStack then sc += 13500
							elseif f.sunder and f.crit then sc += 13200
							elseif f.bossDmg and not entry.hitsAll then sc += 11500
							elseif f.ramp then sc += 11000
							elseif c.fx.DoubleStrike then sc += 9800 end
							if c.ps == "AttackSpeed" or c.ps == "DamagePct" or c.ps == "CritChance" then sc += c.pv * 60 end
						end
					end
				elseif c.slot == "Hat" then
					if entry.isHealer and (stratId == "Wave30Push" or stratId == "ArmorBreak" or stratId == "AutoMeta" or stratId == "TankReflect" or stratId == "SustainCounter") then
						-- Keep Tsunade/Healer alive at range 4.5 (antiHeal50 if boss/raid needs it > antiOneShot / invincible > antiCC > healBoost > team aura)
						if needAntiHeal and not teamHas.antiHeal50 and f.antiHeal50 then sc += 17800
						elseif f.antiOneShot and f.lifesteal then sc += 17500
						elseif f.antiOneShot then sc += 16800
						elseif f.antiCC and needAntiCC then sc += 15500
						elseif f.healBoost then sc += 14000
						elseif f.speedAura and f.teamAura then sc += 12000 end
						if c.ps == "HealthPct" then sc += c.pv * 75
						elseif c.ps == "ManaGain" then sc += c.pv * 55
						elseif c.ps == "DamagePct" then sc += c.pv * 45 end
					elseif stratId == "CarryLeveling" then
						-- Stack StarPlatinumCap across team (team aura doesn't depend on unit level!), or antiOneShot on fragile leveling units if needed
						if f.speedAura and f.teamAura then sc += 15500
						elseif entry.isLeveling and f.antiOneShot then sc += 14000
						elseif f.teamAura then sc += 11500
						elseif f.lifesteal then sc += 10000 end
						if entry.isLeveling and c.ps == "HealthPct" then sc += c.pv * 60
						elseif c.ps == "DamagePct" or c.ps == "ManaGain" then sc += c.pv * 55 end
					elseif stratId == "TankReflect" then
						-- Invincible / Anti-OneShot / Lifesteal / Anti-Heal Hats
						if needAntiHeal and not teamHas.antiHeal50 and f.antiHeal50 and (entry.isHealer or entry.isLeveling) then
							sc += 17000
						elseif f.antiOneShot and f.lifesteal then
							sc += 16500
						elseif f.antiOneShot then
							sc += 15500
						elseif f.lifesteal then
							sc += 14500
						elseif f.antiCC then
							sc += 13000
						elseif f.speedAura and f.teamAura then
							sc += 10000
						end
						if c.ps == "HealthPct" then sc += c.pv * 75 end
					elseif stratId == "SustainCounter" then
						if needAntiHeal and not teamHas.antiHeal50 and f.antiHeal50 and (entry.isHealer or entry.isLeveling) then
							sc += 17000
						elseif (isUnderleveled or entry.isFrontline) and f.antiOneShot then
							sc += 15500
						elseif needAntiCC and f.antiCC then
							sc += 14000
						elseif f.speedAura and f.teamAura then
							sc += 11500
						end
					elseif stratId == "ManaBurst" then
						if not teamHas.ponzuHat and f.manaAura then sc += 17000
						elseif f.manaGain then sc += 16000
						elseif f.manaAfterSkill then sc += 15000
						elseif f.speedAura and f.teamAura then sc += 12000 end
						if c.ps == "ManaGain" then sc += c.pv * 120 end
					elseif stratId == "MaxAtkSpeed" then
						if f.speedAura and f.teamAura then sc += 17000
						elseif f.aspdBoost then sc += 15500
						elseif f.teamAura then sc += 11000 end
						if c.ps == "DamagePct" or c.ps == "ManaGain" then sc += c.pv * 55 end
					elseif stratId == "CritStack" then
						if f.speedAura and f.crit then sc += 17500
						elseif f.speedAura and f.teamAura then sc += 15500
						elseif f.crit then sc += 13000
						elseif f.teamAura then sc += 9500 end
						if c.ps == "DamagePct" or c.ps == "ManaGain" then sc += c.pv * 55 end
					elseif stratId == "SkillSpamCC" then
						if entry.isHealer and f.healBoost then
							sc += 16000
						elseif f.mana and f.teamAura then
							sc += 14500
						elseif f.mana then
							sc += 12500
						elseif f.speedAura and f.teamAura then
							sc += 11500
						end
						if c.ps == "ManaGain" then sc += c.pv * 80 end
					else
						if stratId == "Wave30Push" and not teamHas.ponzuHat and f.manaAura then
							sc += 16500
						elseif stratId == "Wave30Push" and teamHas.leorioCount < 2 and f.healBoost then
							sc += 15500
						elseif stratId == "AutoMeta" and entry.isLeveling then
							if f.speedAura and f.teamAura then sc += 15500
							elseif f.antiOneShot then sc += 14500
							elseif f.teamAura then sc += 12000 end
						elseif stratId == "AutoMeta" and entry.isFrontline then
							if f.antiOneShot and f.lifesteal then sc += 16000
							elseif f.antiOneShot then sc += 15000
							elseif needAntiCC and f.antiCC then sc += 14500
							elseif f.lifesteal then sc += 13500
							elseif f.speedAura and f.teamAura then sc += 12500 end
						elseif stratId == "AutoMeta" and entry.usesMana then
							if not teamHas.ponzuHat and f.manaAura then sc += 16200
							elseif f.manaGain then sc += 15000
							elseif f.manaAfterSkill then sc += 14500
							elseif f.speedAura and f.teamAura then sc += 13500 end
						elseif isPvpMode and entry.arch == "Assassin" then
							if f.antiOneShot and f.crit then sc += 17200
							elseif f.speedAura and f.crit then sc += 16500
							elseif f.antiOneShot then sc += 15500 end
							if c.ps == "DamagePct" then sc += c.pv * 110
							elseif c.ps == "ManaGain" or c.ps == "HealthPct" then sc += c.pv * 60 end
						elseif isPvpMode and (entry.isFrontline or not entry.isHealer) then
							if not teamHas.antiHeal50 and f.antiHeal50 then sc += 16200
							elseif f.antiOneShot then sc += 16800
							elseif needAntiCC and f.antiCC then sc += 15000
							elseif f.speedAura and f.crit then sc += 14500
							elseif f.lifesteal then sc += 13500 end
							if c.ps == "HealthPct" then sc += c.pv * 75
							elseif c.ps == "DamagePct" or c.ps == "ManaGain" then sc += c.pv * 55 end
						elseif isPvpMode and not teamHas.antiHeal50 and f.antiHeal50 then
							sc += 16500
						elseif isPvpMode and f.antiOneShot then
							sc += 16000
						elseif needAntiCC and f.antiCC then
							sc += 15000
						elseif f.speedAura and f.crit then
							sc += 15500
						elseif f.speedAura and f.teamAura then
							sc += 14500
						elseif f.crit then
							sc += 12000
						elseif f.teamAura then
							sc += 9500
						end
						if (entry.usesMana or entry.isHealer) and c.ps == "ManaGain" then sc += c.pv * 65
						elseif (entry.isFrontline or entry.isLeveling) and c.ps == "HealthPct" then sc += c.pv * 55
						elseif c.ps == "DamagePct" then sc += c.pv * 50
						elseif c.ps == "HealthPct" then sc += c.pv * 35 end
					end
				elseif c.slot == "Clothing" then
					-- Move SoulGem (MoonpetalBattleDress) OFF the Healer onto a leveling/secondary unit so Healer can wear real armor/shield/parry
					if (needNoDeath or stratId == "Wave30Push" or stratId == "CarryLeveling" or stratId == "TankReflect") and not teamHas.soulGem and f.soulGem and (not entry.isHealer or #targetEntries == 1) then
						sc += 18000
					elseif entry.isHealer and (stratId == "Wave30Push" or stratId == "ArmorBreak" or stratId == "AutoMeta" or stratId == "TankReflect" or stratId == "SustainCounter") then
						-- Healer frontline survivability: Shield+Regen (Amestris) / Parry (Wraith) / Revive (Saber)
						if f.shield and f.regen then sc += 17200
						elseif f.parry then sc += 16800
						elseif f.revive and not noReviveMode then sc += 15500
						elseif f.dmgReduce then sc += 14000 end
						if c.ps == "HealthPct" or c.ps == "Armor" or c.ps == "Dodge" then sc += c.pv * 75 end
					elseif stratId == "CarryLeveling" then
						if entry.isLeveling then
							if f.teamDeathBuff then sc += 16000
							elseif f.parry or f.shield then sc += 15000
							elseif f.teamAura then sc += 14000
							elseif f.reflect or f.dmgReduce then sc += 12500 end
							if c.ps == "HealthPct" or c.ps == "Armor" or c.ps == "Dodge" then sc += c.pv * 65 end
						else
							if f.ramp and f.dodge then sc += 14500
							elseif f.shield or f.parry then sc += 12500
							elseif f.reflect then sc += 10500 end
							if c.ps == "HealthPct" or c.ps == "Armor" or c.ps == "Dodge" then sc += c.pv * 50 end
						end
					elseif stratId == "TankReflect" then
						-- Reflect + Parry + Shield + Revive + Damage Reduction
						if f.reflect and (f.dmgReduce or f.antiCC or f.regen) then sc += 16500
						elseif f.reflect then sc += 15500
						elseif f.parry then sc += 15000
						elseif f.shield and f.regen then sc += 14800
						elseif f.revive and not noReviveMode then sc += 14000
						elseif f.dmgReduce then sc += 13000 end
						if c.ps == "Armor" or c.ps == "HealthPct" or c.ps == "Dodge" then sc += c.pv * 75 end
					elseif stratId == "SustainCounter" then
						if f.parry or f.shield then
							sc += 15000
						elseif f.teamAura then
							sc += 13500
						elseif f.reflect then
							sc += 12500
						elseif f.ramp and f.dodge then
							sc += 9500
						end
						if c.ps == "HealthPct" or c.ps == "Armor" or c.ps == "Dodge" then sc += c.pv * 65 end
					elseif stratId == "ManaBurst" then
						-- Mana Veil (start floor with 30% mana) or Okabe (instant 100% mana on ally death)
						if f.manaStart then sc += 17500
						elseif f.manaOnKill then sc += 15500
						elseif f.manaVeil then sc += 14500
						elseif f.ramp and f.dodge then sc += 10500 end
						if c.ps == "HealthPct" or c.ps == "Dodge" or c.ps == "Armor" then sc += c.pv * 50 end
					elseif stratId == "MaxAtkSpeed" then
						-- GodspeedTop (+100% ASPD Ramp + 30% Dodge)
						if f.ramp then sc += 17500
						elseif f.dodge then sc += 12500
						elseif f.shield then sc += 10000 end
						if c.ps == "Dodge" or c.ps == "HealthPct" or c.ps == "Armor" then sc += c.pv * 55 end
					elseif stratId == "CritStack" then
						if f.ramp and f.dodge then sc += 17500
						elseif f.dodge then sc += 12500
						elseif f.shield then sc += 9500 end
						if c.ps == "Dodge" or c.ps == "HealthPct" or c.ps == "Armor" then sc += c.pv * 55 end
					elseif stratId == "SkillSpamCC" then
						if f.manaVeil or f.shield then
							sc += 13500
						elseif f.ramp and f.dodge then
							sc += 11000
						end
					else
						if stratId == "Wave30Push" and not teamHas.psygerArmor and f.dmgReduce and f.regen and (c.def and c.def.Id == "Psyger0WhiteArmor" or f.teamAura) then
							sc += 16500
						elseif stratId == "AutoMeta" and entry.isLeveling then
							if f.teamDeathBuff then sc += 16000
							elseif f.parry or f.shield then sc += 15000
							elseif f.teamAura then sc += 14000
							elseif f.reflect or f.dmgReduce then sc += 12500 end
						elseif stratId == "AutoMeta" and entry.isFrontline then
							if f.shield and f.regen then sc += 15800
							elseif f.parry then sc += 15200
							elseif f.reflect then sc += 14500
							elseif f.revive and not noReviveMode then sc += 14000
							elseif f.dmgReduce then sc += 13500
							elseif f.ramp and f.dodge then sc += 11500 end
						elseif stratId == "AutoMeta" and entry.usesMana then
							if f.manaStart then sc += 16200
							elseif f.manaVeil then sc += 15000
							elseif f.shield then sc += 12500
							elseif f.ramp and f.dodge then sc += 11500 end
						elseif isPvpMode and entry.arch == "Assassin" then
							if f.ramp and f.dodge then sc += 17200
							elseif f.revive and not noReviveMode then sc += 16200
							elseif f.parry then sc += 15600 end
							if c.ps == "Dodge" or c.ps == "HealthPct" or c.ps == "Armor" then sc += c.pv * 75 end
						elseif isPvpMode then
							if not teamHas.soulGem and f.soulGem and not entry.isHealer then sc += 17500
							elseif f.revive and not noReviveMode then sc += 16600
							elseif f.antiOneShot and f.reflect then sc += 16200
							elseif f.parry then sc += 15800
							elseif f.dmgReduce and f.teamAura then sc += 15400
							elseif f.ramp and f.dodge then sc += 14800
							elseif f.dmgReduce then sc += 14000 end
							if c.ps == "HealthPct" or c.ps == "Armor" or c.ps == "Dodge" then sc += c.pv * 70 end
						elseif f.ramp and f.dodge then
							sc += 14800
						elseif f.parry then
							sc += 12200
						elseif f.shield then
							sc += 11000
						elseif f.revive and not noReviveMode then
							sc += 10200
						elseif f.dodge then
							sc += 9000
						end
						if (entry.isFrontline or entry.isLeveling) and (c.ps == "HealthPct" or c.ps == "Armor" or c.ps == "Dodge") then sc += c.pv * 65
						elseif c.ps == "HealthPct" or c.ps == "Armor" or c.ps == "Dodge" then sc += c.pv * 45 end
					end
				end
				return sc
			end

			local function pickBest(slot, entry)
				local best, bestSc = nil, -1e9
				for _, cand in ipairs(bySlot[slot]) do
					if not usedItem[cand.it.id] then
						local sc = scoreCandidate(cand, entry)
						if sc > bestSc then
							bestSc = sc
							best = cand
						end
					end
				end
				if best then
					usedItem[best.it.id] = true
					if best.flags.soulGem then teamHas.soulGem = true end
					if best.flags.antiHeal50 then teamHas.antiHeal50 = true end
					if best.flags.arrowOfHope then teamHas.roseprism = true end
					if best.flags.sunder then teamHas.sunderCount += 1 end
					if best.flags.manaAura then teamHas.ponzuHat = true end
					if best.flags.healBoost then teamHas.leorioCount += 1 end
					if best.def and best.def.Id == "Psyger0WhiteArmor" then teamHas.psygerArmor = true end
				end
				return best
			end

			local builtPlan = {}
			local sigParts = {}
			for _, item in ipairs(assignOrder) do
				local w = pickBest("Weapon", item.entry)
				local h = pickBest("Hat", item.entry)
				local c = pickBest("Clothing", item.entry)
				builtPlan[item.slotIdx] = {
					entry = item.entry,
					Weapon = w and w.it.id or nil,
					Hat = h and h.it.id or nil,
					Clothing = c and c.it.id or nil,
					names = {
						w and w.def.Name or "-",
						h and h.def.Name or "-",
						c and c.def.Name or "-",
					},
				}
				table.insert(sigParts, item.entry.u.id .. ":" .. tostring(w and w.it.id) .. "," .. tostring(h and h.it.id) .. "," .. tostring(c and c.it.id))
			end
			table.sort(sigParts)
			return builtPlan, table.concat(sigParts, "|")
		end

		local selectedPreset = tostring(Core.Flags.SmartGearPreset or "AutoMeta")
		local plan, newSig, chosenStratLabel = nil, "", selectedPreset
		if not isReanalyze then
			for _, st in ipairs(STRATEGIES) do
				if st.id == selectedPreset then chosenStratLabel = st.label; break end
			end
			if selectedPreset == "AutoMeta" then chosenStratLabel = "Auto Meta (" .. mode .. ")" end
			plan, newSig = buildPlanForStrategy(selectedPreset, false)
		else
			-- Try up to #STRATEGIES with strong penalty when needed to guarantee a visibly different loadout
			for stepOffset = 0, #STRATEGIES - 1 do
				local idx = ((stState.attempt - 1 + stepOffset) % #STRATEGIES) + 1
				local strat = STRATEGIES[idx]
				local usePenalty = (stepOffset >= 1) or (strat.id == "TankReflect") or (strat.id == "SustainCounter") or (strat.id == "SkillSpamCC")
				local candPlan, candSig = buildPlanForStrategy(strat.id, usePenalty)
				plan, newSig, chosenStratLabel = candPlan, candSig, strat.label
				if candSig ~= curTeamSig then
					stState.attempt = idx
					break
				end
			end
			if #auditReasons > 0 then
				logAction("SMART", "🔍 วิเคราะห์ชุดเดิม: " .. table.concat(auditReasons, " | ") .. " → สลับเป็น: " .. chosenStratLabel, true)
			else
				logAction("SMART", "🔍 สลับกลยุทธ์ทดสอบชุดใหม่: " .. chosenStratLabel, true)
			end
		end
		stState.lastSignature = newSig

		-- Diff-Based Equip: build current item->owner map across all units to unequip only conflicts
		local itemOwner = {}
		for _, u in pairs(inv.units) do
			if type(u) == "table" and u.id and type(u.equip) == "table" then
				for _, sl in ipairs({ "Weapon", "Hat", "Clothing" }) do
					local iid = u.equip[sl]
					if iid then itemOwner[iid] = { uid = u.id, slot = sl } end
				end
			end
		end

		local equipCount = 0
		for i = 1, #targetEntries do
			local p = plan[i]
			if p then
				local uid = p.entry.u.id
				for _, sl in ipairs({ "Weapon", "Hat", "Clothing" }) do
					local wantId = p[sl]
					if wantId then
						local curOwn = itemOwner[wantId]
						if curOwn and (curOwn.uid ~= uid or curOwn.slot ~= sl) then
							Net.Invoke(equipRem, curOwn.uid, curOwn.slot, nil)
							itemOwner[wantId] = nil
							if unitById[curOwn.uid] and type(unitById[curOwn.uid].equip) == "table" then
								unitById[curOwn.uid].equip[curOwn.slot] = nil
							end
							task.wait(0.03)
						end
					end
				end
			end
		end

		local curTeamSlots = {}
		local uidToSlot = {}
		for k, t in pairs(inv.team or {}) do
			local idx = tonumber(k)
			local uid = type(t) == "table" and t.id or t
			if idx and uid then
				curTeamSlots[idx] = uid
				uidToSlot[uid] = idx
			end
		end

		local failCount = 0
		if scope == "TeamAndGear" and setSlotRem then
			-- Clear any slot whose unit is moving to a different slot first to prevent duplicate-slot rejection
			for i = 1, #targetEntries do
				local p = plan[i]
				if p then
					local uid = p.entry.u.id
					local oldSlot = uidToSlot[uid]
					if oldSlot and oldSlot ~= i then
						Net.Invoke(setSlotRem, oldSlot, nil)
						curTeamSlots[oldSlot] = nil
						uidToSlot[uid] = nil
						task.wait(0.04)
					end
				end
			end
		end

		local summary = {}
		for i = 1, #targetEntries do
			local p = plan[i]
			if p then
				local uid = p.entry.u.id
				if scope == "TeamAndGear" and setSlotRem and curTeamSlots[i] ~= uid then
					local okSlot, resSlot = Net.Invoke(setSlotRem, i, uid)
					if okSlot and resSlot ~= false then
						curTeamSlots[i] = uid
					else
						failCount += 1
					end
					task.wait(0.05)
				end
				if type(p.entry.u.equip) ~= "table" then p.entry.u.equip = {} end
				local curEq = p.entry.u.equip
				for _, sl in ipairs({ "Weapon", "Hat", "Clothing" }) do
					local wantId = p[sl]
					if wantId and curEq[sl] ~= wantId then
						local okEq, resEq = Net.Invoke(equipRem, uid, sl, wantId)
						if okEq and resEq ~= false then
							equipCount += 1
							curEq[sl] = wantId
						else
							failCount += 1
						end
						task.wait(0.04)
					end
				end
				table.insert(summary, p.entry.u.name .. "[" .. p.names[1] .. "]")
			end
		end

		if (equipCount > 0 or scope == "TeamAndGear") and req then
			pcall(function() req:FireServer() end)
		end

		if failCount > 0 then
			local warnMsg = "⚠️ [" .. (isReanalyze and chosenStratLabel or mode) .. "] ใส่สำเร็จ " .. equipCount .. " ชิ้น / ล้มเหลว " .. failCount .. " ชิ้น (เกมอาจล็อกระหว่างสู้หรือคูลดาวน์)"
			setStatus(warnMsg, false)
		else
			local statusMsg = (isReanalyze and ("✅ [" .. chosenStratLabel .. "] ") or ("✅ [" .. mode .. "] "))
				.. "เปลี่ยน " .. equipCount .. " ชิ้น: " .. table.concat(summary, ", ")
			setStatus(statusMsg, true)
		end
	end

	function Loops.AutoTravelBossTick()
		if os.clock() - Loops.lastTravelAt < 5 then return end
		if Helpers.IsBossPlace() then return end
		if LocalPlayer:GetAttribute("BossLocked") == true or LocalPlayer:GetAttribute("InBattle") == true then return end
		local lobby = Workspace:FindFirstChild("Lobby")
		local areas = lobby and lobby:FindFirstChild("Areas")
		if not areas then return end
		for _, areaName in ipairs({ "Boss", "Bosses", "BossBattles", "Boss Battles" }) do
			if areas:FindFirstChild(areaName) then
				Loops.lastTravelAt = os.clock()
				if Helpers.TriggerAreaPrompt(areaName, "BossTravelPrompt") or Helpers.TriggerAreaPrompt(areaName, "RaidTravelPrompt") or Helpers.TriggerAreaPrompt(areaName, nil) then
					logAction("BOSS", "วาร์ปเข้าโซน Boss Battles อัตโนมัติ", true)
				end
				return
			end
		end
	end

	function Loops.StartAutoTravelBoss()
		if Core.Flags.AutoTravelBoss then
			Core:Loop("AutoTravelBoss", "AutoTravelBoss", 1.5, Loops.AutoTravelBossTick)
		end
	end

	function Loops.ApplyBossSetup(state)
		if Loops.bossSetupBusy then return end
		local raidQueue = Net.Remote("RaidQueue")
		if not (raidQueue and raidQueue:IsA("RemoteEvent") and type(state) == "table" and state.leader) then return end
		if LocalPlayer:GetAttribute("InRaid") == true or LocalPlayer:GetAttribute("InBattle") == true then return end
		Loops.bossSetupBusy = true
		local function stillBuilding()
			if not (Core._alive and Core.Flags.AutoBoss and Helpers.IsBossPlace()) then return false end
			if LocalPlayer:GetAttribute("InRaid") == true or LocalPlayer:GetAttribute("InBattle") == true then return false end
			local cur = Helpers.RaidQueueState
			return type(cur) == "table" and cur.leader and cur.state == "building"
		end
		pcall(function()
			local diff = tostring(Core.Flags.BossDifficulty or "Easy")
			local size = math.clamp(math.floor(tonumber(Core.Flags.BossPartySize) or 4), 1, 4)
			local friends = Core.Flags.BossFriendsOnly == true
			task.wait(0.6)
			if not stillBuilding() then return end
			local cur = Helpers.RaidQueueState or state
			if cur.difficulty ~= diff then
				pcall(function() raidQueue:FireServer("Difficulty", diff) end)
				task.wait(0.35)
				if not stillBuilding() then return end
			end
			cur = Helpers.RaidQueueState or cur
			if tonumber(cur.size) ~= size then
				pcall(function() raidQueue:FireServer("Size", size) end)
				task.wait(0.35)
				if not stillBuilding() then return end
			end
			cur = Helpers.RaidQueueState or cur
			if (cur.friendsOnly == true) ~= friends then
				pcall(function() raidQueue:FireServer("Friends") end)
				task.wait(0.35)
				if not stillBuilding() then return end
			end
			task.wait(0.5)
			if not stillBuilding() then return end
			Loops.lastBossAt = os.clock()
			pcall(function() raidQueue:FireServer("Play") end)
			logAction("BOSS", string.format("ตั้งค่าคิว Boss (%s | %d คน) และกด Play", diff, size), true)
		end)
		Loops.bossSetupBusy = false
	end

	function Loops.ResetBossReplayState()
		Loops.bossEndScreenAt = 0
		Loops.bossRevealAt = 0
		Loops.bossReplayMine = false
		Loops.bossReplayState = nil
		Loops.bossReplaySentAt = 0
		Loops.bossReplayTries = 0
	end

	function Loops.TryBossReplay(fromEvent: boolean?): boolean
		if not (Core.Flags.AutoBossReplay and Helpers.IsBossPlace()) then return false end
		local now = os.clock()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		local reveal = results and results:FindFirstChild("Reveal")
		local endScreen = results and results:FindFirstChild("EndScreen")
		local endVisible = endScreen and endScreen:IsA("GuiObject") and endScreen.Visible

		if reveal and reveal:IsA("GuiObject") and reveal.Visible and not endVisible then
			if Loops.bossRevealAt == 0 then
				Loops.bossRevealAt = now
			end
			if now - Loops.bossRevealAt >= 0.15 then
				if firesignal and reveal:IsA("GuiButton") then
					pcall(firesignal, reveal.Activated)
				end
				if now - Loops.bossRevealAt >= 0.3 and reveal.Visible then
					pcall(function() reveal.Visible = false end)
				end
			end
			return true
		else
			Loops.bossRevealAt = 0
		end

		if not endVisible then
			Loops.ResetBossReplayState()
			return false
		end

		-- กด READY แล้ว (เซิร์ฟยืนยัน mine) -> ห้ามกดซ้ำ
		if Loops.bossReplayMine then return true end

		local replayBtn = nil
		local left = endScreen:FindFirstChild("Left")
		local buttons = left and left:FindFirstChild("Buttons")
		local btn = buttons and buttons:FindFirstChild("Replay")
		if btn and btn:IsA("GuiButton") and btn.Visible then
			replayBtn = btn
			local title = btn:FindFirstChild("Title")
			if title and title:IsA("TextLabel") then
				-- ยืนยัน READY จากข้อความปุ่มเฉพาะหลังส่งคำสั่งในรอบนี้แล้ว ป้องกันข้อความค้างจากรอบก่อน
				local txt = tostring(title.Text or ""):upper()
				if Loops.bossReplaySentAt > 0 and txt:sub(1, 5) == "READY" then
					Loops.bossReplayMine = true
					return true
				end
			end
		end

		if Loops.bossEndScreenAt == 0 then
			Loops.bossEndScreenAt = now
		end
		if Loops.bossReplaySentAt > 0 and (now - Loops.bossReplaySentAt < 0.7) then return true end
		local tries = tonumber(Loops.bossReplayTries) or 0
		if tries >= 12 then return true end

		local raidQueue = Net.Remote("RaidQueue") or Net.Remote("BossQueue")
		if raidQueue and raidQueue:IsA("RemoteEvent") then
			Loops.bossReplayTries = tries + 1
			Loops.bossReplaySentAt = now
			Loops.lastBossAt = now
			if Loops.bossReplayState == nil then
				pcall(function() raidQueue:FireServer("ResultsOpen") end)
			end
			pcall(function() raidQueue:FireServer("Again") end)
			logAction("BOSS", string.format("กด READY สู้บอสซ้ำทันที (Again) #%d", tries + 1), true)
			return true
		elseif replayBtn and firesignal then
			Loops.bossReplayTries = tries + 1
			Loops.bossReplaySentAt = now
			Loops.lastBossAt = now
			pcall(firesignal, replayBtn.Activated)
			logAction("BOSS", string.format("กดปุ่ม READY สู้บอสซ้ำทันที (UI) #%d", tries + 1), true)
			return true
		else
			local battleReq = Net.Remote("BattleRequest")
			if battleReq then
				Loops.bossReplayTries = tries + 1
				Loops.bossReplaySentAt = now
				Loops.lastBossAt = now
				local ok, res = Net.Invoke(battleReq, "Replay")
				logAction("BOSS", ok and res ~= false and "ส่งคำสั่งสู้บอสซ้ำ (BattleRequest)" or "ส่งคำสั่งสู้บอสซ้ำไม่สำเร็จ", ok and res ~= false)
				return true
			end
		end
		return false
	end

	function Loops.AutoBossTick()
		if not Helpers.IsBossPlace() then return end
		if Loops.bossSetupBusy then return end
		local now = os.clock()
		local raidQueue = Net.Remote("RaidQueue") or Net.Remote("BossQueue")
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local results = pg and pg:FindFirstChild("Results")
		local reveal = results and results:FindFirstChild("Reveal")
		local endScreen = results and results:FindFirstChild("EndScreen")
		local endVisible = endScreen and endScreen:IsA("GuiObject") and endScreen.Visible
		local revealVisible = reveal and reveal:IsA("GuiObject") and reveal.Visible
		if endVisible or revealVisible then
			if Core.Flags.AutoBossReplay then
				Loops.TryBossReplay(false)
				return
			end
			if endVisible then
				if Loops.bossEndScreenAt == 0 then
					Loops.bossEndScreenAt = now
					return
				end
				if now - Loops.bossEndScreenAt < 1.8 or now - Loops.lastBossAt < 3.5 then return end
				if Core.Flags.AutoBossReturn and raidQueue and raidQueue:IsA("RemoteEvent") then
					Loops.lastBossAt = now
					pcall(function() raidQueue:FireServer("Return") end)
					logAction("BOSS", "ออกจากบอสกลับล็อบบี้ (Return)", true)
				end
			end
			return
		else
			Loops.ResetBossReplayState()
		end

		if LocalPlayer:GetAttribute("InRaid") == true or LocalPlayer:GetAttribute("InBattle") == true then
			Helpers.RaidQueueState = nil
			Loops.bossQueueState = nil
			Loops.bossStartSentAt = 0
			Loops.ResetBossReplayState()
			return
		end
		if now - Loops.lastBossAt < 3.5 then return end

		local qState = Helpers.RaidQueueState
		if type(qState) == "table" then
			if qState.leader then
				if qState.state == "building" then
					if now - Loops.bossQueueStateAt < 1.0 then return end
					Loops.lastBossAt = now
					Loops.ApplyBossSetup(qState)
					return
				elseif qState.state == "queued" then
					if Core.Flags.BossStartNow and raidQueue and raidQueue:IsA("RemoteEvent") then
						if now - Loops.bossQueueStateAt < 1.8 then return end
						if Loops.bossStartSentAt < Loops.bossQueueStateAt or (now - Loops.bossStartSentAt >= 5) then
							Loops.lastBossAt = now
							Loops.bossStartSentAt = now
							pcall(function() raidQueue:FireServer("StartNow") end)
							logAction("BOSS", "กดเริ่มสู้บอสทันที (StartNow)", true)
						end
					end
					return
				end
			end
			return
		end

		local lobby = Workspace:FindFirstChild("Lobby")
		local queues = lobby and lobby:FindFirstChild("Queues")
		if not (queues and Helpers.IsAlive()) then return end
		local root = Helpers.GetRoot()
		if not root then return end
		for _, pad in ipairs(queues:GetChildren()) do
			local blocked = pad:GetAttribute("Blocked") == true
			local leaderId = pad:GetAttribute("LeaderId")
			if not blocked or leaderId == LocalPlayer.UserId then
				local hitbox = pad:FindFirstChild("Hitbox") or pad:FindFirstChildWhichIsA("BasePart")
				if hitbox and hitbox:IsA("BasePart") then
					Loops.lastBossAt = now
					root.CFrame = hitbox.CFrame + Vector3.new(0, 3, 0)
					logAction("BOSS", "เข้าแท่นคิว Boss: " .. pad.Name, true)
					return
				end
			end
		end
	end

	function Loops.StartAutoBoss()
		if Core.Flags.AutoBoss then
			Core:Loop("AutoBoss", "AutoBoss", 1.0, Loops.AutoBossTick)
		end
	end

	function Loops.AutoBossReplayTick()
		Loops.TryBossReplay(false)
	end

	function Loops.StartAutoBossReplay()
		if Core.Flags.AutoBossReplay then
			Loops.ResetBossReplayState()
			Core:Loop("AutoBossReplay", "AutoBossReplay", 0.3, Loops.AutoBossReplayTick)
		end
	end

	function Loops.AutoBuyBossShopTick()
		if not Helpers.IsBossPlace() then return end
		if os.clock() - Loops.lastBossShopAt < 3 then return end
		local raidShop = Net.Remote("RaidShop")
		if not (raidShop and raidShop:IsA("RemoteFunction")) then return end
		local cash = Helpers.GetCash()
		if cash <= 0 then return end
		Loops.lastBossShopAt = os.clock()
		local okC, okRes, catalog = Net.Invoke(raidShop, "Catalog")
		local items = (okC and okRes and type(catalog) == "table") and (type(catalog.offers) == "table" and catalog.offers or catalog) or nil
		if not items then
			local cfg = Helpers.GetBossConfig()
			items = cfg and cfg.Merchant
		end
		if type(items) ~= "table" then return end
		local target = tostring(Core.Flags.BossShopTarget or "All")
		for _, item in ipairs(items) do
			if type(item) == "table" and item.id then
				local matchTarget = (target == "All") or (tostring(item.id) == target)
				local price = tonumber(item.price) or math.huge
				local stock = item.stock or item.remaining
				local inStock = (stock == nil) or (tonumber(stock) or 0) > 0
				if matchTarget and inStock and cash >= price then
					local okB, resB, errB = Net.Invoke(raidShop, "Buy", item.id, 1)
					if okB and resB ~= false then
						cash -= price
						logAction("BOSSSHOP", string.format("ซื้อ %s (-¥%s)", tostring(item.ref or item.id), Helpers.Format(price)), true)
					elseif errB then
						logAction("BOSSSHOP", "ซื้อไม่สำเร็จ: " .. tostring(errB), false)
					end
				end
			end
		end
	end

	function Loops.StartAutoBuyBossShop()
		if Core.Flags.AutoBuyBossShop then
			Core:Loop("AutoBuyBossShop", "AutoBuyBossShop", 1.5, Loops.AutoBuyBossShopTick)
		end
	end

	function Loops.AutoAscendTick()
		if os.clock() - Loops.lastAscendAt < 4 then return end
		local inv = Helpers.Inventory
		if type(inv) ~= "table" or type(inv.units) ~= "table" then
			Loops.RequestSkillSync()
			return
		end
		local ascCfg = Helpers.GetAscensionConfig()
		local ascendRemote = Net.Remote("AscendUnit")
		if not (ascCfg and type(ascCfg.Paths) == "table" and ascendRemote and ascendRemote:IsA("RemoteFunction")) then return end

		local pathByFrom = {}
		for _, p in ipairs(ascCfg.Paths) do
			if type(p) == "table" and p.From and p.To then
				pathByFrom[tostring(p.From)] = p
			end
		end
		local reqStars = tonumber(ascCfg.RequiredStars) or 5
		local baseMats = type(ascCfg.Materials) == "table" and ascCfg.Materials or {}
		local cash = Helpers.GetCash()

		for _, unit in pairs(inv.units) do
			if type(unit) == "table" and unit.id and unit.name then
				local path = pathByFrom[tostring(unit.name)]
				if path and (tonumber(unit.stars) or 0) >= reqStars then
					local needCoins = tonumber(path.Coins) or 0
					local okCost = cash >= needCoins
					if okCost and path.Item then
						local have = Helpers.FindItemCount(inv, tostring(path.Item))
						if have < (tonumber(path.Count) or 1) then okCost = false end
					end
					if okCost then
						for _, m in ipairs(baseMats) do
							if type(m) == "table" and m.Id then
								if Helpers.FindItemCount(inv, tostring(m.Id)) < (tonumber(m.Count) or 1) then
									okCost = false
									break
								end
							end
						end
					end
					if okCost then
						Loops.lastAscendAt = os.clock()
						local okA, resA, errA = Net.Invoke(ascendRemote, unit.id)
						if okA and resA ~= false then
							logAction("ASCEND", string.format("Ascend สำเร็จ: %s -> %s", tostring(unit.name), tostring(path.To)), true)
							Loops.RequestSkillSync()
						else
							logAction("ASCEND", string.format("Ascend %s ไม่สำเร็จ: %s", tostring(unit.name), tostring(errA or resA)), false)
						end
						return
					end
				end
			end
		end
	end

	function Loops.StartAutoAscend()
		if Core.Flags.AutoAscendUnit then
			if type(Helpers.Inventory) ~= "table" then Loops.RequestSkillSync() end
			Core:Loop("AutoAscendUnit", "AutoAscendUnit", 2.0, Loops.AutoAscendTick)
		end
	end

	function Loops.SellTrashUnits(maxRarity: string?, silentIfEmpty: boolean?)
		local inv = Helpers.Inventory
		if type(inv) ~= "table" or type(inv.units) ~= "table" then
			Loops.RequestSkillSync()
			if not silentIfEmpty then
				logAction("SELL", "กำลังซิงค์ข้อมูลคลังตัวละคร ลองใหม่อีกครั้ง", false)
			end
			return 0, 0
		end
		if #Helpers.RarityOrder == 0 then Helpers.RefreshRaritiesAndAscension() end
		local rarityRank = {}
		for i, r in ipairs(Helpers.RarityOrder) do
			rarityRank[r] = i
		end
		local targetRarity = tostring(maxRarity or Core.Flags.SellUnitMaxRarity or "Epic")
		local maxRank = rarityRank[targetRarity]
		if not maxRank then
			if not silentIfEmpty then
				logAction("SELL", "ไม่พบระดับความหายาก: " .. targetRarity, false)
			end
			return 0, 0
		end

		local teamIds = {}
		if type(inv.team) == "table" then
			for _, t in pairs(inv.team) do
				if type(t) == "table" and t.id then
					teamIds[t.id] = true
				end
			end
		end

		local batch = {}
		for _, unit in pairs(inv.units) do
			if type(unit) == "table" and unit.id and unit.name then
				if unit.locked ~= true and unit.placed ~= true and not teamIds[unit.id] then
					local rarity = Helpers.GetUnitRarity(unit)
					local rank = rarityRank[rarity]
					if rank and rank <= maxRank then
						table.insert(batch, { kind = "Unit", id = unit.id, count = 1 })
					end
				end
			end
		end

		if #batch == 0 then
			if not silentIfEmpty then
				logAction("SELL", string.format("ไม่พบตัวละครระดับ %s ลงมาที่ขายได้", targetRarity), true)
			end
			return 0, 0
		end

		local sellItemsRemote = Net.Remote("SellItems")
		local sellItemRemote = Net.Remote("SellItem")
		local totalSold, totalCoins = 0, 0

		if sellItemsRemote and sellItemsRemote:IsA("RemoteFunction") then
			for i = 1, #batch, 300 do
				if not Core._alive then break end
				if i > 1 then task.wait(0.2) end
				local chunk = table.move(batch, i, math.min(i + 299, #batch), 1, {})
				local okS, resS = Net.Invoke(sellItemsRemote, chunk)
				if okS and type(resS) == "table" then
					totalSold += tonumber(resS.sold) or #chunk
					totalCoins += tonumber(resS.coins) or 0
				elseif not okS then
					logAction("SELL", "ขายตัวละครล้มเหลว: " .. tostring(resS), false)
					break
				end
			end
		elseif sellItemRemote and sellItemRemote:IsA("RemoteFunction") then
			for _, entry in ipairs(batch) do
				if not Core._alive then break end
				local okS, resS = Net.Invoke(sellItemRemote, entry.kind, entry.id, entry.count)
				if okS and type(resS) == "number" then
					totalSold += 1
					totalCoins += resS
				end
			end
		else
			logAction("SELL", "ไม่พบ Remote สำหรับขายตัวละคร (SellItems/SellItem)", false)
			return 0, 0
		end

		if totalSold > 0 then
			Stats.soldUnits += totalSold
			logAction("SELL", string.format("ขายตัวละครระดับ %s ลงมาสำเร็จ %d ตัว (+%s coins)", targetRarity, totalSold, Helpers.Format(math.floor(totalCoins + 0.5))), true)
			Loops.RequestSkillSync()
		elseif not silentIfEmpty then
			logAction("SELL", string.format("ไม่สามารถขายตัวละครระดับ %s ลงมาได้", targetRarity), false)
		end
		return totalSold, totalCoins
	end

	function Loops.AutoSellUnitsTick()
		if os.clock() - Loops.lastSellAt < 4 then return end
		Loops.lastSellAt = os.clock()
		Loops.SellTrashUnits(Core.Flags.SellUnitMaxRarity, true)
	end

	function Loops.StartAutoSellUnits()
		if Core.Flags.AutoSellUnits then
			if type(Helpers.Inventory) ~= "table" then Loops.RequestSkillSync() end
			Core:Loop("AutoSellUnits", "AutoSellUnits", 2.0, Loops.AutoSellUnitsTick)
		end
	end

	function Loops.AutoClaimBattlePassTick()
		if Loops.bpBusy then return end
		if os.clock() - Loops.lastBpAt < 5 then return end
		local bp = Net.Remote("BattlePass")
		if not (bp and bp:IsA("RemoteFunction")) then return end

		local bpCfg = Helpers.GetBattlePassConfig()
		local maxLevel = tonumber(bpCfg and bpCfg.MaxLevel) or 50
		local claimable = tonumber(LocalPlayer:GetAttribute("BattlePassClaimable")) or 0
		local bpLevel = tonumber(LocalPlayer:GetAttribute("BattlePassLevel")) or 0
		local needClaim = claimable > 0
		local canCheckReset = bpLevel >= maxLevel and (os.clock() - Loops.lastBpResetAt >= 10)
		if not needClaim and not canCheckReset then return end

		Loops.bpBusy = true
		Loops.lastBpAt = os.clock()

		local okRun, runErr = pcall(function()
			if needClaim then
				local ok, res, err = Net.Invoke(bp, "ClaimAll")
				if ok and res == true then
					logAction("PASS", string.format("รับรางวัล Battle Pass ทั้งหมดสำเร็จ (%d รายการ)", claimable), true)
					if canCheckReset then task.wait(0.35) end
				else
					logAction("PASS", "รับรางวัล Battle Pass ไม่สำเร็จ: " .. tostring(err or res), false)
					return
				end
			end

			if canCheckReset then
				-- เช็กสถานะจริงจาก Server ก่อนยิงคำสั่ง Reset
				local okS, stOk, stData = Net.Invoke(bp, "State")
				if not (okS and stOk == true and type(stData) == "table") then return end

				local srvLevel = tonumber(stData.level) or 0
				if srvLevel < maxLevel then return end

				local endsAt = tonumber(stData.endsAt) or tonumber(bpCfg and bpCfg.Ends) or 0
				if endsAt > 0 and endsAt <= os.time() then return end

				local srvClaimable = tonumber(stData.claimable) or 0
				if srvClaimable > 0 then
					local okC, resC, errC = Net.Invoke(bp, "ClaimAll")
					if okC and resC == true then
						logAction("PASS", string.format("รับรางวัล Battle Pass ก่อนรีเซ็ตสำเร็จ (%d รายการ)", srvClaimable), true)
						task.wait(0.35)
					else
						logAction("PASS", "รับรางวัลก่อนรีเซ็ตไม่สำเร็จ (ยกเลิกการรีเซ็ต): " .. tostring(errC or resC), false)
						return
					end
				end

				Loops.lastBpResetAt = os.clock()
				local okR, resR, errR = Net.Invoke(bp, "Reset")
				if okR and resR == true then
					logAction("PASS", string.format("รีเซ็ต Battle Pass สำเร็จ (Lv.%d -> Lv.0)", srvLevel), true)
				else
					logAction("PASS", "รีเซ็ต Battle Pass ไม่สำเร็จ: " .. tostring(errR or resR), false)
				end
			end
		end)

		Loops.bpBusy = false
		if not okRun then
			logAction("PASS", "Battle Pass error: " .. tostring(runErr), false)
		end
	end

	function Loops.StartAutoClaimBattlePass()
		if Core.Flags.AutoClaimBattlePass then
			Core:Loop("AutoClaimBattlePass", "AutoClaimBattlePass", 3.0, Loops.AutoClaimBattlePassTick)
		end
	end

	function Loops.AutoClaimWeeklyTick()
		if os.clock() - Loops.lastWeeklyAt < 15 then return end
		local weekly = Net.Remote("WeeklyRewards")
		if not (weekly and weekly:IsA("RemoteFunction")) then return end
		Loops.lastWeeklyAt = os.clock()
		local okS, resS, state = Net.Invoke(weekly, "State")
		if not (okS and resS and type(state) == "table") then return end
		local list = type(state.claimable) == "table" and state.claimable or (type(state.pending) == "table" and state.pending or state)
		for _, entry in ipairs(list) do
			if type(entry) == "table" and entry.board and entry.week and entry.claimed ~= true then
				local okC, resC = Net.Invoke(weekly, "Claim", entry.board, entry.week)
				if okC and resC ~= false then
					logAction("WEEKLY", string.format("รับรางวัลประจำสัปดาห์สำเร็จ (%s)", tostring(entry.board)), true)
				end
				task.wait(0.2)
			end
		end
	end

	function Loops.StartAutoClaimWeekly()
		if Core.Flags.AutoClaimWeekly then
			Core:Loop("AutoClaimWeekly", "AutoClaimWeekly", 15.0, Loops.AutoClaimWeeklyTick)
		end
	end

	function Loops.AutoTravelPvpTick()
		if os.clock() - Loops.lastTravelAt < 5 then return end
		if LocalPlayer:GetAttribute("PvpLocked") == true or LocalPlayer:GetAttribute("InBattle") == true then return end
		local lobby = Workspace:FindFirstChild("Lobby")
		local areas = lobby and lobby:FindFirstChild("Areas")
		if not (areas and areas:FindFirstChild("PVP")) then return end
		Loops.lastTravelAt = os.clock()
		if Helpers.TriggerAreaPrompt("PVP", "PvpTravelPrompt") then
			logAction("PVP", "วาร์ปเข้าโซน PvP อัตโนมัติ", true)
		end
	end

	function Loops.StartAutoTravelPvp()
		if Core.Flags.AutoTravelPvp then
			Core:Loop("AutoTravelPvp", "AutoTravelPvp", 1.5, Loops.AutoTravelPvpTick)
		end
	end

	Loops.PvpState = {
		bound = false,
		inMatch = false,
		inQueue = false,
		phase = "",
		side = 1,
		myWins = 0,
		theirWins = 0,
		lostLastRound = false,
		stickCounter = false,
		lastTeamKey = nil,
		bannedDone = false,
		pickedDone = false,
		lastBanAt = 0,
		lastPickAt = 0,
		lastEndAt = 0,
		lastPadWarpAt = 0,
		queueSetAt = 0,
		matchSetAt = 0,
		banned = {},
	}

	function Loops.MarkPvpReadyLabel(labelText)
		pcall(function()
			local pg = LocalPlayer:FindFirstChild("PlayerGui")
			local pvpGui = pg and pg:FindFirstChild("Pvp")
			local editFrame = pvpGui and pvpGui:FindFirstChild("Edit", true)
			local footer = editFrame and editFrame:FindFirstChild("Footer")
			local readyBtn = footer and footer:FindFirstChild("Ready")
			local readyTitle = readyBtn and readyBtn:FindFirstChild("Title")
			if readyTitle and readyTitle:IsA("TextLabel") then
				readyTitle.Text = labelText
			end
		end)
	end

	Helpers.PvpBanPriority = {
		"Mugetsu",
		"DIO",
		"Shadow Monarch",
		"Frost Captain (Bankai)",
		"Resurreccion",
		"Adult Gon",
	}

	Helpers.PvpMetaTeams = {
		-- Team 1 (69/100 | +13.95% Bonus, 1 Fusion = Vigito): Vigito + Chainsaw Carry + Low-Cost Buffers (The Warld + Noruto + Lelouche)
		{ name = "Team 1 (Vigito + Chainsaw + 3 Low-Cost Buffers 69/100 | +13.95%)", units = { "Vigito", "Chainsaw Devil", "The Warld", "Noruto (Six Paths)", "Lelouche" } },
		-- Team 2 (68/100 | +14.40% Bonus, 1 Fusion = Vigito): Ant 25% Redirect + GreyBeard Vortex Stun + Lelouche
		{ name = "Team 2 (Vigito + Chainsaw + Ant + GreyBeard + Lelouche 68/100)", units = { "Vigito", "Chainsaw Devil", "Ant Awakened", "GreyBeard", "Lelouche" } },
		-- Team 3 (73/100 | +12.15% Bonus, 1 Fusion = Vigito): Ant + The Warld + Noruto
		{ name = "Team 3 (Vigito + Chainsaw + Ant + The Warld + Noruto 73/100)", units = { "Vigito", "Chainsaw Devil", "Ant Awakened", "The Warld", "Noruto (Six Paths)" } },
		-- Team 4 (94/100 | +2.70% Bonus, 1 Fusion = Vigito): Heavy Sustain with Tsunade
		{ name = "Team 4 (Vigito + Chainsaw + Tsunade + Ant + The Warld 94/100)", units = { "Vigito", "Chainsaw Devil", "Tsunade", "Ant Awakened", "The Warld" } },
		-- Team 5 (43/100 | +25.00% Max Bonus, 0 Fusion, when Vigito is banned)
		{ name = "Team 5 (Chainsaw + 4 Low-Cost Buffers 43/100 | +25% Bonus)", units = { "Chainsaw Devil", "Ant Awakened", "The Warld", "Noruto (Six Paths)", "Lelouche" } },
	}

	Helpers.PvpCounterTeams = {
		-- Counter 1 (68/100 | +14.40% Bonus, 1 Fusion = Vigito): Ant 25% Redirect + GreyBeard Vortex Stun + Lelouche Speed
		{ name = "Counter 1 (Vigito + Chainsaw + Ant + GreyBeard + Lelouche 68/100)", units = { "Vigito", "Chainsaw Devil", "Ant Awakened", "GreyBeard", "Lelouche" } },
		-- Counter 2 (73/100 | +12.15% Bonus, 1 Fusion = Vigito): Ant + The Warld + Noruto
		{ name = "Counter 2 (Vigito + Chainsaw + Ant + The Warld + Noruto 73/100)", units = { "Vigito", "Chainsaw Devil", "Ant Awakened", "The Warld", "Noruto (Six Paths)" } },
		-- Counter 3 (94/100 | +2.70% Bonus, 1 Fusion = Vigito): Tsunade Heavy Sustain Counter
		{ name = "Counter 3 (Vigito + Chainsaw + Tsunade + Ant + The Warld 94/100)", units = { "Vigito", "Chainsaw Devil", "Tsunade", "Ant Awakened", "The Warld" } },
		-- Counter 4 (43/100 | +25.00% Max Bonus, 0 Fusion): Vigito-Banned Max-Bonus Carry
		{ name = "Counter 4 (Chainsaw + 4 Low-Cost Buffers 43/100 | +25% Bonus)", units = { "Chainsaw Devil", "Ant Awakened", "The Warld", "Noruto (Six Paths)", "Lelouche" } },
		-- Counter 5 (74/100 | +11.70% Bonus, 1 Fusion = Vigito): Vigito + Hollow Lord + Buffers
		{ name = "Counter 5 (Vigito + Hollow Lord + Ant + The Warld + Noruto 74/100)", units = { "Vigito", "Hollow Lord (Vasto)", "Ant Awakened", "The Warld", "Noruto (Six Paths)" } },
	}

	Helpers.PvpRoleBackups = {
		Tank = { "Knight King (Excalibur)", "Lamillion", "Ant Awakened", "Cel (Perfect)", "Salter" },
		Healer = { "Bird Guy", "Noruto (Six Paths)", "Tsunade" },
		Carry = {
			"Vigito",
			"Chainsaw Devil",
			"Hollow Lord (Vasto)",
			"Joy Boy",
			"Blossom",
			"Gilgamesh",
			"Mugetsu",
			"Resurreccion",
			"Sin of Pride",
			"Frost Captain (Bankai)",
			"Asta",
			"Gujo",
			"GreyBeard",
			"Celeste",
			"King Crimsen",
			"Lelouche",
			"Adult Gon",
		},
	}

	Helpers.PvpFallbackPool = {
		"Vigito",
		"Salter",
		"Hollow Lord (Vasto)",
		"Gilgamesh",
		"Chainsaw Devil",
		"Mugetsu",
		"Sin of Pride",
		"Asta",
		"Joy Boy",
		"Blossom",
		"Lamillion",
		"Knight King (Excalibur)",
		"Bird Guy",
		"Ant Awakened",
		"Gujo",
		"Celeste",
		"GreyBeard",
		"Noruto (Six Paths)",
		"King Crimsen",
		"Lelouche",
	}

	function Helpers.GetPvpUnitCost(unitName, pvpCfg)
		if type(pvpCfg) == "table" then
			if type(pvpCfg.BudgetCostOverrides) == "table" and pvpCfg.BudgetCostOverrides[unitName] then
				return tonumber(pvpCfg.BudgetCostOverrides[unitName]) or 0
			end
			local unitsFolder = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Units")
			local model = unitsFolder and unitsFolder:FindFirstChild(unitName)
			local rarity = model and tostring(model:GetAttribute("Rarity")) or nil
			if rarity and type(pvpCfg.BudgetCostByRarity) == "table" and pvpCfg.BudgetCostByRarity[rarity] then
				return tonumber(pvpCfg.BudgetCostByRarity[rarity]) or 0
			end
			if rarity and type(pvpCfg.CostByRarity) == "table" and pvpCfg.CostByRarity[rarity] then
				return tonumber(pvpCfg.CostByRarity[rarity]) or 0
			end
		end
		return 10
	end

	function Helpers.FindBestPvpUnitId(unitName, roster)
		local bestId, bestScore = nil, -1
		local function evalEntry(u)
			if type(u) ~= "table" or u.name ~= unitName or type(u.id) ~= "string" then return end
			local eqCnt = 0
			if type(u.equip) == "table" then
				for _ in pairs(u.equip) do eqCnt += 1 end
			elseif type(u.items) == "table" then
				for _ in pairs(u.items) do eqCnt += 1 end
			end
			local lv = tonumber(u.level) or 1
			local stars = tonumber(u.stars) or 0
			-- Prioritize 3/3 equipped units first, then highest level, then stars
			local score = (eqCnt * 100000) + (lv * 100) + stars
			if score > bestScore then
				bestScore = score
				bestId = u.id
			end
		end

		if type(roster) == "table" and #roster > 0 then
			-- Match roster IDs against Helpers.Inventory to read live equip counts
			local invUnitsById = {}
			if type(Helpers.Inventory) == "table" and type(Helpers.Inventory.units) == "table" then
				for _, iu in pairs(Helpers.Inventory.units) do
					if type(iu) == "table" and iu.id then invUnitsById[iu.id] = iu end
				end
			end
			for _, ru in ipairs(roster) do
				if type(ru) == "table" then
					local merged = (ru.id and invUnitsById[ru.id]) or ru
					if merged.name == unitName then
						evalEntry(merged)
					elseif ru.name == unitName then
						evalEntry(ru)
					end
				end
			end
		end

		if not bestId and type(Helpers.Inventory) == "table" and type(Helpers.Inventory.units) == "table" then
			for _, iu in pairs(Helpers.Inventory.units) do
				evalEntry(iu)
			end
		end
		return bestId
	end

	function Helpers.BuildPvpMetaPick(roster, bannedSet, useCounter)
		local pvpCfg = Helpers.RequireModule("PvpConfig", "Modules", "Gameplay", "PvpConfig")
		local pvpStd = Helpers.RequireModule("PvpStandard", "Modules", "Gameplay", "PvpStandard")
		local maxBudget = (type(pvpCfg) == "table" and tonumber(pvpCfg.Budget)) or 100
		local maxTeam = (type(pvpCfg) == "table" and tonumber(pvpCfg.MaxTeam)) or 5
		local fusionMax = (type(pvpStd) == "table" and type(pvpStd.FusionMax) == "function" and tonumber(pvpStd.FusionMax())) or 1
		local banned = type(bannedSet) == "table" and bannedSet or {}

		local function isFusionUnit(uname)
			if type(pvpStd) == "table" and type(pvpStd.IsFusion) == "function" then
				local okF, resF = pcall(pvpStd.IsFusion, uname)
				if okF then return resF == true end
			end
			local unitsFolder = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Units")
			local m = unitsFolder and unitsFolder:FindFirstChild(tostring(uname))
			return m ~= nil and tostring(m:GetAttribute("Rarity")) == "Fusion"
		end

		local function makeTeamKey(unitList)
			local copy = {}
			for _, n in ipairs(unitList) do table.insert(copy, tostring(n)) end
			table.sort(copy)
			return table.concat(copy, "|")
		end

		local function tryPresets(list, skipKey)
			if type(list) ~= "table" then return nil end
			for _, preset in ipairs(list) do
				local tKey = makeTeamKey(preset.units)
				if not skipKey or tKey ~= skipKey then
					local ids, usedCost, fusionCnt, okTeam = {}, 0, 0, true
					for _, uname in ipairs(preset.units) do
						if banned[uname] then
							okTeam = false
							break
						end
						local isFus = isFusionUnit(uname)
						local uid = Helpers.FindBestPvpUnitId(uname, roster)
						local cost = Helpers.GetPvpUnitCost(uname, pvpCfg)
						if not uid or (usedCost + cost) > maxBudget or (isFus and fusionCnt >= fusionMax) then
							okTeam = false
							break
						end
						table.insert(ids, uid)
						usedCost += cost
						if isFus then fusionCnt += 1 end
					end
					if okTeam and #ids > 0 then
						return ids, preset.name, usedCost, tKey
					end
				end
			end
			return nil
		end

		-- If we lost the previous round, switch to a DIFFERENT Counter Team to reverse-sweep 2-1
		if useCounter then
			local skipKey = Loops and Loops.PvpState and Loops.PvpState.lastTeamKey or nil
			local cIds, cName, cCost, cKey = tryPresets(Helpers.PvpCounterTeams, skipKey)
			if not cIds and skipKey then
				cIds, cName, cCost, cKey = tryPresets(Helpers.PvpCounterTeams)
			end
			if cIds then
				if Loops and Loops.PvpState then Loops.PvpState.lastTeamKey = cKey end
				return cIds, cName, cCost
			end
		end

		-- Try Meta Teams 1 -> 2 -> 3 -> 4
		local mIds, mName, mCost, mKey = tryPresets(Helpers.PvpMetaTeams)
		if mIds then
			if Loops and Loops.PvpState then Loops.PvpState.lastTeamKey = mKey end
			return mIds, mName, mCost
		end

		-- Role-based backup plan: always secure 1 Tank + 1 Healer + 3 Carry/Support within budget and fusion cap
		local ids, pickedNames, usedCost, fusionCnt = {}, {}, 0, 0
		local function tryPickFrom(pool, limit)
			local added = 0
			for _, uname in ipairs(pool) do
				if #ids >= maxTeam or added >= limit then break end
				local isFus = isFusionUnit(uname)
				if not banned[uname] and not pickedNames[uname] and (not isFus or fusionCnt < fusionMax) then
					local uid = Helpers.FindBestPvpUnitId(uname, roster)
					local cost = Helpers.GetPvpUnitCost(uname, pvpCfg)
					if uid and (usedCost + cost) <= maxBudget then
						table.insert(ids, uid)
						pickedNames[uname] = true
						usedCost += cost
						if isFus then fusionCnt += 1 end
						added += 1
					end
				end
			end
		end

		if type(Helpers.PvpRoleBackups) == "table" then
			tryPickFrom(Helpers.PvpRoleBackups.Tank, 1)
			tryPickFrom(Helpers.PvpRoleBackups.Healer, 1)
			tryPickFrom(Helpers.PvpRoleBackups.Carry, maxTeam - #ids)
		end
		if #ids < maxTeam then
			tryPickFrom(Helpers.PvpFallbackPool, maxTeam - #ids)
		end
		return ids, "Backup Plan (Role-Balanced)", usedCost
	end

	function Loops.BindPvpEvents()
		if Loops.PvpState.bound then return end
		local pvpEvent = Net.Remote("PvpEvent")
		if not (pvpEvent and pvpEvent:IsA("RemoteEvent")) then return end
		Loops.PvpState.bound = true
		Core:Connect(pvpEvent.OnClientEvent, function(payload)
			if type(payload) ~= "table" then return end
			local t = tostring(payload.t or "")
			if payload.side then Loops.PvpState.side = tonumber(payload.side) or Loops.PvpState.side end
			-- Update round win/loss tracking on ANY PvpEvent packet carrying wins or winner
			if type(payload.wins) == "table" then
				local mySide = tonumber(LocalPlayer:GetAttribute("PvpSide")) or Loops.PvpState.side or 1
				local oppSide = 3 - mySide
				local newMy = tonumber(payload.wins[mySide]) or tonumber(payload.wins[tostring(mySide)]) or Loops.PvpState.myWins
				local newOpp = tonumber(payload.wins[oppSide]) or tonumber(payload.wins[tostring(oppSide)]) or Loops.PvpState.theirWins
				if newOpp > Loops.PvpState.theirWins then
					Loops.PvpState.lostLastRound = true
					Loops.PvpState.stickCounter = true
					logAction("PVP", string.format("แพ้รอบนี้ (%d-%d) → รอบหน้าสลับเป็น Counter Team อัตโนมัติ", newMy, newOpp), false)
				elseif newMy > Loops.PvpState.myWins then
					Loops.PvpState.lostLastRound = false
				end
				Loops.PvpState.myWins = newMy
				Loops.PvpState.theirWins = newOpp
			end
			if payload.winner ~= nil and t ~= "ended" and t ~= "over" and t ~= "result" then
				local mySide = tonumber(payload.side) or tonumber(LocalPlayer:GetAttribute("PvpSide")) or Loops.PvpState.side or 1
				if tonumber(payload.winner) ~= mySide then
					Loops.PvpState.lostLastRound = true
					Loops.PvpState.stickCounter = true
					logAction("PVP", "แพ้รอบนี้ → รอบหน้าสลับเป็น Counter Team อัตโนมัติ", false)
				else
					Loops.PvpState.lostLastRound = false
				end
			end
			if t == "match" or t == "found" then
				Loops.PvpState.inMatch = true
				Loops.PvpState.matchSetAt = os.clock()
				Loops.PvpState.inQueue = false
				Loops.PvpState.queueSetAt = 0
				Loops.PvpState.phase = t
				Loops.PvpState.side = tonumber(payload.side) or 1
				Loops.PvpState.myWins = 0
				Loops.PvpState.theirWins = 0
				Loops.PvpState.lostLastRound = false
				Loops.PvpState.stickCounter = false
				Loops.PvpState.lastTeamKey = nil
				Loops.PvpState.lastRoster = nil
				Loops.PvpState.pickBusy = false
				table.clear(Loops.PvpState.banned)
			elseif t == "queue" or t == "pad" then
				Loops.PvpState.inQueue = true
				Loops.PvpState.queueSetAt = os.clock()
				Loops.PvpState.phase = t
			elseif t == "idle" or t == "padLeft" then
				Loops.PvpState.inMatch = false
				Loops.PvpState.inQueue = false
				Loops.PvpState.queueSetAt = 0
				Loops.PvpState.matchSetAt = 0
				Loops.PvpState.phase = t
			elseif t == "banned" then
				if payload.mine then Loops.PvpState.banned[tostring(payload.mine)] = true end
				if payload.theirs then Loops.PvpState.banned[tostring(payload.theirs)] = true end
			elseif t == "ban" then
				Loops.PvpState.inMatch = true
				Loops.PvpState.phase = "ban"
				Loops.PvpState.bannedDone = false
				if not (Core.Flags.AutoPvp and Core.Flags.AutoPvpDraft) then return end
				if os.clock() - Loops.PvpState.lastBanAt < 0.5 then return end
				Loops.PvpState.lastBanAt = os.clock()
				task.spawn(function()
					task.wait(0.05)
					if not (Core._alive and Core.Flags.AutoPvp and Core.Flags.AutoPvpDraft) then return end
					local pvpReq = Net.Remote("PvpRequest")
					if not (pvpReq and pvpReq:IsA("RemoteFunction")) then return end
					for attempt = 1, 2 do
						for _, banName in ipairs(Helpers.PvpBanPriority) do
							local ok, res = Net.Invoke(pvpReq, "Ban", banName)
							if ok and res ~= false then
								Loops.PvpState.bannedDone = true
								Loops.MarkPvpReadyLabel("WAITING FOR OPPONENT...")
								logAction("PVP", "Auto Ban: " .. banName, true)
								return
							end
						end
						if attempt == 1 then task.wait(0.3) end
					end
				end)
			elseif t == "pick" then
				Loops.PvpState.inMatch = true
				Loops.PvpState.phase = "pick"
				Loops.PvpState.pickedDone = false
				if payload.bannedMine then Loops.PvpState.banned[tostring(payload.bannedMine)] = true end
				if payload.bannedTheirs then Loops.PvpState.banned[tostring(payload.bannedTheirs)] = true end
				if not (Core.Flags.AutoPvp and Core.Flags.AutoPvpDraft) then return end
				if os.clock() - Loops.PvpState.lastPickAt < 0.5 then return end
				Loops.PvpState.lastPickAt = os.clock()
				if payload.side then Loops.PvpState.side = tonumber(payload.side) or Loops.PvpState.side end
				Loops.PvpState.lastRoster = payload.roster
				local roster = payload.roster
				local roundNum = tonumber(payload.round) or 1
				local useCounter = roundNum >= 2 and (Loops.PvpState.lostLastRound == true or Loops.PvpState.stickCounter == true)
				if useCounter then Loops.PvpState.stickCounter = true end
				Loops.PvpState.pickBusy = true
				task.spawn(function()
					task.wait(0.05)
					if not (Core._alive and Core.Flags.AutoPvp and Core.Flags.AutoPvpDraft) then Loops.PvpState.pickBusy = false; return end
					local pvpReq = Net.Remote("PvpRequest")
					if not (pvpReq and pvpReq:IsA("RemoteFunction")) then Loops.PvpState.pickBusy = false; return end
					local ids, label, cost = Helpers.BuildPvpMetaPick(roster, Loops.PvpState.banned, useCounter)
					if #ids == 0 then
						Loops.PvpState.pickBusy = false
						logAction("PVP", "ไม่พบตัวเมต้าในคลังสำหรับ Pick รอบ " .. tostring(roundNum), false)
						return
					end
					for attempt = 1, 2 do
						local ok, res, err = Net.Invoke(pvpReq, "Pick", ids)
						if ok and res ~= false then
							Loops.PvpState.pickedDone = true
							Loops.PvpState.pickBusy = false
							Loops.MarkPvpReadyLabel("LOCKED IN (WAITING...)")
							logAction("PVP", string.format("Auto Pick รอบ %d: %s (%d ตัว | Cost %d)", roundNum, label, #ids, cost), true)
							return
						end
						if attempt == 1 then
							task.wait(0.35)
						else
							logAction("PVP", "Auto Pick ไม่สำเร็จ: " .. tostring(err or res), false)
						end
					end
					Loops.PvpState.pickBusy = false
				end)
			elseif t == "round" then
				Loops.PvpState.phase = "round"
				Loops.PvpState.pickedDone = false
			elseif payload.won ~= nil or payload.draw ~= nil or t == "ended" or t == "over" or t == "result" then
				Loops.PvpState.inMatch = false
				Loops.PvpState.inQueue = false
				Loops.PvpState.phase = "ended"
				Loops.PvpState.lastEndAt = os.clock()
				Loops.lastPvpAt = 0
				local resText = payload.draw and "DRAW" or (payload.won and "VICTORY" or "DEFEAT")
				logAction("PVP", string.format("จบแมตช์ PvP (%s | RP: %s)", resText, tostring(payload.rp or "-")), payload.won == true)
			end
		end)
	end

	function Loops.ClickPostMatchUi(pg)
		if not pg then return false end
		local clicked = false
		local vim = nil
		pcall(function() vim = game:GetService("VirtualInputManager") end)

		local function tapPoint(cx, cy)
			if not vim then return end
			pcall(function()
				vim:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
				task.wait(0.03)
				vim:SendMouseButtonEvent(cx, cy, 0, false, game, 0)
			end)
		end

		local function clickBtn(btn)
			if not (btn and btn:IsA("GuiButton") and btn.Visible) then return end
			clicked = true
			if firesignal then
				pcall(firesignal, btn.Activated)
				pcall(firesignal, btn.MouseButton1Click)
				pcall(firesignal, btn.MouseButton1Down)
				pcall(firesignal, btn.MouseButton1Up)
			end
			local pos = btn.AbsolutePosition
			local sz = btn.AbsoluteSize
			if sz.X > 10 and sz.Y > 10 then
				tapPoint(math.floor(pos.X + sz.X * 0.5), math.floor(pos.Y + sz.Y * 0.5))
			end
		end

		-- 1. Results.Reveal (click-to-reveal reward summary screen)
		local results = pg:FindFirstChild("Results")
		local revealBtn = results and results:FindFirstChild("Reveal")
		if revealBtn and revealBtn:IsA("GuiButton") and revealBtn.Visible then
			clickBtn(revealBtn)
		end

		-- 2. Scan ALL ScreenGuis in PlayerGui for dynamic "Click anywhere to continue" / Rank Up / Ranked Victory overlays
		for _, gui in ipairs(pg:GetChildren()) do
			if gui:IsA("ScreenGui") and gui.Enabled and gui ~= Core._gui then
				local foundPrompt = false
				for _, desc in ipairs(gui:GetDescendants()) do
					if (desc:IsA("TextLabel") or desc:IsA("TextButton")) and desc.Visible then
						local txt = tostring(desc.Text or ""):lower()
						if txt:find("click anywhere", 1, true) or txt:find("tap anywhere", 1, true) then
							foundPrompt = true
							break
						end
					end
				end
				if foundPrompt then
					clicked = true
					for _, desc in ipairs(gui:GetDescendants()) do
						if desc:IsA("GuiButton") and desc.Visible then
							clickBtn(desc)
						end
					end
					-- Also send a direct center-screen click (works when overlay listens to UserInputService.InputBegan)
					local cam = Workspace.CurrentCamera
					if cam then
						local vp = cam.ViewportSize
						tapPoint(math.floor(vp.X * 0.5), math.floor(vp.Y * 0.65))
					end
				end
			end
		end

		-- 3. RewardPopup (if popped up after match)
		local rewardPopup = pg:FindFirstChild("RewardPopup")
		if rewardPopup and rewardPopup:IsA("ScreenGui") and rewardPopup.Enabled then
			for _, desc in ipairs(rewardPopup:GetDescendants()) do
				if desc:IsA("GuiButton") and desc.Visible then
					local dn = desc.Name:lower()
					local txt = desc:IsA("TextButton") and desc.Text:lower() or ""
					if dn:find("close", 1, true) or dn:find("ok", 1, true) or dn:find("claim", 1, true) or dn:find("continue", 1, true) or dn:find("bg", 1, true) or txt:find("continue", 1, true) or txt:find("ok", 1, true) then
						clickBtn(desc)
						break
					end
				end
			end
		end
		return clicked
	end

	function Loops.AutoPvpTick()
		Loops.BindPvpEvents()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local pvpGui = pg and pg:FindFirstChild("Pvp")

		-- Fast-click post-match summary / Reveal / RankUp overlays (runs every 0.25s, skips remote cooldown)
		if Loops.ClickPostMatchUi(pg) then
			return
		end

		-- Fast non-blocking Ban / Pick / Lock-In sync when Edit screen is visible (no 1.0s delay)
		if Core.Flags.AutoPvpDraft and pvpGui then
			local editFrame = pvpGui:FindFirstChild("Edit", true)
			if editFrame and editFrame:IsA("GuiObject") and editFrame.Visible then
				local footer = editFrame:FindFirstChild("Footer")
				local readyBtn = footer and footer:FindFirstChild("Ready")
				local readyTitle = readyBtn and readyBtn:FindFirstChild("Title")
				local titleText = (readyTitle and readyTitle:IsA("TextLabel")) and readyTitle.Text:upper() or ""
				local bar = editFrame:FindFirstChild("Title_Bar")
				local barTitle = bar and bar:FindFirstChild("Title")
				local headerText = (barTitle and barTitle:IsA("TextLabel")) and barTitle.Text:upper() or ""
				if not titleText:find("WAITING", 1, true) then
					local nowDraft = os.clock()
					if headerText:find("BAN", 1, true) and not Loops.PvpState.bannedDone and (nowDraft - Loops.PvpState.lastBanAt) >= 0.65 then
						Loops.PvpState.lastBanAt = nowDraft
						task.spawn(function()
							local pvpReq = Net.Remote("PvpRequest")
							if not (pvpReq and pvpReq:IsA("RemoteFunction")) then return end
							for _, banName in ipairs(Helpers.PvpBanPriority) do
								local ok, res = Net.Invoke(pvpReq, "Ban", banName)
								if ok and res ~= false then
									Loops.PvpState.bannedDone = true
									Loops.MarkPvpReadyLabel("WAITING FOR OPPONENT...")
									logAction("PVP", "Auto Ban (Fast): " .. banName, true)
									return
								end
							end
						end)
						return
					elseif (headerText:find("PICK", 1, true) or titleText:find("LOCK", 1, true)) and not Loops.PvpState.pickedDone and not Loops.PvpState.pickBusy and (nowDraft - Loops.PvpState.lastPickAt) >= 0.85 then
						Loops.PvpState.lastPickAt = nowDraft
						task.spawn(function()
							local pvpReq = Net.Remote("PvpRequest")
							if pvpReq and pvpReq:IsA("RemoteFunction") then
								local useCounterSync = Loops.PvpState.lostLastRound == true or Loops.PvpState.stickCounter == true
								if useCounterSync then Loops.PvpState.stickCounter = true end
								local ids, label, cost = Helpers.BuildPvpMetaPick(Loops.PvpState.lastRoster, Loops.PvpState.banned, useCounterSync)
								if #ids > 0 then
									local ok, res = Net.Invoke(pvpReq, "Pick", ids)
									if ok and res ~= false then
										Loops.PvpState.pickedDone = true
										Loops.MarkPvpReadyLabel("LOCKED IN (WAITING...)")
										logAction("PVP", string.format("Auto Pick (Fast): %s (%d ตัว | Cost %d)", label, #ids, cost), true)
										return
									end
								end
							end
							if firesignal and readyBtn and readyBtn:IsA("GuiButton") then
								pcall(firesignal, readyBtn.Activated)
							end
						end)
						return
					end
				end
			end
		end

		if os.clock() - Loops.lastPvpAt < 1.0 then return end
		local bk = tostring(LocalPlayer:GetAttribute("BattleKind") or "")
		local pvpMatchAttr = LocalPlayer:GetAttribute("PvpMatch")
		local inPvpMatchAttr = pvpMatchAttr ~= nil and pvpMatchAttr ~= false and pvpMatchAttr ~= ""
		local isPvp = PlaceId == 128608990840351 or bk == "PvP" or bk == "Pvp" or LocalPlayer:GetAttribute("PvpSide") ~= nil or inPvpMatchAttr

		local results = pg and pg:FindFirstChild("Results")
		local endScreen = results and results:FindFirstChild("EndScreen")
		if endScreen and endScreen:IsA("GuiObject") and endScreen.Visible and isPvp then
			Loops.lastPvpAt = os.clock()
			local pvpReq = Net.Remote("PvpRequest")
			local leftFrame = endScreen:FindFirstChild("Left")
			local buttonsFrame = leftFrame and leftFrame:FindFirstChild("Buttons")
			local replayBtn = buttonsFrame and buttonsFrame:FindFirstChild("Replay")
			local quitBtn = buttonsFrame and buttonsFrame:FindFirstChild("Quit")
			if Core.Flags.AutoPvpReplay then
				local canRematch = replayBtn and replayBtn:IsA("GuiObject") and replayBtn.Visible
				if canRematch then
					if firesignal and replayBtn:IsA("GuiButton") then
						pcall(firesignal, replayBtn.Activated)
					end
					if pvpReq and pvpReq:IsA("RemoteFunction") then
						local ok, res = Net.Invoke(pvpReq, "Rematch")
						if ok and res ~= false then
							Loops.PvpState.inQueue = true
							Loops.PvpState.queueSetAt = os.clock()
							logAction("PVP", "ส่งคำสั่งเล่น PvP อีกครั้ง (Rematch)", true)
							return
						end
					end
					logAction("PVP", "กดปุ่ม PLAY AGAIN อัตโนมัติ", true)
				else
					if firesignal and quitBtn and quitBtn:IsA("GuiButton") then
						pcall(firesignal, quitBtn.Activated)
					end
					if pvpReq and pvpReq:IsA("RemoteFunction") then
						Net.Invoke(pvpReq, "Return")
					end
					logAction("PVP", "กลับห้อง PvP เพื่อเข้าคิวใหม่ (Return)", true)
				end
			else
				if firesignal and quitBtn and quitBtn:IsA("GuiButton") then
					pcall(firesignal, quitBtn.Activated)
				end
				if pvpReq and pvpReq:IsA("RemoteFunction") then
					Net.Invoke(pvpReq, "Return")
				end
				logAction("PVP", "ออกจากหน้าผลลัพธ์ PvP (Return)", true)
			end
			return
		end

		-- (Edit screen Ban/Pick already handled above before cooldown)

		-- Self-healing watchdog for UGPhone high-latency / dropped packets
		local nowTick = os.clock()
		local editFrameCheck = pvpGui and pvpGui:FindFirstChild("Edit")
		local editVisible = editFrameCheck and editFrameCheck:IsA("GuiObject") and editFrameCheck.Visible
		local raidUI = pg and pg:FindFirstChild("RaidUI")
		local queuedFrame = raidUI and raidUI:FindFirstChild("Queued")
		local pvpQueueBar = pvpGui and pvpGui:FindFirstChild("QueueBar")
		local uiQueued = (queuedFrame and queuedFrame:IsA("GuiObject") and queuedFrame.Visible)
			or (pvpQueueBar and pvpQueueBar:IsA("GuiObject") and pvpQueueBar.Visible)

		if Loops.PvpState.inMatch and not inPvpMatchAttr and LocalPlayer:GetAttribute("InBattle") ~= true and not editVisible then
			if (nowTick - (Loops.PvpState.matchSetAt or 0)) >= 6.0 then
				Loops.PvpState.inMatch = false
				Loops.PvpState.matchSetAt = 0
			end
		end
		if Loops.PvpState.inQueue and not uiQueued then
			if (nowTick - (Loops.PvpState.queueSetAt or 0)) >= 4.0 then
				Loops.PvpState.inQueue = false
				Loops.PvpState.queueSetAt = 0
			end
		end

		-- Do NOT queue/warp if currently in a match or battle
		if Loops.PvpState.inMatch or inPvpMatchAttr then return end
		if LocalPlayer:GetAttribute("PvpLocked") == true or LocalPlayer:GetAttribute("InBattle") == true then return end
		-- Do NOT warp if already queued (prevents bouncing/resetting queue timer on the Ranked gate)
		if Loops.PvpState.inQueue or uiQueued then
			return
		end
		-- Wait briefly after match ends so EndScreen/RankUp can appear first
		if Loops.PvpState.lastEndAt > 0 and (nowTick - Loops.PvpState.lastEndAt) < 3.0 then return end

		-- RANKED ONLY: only enter pads with PvpMode == "Ranked"
		local lobby = Workspace:FindFirstChild("Lobby")
		local pvpQueues = lobby and (lobby:FindFirstChild("Queues") or lobby:FindFirstChild("PvpQueues") or lobby:FindFirstChild("PVPQueues"))
		if pvpQueues and Helpers.IsAlive() then
			local root = Helpers.GetRoot()
			if root then
				local rankedPad = nil
				for _, pad in ipairs(pvpQueues:GetChildren()) do
					if pad:GetAttribute("PvpMode") == "Ranked" and (pad:GetAttribute("Blocked") ~= true or pad:GetAttribute("LeaderId") == LocalPlayer.UserId) then
						local hitbox = pad:FindFirstChild("Hitbox") or pad:FindFirstChildWhichIsA("BasePart")
						if hitbox and hitbox:IsA("BasePart") then
							rankedPad = hitbox
							break
						end
					end
				end
				if rankedPad then
					local now = os.clock()
					local dist = (root.Position - rankedPad.Position).Magnitude
					local elapsedWarp = now - (Loops.PvpState.lastPadWarpAt or 0)
					if dist > 2.5 or elapsedWarp >= 7.0 then
						Loops.lastPvpAt = now
						Loops.PvpState.lastPadWarpAt = now
						-- If already close to pad but still not queued after 7s, step out briefly to force a fresh Touched event on UGPhone
						if dist <= 2.5 and elapsedWarp >= 7.0 then
							root.CFrame = rankedPad.CFrame + Vector3.new(0, 2.5, 14)
							task.wait(0.25)
						end
						root.CFrame = rankedPad.CFrame + Vector3.new(0, 2.2, 0)
						if firetouchinterest then
							pcall(firetouchinterest, root, rankedPad, 0)
							task.wait(0.05)
							pcall(firetouchinterest, root, rankedPad, 1)
						end
						task.wait(0.35)
						local pvpReq = Net.Remote("PvpRequest")
						if pvpReq and pvpReq:IsA("RemoteFunction") then
							local ok, res = Net.Invoke(pvpReq, "PadPlay")
							if ok and res ~= false then
								Loops.PvpState.inQueue = true
								Loops.PvpState.queueSetAt = os.clock()
							end
						end
						logAction("PVP", "เข้าแท่นคิว Ranked PvP อัตโนมัติ", true)
					end
					return
				end
			end
		end

		local pvpRemote = Net.Remote("PvpQueue") or Net.Remote("PvpMatch") or Net.Remote("PvpRequest")
		if pvpRemote then
			Loops.lastPvpAt = os.clock()
			if pvpRemote:IsA("RemoteEvent") then
				pcall(function() pvpRemote:FireServer("Queue") end)
				pcall(function() pvpRemote:FireServer("Play") end)
				logAction("PVP", "ส่งคำสั่งเข้าคิว PvP อัตโนมัติ", true)
			elseif pvpRemote:IsA("RemoteFunction") then
				local ok, res = Net.Invoke(pvpRemote, "Queue")
				if ok and res ~= false then
					logAction("PVP", "เข้าคิว PvP สำเร็จ", true)
				else
					local ok2, res2 = Net.Invoke(pvpRemote, "PadPlay")
					if ok2 and res2 ~= false then logAction("PVP", "เข้าคิว PvP (PadPlay) สำเร็จ", true) end
				end
			end
			return
		end
	end

	function Loops.StartAutoPvp()
		Loops.BindPvpEvents()
		if Core.Flags.AutoPvp then
			Loops.lastPvpAt = 0
			Core:Loop("AutoPvp", "AutoPvp", 0.25, Loops.AutoPvpTick)
		end
	end

	function Loops.AutoBuyPvpShopTick()
		if os.clock() - Loops.lastPvpShopAt < 3 then return end
		local pvpShop = Net.Remote("PvpShop") or Net.Remote("PvpMerchant")
		if not (pvpShop and pvpShop:IsA("RemoteFunction")) then return end
		Loops.lastPvpShopAt = os.clock()
		local okC, okRes, catalog = Net.Invoke(pvpShop, "Catalog")
		if not (okC and okRes and type(catalog) == "table") then return end
		local coins = tonumber(LocalPlayer:GetAttribute("PvpCoins") or LocalPlayer:GetAttribute("PvpTokens")) or 0
		for _, item in ipairs(catalog) do
			if type(item) == "table" and item.id then
				local price = tonumber(item.price) or math.huge
				local stock = item.stock or item.remaining
				if (stock == nil or (tonumber(stock) or 0) > 0) and coins >= price then
					local okB, resB = Net.Invoke(pvpShop, "Buy", item.id, 1)
					if okB and resB ~= false then
						coins -= price
						logAction("PVPSHOP", string.format("ซื้อ %s (-%s)", tostring(item.ref or item.id), Helpers.Format(price)), true)
					end
				end
			end
		end
	end

	function Loops.StartAutoBuyPvpShop()
		if Core.Flags.AutoBuyPvpShop then
			Core:Loop("AutoBuyPvpShop", "AutoBuyPvpShop", 1.5, Loops.AutoBuyPvpShopTick)
		end
	end

	function Loops.AutoBuyShopTick()
		if os.clock() - Loops.lastShopAt < 1.2 then return end
		local shopBuy = Net.Remote("ShopBuy")
		if not (shopBuy and shopBuy:IsA("RemoteFunction")) then return end
		if type(Helpers.Inventory) ~= "table" then
			local req = Net.Remote("RequestInventory")
			if req and req:IsA("RemoteEvent") then pcall(function() req:FireServer() end) end
			return
		end
		if Helpers.RefreshShop() and Core._rebuildShopUI then
			pcall(Core._rebuildShopUI)
		end
		if #Helpers.ShopOffers == 0 then return end
		local cash = Helpers.GetCash()
		if cash <= 0 then return end
		Loops.lastShopAt = os.clock()

		local rarityRank = {}
		for i, r in ipairs(Helpers.RarityOrder) do rarityRank[r] = i end
		local minRarity = tostring(Core.Flags.ShopMinRarity or "All")
		local minRank = (minRarity ~= "All") and (rarityRank[minRarity] or 0) or 0
		local filterKind = tostring(Core.Flags.ShopFilterKind or "All")
		local buyAll = Core.Flags.ShopBuyAll == true
		local targets = type(Core.Flags.ShopTargets) == "table" and Core.Flags.ShopTargets or {}
		local boughtAny = false

		for _, offer in ipairs(Helpers.ShopOffers) do
			if not Core._alive or not Core.Flags.AutoBuyShop then break end
			if type(offer) == "table" and offer.id then
				local rem = Helpers.GetShopRemaining(offer, Helpers.ShopRotation)
				local price = tonumber(offer.price) or math.huge
				local kind = tostring(offer.kind or "")
				local ref = tostring(offer.ref or offer.id)
				local rarity = tostring(offer.rarity or "Common")
				local okKind = (filterKind == "All") or (kind == filterKind)
				local okRarity = (minRank == 0) or ((rarityRank[rarity] or 0) >= minRank)
				local okTarget = buyAll or (targets[ref] == true)
				if rem > 0 and price > 0 and cash >= price and okKind and okRarity and okTarget then
					local qty = math.min(rem, math.floor(cash / price))
					if qty >= 1 then
						local okB, resB, errB = Net.Invoke(shopBuy, offer.id, qty)
						if okB and resB == true then
							local spent = price * qty
							cash -= spent
							Stats.spent += spent
							boughtAny = true
							if type(Helpers.Inventory) == "table" then
								if type(Helpers.Inventory.shop) ~= "table" or Helpers.Inventory.shop.Rotation ~= Helpers.ShopRotation then
									Helpers.Inventory.shop = { Rotation = Helpers.ShopRotation, Used = {} }
								end
								Helpers.Inventory.shop.Used = Helpers.Inventory.shop.Used or {}
								Helpers.Inventory.shop.Used[offer.id] = (tonumber(Helpers.Inventory.shop.Used[offer.id]) or 0) + qty
							end
							local totalAmt = qty * (tonumber(offer.amount) or 1)
							logAction("SHOP", string.format("ซื้อ %dx %s (-¥%s)", totalAmt, Helpers.GetShopOfferName(offer), Helpers.Format(spent)), true)
							task.wait(0.15)
						elseif errB then
							logAction("SHOP", "ซื้อไม่สำเร็จ (" .. Helpers.GetShopOfferName(offer) .. "): " .. tostring(errB), false)
							Loops.lastShopAt = os.clock() + 1.5
							break
						end
					end
				end
			end
		end

		if boughtAny and Helpers.RefreshShop() and Core._rebuildShopUI then
			pcall(Core._rebuildShopUI)
		end
	end

	function Loops.StartAutoBuyShop()
		if Core.Flags.AutoBuyShop then
			Core:Loop("AutoBuyShop", "AutoBuyShop", 1.5, Loops.AutoBuyShopTick)
		end
	end

	function Loops.RequestSkillSync()
		local now = os.clock()
		if now - (Loops.lastSkillSyncAt or 0) < 4 then return end
		Loops.lastSkillSyncAt = now
		local req = Net.Remote("RequestInventory")
		if req and req:IsA("RemoteEvent") then
			pcall(function() req:FireServer() end)
		end
	end

	function Loops.AutoUpgradeSkillTick()
		if os.clock() < (Loops.skillBackoffUntil or 0) then return end
		if not Helpers._skillSynced then
			Loops.RequestSkillSync()
			return
		end
		local defs = Helpers.GetUpgradeDefs()
		if not (defs and type(defs.Order) == "table" and type(defs.Get) == "function" and type(defs.ArePrerequisitesMet) == "function") then return end
		local remote = Net.Remote("PurchaseSkillNode")
		if not remote then return end

		local cash = Helpers.GetCash()
		local bestNode, bestPrice = nil, math.huge
		for _, id in ipairs(defs.Order) do
			if Helpers.SkillTree[id] ~= true then
				local node = defs.Get(id)
				if node and defs.ArePrerequisitesMet(Helpers.SkillTree, node) then
					local price = tonumber(node.Price) or 0
					if price <= cash and price < bestPrice then
						bestNode, bestPrice = node, price
					end
				end
			end
		end
		if not bestNode then return end

		local ok, res, err = Net.Invoke(remote, bestNode.Id)
		if ok and res == true then
			Helpers.SkillTree[bestNode.Id] = true
			logAction("SKILL", string.format("อัปเกรด %s (-¥%s)", tostring(bestNode.DisplayName or bestNode.Id), Helpers.Format(bestPrice)), true)
		else
			Loops.skillBackoffUntil = os.clock() + 3
			logAction("SKILL", string.format("อัปเกรด %s ไม่สำเร็จ: %s", tostring(bestNode.DisplayName or bestNode.Id), tostring(err or res)), false)
		end
	end

	function Loops.StartAutoUpgradeSkill()
		if Core.Flags.AutoUpgradeSkill then
			if not Helpers._skillSynced then Loops.RequestSkillSync() end
			Core:Loop("AutoUpgradeSkill", "AutoUpgradeSkill", 0.6, Loops.AutoUpgradeSkillTick)
		end
	end

	function Loops.InitAntiAfk()
		if Loops._antiAfkInit then return end
		Loops._antiAfkInit = true
		Core:Connect(LocalPlayer.Idled, function()
			if not Core.Flags.AntiAfk then return end
			local ok = pcall(function()
				local vu = game:GetService("VirtualUser")
				vu:CaptureController()
				vu:ClickButton2(Vector2.new(0, 0))
			end)
			if ok then
				local now = os.clock()
				if now - (Loops._lastAntiAfkLogAt or 0) >= 300 then
					Loops._lastAntiAfkLogAt = now
					logAction("SYS", "Anti-AFK ทำงาน (รีเซ็ตเวลา Idle)", true)
				end
			end
		end)
	end

	function Loops.HideAfkNotice()
		local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg then return end
		local onScreen = pg:FindFirstChild("OnScreen")
		local afk = onScreen and onScreen:FindFirstChild("AFK")
		if afk and afk:IsA("GuiObject") then
			if afk.Visible then afk.Visible = false end
			if Loops._afkVisInst ~= afk then
				if Loops._afkVisConn then pcall(function() Loops._afkVisConn:Disconnect() end) end
				Loops._afkVisInst = afk
				Loops._afkVisConn = Core:Connect(afk:GetPropertyChangedSignal("Visible"), function()
					if Core.Flags.AntiAfk and afk.Visible then
						afk.Visible = false
					end
				end)
			end
		end
		local tpScreen = pg:FindFirstChild("AfkTeleportScreen")
		if tpScreen then pcall(function() tpScreen:Destroy() end) end
	end

	function Loops.AntiAfkTick()
		Loops.HideAfkNotice()
		pcall(function()
			local vim = game:GetService("VirtualInputManager")
			vim:SendKeyEvent(true, Enum.KeyCode.F15, false, game)
			task.wait(0.03)
			vim:SendKeyEvent(false, Enum.KeyCode.F15, false, game)
		end)
		local afkRemote = Net.Remote("AfkActive")
		if afkRemote and afkRemote:IsA("RemoteEvent") then
			pcall(function() afkRemote:FireServer() end)
		end
	end

	function Loops.StartAntiAfk()
		Loops.InitAntiAfk()
		if Core.Flags.AntiAfk then
			Loops.HideAfkNotice()
			Core:Loop("AntiAfk", "AntiAfk", 35, Loops.AntiAfkTick)
		end
	end

	function Loops.AutoBuyTick()
		local now = os.clock()
		if Core.Busy or Loops.battleBusy or Core:InTransition() or now < Loops.backoffUntil or now < (Loops._buyFullUntil or 0) or Helpers.IsRaidPlace() or Helpers.IsBossPlace() then return end
		if not Helpers.IsAlive() then return end
		local list, folder = Loops.SelectTargets()
		if not list or #list == 0 then return end
		Core.Busy = true
		for _, entry in ipairs(list) do
			local tNow = os.clock()
			if not (Core._alive and Core.Flags.AutoBuyChest) or Loops.battleBusy or Core:InTransition() or tNow < Loops.backoffUntil or tNow < (Loops._buyFullUntil or 0) then break end
			local ok, bought = pcall(Loops.BuyChest, entry, folder)
			if not ok then
				logAction("ERR", bought, false)
			elseif bought then
				break
			end
		end
		Core.Busy = false
	end

	function Loops.StartAutoBuy()
		if Core.Flags.AutoBuyChest then
			Core:Loop("AutoBuyChest", "AutoBuyChest", 0.25, Loops.AutoBuyTick)
		end
	end

	function Loops.AutoBuyFreeTick()
		if Core.Flags.AutoBuyChest then return end
		local now = os.clock()
		if Core.Busy or Loops.battleBusy or Core:InTransition() or now < Loops.backoffUntil or now < (Loops._buyFullUntil or 0) or Helpers.IsRaidPlace() or Helpers.IsBossPlace() then return end
		if not Helpers.IsAlive() then return end
		local plot = Helpers.GetPlot()
		local folder = plot and plot:FindFirstChild("ActiveChests")
		if not folder then return end
		for _, chest in ipairs(folder:GetChildren()) do
			if chest:IsA("Model") and (Loops.attempts[chest] or 0) < 3 and Helpers.ChestPrice(chest) == 0 then
				Core.Busy = true
				local ok, err = pcall(Loops.BuyChest, { chest = chest, price = 0, tier = Helpers.ChestTier(chest) }, folder)
				Core.Busy = false
				if not ok then logAction("ERR", err, false) end
				break
			end
		end
	end

	function Loops.StartAutoBuyFree()
		if Core.Flags.AutoBuyFreeChest then
			Core:Loop("AutoBuyFreeChest", "AutoBuyFreeChest", 0.35, Loops.AutoBuyFreeTick)
		end
	end

	-- Rogue Like Auto-Pick & Smart Reroll (Wave 50+ Push Meta)
	do
		local ROGUE_RARITY_ORDER = {
			Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5,
			Mythic = 6, Heroic = 7, Radiant = 8, Divine = 9, Celestial = 10,
			Secret = 11, Bloodmoon = 12, Godly = 13, Forbidden = 14, Fusion = 15,
		}
		local ROGUE_TIER_ORDER = { Common = 1, Rare = 2, Epic = 3, Legendary = 4, Mythic = 5 }
		local ROGUE_MUT_MULT = { Silver = 1.3, Gold = 1.75, Diamond = 2.5, Shadow = 3.125 }
		local ROGUE_RELIC_META = {
			PhoenixFeather = { base = 90000, tierW = 4000, sub = 50 },
			VeteransBond = { base = 80000, tierW = 4500, sub = 45 },
			Momentum = { base = 78000, tierW = 4500, sub = 40 },
			WarChest = { base = 76000, tierW = 4500, sub = 35 },
			IronWall = { base = 68000, tierW = 4500, sub = 32, lateBase = 84000 },
			LuckyCoin = { base = 74000, tierW = 4000, sub = 30, lateBase = 52000 },
			TrainingRegimen = { base = 60000, tierW = 3500, sub = 22 },
			GamblersDice = { base = 56000, tierW = 3500, sub = 18 },
			LoneWolf = { base = 52000, tierW = 3500, sub = 12 },
			GlassCannon = { base = 30000, tierW = 2000, sub = 5, risky = true },
		}
		local ROGUE_BLESSING_SUB = {
			Leech = 55, Might = 50, Bulwark = 48, Haste = 45, Vigor = 44,
			Ferocity = 42, Renewal = 40, Focus = 28, Evasion = 24, Insight = 10,
		}
		local rogueConn = nil
		local rogueBusy = false
		local lastRoguePayload = nil
		local rogueOfferCount = 0
		local rogueRunHistory = {}

		local function saveRogueHistory(entry)
			table.insert(rogueRunHistory, entry)
			if #rogueRunHistory > 120 then table.remove(rogueRunHistory, 1) end
			if type(writefile) == "function" then
				pcall(function()
					writefile("kuykuy_rogue_history.json", HttpService:JSONEncode(rogueRunHistory))
				end)
			end
		end

		local ROGUE_ROLE_MAP = {
			Healer = "Support", Buffer = "Support", Commander = "Support", Controller = "Support",
			Guardian = "Tank", ["Royal Guard"] = "Tank", Regenerator = "Tank",
		}
		local function getRogueUnitInfo(unitName, fallbackTier)
			local rarity = (type(fallbackTier) == "string" and ROGUE_RARITY_ORDER[fallbackTier]) and fallbackTier or "Common"
			local roleBucket = "Damage"
			if unitName then
				local assets = ReplicatedStorage:FindFirstChild("Assets")
				local units = assets and assets:FindFirstChild("Units")
				local model = units and units:FindFirstChild(unitName)
				if model then
					local rAttr = model:GetAttribute("Rarity")
					if type(rAttr) == "string" and ROGUE_RARITY_ORDER[rAttr] then rarity = rAttr end
					local arch = model:GetAttribute("Arch")
					local classAttr = model:GetAttribute("Class")
					local roleAttr = model:GetAttribute("Role")
					if arch == "Tank" or classAttr == "Tank" or ROGUE_ROLE_MAP[tostring(roleAttr)] == "Tank" then
						roleBucket = "Tank"
					elseif arch == "Support" or classAttr == "Support" or ROGUE_ROLE_MAP[tostring(roleAttr)] == "Support" then
						roleBucket = "Support"
					end
				end
			end
			return rarity, roleBucket
		end

		local function getRogueRoleCounts(roster)
			local counts = { Tank = 0, Support = 0, Damage = 0 }
			if type(roster) ~= "table" or type(roster.units) ~= "table" then return counts end
			for _, u in ipairs(roster.units) do
				local _, bucket = getRogueUnitInfo(u.name, u.rarity)
				counts[bucket] = (counts[bucket] or 0) + 1
			end
			return counts
		end

		local function rogueUnitPower(u)
			local rIdx = ROGUE_RARITY_ORDER[tostring(u.rarity or "Common")] or 1
			local stars = tonumber(u.stars) or 0
			local mut = ROGUE_MUT_MULT[tostring(u.mutation or "")] or 1
			local lv = tonumber(u.level) or 1
			return (rIdx * 10000) + (stars * 1000) + (mut * 200) + lv
		end

		local function findWeakestRogueUnit(roster, incomingRole)
			if type(roster) ~= "table" or type(roster.units) ~= "table" then return nil end
			local roleCounts = getRogueRoleCounts(roster)
			local weakest, weakestScore = nil, math.huge
			for _, u in ipairs(roster.units) do
				local _, bucket = getRogueUnitInfo(u.name, u.rarity)
				local isProtected = (roleCounts[bucket] or 0) <= 1 and bucket ~= incomingRole
				if not isProtected then
					local sc = rogueUnitPower(u)
					if sc < weakestScore then weakestScore = sc; weakest = u end
				end
			end
			if not weakest then
				for _, u in ipairs(roster.units) do
					local sc = rogueUnitPower(u)
					if sc < weakestScore then weakestScore = sc; weakest = u end
				end
			end
			return weakest
		end

		local function matchRogueSub(title, map)
			if type(title) ~= "string" then return nil end
			local lower = string.lower(title)
			for k, v in pairs(map) do
				if string.find(lower, string.lower(k), 1, true) then return v end
			end
			return nil
		end

		local function getBaseHpPct(roster)
			if type(roster) ~= "table" then return 1 end
			local hp = tonumber(roster.baseHp or roster.baseHP or roster.hp)
			local maxHp = tonumber(roster.baseMaxHp or roster.baseMaxHP or roster.maxHp or roster.maxHP)
			if hp and maxHp and maxHp > 0 then return hp / maxHp end
			return 1
		end

		local function evalRogueOffer(offer, roster, wave)
			local kind = tostring(offer.kind or "")
			local tier = tostring(offer.tier or "Common")
			local tierIdx = ROGUE_TIER_ORDER[tier] or 1
			local w = tonumber(wave) or 1
			local score, swapUid, isBottom3 = 20000, nil, false
			local reason = kind .. " (" .. tier .. ")"

			if kind == "Fuse" then
				score = 95000 + (tierIdx * 6000)
			elseif kind == "Ascend" then
				score = 88000 + (tierIdx * 5500)
			elseif kind == "Star" then
				score = 82000 + (tierIdx * 5000)
			elseif kind == "Mutation" then
				score = 78000 + (tierIdx * 5000)
			elseif kind == "Relic" then
				local info = ROGUE_RELIC_META[tostring(offer.id or "")] or matchRogueSub(offer.title, ROGUE_RELIC_META)
				if info then
					local baseVal = (w >= 20 and info.lateBase) or info.base
					score = baseVal + (tierIdx * info.tierW) + info.sub
					if info.risky then isBottom3 = true end
				else
					score = 56000 + (tierIdx * 3500)
				end
			elseif kind == "Grades" then
				score = 64000 + (tierIdx * 4000)
			elseif kind == "Passive" then
				score = 62000 + (tierIdx * 4000)
			elseif kind == "Blessing" then
				local sub = matchRogueSub(offer.title, ROGUE_BLESSING_SUB) or 15
				score = 38000 + (tierIdx * 3500) + sub
				isBottom3 = true
			elseif kind == "Recruit" then
				local offerRarity, offerRole = getRogueUnitInfo(offer.unitName, tier)
				local offerRarityIdx = ROGUE_RARITY_ORDER[offerRarity] or 1
				local unitCount = (type(roster) == "table" and type(roster.units) == "table") and #roster.units or 0
				local roleCounts = getRogueRoleCounts(roster)
				local needsRole = (roleCounts[offerRole] or 0) == 0

				if not offer.full or unitCount < 5 then
					local roleBonus = needsRole and 30000 or 0
					score = 200000 + roleBonus + (offerRarityIdx * 150) + (tierIdx * 20)
					reason = string.format("Recruit %s [%s/%s]%s (เติมทีม %d/5)", tostring(offer.unitName), offerRarity, offerRole, needsRole and " ★ขาดสาย" or "", unitCount)
				else
					local weakest = findWeakestRogueUnit(roster, offerRole)
					local weakRarityIdx = weakest and (ROGUE_RARITY_ORDER[tostring(weakest.rarity or "Common")] or 1) or 1
					local diff = offerRarityIdx - weakRarityIdx
					if weakest and needsRole then
						swapUid = tostring(weakest.uid)
						score = 160000 + (offerRarityIdx * 150) + (tierIdx * 20)
						reason = string.format("Recruit %s [%s/%s] ★เติมสายที่ขาด > แทน %s", tostring(offer.unitName), offerRarity, offerRole, tostring(weakest.name))
					elseif weakest and diff >= 2 then
						swapUid = tostring(weakest.uid)
						score = 110000 + (diff * 4500) + (tierIdx * 2500)
						reason = string.format("Recruit %s [%s/%s] ★อัปเกรดใหญ่ > แทน %s [%s]", tostring(offer.unitName), offerRarity, offerRole, tostring(weakest.name), tostring(weakest.rarity))
					elseif weakest and diff == 1 then
						swapUid = tostring(weakest.uid)
						local highRarityBoost = (offerRarityIdx >= 6) and 18000 or 0
						score = 66000 + highRarityBoost + (tierIdx * 3500) + offerRarityIdx
						reason = string.format("Recruit %s [%s/%s] > แทน %s [%s]", tostring(offer.unitName), offerRarity, offerRole, tostring(weakest.name), tostring(weakest.rarity))
					else
						swapUid = weakest and tostring(weakest.uid) or nil
						score = 28000 + (tierIdx * 2000) + offerRarityIdx
						isBottom3 = true
						reason = string.format("Recruit %s [%s/%s] (ไม่ดีกว่าทีม)", tostring(offer.unitName), offerRarity, offerRole)
					end
				end
			elseif kind == "Base" then
				local hpPct = getBaseHpPct(roster)
				if hpPct <= 0.45 then
					score = 85000 + (tierIdx * 3000)
					reason = string.format("Base (%s) ★ฉุกเฉิน HP %.0f%%", tier, hpPct * 100)
				else
					score = 20000 + (tierIdx * 2000)
					isBottom3 = true
				end
			end

			return { offer = offer, score = score, swapUid = swapUid, isBottom3 = isBottom3, reason = reason }
		end

		local function handleRogueOffers(payload, roguePick)
			if rogueBusy or not Core.Flags.AutoRoguePick then return end
			rogueBusy = true
			local offers = payload.offers
			if type(offers) ~= "table" or #offers == 0 then rogueBusy = false return end

			if payload.starter then
				rogueOfferCount = 1
				rogueRunHistory = {}
			else
				rogueOfferCount = rogueOfferCount + 1
			end

			local rawWave = tonumber(payload.wave or (payload.roster and payload.roster.wave))
			local wave = rawWave or rogueOfferCount
			local ranked = {}
			for _, o in ipairs(offers) do
				table.insert(ranked, evalRogueOffer(o, payload.roster, wave))
			end
			table.sort(ranked, function(a, b) return a.score > b.score end)

			local offerSummary = {}
			for _, item in ipairs(ranked) do
				table.insert(offerSummary, { kind = item.offer.kind, tier = item.offer.tier, title = item.offer.title or item.offer.unitName, score = item.score, reason = item.reason })
			end

			local canReroll = Core.Flags.AutoRogueReroll and (not payload.starter) and ((tonumber(payload.roster and payload.roster.rerolls) or 0) > 0)
			local allBottom3 = true
			for _, item in ipairs(ranked) do
				if not item.isBottom3 then allBottom3 = false break end
			end
			local weakMidLate = (wave >= 15) and ranked[1] and (ranked[1].score < 68000)

			if canReroll and (allBottom3 or weakMidLate) then
				logAction("ROGUE", string.format("W%d ของไม่แรงพอ (Top=%d) → รีโรล (เหลือ %d)", wave, ranked[1] and ranked[1].score or 0, tonumber(payload.roster.rerolls) or 0), true)
				saveRogueHistory({ wave = wave, action = "Reroll", rerolls = tonumber(payload.roster.rerolls) or 0, offers = offerSummary })
				rogueBusy = false
				local ok, res, err = Net.Invoke(roguePick, "Reroll")
				if not ok or res == false then
					logAction("ROGUE", "รีโรลไม่สำเร็จ: " .. tostring(err or res), true)
					if ranked[1] then
						Net.Invoke(roguePick, ranked[1].offer.id, ranked[1].swapUid)
						lastRoguePayload = nil
					end
				end
				return
			end

			local best = ranked[1]
			if best then
				logAction("ROGUE", string.format("W%d เลือก: %s (Score=%d)", wave, best.reason, best.score), true)
				saveRogueHistory({ wave = wave, action = "Pick", picked = best.reason, score = best.score, offers = offerSummary })
				local ok, res, err = Net.Invoke(roguePick, best.offer.id, best.swapUid)
				if not ok or res == false then
					logAction("ROGUE", "เลือกการ์ดไม่สำเร็จ: " .. tostring(err or res), true)
				else
					lastRoguePayload = nil
				end
			end
			rogueBusy = false
		end

		function Loops.StopAutoRogue()
			rogueBusy = false
			if rogueConn then
				rogueConn:Disconnect()
				rogueConn = nil
			end
		end

		function Loops.StartAutoRogue()
			Loops.StopAutoRogue()
			local ev = ReplicatedStorage:FindFirstChild("Events")
			local ai = ev and ev:FindFirstChild("AnimeIdle")
			local rogueEvent = ai and ai:FindFirstChild("RogueEvent")
			local roguePick = ai and ai:FindFirstChild("RoguePick")
			if not (rogueEvent and roguePick) then return end
			rogueConn = rogueEvent.OnClientEvent:Connect(function(payload)
				if type(payload) ~= "table" then return end
				if payload.t == "offers" then
					lastRoguePayload = payload
					if Core.Flags.AutoRoguePick then
						task.spawn(handleRogueOffers, payload, roguePick)
					end
				end
			end)
			if Core.Flags.AutoRoguePick and lastRoguePayload then
				task.spawn(handleRogueOffers, lastRoguePayload, roguePick)
			end
		end
	end

	-- Notify & InventoryChanged listeners
	task.spawn(function()
		local ev = ReplicatedStorage:WaitForChild("Events", 10)
		ev = ev and ev:WaitForChild("AnimeIdle", 10)
		if not (ev and Core._alive) then return end
		local invChanged = ev:FindFirstChild("InventoryChanged")
		if invChanged and invChanged:IsA("RemoteEvent") then
			Core:Connect(invChanged.OnClientEvent, function(data)
				if type(data) == "table" then
					Helpers.Inventory = data
					Helpers._invSeq = (Helpers._invSeq or 0) + 1
					if type(data.skillTree) == "table" then
						Helpers.SkillTree = data.skillTree
						Helpers._skillSynced = true
					end
					Core._pendingShopRebuild = true
					Core._pendingTeamRebuild = true
					if Core.Flags.AutoPlaceChest and type(data.chests) == "table" and next(data.chests) ~= nil then
						task.defer(Loops.AutoPlaceTick)
					end
				end
			end)
			local reqInvInit = ev:FindFirstChild("RequestInventory")
			if reqInvInit and reqInvInit:IsA("RemoteEvent") then
				pcall(function() reqInvInit:FireServer() end)
			end
		end
		local travelFade = ev:FindFirstChild("TravelFade")
		if travelFade and travelFade:IsA("RemoteEvent") then
			Core:Connect(travelFade.OnClientEvent, function(_mode, dur)
				Core:MarkTransition((tonumber(dur) or 0.8) + 0.6)
			end)
		end
		local function bindShopChanged(sc)
			if not (sc and sc:IsA("RemoteEvent")) then return end
			Core:Connect(sc.OnClientEvent, function()
				Core._pendingShopRebuild = true
				if Core.Flags.AutoBuyShop then
					task.defer(Loops.AutoBuyShopTick)
				end
			end)
		end
		bindShopChanged(ev:FindFirstChild("ShopChanged"))
		local function bindRaidQueue(rq)
			if not (rq and rq:IsA("RemoteEvent")) then return end
			Core:Connect(rq.OnClientEvent, function(payload)
				if type(payload) ~= "table" then return end
				local isBoss = Helpers.IsBossPlace()
				if payload.state == "building" or payload.state == "queued" then
					if LocalPlayer:GetAttribute("InRaid") == true or LocalPlayer:GetAttribute("InBattle") == true then return end
					if isBoss then
						if Loops.bossQueueState ~= payload.state then
							Loops.bossQueueState = payload.state
							Loops.bossQueueStateAt = os.clock()
							if payload.state == "building" then
								Loops.bossStartSentAt = 0
							end
						end
						Helpers.RaidQueueState = payload
					else
						if Loops.raidQueueState ~= payload.state then
							Loops.raidQueueState = payload.state
							Loops.raidQueueStateAt = os.clock()
							if payload.state == "building" then
								Loops.raidStartSentAt = 0
							end
						end
						Helpers.RaidQueueState = payload
						if payload.leader then
							if payload.state == "building" and Core.Flags.AutoRaid and not Loops.raidSetupBusy then
								task.defer(function()
									if Core._alive and Core.Flags.AutoRaid and Helpers.IsRaidPlace() and not Loops.raidSetupBusy then
										Loops.ApplyRaidSetup(payload)
									end
								end)
							elseif payload.state == "queued" and Core.Flags.RaidStartNow then
								task.delay(0.12, function()
									if Core._alive and Core.Flags.RaidStartNow and Helpers.IsRaidPlace() then
										Loops.TryRaidStartNow()
									end
								end)
							end
						end
					end
				elseif payload.state == "replay" then
					local nowEv = os.clock()
					if isBoss then
						local firstState = Loops.bossReplayState == nil
						Loops.bossReplayState = payload
						Loops.bossReplayMine = payload.mine == true
						if Core.Flags.AutoBossReplay and not Loops.bossReplayMine then
							if firstState or (Loops.bossReplaySentAt > 0 and nowEv - Loops.bossReplaySentAt >= 0.25) then
								Loops.bossReplaySentAt = 0
							end
							task.defer(function()
								if not (Core._alive and Core.Flags.AutoBossReplay and Helpers.IsBossPlace()) then return end
								Loops.TryBossReplay(true)
							end)
						end
					else
						local firstState = Loops.raidReplayState == nil
						Loops.raidReplayState = payload
						Loops.raidReplayMine = payload.mine == true
						if Core.Flags.AutoRaidReplay and not Loops.raidReplayMine then
							if firstState or (Loops.raidReplaySentAt > 0 and nowEv - Loops.raidReplaySentAt >= 0.25) then
								Loops.raidReplaySentAt = 0
							end
							task.defer(function()
								if not (Core._alive and Core.Flags.AutoRaidReplay and Helpers.IsRaidPlace()) then return end
								Loops.TryRaidReplay(true)
							end)
						end
					end
				elseif payload.state == "replayGo" or payload.state == "idle" or payload.state == "left" or payload.state == "started" or payload.state == "fighting" or payload.state == "closed" or payload.state == "cancelled" then
					Helpers.RaidQueueState = nil
					if isBoss then
						Loops.bossQueueState = nil
						Loops.bossStartSentAt = 0
						Loops.ResetBossReplayState()
					else
						Loops.raidQueueState = nil
						Loops.raidStartSentAt = 0
						Loops.ResetRaidReplayState()
					end
				end
			end)
		end
		local function bindResultsUI(res)
			if not res then return end
			task.spawn(function()
				local es = res:FindFirstChild("EndScreen") or res:WaitForChild("EndScreen", 10)
				if Core._alive and es and es:IsA("GuiObject") then
					local function onEndVisible()
						if es.Visible then
							if Core.Flags.AutoBossReplay and Helpers.IsBossPlace() then
								Loops.bossEndScreenAt = 0
								Loops.bossReplayMine = false
								Loops.bossReplaySentAt = 0
								Loops.bossReplayTries = 0
								task.defer(Loops.TryBossReplay, true)
							elseif Core.Flags.AutoRaidReplay and Helpers.IsRaidPlace() then
								Loops.raidEndScreenAt = 0
								Loops.raidReplayMine = false
								Loops.raidReplaySentAt = 0
								Loops.raidReplayTries = 0
								task.defer(Loops.TryRaidReplay, true)
							end
						else
							Loops._storyEndHandled = false
							Loops._storyInvRequested = false
							Loops._nextEndHandled = false
							if Helpers.IsBossPlace() then
								Loops.ResetBossReplayState()
							elseif Helpers.IsRaidPlace() then
								Loops.ResetRaidReplayState()
							end
						end
					end
					Core:Connect(es:GetPropertyChangedSignal("Visible"), onEndVisible)
					if es.Visible then onEndVisible() end
				end
			end)
			task.spawn(function()
				local rev = res:FindFirstChild("Reveal") or res:WaitForChild("Reveal", 10)
				if Core._alive and rev and rev:IsA("GuiObject") then
					Core:Connect(rev:GetPropertyChangedSignal("Visible"), function()
						if rev.Visible then
							if Core.Flags.AutoBossReplay and Helpers.IsBossPlace() then
								task.defer(Loops.TryBossReplay, false)
							elseif Core.Flags.AutoRaidReplay and Helpers.IsRaidPlace() then
								task.defer(Loops.TryRaidReplay, false)
							end
						end
					end)
				end
			end)
		end
		local pgNow = LocalPlayer:FindFirstChild("PlayerGui")
		if pgNow then
			bindResultsUI(pgNow:FindFirstChild("Results"))
			Core:Connect(pgNow.ChildAdded, function(ch)
				if ch.Name == "Results" then
					task.defer(bindResultsUI, ch)
				end
			end)
		end
		Core:Connect(LocalPlayer:GetAttributeChangedSignal("InBattle"), function()
			if LocalPlayer:GetAttribute("InBattle") == true then
				Core:MarkTransition(1.0)
				Loops.raidBattleStartedAt = os.clock()
				Loops.raidTargetWaveAt = 0
				Loops.raidWaveArmed = false
				Loops.raidQuitTriggered = false
			else
				Core:MarkTransition(2.0)
				Loops.raidBattleStartedAt = 0
				Loops.raidTargetWaveAt = 0
				Loops.raidWaveArmed = false
				Loops.raidQuitTriggered = false
				task.delay(1.2, function()
					if not Core._alive then return end
					Core:PruneConns()
					pcall(collectgarbage, "step", 200)
				end)
			end
		end)
		Core:Connect(LocalPlayer:GetAttributeChangedSignal("BattleFloor"), function()
			if Core.Flags.AutoRaid and Helpers.IsRaidPlace() and (tonumber(Core.Flags.RaidEndWave) or 0) > 0 then
				task.defer(Loops.TryRaidEndWave)
			end
		end)
		local function bindBossEvent(be)
			if not (be and be:IsA("RemoteEvent")) then return end
			Core:Connect(be.OnClientEvent, function(payload)
				if type(payload) == "table" and payload.t == "boss" then
					Helpers.RaidQueueState = nil
					Loops.bossQueueState = nil
					Loops.bossStartSentAt = 0
					Loops.ResetBossReplayState()
					if payload.phase then
						logAction("BOSS", "Boss Phase " .. tostring(payload.phase), true)
					end
				end
			end)
		end
		bindRaidQueue(ev:FindFirstChild("RaidQueue"))
		bindBossEvent(ev:FindFirstChild("BossEvent"))
		Core:Connect(ev.ChildAdded, function(ch)
			table.clear(Net._cache)
			if ch.Name == "RaidQueue" then bindRaidQueue(ch) end
			if ch.Name == "BossEvent" then bindBossEvent(ch) end
			if ch.Name == "ShopChanged" then bindShopChanged(ch) end
			local lower = ch.Name:lower()
			if lower:find("pvp", 1, true) or lower:find("raid", 1, true) or lower:find("boss", 1, true) or lower:find("shop", 1, true) then
				Core._pendingSyncReason = Core._pendingSyncReason or ""
				Core._syncQueuedAt = os.clock()
			end
		end)
		local notify = ev:WaitForChild("Notify", 10)
		if not (notify and notify:IsA("RemoteEvent") and Core._alive) then return end
		Core:Connect(notify.OnClientEvent, function(msg, kind)
			if os.clock() - Loops.lastBuyAt > 2.5 then return end
			msg = tostring(msg)
			if kind ~= "Success" then
				Loops.backoffUntil = os.clock() + 5
				logAction("GAME", msg .. " (พัก 5s)", false)
			end
		end)
	end)

	-- =================================================================
	-- 6.5 ULTIMATE FPS BOOST + FARMING STATS OVERLAY
	-- =================================================================
	local FpsBoost = {
		active = false,
		render3DOff = false,
		fps = 0,
		savedProps = setmetatable({}, { __mode = "k" }),
		savedLighting = nil,
		savedTerrain = nil,
		savedQuality = nil,
		_descConn = nil,
		_fpsConn = nil,
		_uiThread = nil,
		_scanThread = nil,
		_optThread = nil,
		_pendingOpt = {},
		_lastLogVer = -1,
		_capApplied = false,
		_gui = nil,
		_fullFrame = nil,
		_miniFrame = nil,
		_refs = {},
	}

	function FpsBoost.GetCapOptions()
		return {
			{ id = "0", name = "ไม่จำกัด (Max)" },
			{ id = "30", name = "30 FPS" },
			{ id = "60", name = "60 FPS" },
			{ id = "15", name = "15 FPS (ประหยัดสุด)" },
		}
	end

	local function setPropRaw(inst: any, prop: string, val: any)
		inst[prop] = val
	end

	local function setPartLowPoly(inst: BasePart)
		inst.Material = Enum.Material.SmoothPlastic
		inst.CastShadow = false
		inst.Reflectance = 0
	end

	local function saveProp(inst: Instance, prop: string, curVal: any)
		local bucket = FpsBoost.savedProps[inst]
		if not bucket then
			local cnt = (FpsBoost._savedCount or 0)
			if cnt >= 2500 then return end
			FpsBoost._savedCount = cnt + 1
			bucket = {}
			FpsBoost.savedProps[inst] = bucket
		end
		if bucket[prop] == nil then
			if curVal ~= nil then
				bucket[prop] = curVal
			else
				local ok, val = pcall(function() return (inst :: any)[prop] end)
				if ok then bucket[prop] = val end
			end
		end
	end

	local function isOptimizableVisual(inst: Instance): boolean
		return inst:IsA("BasePart")
			or inst:IsA("ParticleEmitter")
			or inst:IsA("Trail")
			or inst:IsA("Beam")
			or inst:IsA("Fire")
			or inst:IsA("Smoke")
			or inst:IsA("Sparkles")
			or inst:IsA("Light")
			or inst:IsA("Explosion")
			or inst:IsA("Decal")
			or inst:IsA("Texture")
			or inst:IsA("PostEffect")
			or inst:IsA("Clouds")
			or inst:IsA("Atmosphere")
	end

	function FpsBoost.OptimizeInstance(inst: Instance)
		if not FpsBoost.active or not inst or not inst.Parent then return end
		if inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam")
			or inst:IsA("Fire") or inst:IsA("Smoke") or inst:IsA("Sparkles")
			or inst:IsA("Light") then
			local cur = (inst :: any).Enabled
			if cur then
				saveProp(inst, "Enabled", cur)
				pcall(setPropRaw, inst, "Enabled", false)
			end
		elseif inst:IsA("Explosion") then
			if inst.Visible then
				saveProp(inst, "Visible", true)
				pcall(setPropRaw, inst, "Visible", false)
			end
		elseif inst:IsA("Decal") or inst:IsA("Texture") then
			local cur = (inst :: any).Transparency
			if cur < 1 then
				saveProp(inst, "Transparency", cur)
				pcall(setPropRaw, inst, "Transparency", 1)
			end
		elseif inst:IsA("BasePart") then
			if FpsBoost.render3DOff then return end
			local mat = inst.Material
			local sh = inst.CastShadow
			local ref = inst.Reflectance
			if mat ~= Enum.Material.SmoothPlastic or sh or ref ~= 0 then
				if mat ~= Enum.Material.SmoothPlastic then saveProp(inst, "Material", mat) end
				if sh then saveProp(inst, "CastShadow", sh) end
				if ref ~= 0 then saveProp(inst, "Reflectance", ref) end
				pcall(setPartLowPoly, inst)
			end
		elseif inst:IsA("PostEffect") or inst:IsA("Clouds") then
			local cur = (inst :: any).Enabled
			if cur then
				saveProp(inst, "Enabled", cur)
				pcall(setPropRaw, inst, "Enabled", false)
			end
		elseif inst:IsA("Atmosphere") then
			if inst.Density ~= 0 then
				saveProp(inst, "Density", inst.Density)
				pcall(setPropRaw, inst, "Density", 0)
			end
		end
	end

	function FpsBoost.ApplyEnvironment()
		if not FpsBoost.savedLighting then
			local lSave = {}
			for _, prop in ipairs({ "GlobalShadows", "FogEnd", "EnvironmentDiffuseScale", "EnvironmentSpecularScale" }) do
				local ok, val = pcall(function() return (Lighting :: any)[prop] end)
				if ok then lSave[prop] = val end
			end
			FpsBoost.savedLighting = lSave
		end
		pcall(function()
			Lighting.GlobalShadows = false
			Lighting.FogEnd = 9e9
			Lighting.EnvironmentDiffuseScale = 0
			Lighting.EnvironmentSpecularScale = 0
		end)
		for _, ch in ipairs(Lighting:GetChildren()) do
			FpsBoost.OptimizeInstance(ch)
		end

		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			if not FpsBoost.savedTerrain then
				local tSave = {}
				for _, prop in ipairs({ "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "WaterTransparency" }) do
					local ok, val = pcall(function() return (terrain :: any)[prop] end)
					if ok then tSave[prop] = val end
				end
				FpsBoost.savedTerrain = tSave
			end
			pcall(function()
				terrain.WaterWaveSize = 0
				terrain.WaterWaveSpeed = 0
				terrain.WaterReflectance = 0
				terrain.WaterTransparency = 0
			end)
		end

		pcall(function()
			local rs = settings().Rendering
			if FpsBoost.savedQuality == nil then
				FpsBoost.savedQuality = rs.QualityLevel
			end
			rs.QualityLevel = Enum.QualityLevel.Level01
		end)
	end

	function FpsBoost.ApplyFpsCap()
		local capFn = (ENV and ENV.setfpscap) or setfpscap
		if type(capFn) == "function" then
			local cap = tonumber(Core.Flags.FpsBoostCap) or 0
			pcall(capFn, cap)
			FpsBoost._capApplied = true
		end
	end

	local function formatDuration(sec: number): string
		sec = math.max(0, math.floor(sec))
		local h = sec // 3600
		local m = (sec % 3600) // 60
		local s = sec % 60
		return string.format("%02d:%02d:%02d", h, m, s)
	end

	function FpsBoost.GetFarmingSummary()
		local inBattle = LocalPlayer:GetAttribute("InBattle") == true
		local battleKind = tostring(LocalPlayer:GetAttribute("BattleKind") or "")
		local battleFloor = tonumber(LocalPlayer:GetAttribute("BattleFloor")) or 0
		local inRaid = LocalPlayer:GetAttribute("InRaid") == true
		local pvpSide = LocalPlayer:GetAttribute("PvpSide")

		local activity = "💤 สแตนด์บาย (ยังไม่ได้เปิดโหมดฟาร์ม)"
		if battleKind == "Story" or (Core.Flags.AutoStory and not Helpers.IsBossPlace() and not Helpers.IsRaidPlace()) then
			local ls = type(Loops._lastStory) == "table" and Loops._lastStory or nil
			local world = ls and ls.world or tostring(Core.Flags.StoryWorld or "World_1")
			local act = ls and ls.level or (tonumber(Core.Flags.StoryAct) or 1)
			local diff = ls and ls.difficulty or tostring(Core.Flags.StoryDifficulty or "Easy")
			local stateTxt = inBattle and "กำลังต่อสู้" or "รอเข้าด่าน"
			activity = string.format("🗺️ ฟาร์มเนื้อเรื่อง: %s Act %d (%s) [%s]", tostring(world), tonumber(act) or 1, tostring(diff), stateTxt)
		elseif battleKind == "Dungeon" or Core.Flags.AutoDungeon then
			local dId = tostring(Core.Flags.DungeonId or "ShrineGrounds")
			local endF = tonumber(Core.Flags.DungeonEndFloor) or 10
			local flTxt = battleFloor > 0 and string.format("ชั้น %d/%d", battleFloor, endF) or (inBattle and "กำลังลุย" or "รอเข้าด่าน")
			activity = string.format("🏰 ฟาร์มดันเจียน: %s (%s)", dId, flTxt)
		elseif battleKind == "Raid" or inRaid or Helpers.IsRaidPlace() or Core.Flags.AutoRaid then
			local rDiff = tostring(Core.Flags.RaidDifficulty or "Easy")
			local waveTxt = battleFloor > 0 and ("Wave " .. tostring(battleFloor)) or (inBattle and "กำลังสู้" or "หน้าคิว Raid")
			activity = string.format("🔥 ฟาร์ม Raid: %s (%s)", rDiff, waveTxt)
		elseif battleKind == "Boss" or Helpers.IsBossPlace() or Core.Flags.AutoBoss then
			local bName = tostring(Helpers.BossToday or "Daily Boss")
			local bDiff = tostring(Core.Flags.BossDifficulty or "Easy")
			local st = inBattle and "กำลังสู้บอส" or "หน้าคิว Boss"
			activity = string.format("👹 ฟาร์ม Boss: %s (%s | %s)", bName, bDiff, st)
		elseif battleKind == "Pvp" or pvpSide ~= nil or Core.Flags.AutoPvp then
			local sideTxt = pvpSide and ("Side " .. tostring(pvpSide)) or (inBattle and "กำลังสู้" or "รอคิว")
			activity = string.format("⚔️ ฟาร์ม PvP (%s)", sideTxt)
		elseif Core.Flags.AutoBuyChest or Core.Flags.AutoOpenChest or Core.Flags.AutoBuyShop or Core.Flags.AutoBuyFreeChest then
			local parts = {}
			if Core.Flags.AutoBuyChest then table.insert(parts, "ซื้อกล่อง") end
			if Core.Flags.AutoBuyFreeChest then table.insert(parts, "กล่องฟรี") end
			if Core.Flags.AutoOpenChest then table.insert(parts, "เปิดกล่อง") end
			if Core.Flags.AutoBuyShop then table.insert(parts, "ซื้อร้านค้า") end
			activity = "📦 ฟาร์มล็อบบี้: " .. table.concat(parts, " + ")
		end

		local activeList = {}
		local labels = {
			{ "AutoBuyChest", "ซื้อกล่อง" },
			{ "AutoBuyFreeChest", "กล่องฟรี" },
			{ "AutoOpenChest", "เปิดกล่อง" },
			{ "AutoBuyShop", "ร้านค้า" },
			{ "AutoStory", "เนื้อเรื่อง" },
			{ "AutoDungeon", "ดันเจียน" },
			{ "AutoRaid", "Raid" },
			{ "AutoBoss", "Boss" },
			{ "AutoPvp", "PvP" },
			{ "AutoAscendUnit", "Ascend" },
			{ "AutoSellUnits", "ขายยูนิต" },
			{ "AutoUpgradeSkill", "อัพสกิล" },
			{ "AutoClaimBattlePass", "รับ BP" },
			{ "AutoClaimWeekly", "รับ Weekly" },
		}
		for _, pair in ipairs(labels) do
			if Core.Flags[pair[1]] == true then
				table.insert(activeList, pair[2])
			end
		end

		local ping = 0
		pcall(function()
			ping = math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue())
		end)

		local cash = Helpers.GetCash()
		local baseCash = Stats.startCash or cash
		local deltaCash = cash - baseCash
		local deltaPrefix = deltaCash >= 0 and "+" or "-"

		local logLines = {}
		for i = 1, math.min(#Stats.logs, 5) do
			local e = Stats.logs[i]
			local col = e.ok and "#7CFC8A" or "#FF7070"
			local clean = e.msg:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
			table.insert(logLines, string.format('<font color="%s">[%s] %s</font> %s', col, e.time, e.cat, clean))
		end

		return {
			activity = activity,
			activeModules = #activeList > 0 and table.concat(activeList, " • ") or "ไม่มีระบบอัตโนมัติที่เปิดอยู่",
			fps = math.max(0, math.floor(FpsBoost.fps + 0.5)),
			ping = ping,
			uptime = formatDuration(os.time() - (Stats.startedAt or os.time())),
			cashText = string.format("¥%s (%s¥%s)", Helpers.Format(cash), deltaPrefix, Helpers.Format(math.abs(deltaCash))),
			chestText = string.format("ซื้อ %d (¥%s) | เปิด %d | ร้าน %d", Stats.bought, Helpers.Format(Stats.spent), Stats.opened, Stats.shopBought),
			runsText = string.format("Story %d | Dgn %d | Raid %d | Boss %d | PvP %d", Stats.storyRuns, Stats.dungeonRuns, Stats.raidRuns, Stats.bossRuns, Stats.pvpRuns),
			currencyText = string.format("Raid: %s | PvP: %s | BP Lv.%d | Ascend: %d",
				Helpers.Format(tonumber(LocalPlayer:GetAttribute("RaidCoins")) or 0),
				Helpers.Format(tonumber(LocalPlayer:GetAttribute("PvpTokens")) or tonumber(LocalPlayer:GetAttribute("PvpCoins")) or 0),
				tonumber(LocalPlayer:GetAttribute("BattlePassLevel")) or 0,
				Stats.ascended),
			logsRich = #logLines > 0 and table.concat(logLines, "\n") or '<font color="#9696A5">ยังไม่มีประวัติการทำงาน</font>',
		}
	end

	function FpsBoost.EnsureOverlay()
		if FpsBoost._gui and FpsBoost._gui.Parent then return end
		local og = Instance.new("ScreenGui")
		og.Name = "KuykuyHub_FpsBoostOverlay"
		og.IgnoreGuiInset = true
		og.ResetOnSpawn = false
		og.DisplayOrder = 900
		og.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		og.Enabled = false
		Helpers.SafeMountGui(og)
		FpsBoost._gui = og

		local function mk(cls, props, parent)
			local o = Instance.new(cls)
			for k, v in pairs(props) do (o :: any)[k] = v end
			o.Parent = parent
			return o
		end
		local function corner(o, r)
			mk("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o)
		end

		local C_DARK, C_CARD, C_PANEL, C_ACC, C_TXT, C_SUB =
			Color3.fromRGB(12, 13, 18), Color3.fromRGB(22, 23, 30), Color3.fromRGB(32, 34, 44),
			Color3.fromRGB(255, 140, 60), Color3.fromRGB(238, 240, 245), Color3.fromRGB(155, 160, 175)

		-- Full-Screen Dark Dashboard (3D OFF mode)
		local full = mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C_DARK, BorderSizePixel = 0, Visible = false }, og)
		FpsBoost._fullFrame = full

		local card = mk("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.92, 0, 0.88, 0),
			BackgroundColor3 = C_CARD,
			BorderSizePixel = 0,
		}, full)
		corner(card, 10)
		mk("UISizeConstraint", { MaxSize = Vector2.new(580, 440), MinSize = Vector2.new(300, 280) }, card)
		mk("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, card)
		mk("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, card)

		local hdr = mk("Frame", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1 }, card)
		mk("TextLabel", { Size = UDim2.new(0.55, 0, 1, 0), BackgroundTransparency = 1, Text = "⚡ KUYKUY HUB | FPS BOOST", TextColor3 = C_ACC, Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, hdr)
		local fullPerf = mk("TextLabel", { Size = UDim2.new(0.45, 0, 1, 0), Position = UDim2.fromScale(0.55, 0), BackgroundTransparency = 1, Text = "FPS: -- | Ping: --ms", TextColor3 = Color3.fromRGB(124, 252, 138), Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right }, hdr)

		local actBox = mk("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, card)
		corner(actBox, 8)
		mk("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, actBox)
		mk("TextLabel", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = "🎯 สถานะการฟาร์มปัจจุบัน (Current Activity)", TextColor3 = C_SUB, Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, actBox)
		local fullActivity = mk("TextLabel", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 18), BackgroundTransparency = 1, Text = "...", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, actBox)

		local modBox = mk("Frame", { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 42), BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, card)
		corner(modBox, 8)
		mk("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, modBox)
		local fullMods = mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", TextColor3 = C_TXT, Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, modBox)

		local statBox = mk("Frame", { LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, card)
		corner(statBox, 8)
		mk("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, statBox)
		local fullStats = mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", TextColor3 = C_TXT, Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, statBox)

		local logBox = mk("Frame", { LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 114), BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, card)
		corner(logBox, 8)
		mk("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, logBox)
		local fullLogs = mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", RichText = true, TextColor3 = C_TXT, Font = Enum.Font.Code, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, logBox)

		local btnRow = mk("Frame", { LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1 }, card)
		mk("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 1, 0), CellPadding = UDim2.fromOffset(8, 0), SortOrder = Enum.SortOrder.LayoutOrder }, btnRow)
		local btnToggle3D = mk("TextButton", { LayoutOrder = 1, BackgroundColor3 = Color3.fromRGB(55, 85, 130), Text = "👁️ เปิดภาพ 3D (โหมดย่อ)", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 12 }, btnRow)
		corner(btnToggle3D, 6)
		local btnStopBoost = mk("TextButton", { LayoutOrder = 2, BackgroundColor3 = Color3.fromRGB(160, 52, 52), Text = "⏹️ ปิด FPS Boost", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 12 }, btnRow)
		corner(btnStopBoost, 6)

		-- Compact Floating Mini-HUD (Low-Poly 3D ON mode)
		local mini = mk("Frame", {
			Position = UDim2.new(1, -310, 0, 14),
			Size = UDim2.fromOffset(296, 152),
			BackgroundColor3 = C_CARD,
			BackgroundTransparency = 0.12,
			BorderSizePixel = 0,
			Visible = false,
		}, og)
		corner(mini, 8)
		mk("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, mini)
		mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, mini)

		local miniPerf = mk("TextLabel", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = "⚡ FPS: -- | Ping: --ms", TextColor3 = Color3.fromRGB(124, 252, 138), Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, mini)
		local miniAct = mk("TextLabel", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = "...", TextColor3 = C_ACC, Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, mini)
		local miniStats = mk("TextLabel", { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 62), BackgroundTransparency = 1, Text = "", TextColor3 = C_TXT, Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, mini)

		local miniBtns = mk("Frame", { LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1 }, mini)
		mk("UIGridLayout", { CellSize = UDim2.new(0.5, -3, 1, 0), CellPadding = UDim2.fromOffset(6, 0), SortOrder = Enum.SortOrder.LayoutOrder }, miniBtns)
		local btnMini3DOff = mk("TextButton", { LayoutOrder = 1, BackgroundColor3 = C_PANEL, Text = "🌑 ปิด 3D (จอดำ)", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 11 }, miniBtns)
		corner(btnMini3DOff, 5)
		local btnMiniStop = mk("TextButton", { LayoutOrder = 2, BackgroundColor3 = Color3.fromRGB(160, 52, 52), Text = "⏹️ ปิด Boost", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 11 }, miniBtns)
		corner(btnMiniStop, 5)

		btnToggle3D.MouseButton1Click:Connect(function()
			Config.Set("FpsBoost3DOff", false)
			FpsBoost.Set3DRenderOff(false)
			if Core._syncToggle then Core._syncToggle("FpsBoost3DOff") end
		end)
		btnMini3DOff.MouseButton1Click:Connect(function()
			Config.Set("FpsBoost3DOff", true)
			FpsBoost.Set3DRenderOff(true)
			if Core._syncToggle then Core._syncToggle("FpsBoost3DOff") end
		end)
		local function stopAll()
			Config.Set("FpsBoost", false)
			FpsBoost.Disable()
			if Core._syncToggle then Core._syncToggle("FpsBoost") end
		end
		btnStopBoost.MouseButton1Click:Connect(stopAll)
		btnMiniStop.MouseButton1Click:Connect(stopAll)

		FpsBoost._refs = {
			fullPerf = fullPerf,
			fullActivity = fullActivity,
			fullMods = fullMods,
			fullStats = fullStats,
			fullLogs = fullLogs,
			miniPerf = miniPerf,
			miniAct = miniAct,
			miniStats = miniStats,
		}
	end

	function FpsBoost.UpdateOverlay()
		if not FpsBoost.active or not FpsBoost._gui or not FpsBoost._gui.Enabled then return end
		local activeFrame = FpsBoost.render3DOff and FpsBoost._fullFrame or FpsBoost._miniFrame
		if not (activeFrame and activeFrame.Visible) then return end
		local s = FpsBoost.GetFarmingSummary()
		local r = FpsBoost._refs
		if FpsBoost.render3DOff then
			if r.fullPerf then
				r.fullPerf.Text = string.format("FPS: %d | Ping: %dms | %s | 3D: OFF", s.fps, s.ping, s.uptime)
				r.fullActivity.Text = s.activity
				r.fullMods.Text = "⚙️ ระบบที่เปิดอยู่: " .. s.activeModules
				r.fullStats.Text = string.format("💰 เงิน: %s\n📦 กล่อง/ร้าน: %s\n⚔️ รอบที่ลง: %s\n🏅 แต้ม: %s", s.cashText, s.chestText, s.runsText, s.currencyText)
				local curVer = Stats._logVersion or 0
				if FpsBoost._lastLogVer ~= curVer then
					FpsBoost._lastLogVer = curVer
					r.fullLogs.Text = s.logsRich
				end
			end
		else
			if r.miniPerf then
				r.miniPerf.Text = string.format("⚡ FPS: %d | Ping: %dms | %s", s.fps, s.ping, s.uptime)
				r.miniAct.Text = s.activity
				r.miniStats.Text = string.format("💰 %s\n📦 %s\n⚔️ %s", s.cashText, s.chestText, s.runsText)
			end
		end
	end

	function FpsBoost.Set3DRenderOff(off: boolean)
		FpsBoost.render3DOff = off == true
		pcall(function()
			RunService:Set3dRenderingEnabled(not FpsBoost.render3DOff)
		end)
		if FpsBoost._fullFrame and FpsBoost._miniFrame then
			FpsBoost._fullFrame.Visible = FpsBoost.active and FpsBoost.render3DOff
			FpsBoost._miniFrame.Visible = FpsBoost.active and (not FpsBoost.render3DOff)
		end
		FpsBoost._lastLogVer = -1
		FpsBoost.UpdateOverlay()
	end

	function FpsBoost.Enable()
		if FpsBoost.active then return end
		FpsBoost.active = true
		FpsBoost._lastLogVer = -1
		table.clear(FpsBoost._pendingOpt)
		if Stats.startCash == nil then Stats.startCash = Helpers.GetCash() end

		FpsBoost.ApplyEnvironment()
		FpsBoost.ApplyFpsCap()

		if FpsBoost._scanThread then pcall(task.cancel, FpsBoost._scanThread) end
		FpsBoost._scanThread = task.spawn(function()
			local all = Workspace:GetDescendants()
			for i, inst in ipairs(all) do
				if not (Core._alive and FpsBoost.active) then break end
				FpsBoost.OptimizeInstance(inst)
				if i % 80 == 0 then task.wait() end
			end
			FpsBoost._scanThread = nil
		end)

		if FpsBoost._descConn then pcall(function() FpsBoost._descConn:Disconnect() end) end
		FpsBoost._descConn = Workspace.DescendantAdded:Connect(function(desc)
			if not FpsBoost.active then return end
			if FpsBoost.render3DOff and desc:IsA("BasePart") then return end
			if not isOptimizableVisual(desc) then return end
			local q = FpsBoost._pendingOpt
			if #q < 250 then
				q[#q + 1] = desc
			end
		end)

		if FpsBoost._optThread then pcall(task.cancel, FpsBoost._optThread) end
		FpsBoost._optThread = task.spawn(function()
			while Core._alive and FpsBoost.active do
				if os.clock() < (Core._transitionUntil or 0) then
					task.wait(0.35)
				else
					local q = FpsBoost._pendingOpt
					local n = #q
					if n > 0 then
						local batch = math.min(n, 25)
						for i = 1, batch do
							local inst = q[n]
							q[n] = nil
							n -= 1
							if inst and inst.Parent then
								FpsBoost.OptimizeInstance(inst)
							end
						end
					end
					task.wait(0.2)
				end
			end
			FpsBoost._optThread = nil
		end)

		if FpsBoost._fpsConn then pcall(function() FpsBoost._fpsConn:Disconnect() end) end
		FpsBoost._fpsAcc = 0
		FpsBoost._fpsFrames = 0
		FpsBoost._fpsConn = RunService.RenderStepped:Connect(function(dt)
			if not (FpsBoost._gui and FpsBoost._gui.Enabled) then return end
			FpsBoost._fpsAcc += dt
			FpsBoost._fpsFrames += 1
			if FpsBoost._fpsAcc >= 0.25 then
				local instFps = FpsBoost._fpsFrames / FpsBoost._fpsAcc
				FpsBoost.fps = (FpsBoost.fps == 0) and instFps or (FpsBoost.fps * 0.75 + instFps * 0.25)
				FpsBoost._fpsAcc = 0
				FpsBoost._fpsFrames = 0
			end
		end)

		FpsBoost.EnsureOverlay()
		if FpsBoost._gui then FpsBoost._gui.Enabled = true end
		FpsBoost.Set3DRenderOff(Core.Flags.FpsBoost3DOff == true)

		if FpsBoost._uiThread then pcall(task.cancel, FpsBoost._uiThread) end
		FpsBoost._uiThread = task.spawn(function()
			while Core._alive and FpsBoost.active do
				pcall(FpsBoost.UpdateOverlay)
				task.wait(1.0)
			end
			FpsBoost._uiThread = nil
		end)

		logAction("FPS", "เปิด Ultimate FPS Boost สำเร็จ" .. (FpsBoost.render3DOff and " (3D OFF)" or " (Low-Poly)"), true)
	end

	function FpsBoost.Disable()
		pcall(function() RunService:Set3dRenderingEnabled(true) end)
		if not FpsBoost.active and not FpsBoost._gui then return end
		local wasActive = FpsBoost.active
		FpsBoost.active = false
		FpsBoost.render3DOff = false

		if FpsBoost._descConn then pcall(function() FpsBoost._descConn:Disconnect() end) FpsBoost._descConn = nil end
		if FpsBoost._fpsConn then pcall(function() FpsBoost._fpsConn:Disconnect() end) FpsBoost._fpsConn = nil end
		if FpsBoost._scanThread then pcall(task.cancel, FpsBoost._scanThread) FpsBoost._scanThread = nil end
		if FpsBoost._optThread then pcall(task.cancel, FpsBoost._optThread) FpsBoost._optThread = nil end
		if FpsBoost._uiThread then pcall(task.cancel, FpsBoost._uiThread) FpsBoost._uiThread = nil end
		table.clear(FpsBoost._pendingOpt)

		if FpsBoost.savedLighting then
			for prop, val in pairs(FpsBoost.savedLighting) do
				pcall(function() (Lighting :: any)[prop] = val end)
			end
			FpsBoost.savedLighting = nil
		end
		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		if terrain and FpsBoost.savedTerrain then
			for prop, val in pairs(FpsBoost.savedTerrain) do
				pcall(function() (terrain :: any)[prop] = val end)
			end
			FpsBoost.savedTerrain = nil
		end
		if FpsBoost.savedQuality ~= nil then
			pcall(function() settings().Rendering.QualityLevel = FpsBoost.savedQuality end)
			FpsBoost.savedQuality = nil
		end
		for inst, props in pairs(FpsBoost.savedProps) do
			if inst and inst.Parent then
				for prop, val in pairs(props) do
					pcall(function() (inst :: any)[prop] = val end)
				end
			end
		end
		table.clear(FpsBoost.savedProps)
		FpsBoost._savedCount = 0

		if FpsBoost._capApplied then
			local capFn = (ENV and ENV.setfpscap) or setfpscap
			if type(capFn) == "function" then pcall(capFn, 60) end
			FpsBoost._capApplied = false
		end

		if FpsBoost._gui then
			FpsBoost._gui.Enabled = false
			if FpsBoost._fullFrame then FpsBoost._fullFrame.Visible = false end
			if FpsBoost._miniFrame then FpsBoost._miniFrame.Visible = false end
		end

		if wasActive and Core._alive then
			logAction("FPS", "ปิด Ultimate FPS Boost และคืนค่ากราฟิกแล้ว", true)
		end
	end

	Core._onDestroy = function()
		FpsBoost.Disable()
		if FpsBoost._gui then
			pcall(function() FpsBoost._gui:Destroy() end)
			FpsBoost._gui = nil
		end
	end

	-- =================================================================
	-- 7. UI
	-- =================================================================
	local UI = {}
	do
		local gui = Instance.new("ScreenGui")
		gui.Name = "KuykuyHub_AnimeFight"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 1000
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		Core._gui = gui
		function UI.Mount()
			Helpers.SafeMountGui(gui)
		end
		UI._toggleRenderers = {}
		function UI.SyncToggle(key)
			if UI._toggleRenderers[key] then UI._toggleRenderers[key]() end
		end
		Core._syncToggle = UI.SyncToggle

		local C_BG, C_PANEL, C_ACC, C_TXT, C_SUB = Color3.fromRGB(22, 22, 28), Color3.fromRGB(34, 34, 44), Color3.fromRGB(255, 140, 60), Color3.fromRGB(235, 235, 240), Color3.fromRGB(150, 150, 165)

		local function corner(o, r)
			local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 6); c.Parent = o
		end
		local function mk(cls, props, parent)
			local o = Instance.new(cls)
			for k, v in pairs(props) do o[k] = v end
			o.Parent = parent
			return o
		end
		UI.mk, UI.corner = mk, corner

		local function getViewportBounds()
			local cam = Workspace.CurrentCamera
			local vp = (cam and cam.ViewportSize.X > 0 and cam.ViewportSize.Y > 0) and cam.ViewportSize or Vector2.new(1280, 720)
			local maxW = math.min(720, math.max(240, math.floor(vp.X - 24)))
			local maxH = math.min(700, math.max(210, math.floor(vp.Y - 24)))
			return vp, maxW, maxH
		end

		local initVp, initMaxW, initMaxH = getViewportBounds()
		local curW = math.clamp(340, 240, initMaxW)
		local curH = math.clamp(450, 210, initMaxH)
		local minimized, expanded = false, false

		local initX = math.clamp(24, 8, math.max(8, math.floor(initVp.X - curW - 8)))
		local initY = math.clamp(math.floor((initVp.Y - curH) * 0.5), 8, math.max(8, math.floor(initVp.Y - curH - 8)))
		local main = mk("Frame", { Size = UDim2.fromOffset(curW, curH), Position = UDim2.fromOffset(initX, initY), BackgroundColor3 = C_BG, BorderSizePixel = 0, Active = true, ClipsDescendants = true }, gui)
		corner(main, 8)
		local top = mk("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, main)
		corner(top, 8)
		mk("TextLabel", { Size = UDim2.new(1, -100, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = "KUYKUY HUB | Anime Fight", TextColor3 = C_ACC, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, top)
		local btnSize = mk("TextButton", { Size = UDim2.fromOffset(26, 22), Position = UDim2.new(1, -86, 0, 4), BackgroundColor3 = C_BG, Text = "□", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 13 }, top)
		corner(btnSize, 4)
		local btnMin = mk("TextButton", { Size = UDim2.fromOffset(26, 22), Position = UDim2.new(1, -58, 0, 4), BackgroundColor3 = C_BG, Text = "-", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 14 }, top)
		corner(btnMin, 4)
		local btnClose = mk("TextButton", { Size = UDim2.fromOffset(26, 22), Position = UDim2.new(1, -30, 0, 4), BackgroundColor3 = Color3.fromRGB(170, 50, 50), Text = "X", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 12 }, top)
		corner(btnClose, 4)

		local contentWrap = mk("Frame", { Size = UDim2.new(1, 0, 1, -30), Position = UDim2.fromOffset(0, 30), BackgroundTransparency = 1, BorderSizePixel = 0 }, main)
		local tabBar = mk("Frame", { Size = UDim2.new(1, -12, 0, 54), Position = UDim2.fromOffset(6, 4), BackgroundTransparency = 1, BorderSizePixel = 0 }, contentWrap)
		mk("UIGridLayout", { CellSize = UDim2.new(1 / 3, -3, 0, 25), CellPadding = UDim2.fromOffset(4, 4), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)

		local pageContainer = mk("Frame", { Size = UDim2.new(1, -12, 1, -120), Position = UDim2.fromOffset(6, 62), BackgroundTransparency = 1, BorderSizePixel = 0 }, contentWrap)
		local statusBar = mk("Frame", { Size = UDim2.new(1, -18, 0, 48), Position = UDim2.new(0, 6, 1, -54), BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, contentWrap)
		corner(statusBar, 6)
		local resizeGrip = mk("TextButton", { Size = UDim2.fromOffset(14, 14), Position = UDim2.new(1, -14, 1, -14), BackgroundTransparency = 1, Text = "◢", TextColor3 = C_SUB, Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false }, contentWrap)

		local function clampWindowPosition()
			local vp = getViewportBounds()
			local hNow = minimized and 30 or curH
			local absX = main.Position.X.Scale * vp.X + main.Position.X.Offset
			local absY = main.Position.Y.Scale * vp.Y + main.Position.Y.Offset
			local nx = math.clamp(math.floor(absX), 8, math.max(8, math.floor(vp.X - curW - 8)))
			local ny = math.clamp(math.floor(absY), 8, math.max(8, math.floor(vp.Y - hNow - 8)))
			main.Position = UDim2.fromOffset(nx, ny)
		end

		local function applyWindowSize(saveIt)
			local _, maxW, maxH = getViewportBounds()
			curW = math.clamp(math.floor(curW), 240, maxW)
			curH = math.clamp(math.floor(curH), 210, maxH)
			contentWrap.Visible = not minimized
			main.Size = minimized and UDim2.fromOffset(curW, 30) or UDim2.fromOffset(curW, curH)
			clampWindowPosition()
			btnMin.Text = minimized and "+" or "-"
			btnSize.Text = expanded and "❐" or "□"
			if saveIt then
				Core.Flags.UIWidth = curW
				Core.Flags.UIHeight = curH
				Core.Flags.UIExpanded = expanded
				Config.Save()
			end
		end

		function UI.ApplySavedSize()
			expanded = Core.Flags.UIExpanded == true
			curW = tonumber(Core.Flags.UIWidth) or (expanded and 480 or 340)
			curH = tonumber(Core.Flags.UIHeight) or (expanded and 560 or 450)
			applyWindowSize(false)
		end

		-- drag & resize
		do
			local dragging, dStart, pStart
			local resizing, rStart, sW, sH
			Core:Connect(top.InputBegan, function(i)
				if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
					dragging, dStart, pStart = true, i.Position, main.Position
				end
			end)
			Core:Connect(resizeGrip.InputBegan, function(i)
				if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
					resizing, rStart, sW, sH = true, i.Position, curW, curH
				end
			end)
			Core:Connect(UserInputService.InputChanged, function(i)
				if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
					if dragging then
						local d = i.Position - dStart
						main.Position = UDim2.new(pStart.X.Scale, pStart.X.Offset + d.X, pStart.Y.Scale, pStart.Y.Offset + d.Y)
						clampWindowPosition()
					elseif resizing and not minimized then
						local _, maxW, maxH = getViewportBounds()
						local d = i.Position - rStart
						curW = math.clamp(sW + d.X, 240, maxW)
						curH = math.clamp(sH + d.Y, 210, maxH)
						expanded = (curW >= 440 or curH >= 520)
						main.Size = UDim2.fromOffset(curW, curH)
						btnSize.Text = expanded and "❐" or "□"
					end
				end
			end)
			Core:Connect(UserInputService.InputEnded, function(i)
				if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
					dragging = false
					if resizing then
						resizing = false
						applyWindowSize(true)
					end
				end
			end)
		end

		Core:Connect(btnSize.MouseButton1Click, function()
			expanded = not expanded
			minimized = false
			curW = expanded and 480 or 340
			curH = expanded and 560 or 450
			applyWindowSize(true)
		end)
		Core:Connect(btnMin.MouseButton1Click, function()
			minimized = not minimized
			applyWindowSize(false)
		end)
		Core:Connect(btnClose.MouseButton1Click, function() Core:Destroy() end)

		local tabs, tabOrder, activeTabId = {}, 0, nil
		local body = pageContainer
		local order = 0
		local function nextOrder() order += 1 return order end

		function UI.SetTab(id)
			if not tabs[id] then return end
			activeTabId = id
			for k, t in pairs(tabs) do
				local on = (k == id)
				t.page.Visible = on
				t.btn.BackgroundColor3 = on and Color3.fromRGB(90, 55, 25) or C_PANEL
				t.btn.TextColor3 = on and C_ACC or C_SUB
			end
			body = tabs[id].page
			if id == "Logs" and Core._updateLogUI then
				pcall(Core._updateLogUI, true)
			end
		end

		function UI.CreateTab(id, label)
			tabOrder += 1
			local btn = mk("TextButton", { LayoutOrder = tabOrder, BackgroundColor3 = C_PANEL, Text = label, AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C_SUB, TextTruncate = Enum.TextTruncate.AtEnd }, tabBar)
			corner(btn, 6)
			local page = mk("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, pageContainer)
			mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)
			mk("UIPadding", { PaddingRight = UDim.new(0, 4) }, page)
			tabs[id] = { btn = btn, page = page }
			Core:Connect(btn.MouseButton1Click, function()
				UI.SetTab(id)
				Config.Set("ActiveTab", id)
			end)
			body = page
			if not activeTabId then UI.SetTab(id) end
			return page
		end

		function UI.Section(text)
			mk("TextLabel", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Text = text, TextColor3 = C_ACC, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, body)
		end

		function UI.Button(text, onClick)
			local b = mk("TextButton", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = C_PANEL, Text = text, TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = true }, body)
			corner(b, 6)
			Core:Connect(b.MouseButton1Click, function() if onClick then onClick() end end)
			return b
		end

		-- toggle row (synced with Core.Flags + saved)
		function UI.Toggle(text, key, onChange)
			local row = mk("TextButton", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C_PANEL, Text = "", AutoButtonColor = false }, body)
			corner(row, 6)
			mk("TextLabel", { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = text, TextColor3 = C_TXT, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, row)
			local track = mk("Frame", { Size = UDim2.fromOffset(36, 18), Position = UDim2.new(1, -46, 0.5, -9), BackgroundColor3 = C_BG, BorderSizePixel = 0 }, row)
			corner(track, 9)
			local knob = mk("Frame", { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = C_SUB, BorderSizePixel = 0 }, track)
			corner(knob, 7)
			local function render()
				local on = Core.Flags[key] == true
				knob.Position = on and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2)
				knob.BackgroundColor3 = on and C_ACC or C_SUB
			end
			UI._toggleRenderers[key] = render
			Core._syncToggle = function(k)
				if UI._toggleRenderers[k] then UI._toggleRenderers[k]() end
			end
			render()
			Core:Connect(row.MouseButton1Click, function()
				Config.Set(key, not (Core.Flags[key] == true))
				render()
				if onChange then onChange(Core.Flags[key]) end
			end)
		end

		-- numeric input (supports K/M/B suffix)
		function UI.AmountInput(text, key)
			local row = mk("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, body)
			corner(row, 6)
			mk("TextLabel", { Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = text, TextColor3 = C_TXT, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, row)
			local box = mk("TextBox", { Size = UDim2.new(0.5, -14, 0, 22), Position = UDim2.new(0.5, 4, 0.5, -11), BackgroundColor3 = C_BG, Text = tostring(Core.Flags[key] or 0), PlaceholderText = "เช่น 500, 2.5K, 1M", TextColor3 = C_TXT, Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false }, row)
			corner(box, 4)
			Core:Connect(box.FocusLost, function()
				local n = Helpers.ParseAmount(box.Text)
				if n then
					Config.Set(key, n)
					logAction("CFG", "ราคาขั้นต่ำ = ¥" .. Helpers.Format(n), true)
				end
				box.Text = tostring(Core.Flags[key] or 0)
			end)
		end

		function UI.NumberInput(text, key, minVal)
			local floorMin = minVal or 1
			local row = mk("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, body)
			corner(row, 6)
			mk("TextLabel", { Size = UDim2.new(0.6, 0, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = text, TextColor3 = C_TXT, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, row)
			local box = mk("TextBox", { Size = UDim2.new(0.4, -14, 0, 22), Position = UDim2.new(0.6, 4, 0.5, -11), BackgroundColor3 = C_BG, Text = tostring(Core.Flags[key] or floorMin), PlaceholderText = "ตัวเลขชั้น", TextColor3 = C_TXT, Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false }, row)
			corner(box, 4)
			Core:Connect(box.FocusLost, function()
				local n = tonumber(box.Text)
				if n then
					n = math.max(floorMin, math.floor(n))
					Config.Set(key, n)
					logAction("CFG", text .. " = " .. tostring(n), true)
				end
				box.Text = tostring(Core.Flags[key] or floorMin)
			end)
		end

		function UI.DungeonSelect()
			local holder = mk("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, body)
			corner(holder, 6)
			mk("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, holder)
			mk("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 26), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
			local btns = {}
			local function renderAll()
				local cur = tostring(Core.Flags.DungeonId or "ShrineGrounds")
				for _, entry in ipairs(btns) do
					local on = (entry.id == cur)
					entry.btn.Text = (on and "● " or "○ ") .. entry.name
					entry.btn.BackgroundColor3 = on and Color3.fromRGB(90, 55, 25) or C_BG
				end
			end
			local function rebuild()
				table.clear(btns)
				for _, ch in ipairs(holder:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
				local dungeons = Helpers.GetDungeons()
				for i, d in ipairs(dungeons) do
					local b = mk("TextButton", { LayoutOrder = i, BackgroundColor3 = C_BG, Text = d.name, AutoButtonColor = false, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C_TXT, TextTruncate = Enum.TextTruncate.AtEnd }, holder)
					corner(b, 4)
					table.insert(btns, { id = d.id, name = d.name, btn = b })
					b.MouseButton1Click:Connect(function()
						Config.Set("DungeonId", d.id)
						logAction("CFG", "เลือกระดับดันเจียน: " .. d.name, true)
						renderAll()
					end)
				end
				renderAll()
			end
			UI.RebuildDungeons = rebuild
			rebuild()
		end

		function UI.OptionSelect(key, defaultVal, getOptionsFn, logPrefix, setterName, onSelect)
			local holder = mk("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, body)
			corner(holder, 6)
			mk("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, holder)
			mk("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 26), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
			local btns = {}
			local function renderAll()
				local cur = tostring(Core.Flags[key] or defaultVal)
				for _, entry in ipairs(btns) do
					local on = (entry.id == cur)
					entry.btn.Text = (on and "● " or "○ ") .. entry.name
					entry.btn.BackgroundColor3 = on and Color3.fromRGB(90, 55, 25) or C_BG
				end
			end
			local function rebuild()
				table.clear(btns)
				for _, ch in ipairs(holder:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
				for i, opt in ipairs(getOptionsFn()) do
					local b = mk("TextButton", { LayoutOrder = i, BackgroundColor3 = C_BG, Text = opt.name, AutoButtonColor = false, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C_TXT, TextTruncate = Enum.TextTruncate.AtEnd }, holder)
					corner(b, 4)
					table.insert(btns, { id = opt.id, name = opt.name, btn = b })
					b.MouseButton1Click:Connect(function()
						Config.Set(key, opt.id)
						logAction("CFG", logPrefix .. opt.name, true)
						renderAll()
						if onSelect then onSelect(opt.id) end
					end)
				end
				renderAll()
			end
			UI[setterName] = rebuild
			rebuild()
		end

		function UI.SingleDropdown(titlePrefix, key, defaultVal, getOptionsFn, logPrefix, setterName, onSelect, isNumber)
			local wrap = mk("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0 }, body)
			mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, wrap)

			local headerBtn = mk("TextButton", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C_PANEL, Text = "", AutoButtonColor = false }, wrap)
			corner(headerBtn, 6)
			local headerLbl = mk("TextLabel", { Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = "", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, headerBtn)
			local arrowLbl = mk("TextLabel", { Size = UDim2.fromOffset(22, 30), Position = UDim2.new(1, -24, 0, 0), BackgroundTransparency = 1, Text = "▼", TextColor3 = C_ACC, Font = Enum.Font.GothamBold, TextSize = 11 }, headerBtn)

			local dropPanel = mk("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C_PANEL, BorderSizePixel = 0, Visible = false }, wrap)
			corner(dropPanel, 6)
			mk("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, dropPanel)
			mk("UIGridLayout", { CellSize = UDim2.new(0.5, -3, 0, 26), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, dropPanel)

			local isOpen = false
			local btns = {}

			local function renderAll()
				local cur = tostring(Core.Flags[key] ~= nil and Core.Flags[key] or defaultVal)
				local disp = cur
				for _, entry in ipairs(btns) do
					local on = (entry.id == cur)
					if on then disp = entry.name end
					entry.btn.Text = (on and "● " or "○ ") .. entry.name
					entry.btn.BackgroundColor3 = on and Color3.fromRGB(90, 55, 25) or C_BG
				end
				headerLbl.Text = titlePrefix .. disp
				arrowLbl.Text = isOpen and "▲" or "▼"
				dropPanel.Visible = isOpen
			end

			Core:Connect(headerBtn.MouseButton1Click, function()
				isOpen = not isOpen
				renderAll()
			end)

			local function rebuild()
				table.clear(btns)
				for _, ch in ipairs(dropPanel:GetChildren()) do
					if ch:IsA("TextButton") then ch:Destroy() end
				end
				local opts = getOptionsFn()
				local curStr = tostring(Core.Flags[key] ~= nil and Core.Flags[key] or defaultVal)
				local found = false
				for i, opt in ipairs(opts) do
					local oid = tostring(opt.id)
					if oid == curStr then found = true end
					local b = mk("TextButton", { LayoutOrder = i, BackgroundColor3 = C_BG, Text = opt.name, AutoButtonColor = false, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C_TXT, TextTruncate = Enum.TextTruncate.AtEnd }, dropPanel)
					corner(b, 4)
					table.insert(btns, { id = oid, name = opt.name, btn = b })
					b.MouseButton1Click:Connect(function()
						local val = isNumber and (tonumber(oid) or defaultVal) or oid
						Config.Set(key, val)
						isOpen = false
						logAction("CFG", logPrefix .. opt.name, true)
						renderAll()
						if onSelect then onSelect(val) end
					end)
				end
				if not found and #opts > 0 then
					local fallbackId = tostring(opts[1].id)
					local val = isNumber and (tonumber(fallbackId) or defaultVal) or fallbackId
					Core.Flags[key] = val
				end
				renderAll()
			end

			UI[setterName] = rebuild
			rebuild()
		end

		function UI.MultiDropdown(titlePrefix, key, getOptionsFn, logPrefix, setterName, onChange)
			local wrap = mk("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0 }, body)
			mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, wrap)

			local headerBtn = mk("TextButton", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C_PANEL, Text = "", AutoButtonColor = false }, wrap)
			corner(headerBtn, 6)
			local headerLbl = mk("TextLabel", { Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = "", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, headerBtn)
			local arrowLbl = mk("TextLabel", { Size = UDim2.fromOffset(22, 30), Position = UDim2.new(1, -24, 0, 0), BackgroundTransparency = 1, Text = "▼", TextColor3 = C_ACC, Font = Enum.Font.GothamBold, TextSize = 11 }, headerBtn)

			local dropPanel = mk("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C_PANEL, BorderSizePixel = 0, Visible = false }, wrap)
			corner(dropPanel, 6)
			mk("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, dropPanel)
			mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, dropPanel)

			local actionsRow = mk("Frame", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1 }, dropPanel)
			mk("UIGridLayout", { CellSize = UDim2.new(0.5, -3, 1, 0), CellPadding = UDim2.fromOffset(6, 0), SortOrder = Enum.SortOrder.LayoutOrder }, actionsRow)
			local btnClear = mk("TextButton", { LayoutOrder = 1, BackgroundColor3 = C_BG, Text = "ล้างทั้งหมด", TextColor3 = C_SUB, Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false }, actionsRow)
			corner(btnClear, 4)
			local btnSelectAll = mk("TextButton", { LayoutOrder = 2, BackgroundColor3 = C_BG, Text = "เลือกทั้งหมด", TextColor3 = C_ACC, Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false }, actionsRow)
			corner(btnSelectAll, 4)

			local gridHolder = mk("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, dropPanel)
			mk("UIGridLayout", { CellSize = UDim2.new(0.5, -3, 0, 26), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, gridHolder)

			local isOpen = false
			local entries = {}
			local rebuild

			local function ensureTbl()
				if type(Core.Flags[key]) ~= "table" then Core.Flags[key] = {} end
				return Core.Flags[key]
			end

			local function updateHeader()
				local tbl = ensureTbl()
				local names = {}
				for _, e in ipairs(entries) do
					if tbl[e.id] == true then
						table.insert(names, e.shortName)
					end
				end
				if #names == 0 then
					headerLbl.Text = titlePrefix .. "ยังไม่เลือก (ใช้ค่าเริ่มต้น)"
				elseif #names <= 3 then
					headerLbl.Text = string.format("%s(%d) %s", titlePrefix, #names, table.concat(names, ", "))
				else
					headerLbl.Text = string.format("%sเลือก %d รายการ (%s...)", titlePrefix, #names, table.concat({ names[1], names[2] }, ", "))
				end
				arrowLbl.Text = isOpen and "▲" or "▼"
				dropPanel.Visible = isOpen
			end

			local function renderAll()
				local tbl = ensureTbl()
				for _, e in ipairs(entries) do
					local on = tbl[e.id] == true
					e.btn.Text = (on and "☑ " or "☐ ") .. e.name
					e.btn.BackgroundColor3 = on and Color3.fromRGB(90, 55, 25) or C_BG
				end
				updateHeader()
			end

			Core:Connect(headerBtn.MouseButton1Click, function()
				isOpen = not isOpen
				if isOpen then
					rebuild()
				else
					updateHeader()
				end
			end)

			Core:Connect(btnClear.MouseButton1Click, function()
				Core.Flags[key] = {}
				Config.Save()
				renderAll()
				logAction("CFG", logPrefix .. "ล้างทั้งหมด", true)
				if onChange then onChange() end
			end)

			Core:Connect(btnSelectAll.MouseButton1Click, function()
				local tbl = ensureTbl()
				for _, e in ipairs(entries) do
					tbl[e.id] = true
				end
				Config.Save()
				renderAll()
				logAction("CFG", string.format("%sเลือกทั้งหมด (%d รายการ)", logPrefix, #entries), true)
				if onChange then onChange() end
			end)

			rebuild = function()
				table.clear(entries)
				for _, ch in ipairs(gridHolder:GetChildren()) do
					if ch:IsA("TextButton") then ch:Destroy() end
				end
				local opts = getOptionsFn()
				for i, opt in ipairs(opts) do
					local oid = tostring(opt.id)
					local shortName = opt.shortName or tostring(opt.name):match("^([^:]+)") or tostring(opt.name)
					local b = mk("TextButton", { LayoutOrder = i, BackgroundColor3 = C_BG, Text = "", AutoButtonColor = false, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C_TXT, TextTruncate = Enum.TextTruncate.AtEnd }, gridHolder)
					corner(b, 4)
					table.insert(entries, { id = oid, name = tostring(opt.name), shortName = shortName, btn = b })
					b.MouseButton1Click:Connect(function()
						local tbl = ensureTbl()
						local nextVal = not (tbl[oid] == true)
						tbl[oid] = nextVal and true or nil
						Config.Save()
						renderAll()
						if onChange then onChange() end
					end)
				end
				renderAll()
			end

			UI[setterName] = rebuild
			rebuild()
		end

		-- dynamic multi-select (rebuilt when map/config tiers change)
		function UI.TierMultiSelect()
			local holder = mk("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, body)
			corner(holder, 6)
			mk("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, holder)
			mk("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 26), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
			local function rebuild()
				local cfg = Helpers.GetConfig()
				for _, ch in ipairs(holder:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
				for i, tier in ipairs(Helpers.TierList) do
					local mul = ""
					if cfg and type(cfg.Mutations) == "table" and type(cfg.Mutations[tier]) == "table" and cfg.Mutations[tier].PriceMultiplier then
						mul = " x" .. tostring(cfg.Mutations[tier].PriceMultiplier)
					end
					local b = mk("TextButton", { LayoutOrder = i, BackgroundColor3 = C_BG, Text = "", AutoButtonColor = false, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = C_TXT }, holder)
					corner(b, 4)
					local function render()
						local on = Core.Flags.Tiers[tier] == true
						b.Text = (on and "☑ " or "☐ ") .. (tier == "Normal" and "ธรรมดา" or tier) .. mul
						b.BackgroundColor3 = on and Color3.fromRGB(90, 55, 25) or C_BG
					end
					render()
					b.MouseButton1Click:Connect(function()
						Core.Flags.Tiers[tier] = not (Core.Flags.Tiers[tier] == true)
						Config.Save()
						render()
					end)
				end
			end
			UI.RebuildTiers = rebuild
			rebuild()
		end

		-- collapsible multi-select dropdown for chest rarities (auto-updated in real time)
		function UI.ChestRarityDropdown()
			local wrap = mk("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0 }, body)
			mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, wrap)

			local headerBtn = mk("TextButton", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C_PANEL, Text = "", AutoButtonColor = false }, wrap)
			corner(headerBtn, 6)
			local headerLbl = mk("TextLabel", { Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = "", TextColor3 = C_TXT, Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, headerBtn)
			local arrowLbl = mk("TextLabel", { Size = UDim2.fromOffset(22, 30), Position = UDim2.new(1, -24, 0, 0), BackgroundTransparency = 1, Text = "▼", TextColor3 = C_ACC, Font = Enum.Font.GothamBold, TextSize = 11 }, headerBtn)

			local dropPanel = mk("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C_PANEL, BorderSizePixel = 0, Visible = false }, wrap)
			corner(dropPanel, 6)
			mk("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, dropPanel)
			mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, dropPanel)

			local actionsRow = mk("Frame", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1 }, dropPanel)
			mk("UIGridLayout", { CellSize = UDim2.new(0.5, -3, 1, 0), CellPadding = UDim2.fromOffset(6, 0), SortOrder = Enum.SortOrder.LayoutOrder }, actionsRow)
			local btnClear = mk("TextButton", { LayoutOrder = 1, BackgroundColor3 = C_BG, Text = "ทั้งหมด (ไม่กรอง)", TextColor3 = C_SUB, Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false }, actionsRow)
			corner(btnClear, 4)
			local btnSelectAll = mk("TextButton", { LayoutOrder = 2, BackgroundColor3 = C_BG, Text = "เลือกทุกระดับ", TextColor3 = C_ACC, Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false }, actionsRow)
			corner(btnSelectAll, 4)

			local gridHolder = mk("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, dropPanel)
			mk("UIGridLayout", { CellSize = UDim2.new(0.5, -3, 0, 26), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, gridHolder)

			local isOpen = false
			local renderMap = {}
			local rebuild

			local function updateHeader()
				if type(Core.Flags.ChestRarities) ~= "table" then Core.Flags.ChestRarities = {} end
				local selected = {}
				local seenSel = {}
				for _, r in ipairs(Helpers.ChestRarityList) do
					if Core.Flags.ChestRarities[r] == true then
						seenSel[r] = true
						table.insert(selected, r)
					end
				end
				for r, on in pairs(Core.Flags.ChestRarities) do
					if on == true and not seenSel[r] then
						table.insert(selected, tostring(r))
					end
				end
				if #selected == 0 then
					headerLbl.Text = "ระดับกล่อง (Rarity): ทั้งหมด (All)"
				else
					headerLbl.Text = string.format("ระดับกล่อง (%d): %s", #selected, table.concat(selected, ", "))
				end
				arrowLbl.Text = isOpen and "▲" or "▼"
				dropPanel.Visible = isOpen
			end

			Core:Connect(headerBtn.MouseButton1Click, function()
				isOpen = not isOpen
				if isOpen then
					rebuild()
				else
					updateHeader()
				end
			end)

			Core:Connect(btnClear.MouseButton1Click, function()
				Core.Flags.ChestRarities = {}
				Config.Save()
				for _, fn in pairs(renderMap) do fn() end
				updateHeader()
				logAction("CFG", "ระดับกล่อง (Rarity): ทั้งหมด (All)", true)
			end)

			Core:Connect(btnSelectAll.MouseButton1Click, function()
				if type(Core.Flags.ChestRarities) ~= "table" then Core.Flags.ChestRarities = {} end
				for _, r in ipairs(Helpers.ChestRarityList) do
					Core.Flags.ChestRarities[r] = true
				end
				Config.Save()
				for _, fn in pairs(renderMap) do fn() end
				updateHeader()
				logAction("CFG", string.format("เลือกกล่องทุกระดับ (%d ระดับ)", #Helpers.ChestRarityList), true)
			end)

			rebuild = function()
				table.clear(renderMap)
				for _, ch in ipairs(gridHolder:GetChildren()) do
					if ch:IsA("TextButton") then ch:Destroy() end
				end
				if type(Core.Flags.ChestRarities) ~= "table" then Core.Flags.ChestRarities = {} end
				local seen = {}
				local idx = 0
				local function addBtn(rarityName, extraTag)
					idx += 1
					seen[rarityName] = true
					local b = mk("TextButton", { LayoutOrder = idx, BackgroundColor3 = C_BG, Text = "", AutoButtonColor = false, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C_TXT, TextTruncate = Enum.TextTruncate.AtEnd }, gridHolder)
					corner(b, 4)
					local function render()
						local on = Core.Flags.ChestRarities[rarityName] == true
						b.Text = (on and "☑ " or "☐ ") .. rarityName .. (extraTag or "")
						b.BackgroundColor3 = on and Color3.fromRGB(90, 55, 25) or C_BG
					end
					renderMap[rarityName] = render
					render()
					b.MouseButton1Click:Connect(function()
						local nextVal = not (Core.Flags.ChestRarities[rarityName] == true)
						Core.Flags.ChestRarities[rarityName] = nextVal and true or nil
						Config.Save()
						render()
						updateHeader()
					end)
				end
				for _, r in ipairs(Helpers.ChestRarityList) do
					addBtn(r, nil)
				end
				for r, on in pairs(Core.Flags.ChestRarities) do
					if on == true and not seen[r] then
						addBtn(tostring(r), " (บันทึกไว้)")
					end
				end
				updateHeader()
			end

			UI.RebuildChestRarities = rebuild
			rebuild()
		end

		function UI.ShopMultiSelect()
			local header = mk("TextLabel", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = "สินค้าในร้านปัจจุบัน (อัปเดตเรียลไทม์)", TextColor3 = C_SUB, Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, body)
			local holder = mk("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, body)
			corner(holder, 6)
			mk("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, holder)
			mk("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 28), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
			local function updateHeader()
				local shopCfg = Helpers.GetShopConfig()
				local secLeft = nil
				if shopCfg and type(shopCfg.SecondsLeft) == "function" then
					local okT, now = pcall(function() return Workspace:GetServerTimeNow() end)
					local okS, s = pcall(shopCfg.SecondsLeft, (okT and type(now) == "number") and now or os.time())
					if okS and type(s) == "number" then secLeft = math.max(0, math.floor(s)) end
				end
				if secLeft then
					header.Text = string.format("สินค้าในร้าน (%d รายการ | Restock %d:%02d)", #Helpers.ShopOptions, secLeft // 60, secLeft % 60)
				else
					header.Text = string.format("สินค้าในร้าน (%d รายการ)", #Helpers.ShopOptions)
				end
			end
			local function rebuild()
				updateHeader()
				for _, ch in ipairs(holder:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
				if type(Core.Flags.ShopTargets) ~= "table" then Core.Flags.ShopTargets = {} end
				local seenRef = {}
				local idx = 0
				for _, opt in ipairs(Helpers.ShopOptions) do
					idx += 1
					seenRef[opt.ref] = true
					local refKey = opt.ref
					local stockTxt = opt.remaining <= 0 and "หมด" or (tostring(opt.remaining) .. "/" .. tostring(opt.stock))
					local label = string.format("%s ¥%s [%s]", opt.name, Helpers.Format(opt.price), stockTxt)
					local b = mk("TextButton", { LayoutOrder = idx, BackgroundColor3 = C_BG, Text = "", AutoButtonColor = false, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = opt.remaining <= 0 and C_SUB or C_TXT, TextTruncate = Enum.TextTruncate.AtEnd }, holder)
					corner(b, 4)
					local function render()
						local on = Core.Flags.ShopTargets[refKey] == true
						b.Text = (on and "☑ " or "☐ ") .. label
						b.BackgroundColor3 = on and Color3.fromRGB(90, 55, 25) or C_BG
					end
					render()
					b.MouseButton1Click:Connect(function()
						Core.Flags.ShopTargets[refKey] = not (Core.Flags.ShopTargets[refKey] == true)
						if not Core.Flags.ShopTargets[refKey] then Core.Flags.ShopTargets[refKey] = nil end
						Config.Save()
						render()
					end)
				end
				for refKey, isOn in pairs(Core.Flags.ShopTargets) do
					if isOn == true and not seenRef[refKey] then
						idx += 1
						local rk = tostring(refKey)
						local disp = Helpers.GetShopOfferName({ kind = "Material", ref = rk })
						local b = mk("TextButton", { LayoutOrder = idx, BackgroundColor3 = Color3.fromRGB(90, 55, 25), Text = "☑ " .. disp .. " (รอรอบ)", AutoButtonColor = false, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C_SUB, TextTruncate = Enum.TextTruncate.AtEnd }, holder)
						corner(b, 4)
						b.MouseButton1Click:Connect(function()
							Core.Flags.ShopTargets[rk] = nil
							Config.Save()
							rebuild()
						end)
					end
				end
			end
			UI.RebuildShopItems = rebuild
			UI.UpdateShopHeader = updateHeader
			Core._rebuildShopUI = rebuild
			rebuild()
		end

		function UI.StatusLabel()
			return mk("TextLabel", { Size = UDim2.new(1, -8, 1, 0), Position = UDim2.fromOffset(4, 0), BackgroundTransparency = 1, Text = "", TextColor3 = C_SUB, Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, statusBar)
		end

		function UI.InfoText(initialText)
			local wrap = mk("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C_PANEL, BorderSizePixel = 0 }, body)
			corner(wrap, 6)
			mk("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, wrap)
			local lbl = mk("TextLabel", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = initialText or "", TextColor3 = C_SUB, Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, wrap)
			return function(msg, ok)
				lbl.Text = tostring(msg or "")
				lbl.TextColor3 = (ok == false) and Color3.fromRGB(255, 120, 120) or Color3.fromRGB(160, 235, 175)
			end
		end

		function UI.LogBox()
			local box = mk("ScrollingFrame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 260), BackgroundColor3 = C_PANEL, BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, body)
			corner(box, 6)
			local lbl = mk("TextLabel", { Size = UDim2.new(1, -8, 0, 0), Position = UDim2.fromOffset(4, 2), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = "", RichText = true, TextColor3 = C_TXT, Font = Enum.Font.Code, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, box)
			local lastRenderedVer = -1
			local lastRenderAt = 0
			Core._updateLogUI = function(force)
				if not force and activeTabId ~= "Logs" then return end
				local curVer = Stats._logVersion or 0
				if not force and lastRenderedVer == curVer then return end
				local now = os.clock()
				if not force and now - lastRenderAt < 0.35 then return end
				lastRenderedVer = curVer
				lastRenderAt = now
				local lines = {}
				for i = 1, math.min(#Stats.logs, 40) do
					local e = Stats.logs[i]
					local col = e.ok and "#7CFC8A" or "#FF7070"
					local msg = e.msg:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
					table.insert(lines, string.format('<font color="%s">[%s] %s</font> %s', col, e.time, e.cat, msg))
				end
				lbl.Text = table.concat(lines, "\n")
			end
		end
	end

	-- =================================================================
	-- 8. BOOT
	-- =================================================================
	Config.Load()
	UI.ApplySavedSize()
	if type(Core.Flags.Tiers) ~= "table" then Core.Flags.Tiers = { Normal = true } end
	if type(Core.Flags.ChestRarities) ~= "table" then Core.Flags.ChestRarities = {} end
	if type(Core.Flags.ShopTargets) ~= "table" then Core.Flags.ShopTargets = {} end
	if type(Core.Flags.LockedTeamUnits) ~= "table" then Core.Flags.LockedTeamUnits = {} end
	if type(Core.Flags.StoryWorlds) ~= "table" or next(Core.Flags.StoryWorlds) == nil then
		Core.Flags.StoryWorlds = { [tostring(Core.Flags.StoryWorld or "World_1")] = true }
	end
	if type(Core.Flags.StoryActs) ~= "table" or next(Core.Flags.StoryActs) == nil then
		Core.Flags.StoryActs = { [tostring(math.max(1, math.floor(tonumber(Core.Flags.StoryAct) or 1)))] = true }
	end
	Helpers.RefreshTiers()
	Helpers.RefreshChestRarities()
	Helpers.RefreshStory()
	Helpers.RefreshDungeons()
	Helpers.RefreshRaids()
	Helpers.RefreshBoss()
	Helpers.RefreshRaritiesAndAscension()
	Helpers.RefreshPvp()
	Helpers.RefreshShop()

	UI.CreateTab("Chest", "📦 กล่อง/ร้าน")
	UI.Section("📦 Auto Buy Chest (สายพานฐานตัวเอง)")
	UI.Toggle("เปิด Auto ซื้อกล่อง", "AutoBuyChest", function(on)
		logAction("CFG", "Auto Buy Chest: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoBuy() end
	end)
	UI.Toggle("รับกล่องฟรีช่วงอีเว้นอัตโนมัติ (Free Chest)", "AutoBuyFreeChest", function(on)
		logAction("CFG", "Auto Buy Free Chest: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoBuyFree() end
	end)
	UI.AmountInput("ราคาขั้นต่ำ (¥)", "MinPrice")
	UI.Section("ระดับกล่องที่จะซื้อ (ดรอปดาวเลือกได้หลายระดับ)")
	UI.ChestRarityDropdown()
	UI.Section("ประเภทกล่อง / Mutation (เลือกได้หลายอัน)")
	UI.TierMultiSelect()
	UI.Toggle("วาร์ปไปสายพานเมื่ออยู่ไกล", "TeleportToBelt")
	UI.Toggle("วาร์ปกลับจุดเดิมหลังซื้อ", "ReturnAfterBuy")
	UI.Toggle("วางกล่องที่ฐานอัตโนมัติหลังซื้อ", "AutoPlaceChest", function(on)
		logAction("CFG", "Auto Place Chest: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoPlace() end
	end)
	UI.Toggle("เปิดกล่องอัตโนมัติเมื่อพร้อม", "AutoOpenChest", function(on)
		logAction("CFG", "Auto Open Chest: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoOpen() end
	end)
	UI.Section("🛒 Auto Buy Shop (ร้านค้าหลัก - อัปเดตเรียลไทม์)")
	UI.Toggle("เปิด Auto ซื้อของร้านค้า (Shop)", "AutoBuyShop", function(on)
		logAction("CFG", "Auto Buy Shop: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoBuyShop() end
	end)
	UI.Toggle("ซื้อทั้งหมดที่เงินพอ (ไม่สนรายการที่ติ๊ก)", "ShopBuyAll")
	UI.OptionSelect("ShopFilterKind", "All", Helpers.GetShopKindOptions, "หมวดร้านค้า: ", "RebuildShopKinds")
	UI.OptionSelect("ShopMinRarity", "All", Helpers.GetShopRarityOptions, "ระดับขั้นต่ำร้านค้า: ", "RebuildShopRarities")
	UI.ShopMultiSelect()
	UI.Button("🔄 รีเฟรชรายการร้านค้า", function()
		Helpers.InvalidateModules()
		Helpers.RefreshShop()
		if UI.RebuildShopKinds then UI.RebuildShopKinds() end
		if UI.RebuildShopRarities then UI.RebuildShopRarities() end
		if UI.RebuildShopItems then UI.RebuildShopItems() end
		logAction("SHOP", string.format("รีเฟรชร้านค้าแล้ว (%d รายการ)", #Helpers.ShopOptions), true)
	end)

	UI.CreateTab("Story", "🗺️ เนื้อเรื่อง")
	UI.Section("🗺️ Auto Story (ลงด่านโลก 1-7+ อัตโนมัติ)")
	UI.Toggle("เปิด Auto ลงด่านเนื้อเรื่อง (Auto Story)", "AutoStory", function(on)
		logAction("CFG", "Auto Story: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoStory() end
	end)
	UI.Toggle("เปลี่ยนตัวละครอัตโนมัติเมื่อเวลตัน (เรียงพลังสูงสุด)", "AutoSwapMaxUnits", function(on)
		logAction("CFG", "Auto Swap Max Units: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoSwapMaxUnits() end
	end)
	UI.MultiDropdown("🔒 ตัวที่ไม่เปลี่ยน (ล็อกไว้): ", "LockedTeamUnits", Helpers.GetEquippedTeamOptions, "ล็อกตัวละคร: ", "RebuildLockedUnits")
	UI.MultiDropdown("🌍 โลก (Worlds): ", "StoryWorlds", Helpers.GetStoryWorlds, "เลือกโลกเนื้อเรื่อง: ", "RebuildStoryWorlds", function()
		Loops._storyQueueIdx = 1
	end)
	UI.MultiDropdown("📍 ด่าน (Acts): ", "StoryActs", Helpers.GetAllStoryActOptions, "เลือกด่านเนื้อเรื่อง: ", "RebuildStoryActs", function()
		Loops._storyQueueIdx = 1
	end)
	UI.Section("🔥 ระดับความยาก (Difficulty)")
	UI.OptionSelect("StoryDifficulty", "Easy", Helpers.GetStoryDifficulties, "ระดับความยากเนื้อเรื่อง: ", "RebuildStoryDiffs")
	UI.Section("⚔️ ควบคุมหลังจบด่าน (Auto Replay / Next)")
	UI.Toggle("เล่นด่านซ้ำอัตโนมัติ (Auto Replay)", "AutoReplay", function(on)
		logAction("CFG", "Auto Replay: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoReplay() end
	end)
	UI.Toggle("เล่นด่านถัดไปอัตโนมัติ (Auto Next Stage)", "AutoNextStage", function(on)
		logAction("CFG", "Auto Next Stage: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoNextStage() end
	end)
	UI.Button("🔄 รีเฟรชรายชื่อโลก/ด่าน (Story)", function()
		Helpers.InvalidateModules()
		Helpers.RefreshStory()
		if UI.RebuildStoryWorlds then UI.RebuildStoryWorlds() end
		if UI.RebuildStoryActs then UI.RebuildStoryActs() end
		if UI.RebuildStoryDiffs then UI.RebuildStoryDiffs() end
		logAction("STORY", string.format("รีเฟรชข้อมูลเนื้อเรื่องแล้ว (%d โลก | %d ระดับ)", #Helpers.StoryWorlds, #Helpers.StoryDifficulties), true)
	end)

	UI.CreateTab("Battle", "🏰 ดันเจียน")
	UI.Section("🏰 Auto Dungeon (ลงดันเจียนวนลูป)")
	UI.Toggle("เปิด Auto ลงดันเจียนวนลูป", "AutoDungeon", function(on)
		logAction("CFG", "Auto Dungeon: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoDungeon() end
	end)
	UI.Toggle("วาร์ปกลับบ้านหลังเข้าด่าน (ปิดเพื่อลดแลคบน UGPhone)", "AutoGoHome", function(on)
		logAction("CFG", "Auto GoHome: " .. (on and "ON" or "OFF"), on)
	end)
	UI.NumberInput("ชั้นเริ่มต้น (Start Floor)", "DungeonStartFloor", 1)
	UI.NumberInput("จบชั้นที่ (ออกเมื่อพ้นชั้นนี้)", "DungeonEndFloor", 1)
	UI.DungeonSelect()
	UI.Section("🌀 Rogue Like (Auto Pick & Smart Reroll)")
	UI.Toggle("เลือกการ์ด Rogue ที่ดีที่สุดอัตโนมัติ (สลับตัวอ่อนสุดให้)", "AutoRoguePick", function(on)
		logAction("CFG", "Auto Rogue Pick: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoRogue() else Loops.StopAutoRogue() end
	end)
	UI.Toggle("รีโรลอัตโนมัติเมื่อได้ของ 3 ลำดับสุดท้ายทุกช่อง", "AutoRogueReroll", function(on)
		logAction("CFG", "Auto Rogue Reroll: " .. (on and "ON" or "OFF"), on)
	end)

	UI.CreateTab("Raid", "🔥 Boss/Raid")
	UI.Section("👹 Auto Boss Battles (ต่อสู้บอสอัตโนมัติ)")
	UI.Toggle("วาร์ปเข้าโซน Boss อัตโนมัติ (จากล็อบบี้หลัก)", "AutoTravelBoss", function(on)
		logAction("CFG", "Auto Travel Boss: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoTravelBoss() end
	end)
	UI.Toggle("เปิด Auto สู้บอส (เข้าคิว + กด Play)", "AutoBoss", function(on)
		logAction("CFG", "Auto Boss: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoBoss() end
	end)
	UI.OptionSelect("BossDifficulty", "Easy", Helpers.GetBossDifficulties, "ระดับบอส: ", "RebuildBossDiffs")
	UI.NumberInput("จำนวนคนในปาร์ตี้บอส (1-4)", "BossPartySize", 1)
	UI.Toggle("เฉพาะเพื่อน (Boss Friends Only)", "BossFriendsOnly")
	UI.Toggle("กดเริ่มบอสทันทีเมื่ออยู่หน้าคิว (StartNow)", "BossStartNow")
	UI.Toggle("สู้บอสซ้ำอัตโนมัติ (Play Again)", "AutoBossReplay", function(on)
		logAction("CFG", "Auto Boss Replay: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoBossReplay() end
	end)
	UI.Toggle("กลับล็อบบี้หลังจบบอส (ถ้าไม่ Replay)", "AutoBossReturn")
	UI.Toggle("ซื้อของร้าน Boss Merchant อัตโนมัติ (ใช้เงิน ¥)", "AutoBuyBossShop", function(on)
		logAction("CFG", "Auto Buy Boss Shop: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoBuyBossShop() end
	end)
	UI.OptionSelect("BossShopTarget", "All", Helpers.GetBossShopOptions, "ไอเทม Boss Shop: ", "RebuildBossShop")
	UI.Section("🔥 Auto Raid (ลงเรดอัตโนมัติ)")
	UI.Toggle("วาร์ปเข้าโซน Raid อัตโนมัติ (เมื่อปลดล็อก)", "AutoTravelRaid", function(on)
		logAction("CFG", "Auto Travel Raid: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoTravelRaid() end
	end)
	UI.Toggle("เปิด Auto ลง Raid (เข้าคิว + กด Play)", "AutoRaid", function(on)
		logAction("CFG", "Auto Raid: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoRaid() end
	end)
	UI.OptionSelect("RaidDifficulty", "Easy", Helpers.GetRaidDifficulties, "ระดับ Raid: ", "RebuildRaidDiffs")
	UI.NumberInput("จำนวนคนในปาร์ตี้ (1-4)", "RaidPartySize", 1)
	UI.Toggle("เฉพาะเพื่อน (Friends Only)", "RaidFriendsOnly")
	UI.Toggle("กดเริ่มทันทีเมื่ออยู่หน้าคิว (StartNow)", "RaidStartNow", function(on)
		logAction("CFG", "Raid Start Now: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartRaidStartNow() end
	end)
	UI.Toggle("เล่น Raid ซ้ำอัตโนมัติ (Play Again)", "AutoRaidReplay", function(on)
		logAction("CFG", "Auto Raid Replay: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoRaidReplay() end
	end)
	UI.Toggle("กลับล็อบบี้หลังจบ (ถ้าไม่ Replay)", "AutoRaidReturn", function(on)
		logAction("CFG", "Auto Raid Return: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoRaidReturn() end
	end)
	UI.NumberInput("ออกเข้าใหม่เมื่อถึงเวฟ (0 = ปิด, เฉพาะตอนเปิด Auto Raid)", "RaidEndWave", 0)
	UI.Toggle("ซื้อของร้าน Raid Merchant อัตโนมัติ", "AutoBuyRaidShop", function(on)
		logAction("CFG", "Auto Buy Raid Shop: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoBuyRaidShop() end
	end)
	UI.OptionSelect("RaidShopTarget", "All", Helpers.GetRaidShopOptions, "ไอเทม Raid Shop: ", "RebuildRaidShop")
	UI.Section("🧠 Dynamic Raid Meta (Real-Time ตามแพตช์แมพ)")
	UI.OptionSelect("RaidOptimizerMode", "Push", Helpers.GetRaidOptimizerModes, "โหมดจัดทีม Raid: ", "RebuildRaidOptMode")
	UI.Button("⚔️ จัดทีม & ใส่ของ Raid อัตโนมัติ (Real-Time)", function()
		task.spawn(Helpers.ApplyDynamicRaidMeta)
	end)
	UI.Button("📦 ดัมพ์ข้อมูล Raid ล่าสุดลงไฟล์ JSON", function()
		task.spawn(Helpers.DumpRaidLiveToFile)
	end)
	UI.Section("⚙️ Smart Gear Optimizer (Real-Time ตามตัว & ด่าน)")
	UI.SingleDropdown("โหมด/ด่านเป้าหมาย: ", "SmartGearMode", "Raid_Push", Helpers.GetSmartGearModes, "โหมดจัดของ: ", "RebuildSmartGearMode")
	UI.SingleDropdown("เซ็ต/สไตล์ของ: ", "SmartGearPreset", "AutoMeta", Helpers.GetSmartGearPresets, "เซ็ตของ: ", "RebuildSmartGearPreset")
	UI.OptionSelect("SmartGearScope", "EquipTeamOnly", Helpers.GetSmartGearScopes, "ขอบเขตการจัด: ", "RebuildSmartGearScope")
	UI.Button("⚡ กดปุ่มเดียวใส่ของให้เหมาะกับทีม & ด่าน", function()
		task.spawn(function() Helpers.ApplySmartGear(false) end)
	end)
	UI.Button("🔍 วิเคราะห์เหตุผลที่ยังไม่ดีพอ & จัดให้ดีกว่าเดิม", function()
		task.spawn(function() Helpers.ApplySmartGear(true) end)
	end)
	Core._setSmartGearStatus = UI.InfoText("พร้อมใช้งาน (กดตอนอยู่นอกฉากต่อสู้ / Lobby)")

	UI.CreateTab("PvP", "⚡ PvP/อื่นๆ")
	UI.Section("🚀 Ultimate FPS Boost (บูส FPS + โชว์สถิติฟาร์ม)")
	UI.Toggle("กันหลุด AFK อัตโนมัติ (Anti-AFK + กันหน้าต่าง AFK)", "AntiAfk", function(on)
		logAction("CFG", "Anti-AFK: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAntiAfk() end
	end)
	UI.Toggle("เปิด Ultimate FPS Boost + โชว์สถิติ", "FpsBoost", function(on)
		if on then FpsBoost.Enable() else FpsBoost.Disable() end
	end)
	UI.Toggle("ปิดการเรนเดอร์ 3D (จอดำประหยัดเครื่องสุดยอด)", "FpsBoost3DOff", function(on)
		logAction("CFG", "FPS Boost 3D Off: " .. (on and "ON" or "OFF"), on)
		if FpsBoost.active then FpsBoost.Set3DRenderOff(on) end
	end)
	UI.OptionSelect("FpsBoostCap", "0", FpsBoost.GetCapOptions, "จำกัด FPS: ", "RebuildFpsCap", function()
		if FpsBoost.active then FpsBoost.ApplyFpsCap() end
	end)
	UI.Section("✨ ตัวละครระดับใหม่ (Ascension / Godly)")
	UI.Toggle("อัปขั้นตัวละคร Ascend อัตโนมัติ (5★ + วัตถุดิบครบ)", "AutoAscendUnit", function(on)
		logAction("CFG", "Auto Ascend Unit: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoAscend() end
	end)
	UI.Section("🗑️ ขายตัวละครอัตโนมัติ (Sell Units)")
	UI.OptionSelect("SellUnitMaxRarity", "Epic", Helpers.GetUnitSellRarityOptions, "ขายระดับ: ", "RebuildSellUnitRarities")
	UI.Toggle("ขายตัวละครขยะอัตโนมัติ (ข้ามล็อก/ในทีม)", "AutoSellUnits", function(on)
		logAction("CFG", "Auto Sell Units: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoSellUnits() end
	end)
	UI.Button("🗑️ ขายตัวละครตามระดับที่เลือกทันที", function()
		task.spawn(function()
			Loops.SellTrashUnits(Core.Flags.SellUnitMaxRarity, false)
		end)
	end)
	UI.Section("🎁 รางวัลอัปเดต (Battle Pass / Weekly)")
	UI.Toggle("รับรางวัล + รีเซ็ต Battle Pass อัตโนมัติ (ClaimAll / Reset)", "AutoClaimBattlePass", function(on)
		logAction("CFG", "Auto Claim Battle Pass: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoClaimBattlePass() end
	end)
	UI.Toggle("รับรางวัลอันดับประจำสัปดาห์ (Weekly Rewards)", "AutoClaimWeekly", function(on)
		logAction("CFG", "Auto Claim Weekly: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoClaimWeekly() end
	end)
	UI.Section("⚔️ Auto PvP (ลง PvP อัตโนมัติ - Real-Time)")
	UI.Toggle("วาร์ปเข้าโซน PvP อัตโนมัติ (เมื่อปลดล็อก)", "AutoTravelPvp", function(on)
		logAction("CFG", "Auto Travel PvP: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoTravelPvp() end
	end)
	UI.Toggle("เปิด Auto ลง PvP (คิว + ต่อสู้)", "AutoPvp", function(on)
		logAction("CFG", "Auto PvP: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoPvp() end
	end)
	UI.Toggle("Auto Ban + Pick ทีมเมต้า 1-4 อัตโนมัติ", "AutoPvpDraft")
	UI.Toggle("เล่น PvP ซ้ำอัตโนมัติ (Replay)", "AutoPvpReplay")
	UI.Toggle("ซื้อของร้าน PvP Shop อัตโนมัติ", "AutoBuyPvpShop", function(on)
		logAction("CFG", "Auto Buy PvP Shop: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoBuyPvpShop() end
	end)
	UI.Section("🌟 Skill Tree")
	UI.Toggle("อัปเกรดทักษะอัตโนมัติ (เมื่อตังค์พร้อม)", "AutoUpgradeSkill", function(on)
		logAction("CFG", "Auto Upgrade Skill: " .. (on and "ON" or "OFF"), on)
		if on then Loops.StartAutoUpgradeSkill() end
	end)

	UI.CreateTab("Logs", "📜 Logs")
	UI.Section("📜 ประวัติการทำงาน (Logs)")
	UI.Button("🗑️ ล้าง Logs", function()
		table.clear(Stats.logs)
		Stats._logVersion = (Stats._logVersion or 0) + 1
		if Core._updateLogUI then pcall(Core._updateLogUI, true) end
	end)
	UI.LogBox()

	UI.SetTab(Core.Flags.ActiveTab or "Chest")
	local status = UI.StatusLabel()
	UI.Mount()

	-- real-time: map / config / assets auto-update watchers
	local function syncMapData(reason: string?)
		if not Core._alive then return end
		if LocalPlayer:GetAttribute("InBattle") == true or os.clock() < (Core._transitionUntil or 0) then
			return
		end
		if Helpers.RefreshTiers() and UI.RebuildTiers then
			pcall(UI.RebuildTiers)
			logAction("MAP", reason or "อัปเดตรายการระดับกล่องตามแมพ", true)
		end
		if Helpers.RefreshChestRarities() and UI.RebuildChestRarities then
			pcall(UI.RebuildChestRarities)
			logAction("MAP", reason or "อัปเดตรายการระดับกล่อง (Rarity) ตามแมพ", true)
		end
		task.wait()
		if not Core._alive then return end
		if Helpers.RefreshStory() then
			if UI.RebuildStoryWorlds then pcall(UI.RebuildStoryWorlds) end
			if UI.RebuildStoryActs then pcall(UI.RebuildStoryActs) end
			if UI.RebuildStoryDiffs then pcall(UI.RebuildStoryDiffs) end
			logAction("MAP", reason or string.format("อัปเดตด่านเนื้อเรื่องตามแมพ (%d โลก | %d ระดับ)", #Helpers.StoryWorlds, #Helpers.StoryDifficulties), true)
		end
		if Helpers.RefreshTeamLockOptions() and UI.RebuildLockedUnits then
			pcall(UI.RebuildLockedUnits)
		end
		if Helpers.RefreshDungeons() and UI.RebuildDungeons then
			pcall(UI.RebuildDungeons)
			logAction("MAP", reason or "อัปเดตรายชื่อดันเจียนตามแมพ", true)
		end
		task.wait()
		if not Core._alive then return end
		if Helpers.RefreshRaids() then
			if UI.RebuildRaidDiffs then pcall(UI.RebuildRaidDiffs) end
			if UI.RebuildRaidShop then pcall(UI.RebuildRaidShop) end
			logAction("MAP", reason or "อัปเดตข้อมูล Raid (ความยาก/ร้านค้า) ตามแมพ", true)
		end
		if Helpers.RefreshBoss() then
			if UI.RebuildBossDiffs then pcall(UI.RebuildBossDiffs) end
			if UI.RebuildBossShop then pcall(UI.RebuildBossShop) end
			logAction("MAP", reason or ("อัปเดตข้อมูล Boss: " .. tostring(Helpers.BossToday or "-")), true)
		end
		if Helpers.RefreshRaritiesAndAscension() then
			if UI.RebuildShopRarities then pcall(UI.RebuildShopRarities) end
			if UI.RebuildSellUnitRarities then pcall(UI.RebuildSellUnitRarities) end
			logAction("MAP", reason or string.format("อัปเดตระดับยูนิต (%d ระดับ) / Ascend (%d สาย)", #Helpers.RarityOrder, #Helpers.AscensionPaths), true)
		end
		task.wait()
		if not Core._alive then return end
		if Helpers.RefreshPvp() then
			logAction("MAP", reason or "อัปเดตข้อมูล PvP ตามแมพ", true)
		end
		if Helpers.RefreshShop() then
			if UI.RebuildShopKinds then pcall(UI.RebuildShopKinds) end
			if UI.RebuildShopRarities then pcall(UI.RebuildShopRarities) end
			if UI.RebuildShopItems then pcall(UI.RebuildShopItems) end
			logAction("SHOP", reason or string.format("อัปเดตรายการร้านค้าเรียลไทม์ (%d รายการ)", #Helpers.ShopOptions), true)
		elseif UI.UpdateShopHeader then
			pcall(UI.UpdateShopHeader)
		end
	end

	local function queueMapSync(reason: string?)
		if Core._alive then
			Core._pendingSyncReason = reason or Core._pendingSyncReason or ""
			Core._syncQueuedAt = os.clock()
		end
	end

	local function hookPlotsFolder()
		local function hookPlot(p)
			if not p or Core._hooked[p] then return end
			Core._hooked[p] = true
			local ac = p:WaitForChild("ActiveChests", 10)
			if not (ac and Core._alive) or Core._hooked[ac] then return end
			Core._hooked[ac] = true
			Core:Connect(ac.ChildAdded, function(c)
				if not Core._alive or os.clock() < (Core._transitionUntil or 0) then return end
				if c:IsA("Model") then
					local t = Helpers.ChestTier(c)
					if not table.find(Helpers.TierList, t) then
						queueMapSync("พบระดับ Mutation กล่องใหม่: " .. t)
					end
					local r = Helpers.ChestRarity(c)
					if r and not table.find(Helpers.ChestRarityList, r) then
						queueMapSync("พบระดับกล่อง (Rarity) ใหม่: " .. r)
					end
				end
			end)
		end
		local function bindPlots(plots)
			if not plots or Core._hooked[plots] then return end
			Core._hooked[plots] = true
			for _, p in ipairs(plots:GetChildren()) do task.spawn(hookPlot, p) end
			Core:Connect(plots.ChildAdded, function(p) task.spawn(hookPlot, p) end)
		end
		local function bindLobby(lobby)
			if not lobby or Core._hooked[lobby] then return end
			Core._hooked[lobby] = true
			Core:MarkTransition(1.5)
			local plots = lobby:FindFirstChild("Plots")
			if plots then bindPlots(plots) end
			Core:Connect(lobby.ChildAdded, function(ch)
				if ch.Name == "Plots" then bindPlots(ch) end
			end)
		end
		local lobby = Workspace:FindFirstChild("Lobby")
		if lobby then bindLobby(lobby) end
		Core:Connect(Workspace.ChildAdded, function(ch)
			if ch.Name == "Lobby" then bindLobby(ch) end
		end)
	end
	task.spawn(hookPlotsFolder)

	task.spawn(function()
		local mods = ReplicatedStorage:FindFirstChild("Modules") or ReplicatedStorage:WaitForChild("Modules", 5)
		if mods and Core._alive then
			local function onModChange(desc)
				if desc:IsA("ModuleScript") then
					Helpers.InvalidateModules()
					queueMapSync("ตรวจพบอัปเดตโมดูลแมพ: " .. desc.Name)
				end
			end
			Core:Connect(mods.DescendantAdded, onModChange)
			Core:Connect(mods.DescendantRemoving, onModChange)
		end
		local assets = ReplicatedStorage:FindFirstChild("Assets") or ReplicatedStorage:WaitForChild("Assets", 5)
		local chests = assets and (assets:FindFirstChild("Chests") or assets:WaitForChild("Chests", 5))
		if chests and Core._alive then
			Core:Connect(chests.ChildAdded, function()
				table.clear(Helpers._chestTemplates)
				queueMapSync("พบกล่องใหม่ใน Assets")
			end)
		end
		local units = assets and (assets:FindFirstChild("Units") or assets:WaitForChild("Units", 5))
		if units and Core._alive then
			local function onUnitChange()
				Helpers.InvalidateModules()
				queueMapSync("ตรวจพบอัปเดตยูนิตใน Assets")
			end
			Core:Connect(units.ChildAdded, onUnitChange)
			Core:Connect(units.ChildRemoved, onUnitChange)
		end
		local function bindStoryMode(sm)
			if not (sm and Core._alive) or Core._hooked[sm] then return end
			Core._hooked[sm] = true
			Core:MarkTransition(1.5)
			local function onStoryChange(ch)
				if os.clock() < (Core._transitionUntil or 0) then return end
				queueMapSync("ตรวจพบอัปเดตโลกเนื้อเรื่อง: " .. ch.Name)
			end
			Core:Connect(sm.ChildAdded, onStoryChange)
			Core:Connect(sm.ChildRemoved, onStoryChange)
		end
		local storyMode = Workspace:FindFirstChild("Story_Mode")
		if storyMode then bindStoryMode(storyMode) end
		Core:Connect(Workspace.ChildAdded, function(ch)
			if ch.Name == "Story_Mode" then bindStoryMode(ch) end
		end)
	end)

	Core:Connect(LocalPlayer:GetAttributeChangedSignal("PlotId"), function() Helpers._plot = nil end)
	Core:Connect(LocalPlayer:GetAttributeChangedSignal("RaidLocked"), function()
		if LocalPlayer:GetAttribute("RaidLocked") ~= true then
			logAction("RAID", "ปลดล็อกโซน Raid แล้ว", true)
			if Core.Flags.AutoTravelRaid then Loops.StartAutoTravelRaid() end
		end
	end)
	Core:Connect(LocalPlayer:GetAttributeChangedSignal("PvpLocked"), function()
		if LocalPlayer:GetAttribute("PvpLocked") ~= true then
			logAction("PVP", "ปลดล็อกโซน PvP แล้ว", true)
			if Core.Flags.AutoTravelPvp then Loops.StartAutoTravelPvp() end
		end
	end)
	Core:Connect(LocalPlayer:GetAttributeChangedSignal("BattlePassClaimable"), function()
		if Core.Flags.AutoClaimBattlePass and (tonumber(LocalPlayer:GetAttribute("BattlePassClaimable")) or 0) > 0 then
			task.defer(Loops.AutoClaimBattlePassTick)
		end
	end)
	Core:Connect(LocalPlayer:GetAttributeChangedSignal("BattlePassLevel"), function()
		if Core.Flags.AutoClaimBattlePass then
			local bpCfg = Helpers.GetBattlePassConfig()
			local maxLevel = tonumber(bpCfg and bpCfg.MaxLevel) or 50
			if (tonumber(LocalPlayer:GetAttribute("BattlePassLevel")) or 0) >= maxLevel then
				task.defer(Loops.AutoClaimBattlePassTick)
			end
		end
	end)

	task.spawn(function()
		local lastInvReqAt = 0
		local lastMapSyncAt = os.clock()
		local lastMaintAt = os.clock()
		local lastStatusText = ""
		status.Size = UDim2.new(1, 0, 0, 48)
		while Core._alive do
			local nowTick = os.clock()
			if nowTick - lastMaintAt >= 30 then
				lastMaintAt = nowTick
				Core:PruneConns()
				for k, v in pairs(Net._cache) do
					if not v or not v.Parent then Net._cache[k] = nil end
				end
				pcall(collectgarbage, "step", 150)
			end
			if Helpers.Inventory == nil and nowTick - lastInvReqAt >= 5 then
				lastInvReqAt = nowTick
				local reqInv = Net.Remote("RequestInventory")
				if reqInv and reqInv:IsA("RemoteEvent") then
					pcall(function() reqInv:FireServer() end)
				end
			end
			local inTransition = (LocalPlayer:GetAttribute("InBattle") == true) or (nowTick < (Core._transitionUntil or 0))
			if not inTransition then
				if Core._pendingShopRebuild then
					Core._pendingShopRebuild = false
					if Helpers.RefreshShop() and Core._rebuildShopUI then
						pcall(Core._rebuildShopUI)
					end
				end
				if Core._pendingTeamRebuild then
					Core._pendingTeamRebuild = false
					if Helpers.RefreshTeamLockOptions() and UI.RebuildLockedUnits then
						pcall(UI.RebuildLockedUnits)
					end
				end
				local syncReason = Core._pendingSyncReason
				local syncReady = (syncReason ~= nil) and (nowTick - (Core._syncQueuedAt or 0) >= 1.5)
				if syncReady or (nowTick - lastMapSyncAt >= 120) then
					Core._pendingSyncReason = nil
					lastMapSyncAt = nowTick
					syncMapData((syncReason and syncReason ~= "") and syncReason or nil)
				end
			end
			local plot = Helpers.GetPlot()
			pcall(function()
				local modeLine
				if Helpers.IsBossPlace() then
					local bossState = (LocalPlayer:GetAttribute("InBattle") == true and "Fighting") or (Helpers.RaidQueueState and Helpers.RaidQueueState.state or "Lobby")
					modeLine = string.format("Boss: %s (%s) | BP Lv.%d", tostring(Helpers.BossToday or "-"), bossState, tonumber(LocalPlayer:GetAttribute("BattlePassLevel")) or 0)
				else
					local raidTokens = tonumber(LocalPlayer:GetAttribute("RaidCoins")) or 0
					local pvpTokens = tonumber(LocalPlayer:GetAttribute("PvpTokens")) or tonumber(LocalPlayer:GetAttribute("PvpCoins")) or (type(Helpers.Inventory) == "table" and tonumber(Helpers.Inventory.pvpTokens or Helpers.Inventory.pvpCoins)) or 0
					local raidState = (LocalPlayer:GetAttribute("BattleKind") == "Raid" and ("Wave " .. tostring(LocalPlayer:GetAttribute("BattleFloor") or 0))) or (LocalPlayer:GetAttribute("RaidLocked") == true and "Locked" or "Ready")
					local pvpState = (LocalPlayer:GetAttribute("PvpSide") and ("Side " .. tostring(LocalPlayer:GetAttribute("PvpSide")))) or (LocalPlayer:GetAttribute("PvpLocked") == true and "Locked" or "Ready")
					modeLine = string.format("Raid: %s (%s) | PvP: %s (%s Tokens)", raidState, Helpers.Format(raidTokens), pvpState, Helpers.Format(pvpTokens))
				end
				local nextStatus = string.format("  Plot: %s | เงิน: ¥%s | ขั้นต่ำ: ¥%s\n  ซื้อ: %d กล่อง | ใช้: ¥%s\n  %s",
					plot and plot.Name or "-", Helpers.Format(Helpers.GetCash()), Helpers.Format(tonumber(Core.Flags.MinPrice) or 0),
					Stats.bought, Helpers.Format(Stats.spent), modeLine)
				if nextStatus ~= lastStatusText then
					lastStatusText = nextStatus
					status.Text = nextStatus
				end
			end)
			task.wait(1)
		end
	end)

	Loops.StartAutoBuy()
	Loops.StartAutoBuyFree()
	Loops.StartAutoPlace()
	Loops.StartAutoBuyShop()
	Loops.StartAutoOpen()
	Loops.StartAutoStory()
	Loops.StartAutoSwapMaxUnits()
	if Helpers.Inventory == nil then
		local reqInv = Net.Remote("RequestInventory")
		if reqInv and reqInv:IsA("RemoteEvent") then
			pcall(function() reqInv:FireServer() end)
		end
	end
	Loops.StartAutoReplay()
	Loops.StartAutoNextStage()
	Loops.StartAutoDungeon()
	Loops.StartAutoRogue()
	Loops.StartAutoTravelRaid()
	Loops.StartAutoRaid()
	Loops.StartRaidStartNow()
	Loops.StartAutoRaidReplay()
	Loops.StartAutoRaidReturn()
	Loops.StartAutoBuyRaidShop()
	Loops.StartAutoTravelBoss()
	Loops.StartAutoBoss()
	Loops.StartAutoBossReplay()
	Loops.StartAutoBuyBossShop()
	Loops.StartAutoAscend()
	Loops.StartAutoSellUnits()
	Loops.StartAutoClaimBattlePass()
	Loops.StartAutoClaimWeekly()
	Loops.StartAutoTravelPvp()
	Loops.StartAutoPvp()
	Loops.StartAutoBuyPvpShop()
	Loops.StartAutoUpgradeSkill()
	Loops.StartAntiAfk()
	if Core.Flags.FpsBoost then FpsBoost.Enable() end
	local initPvpTokens = tonumber(LocalPlayer:GetAttribute("PvpTokens")) or tonumber(LocalPlayer:GetAttribute("PvpCoins")) or (type(Helpers.Inventory) == "table" and tonumber(Helpers.Inventory.pvpTokens or Helpers.Inventory.pvpCoins)) or 0
	logAction("PVP", string.format("โทเคน PvP ปัจจุบัน: %s Tokens", Helpers.Format(initPvpTokens)), true)
	local lastNotifiedTokens = initPvpTokens
	local function onPvpTokenChanged()
		local cur = tonumber(LocalPlayer:GetAttribute("PvpTokens")) or tonumber(LocalPlayer:GetAttribute("PvpCoins")) or 0
		if cur ~= lastNotifiedTokens then
			local diff = cur - lastNotifiedTokens
			lastNotifiedTokens = cur
			local diffStr = diff > 0 and (" (+" .. Helpers.Format(diff) .. ")") or ""
			logAction("PVP", string.format("โทเคน PvP: %s Tokens%s", Helpers.Format(cur), diffStr), true)
			pcall(function()
				game:GetService("StarterGui"):SetCore("SendNotification", {
					Title = "🪙 PvP Tokens",
					Text = string.format("มี %s Tokens%s", Helpers.Format(cur), diffStr),
					Duration = 4,
				})
			end)
		end
	end
	Core:Connect(LocalPlayer:GetAttributeChangedSignal("PvpTokens"), onPvpTokenChanged)
	Core:Connect(LocalPlayer:GetAttributeChangedSignal("PvpCoins"), onPvpTokenChanged)
	logAction("SYS", "โหลดสคริปต์สำเร็จ | Config: " .. Config.File, true)
end

local ok, err = pcall(main)
if not ok then
	warn("[KUYKUY HUB] Boot error: " .. tostring(err))
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "KUYKUY HUB | Boot Error",
			Text = tostring(err),
			Duration = 8,
		})
	end)
end
