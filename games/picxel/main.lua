--[[
    ================================================================================
    [KUYKUY HUB — ANIME PIXEL LEGENDS (PICXEL)]
    Target Game: [UPD3] อนิเมะพิกเซลเลเจนด์
    PlaceId: 127888232241302 | GameId (Universe): 10774764208
    Repository: markrunerppl-boop/kuykuyza123
    Loader: loadstring(game:HttpGet("https://raw.githubusercontent.com/markrunerppl-boop/kuykuyza123/main/script.lua?v=" .. tick()))()

    Features:
    - Real-Time Map Update Sync (Dynamic require of ReplicatedStorage.Shared.* + Attribute/Event Listeners)
    - Persistent Config (Auto-Save & Auto-Resume last enabled toggles via writefile/readfile + memory fallback)
    - Self-Contained Responsive UI (PC & Mobile Draggable + Floating Toggle + Circular Live Log)
    - Isolated Session Guard (Zero overlap with other Kuykuy Hub scripts)
    ================================================================================
]]

-- ============================================================================
-- 0. SERVICES & ENVIRONMENT ISOLATION
-- ============================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local SharedEnv = (getgenv and getgenv()) or _G

-- Strict Game Guard: Prevent running on unintended maps
local TARGET_PLACE_ID = 127888232241302
local TARGET_GAME_ID = 10774764208

local function isTargetGame()
    if tonumber(game.PlaceId) == TARGET_PLACE_ID or tonumber(game.GameId) == TARGET_GAME_ID then
        return true
    end
    local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
    local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
    if sharedFolder and remotesFolder then
        if sharedFolder:FindFirstChild("Defs") and remotesFolder:FindFirstChild("Battle") and remotesFolder:FindFirstChild("WorldBoss") then
            return true
        end
    end
    return false
end

if not isTargetGame() then
    warn("[Kuykuy Picxel] Skipped: Current place does not match Anime Pixel Legends.")
    return
end

-- ============================================================================
-- 1. CORE SESSION MANAGER (ISOLATED FROM OTHER SCRIPTS)
-- ============================================================================
local Core = {
    Version = "1.2.0",
    GuiName = "KuykuyHub_Picxel_UI",
    ConfigFile = "KuykuyHub_Picxel_10774764208.json",
    SessionId = HttpService:GenerateGUID(false),
    Running = true,
    Connections = {},
}

-- Cleanly terminate previous instance of THIS script only
if type(SharedEnv._KuykuyPicxelCleanup) == "function" then
    pcall(SharedEnv._KuykuyPicxelCleanup)
end
SharedEnv._KuykuyPicxelSessionId = Core.SessionId

function Core.IsAlive()
    return Core.Running and SharedEnv._KuykuyPicxelSessionId == Core.SessionId
end

function Core.TrackConn(conn)
    if conn then
        table.insert(Core.Connections, conn)
    end
    return conn
end

function Core.Cleanup()
    Core.Running = false
    for i = #Core.Connections, 1, -1 do
        pcall(function()
            Core.Connections[i]:Disconnect()
        end)
        Core.Connections[i] = nil
    end
    pcall(function()
        RunService:Set3dRenderingEnabled(true)
    end)
    pcall(function()
        local parentGui = (typeof(gethui) == "function" and gethui()) or CoreGui
        local old1 = parentGui and parentGui:FindFirstChild(Core.GuiName)
        if old1 then old1:Destroy() end
        local pGui = LocalPlayer:FindFirstChild("PlayerGui")
        local old2 = pGui and pGui:FindFirstChild(Core.GuiName)
        if old2 then old2:Destroy() end
    end)
end

SharedEnv._KuykuyPicxelCleanup = Core.Cleanup

-- ============================================================================
-- 2. STATS & CIRCULAR BUFFER LOGGING
-- ============================================================================
local Stats = {
    Logs = {},
    MaxLogs = 45,
    OnLogUpdate = nil,
    OnStateUpdate = nil,
    PlayerData = {},
    BattleState = {
        state = "idle",
        wave = 0,
        best = 0,
        speed = 1,
        boss = false,
        foes = 0,
        team = 0,
        inStory = false,
        storyStage = 0,
        storyWave = 0,
        storyDiff = 1,
        inWorldBoss = false,
    },
    StoryFarm = {
        Skipped = {},
        Attempts = {},
        StartFails = {},
        LastResult = nil,
        ActiveTarget = nil,
        DoneNotified = false,
    },
    GemFarm = {
        ActiveMode = "IDLE",
        Reason = "Waiting",
        StartGems = nil,
        SessionGained = 0,
        StartTime = 0,
        NextDungeonTry = 0,
        NextRushTry = 0,
        NextStoryTry = 0,
        NextClaimTry = 0,
        NextReviveTry = 0,
        NextSpeedTry = 0,
        LastPower = 0,
    },
    LiveMap = {
        FeaturedMythic = "N/A",
        FeaturedNext = "N/A",
        FeaturedEnds = 0,
        ThemedEnds = 0,
        UpdateStart = 0,
        WorldBossUp = false,
        WorldBossDead = false,
        WorldBossMine = 0,
        WorldBossBags = 0,
        WorldBossPlace = nil,
        WorldBossEpoch = 0,
        WorldBossViewAt = 0,
        WorldBossName = "WORLD BOSS",
        DungeonActs = 4,
        MaxSpeed = 2,
        GuildShopCount = 0,
        ArenaShopCount = 0,
        LastSync = 0,
    },
    Counters = {
        Claims = 0,
        Rolls = 0,
        Purchases = 0,
        Fights = 0,
        Hatches = 0,
    },
}

local function logAction(category, message)
    local line = string.format("[%s] [%s] %s", os.date("%H:%M:%S"), tostring(category), tostring(message))
    table.insert(Stats.Logs, 1, line)
    if #Stats.Logs > Stats.MaxLogs then
        table.remove(Stats.Logs)
    end
    if type(Stats.OnLogUpdate) == "function" then
        pcall(Stats.OnLogUpdate)
    end
end

local function notifyStateChanged()
    if type(Stats.OnStateUpdate) == "function" then
        pcall(Stats.OnStateUpdate)
    end
end

-- ============================================================================
-- 3. CONFIG PERSISTENCE (AUTO-SAVE & AUTO-RESUME)
-- ============================================================================
local Config = {
    Defaults = {
        AutoBattle = false,
        AutoMaxSpeed = false,
        AutoSmartGemFarm = false,
        SmartGemWBTargetBags = 2, -- 1=500k dmg, 2=5M dmg, 3=25M dmg, 5=250M+
        SmartGemMinRushPower = 120000,
        AutoStory = false,
        StoryMode = "next", -- "next" | "repeat"
        AutoStory3Star = false,
        Story3StarDiff = 0, -- 0 = All Unlocked (1..4) | 1..4 = Specific Diff
        AutoRaid = false,
        RaidDiff = 1,
        RaidBosses = {},
        AutoBossRush = false,
        AutoWorldBoss = false,
        WorldBossTargetDmg = 0, -- 0 = unlimited | 500000..250000000
        AutoSecretFight = false,
        AutoDungeonSolo = false,
        DungeonAct = 1,
        AutoDungeonPick = false,
        AutoElemRush = false,
        ElemRushBoss = "er_puck",
        AutoRevive = false,
        ReviveMode = "again", -- "again" | "token"
        AutoClaimAll = false,
        AutoClaimDaily = false,
        AutoClaimIndex = false,
        AutoClaimGuild = false,
        AutoClaimOther = false,
        AutoTavernCollect = false,
        AutoRamenEat = false,
        RamenMeal = "parfait",
        AutoTokenShopGuild = false,
        AutoTokenShopArena = false,
        AutoRoll = false,
        RollCount = 10, -- 1 | 10 | 50
        AutoPostRollSetup = true,
        AutoCrestLegend = false,
        CrestMinRarity = 3, -- 3=Legendary | 4=Mythic | 5=Secret
        LockedCrestUnits = {},
        AutoHatchPet = false,
        PetEggMode = "normal", -- "normal" | "beast"
        AutoSellExtraPets = false,
        AntiAFK = true,
        Disable3DRender = false,
        ActiveTab = "Home",
        Minimized = false,
    },
    State = {},
    _savePending = false,
    StorageMode = "Memory",
}

local function shallowCopy(tbl)
    local out = {}
    for k, v in pairs(tbl) do
        if type(v) == "table" then
            local sub = {}
            for sk, sv in pairs(v) do
                sub[sk] = sv
            end
            out[k] = sub
        else
            out[k] = v
        end
    end
    return out
end

function Config.Load()
    Config.State = shallowCopy(Config.Defaults)
    local loaded = nil

    if typeof(isfile) == "function" and typeof(readfile) == "function" then
        local okFile, exists = pcall(isfile, Core.ConfigFile)
        if okFile and exists then
            local okRead, raw = pcall(readfile, Core.ConfigFile)
            if okRead and type(raw) == "string" and #raw > 2 then
                local okDec, dec = pcall(function()
                    return HttpService:JSONDecode(raw)
                end)
                if okDec and type(dec) == "table" then
                    loaded = dec
                    Config.StorageMode = "File"
                end
            end
        end
    end

    if not loaded and type(SharedEnv._KuykuyPicxelConfigCache) == "table" then
        loaded = SharedEnv._KuykuyPicxelConfigCache
        Config.StorageMode = "Memory"
    end

    if type(loaded) == "table" then
        for k, defaultVal in pairs(Config.Defaults) do
            if loaded[k] ~= nil and type(loaded[k]) == type(defaultVal) then
                Config.State[k] = loaded[k]
            end
        end
    end
end

function Config.SaveImmediate()
    SharedEnv._KuykuyPicxelConfigCache = shallowCopy(Config.State)
    if typeof(writefile) == "function" then
        local okEnc, encoded = pcall(function()
            return HttpService:JSONEncode(Config.State)
        end)
        if okEnc and type(encoded) == "string" then
            local okWrite = pcall(writefile, Core.ConfigFile, encoded)
            if okWrite then
                Config.StorageMode = "File"
                return true
            end
        end
    end
    Config.StorageMode = "Memory"
    return false
end

function Config.Save()
    if Config._savePending then return end
    Config._savePending = true
    task.delay(0.35, function()
        Config._savePending = false
        if Core.IsAlive() then
            Config.SaveImmediate()
        end
    end)
end

function Config.Set(key, value)
    if Config.State[key] == value then return end
    Config.State[key] = value
    Config.Save()
end

function Config.Reset()
    Config.State = shallowCopy(Config.Defaults)
    Config.SaveImmediate()
end

Config.Load()

-- ============================================================================
-- 4. SAFE NETWORK LAYER (DYNAMIC RESOLVER + TIMEOUT GUARD)
-- ============================================================================
local Net = {
    RemotesFolder = ReplicatedStorage:WaitForChild("Remotes", 10),
    Cache = {},
}

function Net.Get(name)
    local cached = Net.Cache[name]
    if cached and cached.Parent then
        return cached
    end
    if not Net.RemotesFolder or not Net.RemotesFolder.Parent then
        Net.RemotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
    end
    if not Net.RemotesFolder then return nil end
    local found = Net.RemotesFolder:FindFirstChild(name)
    if found then
        Net.Cache[name] = found
    end
    return found
end

function Net.Fire(name, ...)
    local remote = Net.Get(name)
    if not remote or not remote:IsA("RemoteEvent") then
        return false, "RemoteEvent not found: " .. tostring(name)
    end
    local args = table.pack(...)
    local ok, err = pcall(function()
        remote:FireServer(table.unpack(args, 1, args.n))
    end)
    return ok, err
end

function Net.Invoke(name, timeoutSec, ...)
    local remote = Net.Get(name)
    if not remote or not remote:IsA("RemoteFunction") then
        return false, "RemoteFunction not found: " .. tostring(name)
    end
    local limit = tonumber(timeoutSec) or 3.5
    local args = table.pack(...)
    local done = false
    local callOk = false
    local callRes = nil

    task.spawn(function()
        local ok, res = pcall(function()
            return remote:InvokeServer(table.unpack(args, 1, args.n))
        end)
        callOk = ok
        callRes = res
        done = true
    end)

    local startT = os.clock()
    while not done and (os.clock() - startT) < limit do
        task.wait(0.05)
    end

    if not done then
        return false, "Timeout (" .. tostring(limit) .. "s): " .. tostring(name)
    end
    return callOk, callRes
end

-- ============================================================================
-- 5. REAL-TIME DYNAMIC GAME DATA LOADER (AUTO-ADAPTS TO MAP UPDATES)
-- ============================================================================
local GameData = {
    Shared = {},
    Client = {},
    KnownCodes = {
        "SORRYRESET!",
        "20KCCU",
    },
}

local function safeRequire(parent, name)
    if not parent then return nil end
    local mod = parent:FindFirstChild(name)
    if not mod or not mod:IsA("ModuleScript") then return nil end
    local ok, res = pcall(require, mod)
    if ok and type(res) == "table" then
        return res
    end
    return nil
end

function GameData.Refresh()
    local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
    local clientFolder = ReplicatedStorage:FindFirstChild("Client")

    GameData.Shared.Defs = safeRequire(sharedFolder, "Defs")
    GameData.Shared.Story = safeRequire(sharedFolder, "Story")
    GameData.Shared.Dungeon = safeRequire(sharedFolder, "Dungeon")
    GameData.Shared.BossRush = safeRequire(sharedFolder, "BossRush")
    GameData.Shared.WorldBoss = safeRequire(sharedFolder, "WorldBoss")
    GameData.Shared.TokenShop = safeRequire(sharedFolder, "TokenShop")
    GameData.Shared.Pets = safeRequire(sharedFolder, "Pets")
    GameData.Shared.World = safeRequire(sharedFolder, "World")
    GameData.Shared.ElemRush = safeRequire(sharedFolder, "ElemRush")
    GameData.Shared.Raid = safeRequire(sharedFolder, "Raid")
    GameData.Shared.Tavern = safeRequire(sharedFolder, "Tavern")
    GameData.Shared.Ramen = safeRequire(sharedFolder, "Ramen")
    GameData.Shared.Meta = safeRequire(sharedFolder, "Meta")
    GameData.Shared.Guild = safeRequire(sharedFolder, "Guild")
    GameData.Shared.Equip = safeRequire(sharedFolder, "Equip")
    GameData.Shared.Balance = safeRequire(sharedFolder, "Balance")
    GameData.Shared.Crests = safeRequire(sharedFolder, "Crests")

    GameData.Client.UI = safeRequire(clientFolder, "UI")
    GameData.Client.PetsUI = safeRequire(clientFolder, "PetsUI")
    GameData.Client.BannerUI = safeRequire(clientFolder, "BannerUI")
    GameData.Client.BossRushUI = safeRequire(clientFolder, "BossRushUI")
    GameData.Client.DungeonUI = safeRequire(clientFolder, "DungeonUI")
    GameData.Client.RaidUI = safeRequire(clientFolder, "RaidUI")

    -- Sync live PlayerData from Client.UI.data() immediately (handles mid-game injection)
    if GameData.Client.UI and type(GameData.Client.UI.data) == "function" then
        local okData, liveData = pcall(GameData.Client.UI.data)
        if okData and type(liveData) == "table" then
            for k, v in pairs(liveData) do
                Stats.PlayerData[k] = v
            end
        end
    end

    -- Read Real-Time Attributes from ReplicatedStorage
    Stats.LiveMap.FeaturedMythic = tostring(ReplicatedStorage:GetAttribute("FeaturedMythic") or "N/A")
    Stats.LiveMap.FeaturedNext = tostring(ReplicatedStorage:GetAttribute("FeaturedNext") or "N/A")
    Stats.LiveMap.FeaturedEnds = tonumber(ReplicatedStorage:GetAttribute("FeaturedEnds")) or 0
    Stats.LiveMap.ThemedEnds = tonumber(ReplicatedStorage:GetAttribute("ThemedEnds")) or 0
    Stats.LiveMap.UpdateStart = tonumber(ReplicatedStorage:GetAttribute("UpdateStart")) or 0

    -- Read Dynamic Module Constants (adapts automatically when game updates)
    if GameData.Shared.Dungeon then
        Stats.LiveMap.DungeonActs = tonumber(GameData.Shared.Dungeon.Acts) or 4
    end

    if GameData.Shared.WorldBoss then
        Stats.LiveMap.WorldBossName = tostring(GameData.Shared.WorldBoss.Name or "WORLD BOSS")
        local nowTs = os.time()
        if GameData.Shared.Tavern and type(GameData.Shared.Tavern.Now) == "function" then
            local okNow, srvNow = pcall(GameData.Shared.Tavern.Now)
            if okNow and tonumber(srvNow) then
                nowTs = tonumber(srvNow)
            end
        end
        if type(GameData.Shared.WorldBoss.Up) == "function" then
            local okUp, isUp = pcall(GameData.Shared.WorldBoss.Up, nowTs)
            if okUp then
                Stats.LiveMap.WorldBossUp = isUp == true
            end
        end
        if type(GameData.Shared.WorldBoss.Epoch) == "function" then
            local okEp, curEp = pcall(GameData.Shared.WorldBoss.Epoch, nowTs)
            if okEp and tonumber(curEp) then
                Stats.LiveMap.WorldBossEpoch = tonumber(curEp)
            end
        end
    end

    if GameData.Shared.Defs and type(GameData.Shared.Defs.MaxSpeed) == "function" then
        local okSpd, maxSpd = pcall(GameData.Shared.Defs.MaxSpeed, Stats.PlayerData)
        if okSpd and tonumber(maxSpd) then
            Stats.LiveMap.MaxSpeed = tonumber(maxSpd)
        end
    end

    if GameData.Shared.TokenShop and type(GameData.Shared.TokenShop.Shops) == "table" then
        local gShop = GameData.Shared.TokenShop.Shops.guild
        local aShop = GameData.Shared.TokenShop.Shops.arena
        Stats.LiveMap.GuildShopCount = (gShop and type(gShop.items) == "table") and #gShop.items or 0
        Stats.LiveMap.ArenaShopCount = (aShop and type(aShop.items) == "table") and #aShop.items or 0
    end

    if GameData.Shared.Raid then
        local raidMod = GameData.Shared.Raid
        if type(raidMod.Diffs) == "table" and #raidMod.Diffs > 0 then
            local diffCache = {}
            for i, d in ipairs(raidMod.Diffs) do
                local name = (type(d) == "table" and d.name) and tostring(d.name) or ("DIFF " .. tostring(i))
                local lv = (type(d) == "table" and d.level) and (" (Lv." .. tostring(d.level) .. ")") or ""
                table.insert(diffCache, { value = i, label = tostring(i) .. ". " .. name .. lv })
            end
            Stats.LiveMap.RaidDiffs = diffCache
        end
        if type(raidMod.List) == "table" and #raidMod.List > 0 then
            local bossCache = {}
            local bosses = type(raidMod.Bosses) == "table" and raidMod.Bosses or nil
            for _, key in ipairs(raidMod.List) do
                local info = bosses and bosses[key]
                local bName = (type(info) == "table" and info.name) and tostring(info.name) or tostring(key)
                table.insert(bossCache, { value = tostring(key), label = bName .. " [" .. tostring(key) .. "]" })
            end
            Stats.LiveMap.RaidBosses = bossCache
        end
    end

    Stats.LiveMap.LastSync = os.time()
    notifyStateChanged()
end

-- ============================================================================
-- 6. HELPERS
-- ============================================================================
local Helpers = {}

function Helpers.FormatNumber(n)
    local num = tonumber(n)
    if not num then return tostring(n or 0) end
    if num >= 1e9 then
        return string.format("%.2fB", num / 1e9)
    elseif num >= 1e6 then
        return string.format("%.2fM", num / 1e6)
    elseif num >= 1e3 then
        return string.format("%.1fK", num / 1e3)
    end
    return tostring(math.floor(num))
end

function Helpers.FormatCountdown(unixTarget)
    local t = tonumber(unixTarget) or 0
    if t <= 0 then return "--:--" end
    local diff = math.max(0, math.floor(t - os.time()))
    local h = math.floor(diff / 3600)
    local m = math.floor((diff % 3600) / 60)
    local s = diff % 60
    if h > 0 then
        return string.format("%dh %02dm %02ds", h, m, s)
    end
    return string.format("%02dm %02ds", m, s)
end

function Helpers.CountKeys(tbl)
    if type(tbl) ~= "table" then return 0 end
    local c = 0
    for _ in pairs(tbl) do
        c += 1
    end
    return c
end

function Helpers.IsInStory()
    if Stats.BattleState.inStory == true then
        return true
    end
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local rb = pGui and pGui:FindFirstChild("RollBrawl")
    if rb then
        local leaveBtn = rb:FindFirstChild("LeaveStory", true)
        if leaveBtn and leaveBtn:IsA("GuiObject") and leaveBtn.Visible then
            return true
        end
    end
    return false
end

function Helpers.GetStoryDiffOptions()
    local opts = {
        { value = 0, label = "All Unlocked (1 -> Max)" },
    }
    local storyMod = GameData.Shared.Story
    if storyMod and type(storyMod.Diffs) == "table" and #storyMod.Diffs > 0 then
        for i, d in ipairs(storyMod.Diffs) do
            local name = (type(d) == "table" and tostring(d.name or ("DIFF " .. i))) or ("DIFF " .. i)
            table.insert(opts, { value = i, label = string.format("%d: %s", i, name) })
        end
    else
        table.insert(opts, { value = 1, label = "1: NORMAL" })
        table.insert(opts, { value = 2, label = "2: HARD" })
        table.insert(opts, { value = 3, label = "3: NIGHTMARE" })
        table.insert(opts, { value = 4, label = "4: ABYSS" })
    end
    return opts
end

function Helpers.GetStoryStageLabel(stageIdx, diffId)
    local storyMod = GameData.Shared.Story
    local diffName = "NORMAL"
    local stageCode = "#" .. tostring(stageIdx)
    if storyMod then
        if type(storyMod.Diff) == "function" then
            local okD, dObj = pcall(storyMod.Diff, diffId)
            if okD and type(dObj) == "table" and dObj.name then
                diffName = tostring(dObj.name)
            end
        elseif type(storyMod.Diffs) == "table" and type(storyMod.Diffs[diffId]) == "table" then
            diffName = tostring(storyMod.Diffs[diffId].name or diffName)
        end
        if type(storyMod.Stage) == "function" then
            local okS, sObj = pcall(storyMod.Stage, stageIdx)
            if okS and type(sObj) == "table" and sObj.code then
                stageCode = tostring(sObj.code)
            end
        end
    end
    return string.format("%s %s", diffName, stageCode)
end

function Helpers.ResetStory3StarSkipped(silent)
    Stats.StoryFarm.Skipped = {}
    Stats.StoryFarm.Attempts = {}
    Stats.StoryFarm.StartFails = {}
    Stats.StoryFarm.DoneNotified = false
    if not silent then
        logAction("STORY 3★", "Reset skipped stages list -> rescanning from Stage 1")
    end
end

function Helpers.FindNextStory3StarTarget(pData)
    local storyMod = GameData.Shared.Story
    if not storyMod or type(storyMod.Prog) ~= "function" or type(storyMod.Unlocked) ~= "function" then
        return nil, nil, nil
    end
    local totalStages = tonumber(storyMod.Count) or (type(storyMod.Stages) == "table" and #storyMod.Stages) or 0
    if totalStages < 1 then
        return nil, nil, nil
    end

    local maxDiff = (type(storyMod.Diffs) == "table" and #storyMod.Diffs > 0) and #storyMod.Diffs or 1
    local wantDiff = tonumber(Config.State.Story3StarDiff) or 0
    local diffList = {}
    if wantDiff >= 1 and wantDiff <= maxDiff then
        table.insert(diffList, wantDiff)
    else
        for d = 1, maxDiff do
            table.insert(diffList, d)
        end
    end

    for _, diffId in ipairs(diffList) do
        local diffUnlocked = (diffId == 1)
        if type(storyMod.DiffUnlocked) == "function" then
            local okU, uVal = pcall(storyMod.DiffUnlocked, pData, diffId)
            if okU then
                diffUnlocked = (uVal == true)
            end
        end
        if diffUnlocked then
            local okP, prog = pcall(storyMod.Prog, pData, diffId)
            if okP and type(prog) == "table" then
                local firstIdx = 1
                if type(storyMod.First) == "function" then
                    local okF, fVal = pcall(storyMod.First, diffId)
                    if okF and tonumber(fVal) and tonumber(fVal) >= 1 then
                        firstIdx = tonumber(fVal)
                    end
                end
                for stageIdx = firstIdx, totalStages do
                    local okSt, stageUnlocked = pcall(storyMod.Unlocked, prog, stageIdx)
                    if okSt and stageUnlocked == true then
                        local stars = tonumber(prog[stageIdx]) or 0
                        if stars < 3 then
                            local key = tostring(diffId) .. ":" .. tostring(stageIdx)
                            if not Stats.StoryFarm.Skipped[key] then
                                return diffId, stageIdx, stars
                            end
                        end
                    end
                end
            end
        end
    end

    return nil, nil, nil
end

function Helpers.ProcessStory3StarResult()
    local res = Stats.StoryFarm.LastResult
    if not res or res.handled then
        return false
    end
    res.handled = true

    local diffId = tonumber(res.diff) or 1
    local stageIdx = tonumber(res.stage) or 0
    if stageIdx < 1 then
        return true
    end

    local key = tostring(diffId) .. ":" .. tostring(stageIdx)
    local label = Helpers.GetStoryStageLabel(stageIdx, diffId)
    local stars = tonumber(res.stars) or 0

    if res.win and stars >= 3 then
        Stats.StoryFarm.Attempts[key] = nil
        Stats.StoryFarm.StartFails[key] = nil
        Stats.StoryFarm.Skipped[key] = nil
        Stats.StoryFarm.DoneNotified = false
        logAction("STORY 3★", label .. " -> 3★ Complete!")
    elseif not res.win then
        Stats.StoryFarm.Skipped[key] = true
        Stats.StoryFarm.Attempts[key] = nil
        logAction("STORY 3★", label .. " -> Failed (Defeated) -> Skipped for now")
    else
        local tries = (Stats.StoryFarm.Attempts[key] or 0) + 1
        Stats.StoryFarm.Attempts[key] = tries
        if tries >= 2 then
            Stats.StoryFarm.Skipped[key] = true
            logAction("STORY 3★", string.format("%s -> %d★ (%d/2 tries) -> Skipped for now", label, stars, tries))
        else
            logAction("STORY 3★", string.format("%s -> %d★ (Retry %d/2 for 3★)", label, stars, tries))
        end
    end
    return true
end

function Helpers.TryStartStory3Star(pData)
    Helpers.ProcessStory3StarResult()

    local diffId, stageIdx, curStars = Helpers.FindNextStory3StarTarget(pData)
    if not stageIdx then
        if not Stats.StoryFarm.DoneNotified then
            Stats.StoryFarm.DoneNotified = true
            local skippedCount = Helpers.CountKeys(Stats.StoryFarm.Skipped)
            if skippedCount > 0 then
                logAction("STORY 3★", string.format("No more reachable <3★ stages (%d skipped). Upgrade team & Reset Skipped.", skippedCount))
            else
                logAction("STORY 3★", "All unlocked Story stages are already 3★!")
            end
        end
        return false
    end

    Stats.StoryFarm.DoneNotified = false
    local key = tostring(diffId) .. ":" .. tostring(stageIdx)
    local label = Helpers.GetStoryStageLabel(stageIdx, diffId)
    local okStart, resStart = Net.Invoke("Story", 3.5, "start", stageIdx, diffId)
    if okStart and type(resStart) == "table" and resStart.ok then
        Stats.BattleState.inStory = true
        Stats.BattleState.storyStage = stageIdx
        Stats.BattleState.storyDiff = diffId
        Stats.StoryFarm.ActiveTarget = { diff = diffId, stage = stageIdx }
        Stats.StoryFarm.StartFails[key] = nil
        Stats.Counters.Fights += 1
        logAction("STORY 3★", string.format("Started %s (%d★ -> 3★)", label, curStars or 0))
        notifyStateChanged()
        return true
    end

    local msg = (type(resStart) == "table" and tostring(resStart.msg or "")) or tostring(resStart or "Failed")
    local lowerMsg = string.lower(msg)
    if lowerMsg:find("bag") or lowerMsg:find("full") or lowerMsg:find("inventory") then
        logAction("STORY 3★", "Paused (" .. msg .. ")")
        return false
    end
    if not lowerMsg:find("already") and not lowerMsg:find("busy") and not lowerMsg:find("fight") then
        local fails = (Stats.StoryFarm.StartFails[key] or 0) + 1
        Stats.StoryFarm.StartFails[key] = fails
        if fails >= 2 then
            Stats.StoryFarm.Skipped[key] = true
            logAction("STORY 3★", label .. " -> Cannot start (" .. msg .. ") -> Skipped")
        end
    end
    return false
end

function Helpers.IsRaidResultVisible()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local rb = pGui and pGui:FindFirstChild("RollBrawl")
    if rb then
        local raidRes = rb:FindFirstChild("RaidResult", true)
        if raidRes and raidRes:IsA("GuiObject") and raidRes.Visible then
            return true
        end
    end
    return false
end

function Helpers.IsMultiRaidBoss()
    local selected = Config.State.RaidBosses
    if type(selected) ~= "table" or #selected < 2 then
        return false
    end
    local allOpts = Helpers.GetRaidBossOptions()
    local validMap = {}
    for _, opt in ipairs(allOpts) do
        validMap[opt.value] = true
    end
    local count = 0
    for _, key in ipairs(selected) do
        if validMap[tostring(key)] then
            count += 1
            if count >= 2 then
                return true
            end
        end
    end
    return false
end

function Helpers.IsInRaid()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local rb = pGui and pGui:FindFirstChild("RollBrawl")
    if rb then
        local leaveRaid = rb:FindFirstChild("LeaveRaid", true)
        if leaveRaid and leaveRaid:IsA("GuiObject") and leaveRaid.Visible then
            return true
        end
        local raidParty = rb:FindFirstChild("RaidParty", true)
        if raidParty and raidParty:IsA("GuiObject") and raidParty.Visible then
            return true
        end
    end
    return false
end

function Helpers.GetServerNow()
    if GameData.Shared.Tavern and type(GameData.Shared.Tavern.Now) == "function" then
        local okNow, srvNow = pcall(GameData.Shared.Tavern.Now)
        if okNow and tonumber(srvNow) then
            return tonumber(srvNow)
        end
    end
    return os.time()
end

function Helpers.RefreshWorldBossState(forceView)
    local wbMod = GameData.Shared.WorldBoss
    local nowTs = Helpers.GetServerNow()
    local wbUp = false

    if wbMod and type(wbMod.Up) == "function" then
        local okUp, resUp = pcall(wbMod.Up, nowTs)
        if okUp then
            wbUp = resUp == true
        end
    end
    Stats.LiveMap.WorldBossUp = wbUp

    if wbMod and type(wbMod.Epoch) == "function" then
        local okEp, curEp = pcall(wbMod.Epoch, nowTs)
        if okEp and tonumber(curEp) and tonumber(curEp) ~= Stats.LiveMap.WorldBossEpoch then
            Stats.LiveMap.WorldBossEpoch = tonumber(curEp)
            Stats.LiveMap.WorldBossDead = false
            Stats.LiveMap.WorldBossMine = 0
            Stats.LiveMap.WorldBossBags = 0
            Stats.LiveMap.WorldBossPlace = nil
            Stats.LiveMap.WorldBossViewAt = 0
        end
    end

    local shouldView = forceView == true or (wbUp and (os.clock() - (Stats.LiveMap.WorldBossViewAt or 0) >= 15))
    if shouldView then
        Stats.LiveMap.WorldBossViewAt = os.clock()
        local okView, resView = Net.Invoke("WorldBoss", 3.5, "view")
        if okView and type(resView) == "table" and resView.ok then
            Stats.LiveMap.WorldBossDead = resView.dead == true
            local mineDmg = tonumber(resView.mine) or 0
            Stats.LiveMap.WorldBossMine = mineDmg
            Stats.LiveMap.WorldBossPlace = tonumber(resView.place)
            if tonumber(resView.e) then
                Stats.LiveMap.WorldBossEpoch = tonumber(resView.e)
            end
            if wbMod and type(wbMod.BagsFor) == "function" then
                local okBags, bags = pcall(wbMod.BagsFor, mineDmg)
                if okBags and tonumber(bags) then
                    Stats.LiveMap.WorldBossBags = tonumber(bags)
                end
            end
            notifyStateChanged()
        end
    end

    return wbUp, Stats.LiveMap.WorldBossDead
end

function Helpers.GetWorldBossTargetOptions()
    return {
        { value = 0, label = "Unlimited (ตีซ้ำตลอด)" },
        { value = 500000, label = "500K (1 Bag)" },
        { value = 5000000, label = "5M (2 Bags)" },
        { value = 25000000, label = "25M (3 Bags)" },
        { value = 100000000, label = "100M (4 Bags)" },
        { value = 250000000, label = "250M (5 Bags)" },
    }
end

function Helpers.IsInSpecialMode()
    if Stats.BattleState.inWorldBoss then
        return true
    end
    if Helpers.IsInStory() or Helpers.IsInRaid() then
        return true
    end
    if GameData.Client.BossRushUI and type(GameData.Client.BossRushUI.InRush) == "function" then
        local okR, inR = pcall(GameData.Client.BossRushUI.InRush)
        if okR and inR then return true end
    end
    if GameData.Client.DungeonUI and type(GameData.Client.DungeonUI.InFight) == "function" then
        local okD, inD = pcall(GameData.Client.DungeonUI.InFight)
        if okD and inD then return true end
    end
    return false
end

function Helpers.GetSafeMaxSpeed()
    local maxSpd = Stats.LiveMap.MaxSpeed or 2
    if GameData.Shared.Defs and type(GameData.Shared.Defs.MaxSpeed) == "function" then
        local ok, spd = pcall(GameData.Shared.Defs.MaxSpeed, Stats.PlayerData)
        if ok and tonumber(spd) and tonumber(spd) >= 1 then
            maxSpd = tonumber(spd)
            Stats.LiveMap.MaxSpeed = maxSpd
        end
    end
    return maxSpd
end

function Helpers.RedeemCode(codeText)
    local clean = tostring(codeText or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if clean == "" then
        logAction("CODE", "Empty code skipped")
        return false
    end
    local ok, res = Net.Invoke("Code", 3.5, clean)
    if ok and type(res) == "table" then
        if res.ok then
            logAction("CODE", "Redeemed: " .. clean)
            return true
        else
            logAction("CODE", clean .. " -> " .. tostring(res.msg or "Invalid"))
            return false
        end
    end
    logAction("CODE", "Failed: " .. tostring(res))
    return false
end

function Helpers.ClaimAllNow()
    local ok, res = Net.Invoke("Claim", 3.5, "all")
    if ok and type(res) == "table" and res.ok then
        Stats.Counters.Claims += 1
        local gems = (type(res.reward) == "table" and res.reward.gems) or 0
        logAction("CLAIM", "Claimed ALL (+" .. Helpers.FormatNumber(gems) .. " Gems)")
        notifyStateChanged()
        return true
    end
    return false
end

function Helpers.ClaimDailyNow()
    local ok, res = Net.Invoke("Claim", 3.5, "daily")
    if ok and type(res) == "table" and res.ok then
        Stats.Counters.Claims += 1
        logAction("CLAIM", "Claimed Daily Reward")
        notifyStateChanged()
        return true
    end
    return false
end

function Helpers.GetLivePlayerData()
    local uiMod = GameData.Client.UI
    local dataFn = uiMod and (uiMod.Data or uiMod.data)
    if type(dataFn) == "function" then
        local okData, liveData = pcall(dataFn)
        if okData and type(liveData) == "table" then
            for k, v in pairs(liveData) do
                Stats.PlayerData[k] = v
            end
        end
    end
    return Stats.PlayerData
end

function Helpers.ClaimIndexRewardsNow()
    local meta = GameData.Shared.Meta
    if not meta or type(meta.IndexRewards) ~= "table" or type(meta.MilestoneProgress) ~= "function" then
        return 0
    end
    local pdata = Helpers.GetLivePlayerData()
    local claimed = 0
    for _, m in ipairs(meta.IndexRewards) do
        if not Core.IsAlive() then break end
        if type(m) == "table" and m.id and not (type(pdata.ms) == "table" and pdata.ms[m.id]) then
            local okProg, prog = pcall(meta.MilestoneProgress, pdata, m)
            if okProg and (tonumber(prog) or 0) >= (tonumber(m.goal) or 1) then
                local ok, res = Net.Invoke("Claim", 3.5, "milestone", m.id)
                if ok and type(res) == "table" and res.ok then
                    claimed += 1
                    Stats.Counters.Claims += 1
                    if type(pdata.ms) == "table" then
                        pdata.ms[m.id] = true
                    end
                    local gems = (type(res.reward) == "table" and res.reward.gems) or m.gems or 0
                    logAction("CLAIM", string.format("Index [%s] (+%s Gems)", tostring(m.id), Helpers.FormatNumber(gems)))
                    notifyStateChanged()
                end
                task.wait(0.25)
            end
        end
    end
    return claimed
end

function Helpers.ClaimAchievementsNow()
    local meta = GameData.Shared.Meta
    if not meta then return 0 end
    local pdata = Helpers.GetLivePlayerData()
    local claimed = 0

    if type(meta.Achievements) == "table" and type(meta.MilestoneProgress) == "function" then
        for _, m in ipairs(meta.Achievements) do
            if not Core.IsAlive() then break end
            if type(m) == "table" and m.id and not (type(pdata.ms) == "table" and pdata.ms[m.id]) then
                local okProg, prog = pcall(meta.MilestoneProgress, pdata, m)
                if okProg and (tonumber(prog) or 0) >= (tonumber(m.goal) or 1) then
                    local ok, res = Net.Invoke("Claim", 3.5, "milestone", m.id)
                    if ok and type(res) == "table" and res.ok then
                        claimed += 1
                        Stats.Counters.Claims += 1
                        if type(pdata.ms) == "table" then
                            pdata.ms[m.id] = true
                        end
                        logAction("CLAIM", "Achievement [" .. tostring(m.id) .. "]")
                        notifyStateChanged()
                    end
                    task.wait(0.25)
                end
            end
        end
    end

    if type(meta.Missions) == "table" and type(pdata.quest) == "table" then
        local quest = pdata.quest
        local progTbl = type(quest.prog) == "table" and quest.prog or {}
        local doneTbl = type(quest.done) == "table" and quest.done or {}
        local allDone = true
        for _, ms in ipairs(meta.Missions) do
            if not Core.IsAlive() then break end
            if type(ms) == "table" and ms.id then
                local isDone = doneTbl[ms.id] == true
                if not isDone then
                    if (tonumber(progTbl[ms.stat]) or 0) >= (tonumber(ms.goal) or 1) then
                        local ok, res = Net.Invoke("Claim", 3.5, "mission", ms.id)
                        if ok and type(res) == "table" and res.ok then
                            claimed += 1
                            Stats.Counters.Claims += 1
                            doneTbl[ms.id] = true
                            isDone = true
                            logAction("CLAIM", "Mission [" .. tostring(ms.id) .. "]")
                            notifyStateChanged()
                        end
                        task.wait(0.25)
                    end
                end
                if not isDone then
                    allDone = false
                end
            end
        end
        if allDone and not quest.bonus then
            local okB, resB = Net.Invoke("Claim", 3.5, "bonus")
            if okB and type(resB) == "table" and resB.ok then
                claimed += 1
                Stats.Counters.Claims += 1
                quest.bonus = true
                logAction("CLAIM", "Claimed All-Missions Bonus")
                notifyStateChanged()
            end
        end
    end

    return claimed
end

function Helpers.ClaimGuildNow()
    local okView, view = Net.Invoke("Guild", 3.5, "view")
    if not (okView and type(view) == "table" and view.ok) then
        return 0
    end
    local claimed = 0

    if type(view.chest) == "table" and view.chest.claim == true then
        local okC, resC = Net.Invoke("Guild", 3.5, "claim")
        if okC and type(resC) == "table" and resC.ok then
            claimed += 1
            Stats.Counters.Claims += 1
            logAction("GUILD", "Claimed Daily Guild Chest")
            notifyStateChanged()
        end
        task.wait(0.3)
    end

    if type(view.quests) == "table" and type(view.quests.list) == "table" then
        for _, q in ipairs(view.quests.list) do
            if not Core.IsAlive() then break end
            if type(q) == "table" and q.id and not q.got and (tonumber(q.have) or 0) >= (tonumber(q.goal) or 1) then
                local okQ, resQ = Net.Invoke("Guild", 3.5, "quest", q.id)
                if okQ and type(resQ) == "table" and resQ.ok then
                    claimed += 1
                    Stats.Counters.Claims += 1
                    logAction("GUILD", "Claimed Guild Quest [" .. tostring(q.id) .. "]")
                    notifyStateChanged()
                end
                task.wait(0.25)
            end
        end
    end

    if type(view.milestones) == "table" then
        for _, m in ipairs(view.milestones) do
            if not Core.IsAlive() then break end
            if type(m) == "table" and m.id and not m.got and (tonumber(m.have) or 0) >= (tonumber(m.goal) or 1) then
                local okM, resM = Net.Invoke("Guild", 3.5, "milestone", m.id)
                if okM and type(resM) == "table" and resM.ok then
                    claimed += 1
                    Stats.Counters.Claims += 1
                    logAction("GUILD", "Claimed Guild Milestone [" .. tostring(m.id) .. "]")
                    notifyStateChanged()
                end
                task.wait(0.25)
            end
        end
    end

    return claimed
end

Helpers._lastGroupTry = 0
function Helpers.ClaimOtherNow()
    local pdata = Helpers.GetLivePlayerData()
    local claimed = 0

    -- 1. Group Reward (cooldown 60s if not joined yet)
    if not pdata.groupGift and (os.clock() - (Helpers._lastGroupTry or 0) >= 60) then
        Helpers._lastGroupTry = os.clock()
        local okG, resG = Net.Invoke("Claim", 3.5, "group")
        if okG and type(resG) == "table" and resG.ok then
            claimed += 1
            Stats.Counters.Claims += 1
            pdata.groupGift = true
            logAction("CLAIM", "Claimed Group Reward")
            notifyStateChanged()
        end
        task.wait(0.25)
    end

    -- 2. Auction Mail Claim All
    if type(pdata.ah) == "table" and type(pdata.ah.hold) == "table" and next(pdata.ah.hold) ~= nil then
        local okA, resA = Net.Invoke("Auction", 3.5, "claim", "all")
        if okA and type(resA) == "table" and resA.ok then
            claimed += 1
            Stats.Counters.Claims += 1
            logAction("AUCTION", "Claimed Auction Mail (" .. tostring(resA.n or 1) .. " items)")
            notifyStateChanged()
        end
        task.wait(0.25)
    end

    -- 3. Guild Loot Bags
    local petsMod = GameData.Shared.Pets
    local guildBagField = (petsMod and type(petsMod.LootBag) == "table" and petsMod.LootBag.field) or "guildBags"
    local guildBagCount = tonumber(pdata[guildBagField]) or 0
    if guildBagCount > 0 then
        local toOpen = math.min(5, guildBagCount)
        for _ = 1, toOpen do
            if not Core.IsAlive() then break end
            local okB, resB = Net.Invoke("Guild", 3.5, "openbag")
            if okB and type(resB) == "table" and resB.ok then
                claimed += 1
                Stats.Counters.Claims += 1
                logAction("BAG", "Opened Guild Loot Bag")
                notifyStateChanged()
            else
                break
            end
            task.wait(0.25)
        end
    end

    -- 4. World Boss Loot Bags
    local wbBagField = (petsMod and type(petsMod.WorldBag) == "table" and petsMod.WorldBag.field) or "wbBags"
    local wbBagCount = tonumber(pdata[wbBagField]) or 0
    if wbBagCount > 0 then
        local toOpen = math.min(5, wbBagCount)
        for _ = 1, toOpen do
            if not Core.IsAlive() then break end
            local okW, resW = Net.Invoke("WorldBoss", 3.5, "openbag")
            if okW and type(resW) == "table" and resW.ok then
                claimed += 1
                Stats.Counters.Claims += 1
                logAction("BAG", "Opened World Boss Loot Bag")
                notifyStateChanged()
            else
                break
            end
            task.wait(0.25)
        end
    end

    return claimed
end

function Helpers.ClaimEverythingNow()
    Helpers.ClaimAllNow()
    task.wait(0.25)
    Helpers.ClaimDailyNow()
    task.wait(0.25)
    Helpers.ClaimIndexRewardsNow()
    task.wait(0.25)
    Helpers.ClaimAchievementsNow()
    task.wait(0.25)
    Helpers.ClaimGuildNow()
    task.wait(0.25)
    Helpers.ClaimOtherNow()
end

function Helpers.RedeemKnownCodes()
    task.spawn(function()
        for _, code in ipairs(GameData.KnownCodes) do
            if not Core.IsAlive() then break end
            Helpers.RedeemCode(code)
            task.wait(0.45)
        end
    end)
end

-- ============================================================================
-- 6B. AUTO BEST TEAM, BEST GEAR, MAX LEVEL & LEGENDARY+ CREST LOCK (24/7)
-- ============================================================================
Helpers._postRollBusy = false
Helpers._crestSkipSyncedRarity = nil

function Helpers.GetCrestRarityOptions()
    return {
        { value = 3, label = "3. Legendary+" },
        { value = 4, label = "4. Mythic+" },
        { value = 5, label = "5. Secret Only" },
    }
end

function Helpers.EquipBestTeam()
    local pdata = Helpers.GetLivePlayerData()
    if type(pdata.owned) ~= "table" then
        return false, 0
    end

    local defs = GameData.Shared.Defs
    local meta = GameData.Shared.Meta
    local teamSize = (defs and tonumber(defs.TeamSize)) or 4
    local candidates = {}

    local setId = setthreadidentity or (syn and syn.set_thread_identity)
    local getId = getthreadidentity or (syn and syn.get_thread_identity)
    local prevId = (getId and pcall(getId)) and getId() or nil

    for charKey, starsVal in pairs(pdata.owned) do
        if type(charKey) == "string" and starsVal ~= nil then
            local powerScore = 0
            if meta and type(meta.FighterStats) == "function" and type(meta.Power) == "function" then
                if setId then pcall(setId, 2) end
                local okSt, fStats = pcall(meta.FighterStats, pdata, charKey)
                if setId and prevId then pcall(setId, prevId) end
                if okSt and type(fStats) == "table" then
                    local okPw, pw = pcall(meta.Power, fStats)
                    if okPw and tonumber(pw) then
                        powerScore = tonumber(pw)
                    end
                end
            end
            if powerScore <= 0 then
                local rar = 1
                if defs and type(defs.RarityOf) == "function" then
                    local okR, rVal = pcall(defs.RarityOf, charKey)
                    if okR then
                        if type(rVal) == "table" then
                            rar = tonumber(rVal.stars) or 1
                        elseif tonumber(rVal) then
                            rar = tonumber(rVal)
                        end
                    end
                end
                local lv = (type(pdata.lv) == "table" and tonumber(pdata.lv[charKey])) or 1
                powerScore = (rar * 1000000) + ((tonumber(starsVal) or 0) * 10000) + lv
            end
            table.insert(candidates, { key = charKey, score = powerScore })
        end
    end

    if #candidates == 0 then
        return false, 0
    end

    table.sort(candidates, function(a, b)
        if a.score ~= b.score then
            return a.score > b.score
        end
        return a.key < b.key
    end)

    local bestTeam = {}
    for i = 1, math.min(teamSize, #candidates) do
        table.insert(bestTeam, candidates[i].key)
    end

    local curTeam = type(pdata.team) == "table" and pdata.team or {}
    local changed = (#curTeam ~= #bestTeam)
    if not changed then
        for i = 1, #bestTeam do
            if curTeam[i] ~= bestTeam[i] then
                changed = true
                break
            end
        end
    end

    if changed then
        local okFire = Net.Fire("SetTeam", bestTeam)
        if okFire then
            pdata.team = table.clone(bestTeam)
            Stats.PlayerData.team = table.clone(bestTeam)
            logAction("TEAM", "Equipped Best Team: " .. table.concat(bestTeam, ", "))
            notifyStateChanged()
            return true, #bestTeam
        end
        return false, 0
    end

    logAction("TEAM", "Best Team already equipped (" .. table.concat(bestTeam, ", ") .. ")")
    return false, #bestTeam
end

function Helpers.EquipBestGear()
    local pdata = Helpers.GetLivePlayerData()
    local team = type(pdata.team) == "table" and pdata.team or {}
    local gearMap = type(pdata.gear) == "table" and pdata.gear or {}
    if #team == 0 or next(gearMap) == nil then
        return 0
    end

    local meta = GameData.Shared.Meta
    local equipMod = GameData.Shared.Equip
    local gearSlots = (meta and tonumber(meta.GearSlots)) or 2

    local rankedGear = {}
    for gearId, g in pairs(gearMap) do
        if type(gearId) == "string" and type(g) == "table" then
            local rarity = tonumber(g.r) or 1
            local level = tonumber(g.l) or 0
            local statSum = 0
            if type(g.s) == "table" then
                for _, sv in pairs(g.s) do
                    if type(sv) == "number" then
                        statSum += sv
                    end
                end
            elseif equipMod and type(equipMod.Stats) == "function" then
                local okS, st = pcall(equipMod.Stats, g)
                if okS and type(st) == "table" then
                    for _, sv in pairs(st) do
                        if type(sv) == "number" then
                            statSum += sv
                        end
                    end
                end
            end

            local gName = tostring(g.t or gearId)
            if meta and type(meta.GearName) == "function" then
                local okN, nm = pcall(meta.GearName, g)
                if okN and type(nm) == "string" and nm ~= "" then
                    gName = nm
                end
            end

            local score = (rarity * 10000000) + (level * 100000) + math.floor(statSum * 1000)
            table.insert(rankedGear, {
                id = gearId,
                name = gName,
                score = score,
            })
        end
    end

    table.sort(rankedGear, function(a, b)
        if a.score ~= b.score then
            return a.score > b.score
        end
        return a.id < b.id
    end)

    local usedGear = {}
    local assignments = {} -- { { charKey, slotIdx, gearId } }
    for _, charKey in ipairs(team) do
        local usedNames = {}
        local slot = 1
        for _, gInfo in ipairs(rankedGear) do
            if slot > gearSlots then break end
            if not usedGear[gInfo.id] and not usedNames[gInfo.name] then
                usedGear[gInfo.id] = true
                usedNames[gInfo.name] = true
                table.insert(assignments, {
                    charKey = charKey,
                    slot = slot,
                    gearId = gInfo.id,
                })
                slot += 1
            end
        end
    end

    pdata.equip = type(pdata.equip) == "table" and pdata.equip or {}
    local equippedCount = 0

    for _, plan in ipairs(assignments) do
        if not Core.IsAlive() then break end
        local curSlots = type(pdata.equip[plan.charKey]) == "table" and pdata.equip[plan.charKey] or {}
        if curSlots[plan.slot] ~= plan.gearId then
            -- Unequip from previous wearer if currently worn elsewhere
            if meta and type(meta.Wearer) == "function" then
                local okW, oldFighter, oldSlot = pcall(meta.Wearer, pdata, plan.gearId)
                if okW and oldFighter and oldSlot and (oldFighter ~= plan.charKey or oldSlot ~= plan.slot) then
                    local okUn, resUn = Net.Invoke("Gear", 4.0, "unequip", oldFighter, oldSlot)
                    if okUn and type(resUn) == "table" and resUn.ok then
                        if type(pdata.equip[oldFighter]) == "table" then
                            pdata.equip[oldFighter][oldSlot] = nil
                        end
                    end
                    task.wait(0.18)
                end
            end

            local okEq, resEq = Net.Invoke("Gear", 4.0, "equip", plan.charKey, plan.slot, plan.gearId)
            if okEq and type(resEq) == "table" and resEq.ok then
                pdata.equip[plan.charKey] = pdata.equip[plan.charKey] or {}
                pdata.equip[plan.charKey][plan.slot] = plan.gearId
                equippedCount += 1
            end
            task.wait(0.22)
        end
    end

    if equippedCount > 0 then
        logAction("GEAR", "Equipped " .. tostring(equippedCount) .. " best gear piece(s) on team")
        notifyStateChanged()
    else
        logAction("GEAR", "Best gear already equipped on team")
    end
    return equippedCount
end

function Helpers.MaxLevelTeam()
    local pdata = Helpers.GetLivePlayerData()
    local team = type(pdata.team) == "table" and pdata.team or {}
    if #team == 0 or type(pdata.scrolls) ~= "table" then
        return 0
    end

    local defs = GameData.Shared.Defs
    local bal = GameData.Shared.Balance
    local scrollOrder = {
        { id = "l", xp = 6000 },
        { id = "m", xp = 1500 },
        { id = "s", xp = 300 },
    }
    if bal and type(bal.Scrolls) == "table" and #bal.Scrolls > 0 then
        scrollOrder = {}
        for _, sc in ipairs(bal.Scrolls) do
            if type(sc) == "table" and sc.id and tonumber(sc.xp) then
                table.insert(scrollOrder, { id = tostring(sc.id), xp = tonumber(sc.xp) })
            end
        end
        table.sort(scrollOrder, function(a, b)
            return a.xp > b.xp
        end)
    end

    local totalLevelsGained = 0
    for _, charKey in ipairs(team) do
        if not Core.IsAlive() then break end
        local guard = 0
        while Core.IsAlive() and guard < 25 do
            guard += 1
            local lv = (type(pdata.lv) == "table" and tonumber(pdata.lv[charKey])) or 1
            local cap = (bal and tonumber(bal.MaxLevel)) or 60
            if defs and type(defs.LevelOf) == "function" then
                local okL, curLv, curCap = pcall(defs.LevelOf, pdata, charKey)
                if okL and tonumber(curLv) and tonumber(curCap) then
                    lv = tonumber(curLv)
                    cap = tonumber(curCap)
                end
            end
            if lv >= cap then break end

            -- Estimate XP needed to reach cap
            local curXp = (type(pdata.cxp) == "table" and tonumber(pdata.cxp[charKey])) or 0
            local needXp = 0
            if bal and type(bal.XpToNext) == "function" then
                for lvl = lv, cap - 1 do
                    local okX, req = pcall(bal.XpToNext, lvl)
                    if okX and tonumber(req) then
                        needXp += tonumber(req)
                    end
                end
                needXp = math.max(1, needXp - curXp)
            else
                needXp = (cap - lv) * 6000
            end

            local pickedId = nil
            local pickedQty = 0
            for idx, sc in ipairs(scrollOrder) do
                local have = tonumber(pdata.scrolls and pdata.scrolls[sc.id]) or 0
                if have > 0 then
                    local isSmallest = (idx == #scrollOrder)
                    local exactNeed = math.floor(needXp / math.max(1, sc.xp))
                    if exactNeed >= 1 then
                        pickedId = sc.id
                        pickedQty = math.min(have, exactNeed)
                        break
                    elseif isSmallest then
                        pickedId = sc.id
                        pickedQty = 1
                        break
                    end
                end
            end

            -- Fallback: if remaining XP is smaller than available larger scrolls and no smaller scroll left
            if not pickedId then
                for i = #scrollOrder, 1, -1 do
                    local sc = scrollOrder[i]
                    local have = tonumber(pdata.scrolls and pdata.scrolls[sc.id]) or 0
                    if have > 0 then
                        pickedId = sc.id
                        pickedQty = 1
                        break
                    end
                end
            end

            if not pickedId or pickedQty <= 0 then
                break
            end

            local okUse, resUse = Net.Invoke("Level", 4.0, "scroll", charKey, pickedId, pickedQty)
            if okUse and type(resUse) == "table" and resUse.ok then
                pdata.lv = type(pdata.lv) == "table" and pdata.lv or {}
                pdata.cxp = type(pdata.cxp) == "table" and pdata.cxp or {}
                if tonumber(resUse.lv) then
                    pdata.lv[charKey] = tonumber(resUse.lv)
                end
                pdata.cxp[charKey] = (tonumber(resUse.cxp) and tonumber(resUse.cxp) > 0) and tonumber(resUse.cxp) or nil
                if type(resUse.scrolls) == "table" then
                    pdata.scrolls = resUse.scrolls
                else
                    pdata.scrolls[pickedId] = math.max(0, (tonumber(pdata.scrolls[pickedId]) or 0) - (tonumber(resUse.used) or pickedQty))
                end
                local gained = tonumber(resUse.levels) or 0
                if gained > 0 then
                    totalLevelsGained += gained
                    logAction("LEVEL", string.format("%s -> Lv.%d/%d (+%d)", charKey, pdata.lv[charKey] or lv, cap, gained))
                    notifyStateChanged()
                end
            else
                break
            end
            task.wait(0.2)
        end
    end

    if totalLevelsGained == 0 then
        logAction("LEVEL", "Team already max level or out of XP scrolls")
    end
    return totalLevelsGained
end

function Helpers.RunPostRollSetup()
    if Helpers._postRollBusy then return end
    Helpers._postRollBusy = true
    local okRun, errRun = pcall(function()
        logAction("SETUP", "Starting Post-Roll Setup (Best Team -> Best Gear -> Max Lv)...")
        Helpers.EquipBestTeam()
        task.wait(0.4)
        Helpers.EquipBestGear()
        task.wait(0.4)
        Helpers.MaxLevelTeam()
        logAction("SETUP", "Post-Roll Setup completed!")
        notifyStateChanged()
    end)
    if not okRun then
        logAction("SETUP", "Error: " .. tostring(errRun))
    end
    Helpers._postRollBusy = false
end

function Helpers.SyncCrestAutoSkip(minRarity)
    local target = math.clamp(math.floor(tonumber(minRarity) or 3), 3, 5)
    if Helpers._crestSkipSyncedRarity == target then return end
    Helpers._crestSkipSyncedRarity = target
    for rIdx = 1, 4 do
        local shouldSkip = (rIdx < target)
        Net.Fire("Setting", "crestSkip", { rIdx, shouldSkip })
        task.wait(0.08)
    end
end

function Helpers.ResolvePendingCrest(pdata, minRarity)
    local crestsMod = GameData.Shared.Crests
    if not crestsMod or type(crestsMod.Defs) ~= "table" then return false end
    local pending = type(pdata.crestPending) == "table" and pdata.crestPending or nil
    if not pending or not pending.k or not pending.c then return false end

    local newDef = crestsMod.Defs[pending.c]
    local newR = (newDef and tonumber(newDef.r)) or 0
    local curId = (type(crestsMod.Of) == "function") and select(2, pcall(crestsMod.Of, pdata, pending.k)) or (type(pdata.crests) == "table" and pdata.crests[pending.k])
    local curDef = curId and crestsMod.Defs[curId]
    local curR = (curDef and tonumber(curDef.r)) or 0

    local action = (newR > curR) and "replace" or "keep"
    local okRes, res = Net.Invoke("Crest", 4.0, action)
    if okRes and type(res) == "table" and res.ok then
        pdata.crestPending = nil
        if action == "replace" then
            pdata.crests = type(pdata.crests) == "table" and pdata.crests or {}
            pdata.crests[pending.k] = pending.c
            local rName = (crestsMod.Rarities and crestsMod.Rarities[newR] and crestsMod.Rarities[newR].name) or ("R" .. tostring(newR))
            logAction("CREST", string.format("Equipped %s [%s] on %s", tostring(newDef and newDef.name or pending.c), tostring(rName), tostring(pending.k)))
            if newR >= minRarity then
                Config.State.LockedCrestUnits = type(Config.State.LockedCrestUnits) == "table" and Config.State.LockedCrestUnits or {}
                Config.State.LockedCrestUnits[pending.k] = pending.c
                Config.Save()
                logAction("CREST", string.format("LOCKED %s with %s (%s)", tostring(pending.k), tostring(newDef and newDef.name or pending.c), tostring(rName)))
            end
        end
        notifyStateChanged()
        return true
    end
    return false
end

function Helpers.ProcessAutoCrestsStep()
    local crestsMod = GameData.Shared.Crests
    if not crestsMod or type(crestsMod.Defs) ~= "table" then
        return "wait"
    end

    local pdata = Helpers.GetLivePlayerData()
    local team = type(pdata.team) == "table" and pdata.team or {}
    if #team == 0 then
        return "wait"
    end

    local minRarity = math.clamp(math.floor(tonumber(Config.State.CrestMinRarity) or 3), 3, 5)
    Helpers.SyncCrestAutoSkip(minRarity)

    if type(pdata.crestPending) == "table" and pdata.crestPending.k then
        Helpers.ResolvePendingCrest(pdata, minRarity)
        return "acted"
    end

    Config.State.LockedCrestUnits = type(Config.State.LockedCrestUnits) == "table" and Config.State.LockedCrestUnits or {}
    local lockedMap = Config.State.LockedCrestUnits
    local rollCost = tonumber(crestsMod.RollCost) or 1
    local tokens = tonumber(pdata.crestTokens) or 0

    for _, charKey in ipairs(team) do
        local curId = nil
        if type(crestsMod.Of) == "function" then
            local okOf, cid = pcall(crestsMod.Of, pdata, charKey)
            if okOf then curId = cid end
        elseif type(pdata.crests) == "table" then
            curId = pdata.crests[charKey]
        end

        local curDef = curId and crestsMod.Defs[curId]
        local curR = (curDef and tonumber(curDef.r)) or 0

        if curR >= minRarity then
            if lockedMap[charKey] ~= curId then
                lockedMap[charKey] = curId
                Config.Save()
                local rName = (crestsMod.Rarities and crestsMod.Rarities[curR] and crestsMod.Rarities[curR].name) or ("R" .. tostring(curR))
                logAction("CREST", string.format("LOCKED %s -> %s (%s)", tostring(charKey), tostring(curDef and curDef.name or curId), tostring(rName)))
                notifyStateChanged()
            end
        else
            if lockedMap[charKey] ~= nil then
                lockedMap[charKey] = nil
                Config.Save()
            end
            if tokens < rollCost then
                return "no_tokens"
            end

            local okRoll, resRoll = Net.Invoke("Crest", 4.0, "roll", charKey)
            if okRoll and type(resRoll) == "table" and resRoll.ok then
                tokens = math.max(0, tokens - rollCost)
                pdata.crestTokens = tokens
                local rInfo = type(resRoll.res) == "table" and resRoll.res or nil
                local gotId = rInfo and (rInfo.crest or rInfo.c or rInfo.id)
                if type(pdata.crestPending) == "table" and pdata.crestPending.k then
                    Helpers.ResolvePendingCrest(pdata, minRarity)
                elseif gotId and crestsMod.Defs[gotId] then
                    local gotDef = crestsMod.Defs[gotId]
                    local gotR = tonumber(gotDef.r) or 0
                    if gotR >= minRarity then
                        pdata.crests = type(pdata.crests) == "table" and pdata.crests or {}
                        pdata.crests[charKey] = gotId
                        lockedMap[charKey] = gotId
                        Config.Save()
                        local rName = (crestsMod.Rarities and crestsMod.Rarities[gotR] and crestsMod.Rarities[gotR].name) or ("R" .. tostring(gotR))
                        logAction("CREST", string.format("LOCKED %s -> %s (%s)", tostring(charKey), tostring(gotDef.name or gotId), tostring(rName)))
                        notifyStateChanged()
                    end
                end
                return "rolled"
            end
            return "wait"
        end
    end

    return "all_locked"
end

function Helpers.GetElemBossList()
    if GameData.Shared.ElemRush and type(GameData.Shared.ElemRush.List) == "table" and #GameData.Shared.ElemRush.List > 0 then
        return GameData.Shared.ElemRush.List
    end
    return { "er_puck", "er_ifrit", "er_adam", "er_guanyin", "er_statue" }
end

function Helpers.GetRaidDiffOptions()
    if type(Stats.LiveMap.RaidDiffs) == "table" and #Stats.LiveMap.RaidDiffs > 0 then
        return Stats.LiveMap.RaidDiffs
    end
    local opts = {}
    local raidMod = GameData.Shared.Raid
    if raidMod and type(raidMod.Diffs) == "table" and #raidMod.Diffs > 0 then
        for i, d in ipairs(raidMod.Diffs) do
            local name = (type(d) == "table" and d.name) and tostring(d.name) or ("DIFF " .. tostring(i))
            local lv = (type(d) == "table" and d.level) and (" (Lv." .. tostring(d.level) .. ")") or ""
            table.insert(opts, { value = i, label = tostring(i) .. ". " .. name .. lv })
        end
        return opts
    end
    return {
        { value = 1, label = "1. NORMAL (Lv.60)" },
        { value = 2, label = "2. NIGHTMARE (Lv.93)" },
        { value = 3, label = "3. ABYSS (Lv.107)" },
    }
end

function Helpers.GetRaidBossOptions()
    if type(Stats.LiveMap.RaidBosses) == "table" and #Stats.LiveMap.RaidBosses > 0 then
        return Stats.LiveMap.RaidBosses
    end
    local opts = {}
    local raidMod = GameData.Shared.Raid
    if raidMod then
        local list = type(raidMod.List) == "table" and raidMod.List or nil
        local bosses = type(raidMod.Bosses) == "table" and raidMod.Bosses or nil
        if list and #list > 0 then
            for _, key in ipairs(list) do
                local info = bosses and bosses[key]
                local bName = (type(info) == "table" and info.name) and tostring(info.name) or tostring(key)
                table.insert(opts, { value = tostring(key), label = bName .. " [" .. tostring(key) .. "]" })
            end
            return opts
        end
    end
    return {
        { value = "raid_gun", label = "Gun Devil [raid_gun]" },
        { value = "rb_golem", label = "Siege Golem [rb_golem]" },
        { value = "rb_twin", label = "Twin Devils [rb_twin]" },
    }
end

function Helpers.GetNextRaidBoss(cursor)
    local allOpts = Helpers.GetRaidBossOptions()
    local validMap = {}
    for _, opt in ipairs(allOpts) do
        validMap[opt.value] = true
    end

    local pool = {}
    local selected = Config.State.RaidBosses
    if type(selected) == "table" then
        for _, key in ipairs(selected) do
            local sKey = tostring(key)
            if validMap[sKey] then
                table.insert(pool, sKey)
            end
        end
    end

    if #pool == 0 then
        local raidMod = GameData.Shared.Raid
        local fallback = (raidMod and type(raidMod.BossKey) == "string" and validMap[raidMod.BossKey]) and raidMod.BossKey or (allOpts[1] and allOpts[1].value or "raid_gun")
        return fallback, 1
    end

    local idx = ((tonumber(cursor) or 0) % #pool) + 1
    return pool[idx], idx
end

-- ============================================================================
-- 7. REAL-TIME LISTENERS (DATA, BATTLE, ATTRIBUTES, REMOTES)
-- ============================================================================
local function bindRealtimeListeners()
    -- 1. Live PlayerData Listener
    local dataRemote = Net.Get("Data")
    if dataRemote and dataRemote:IsA("RemoteEvent") then
        Core.TrackConn(dataRemote.OnClientEvent:Connect(function(payload)
            if not Core.IsAlive() then return end
            if type(payload) == "table" then
                for k, v in pairs(payload) do
                    Stats.PlayerData[k] = v
                end
                notifyStateChanged()
            end
        end))
    end

    -- 2. Live Battle State Listener
    local battleRemote = Net.Get("Battle")
    if battleRemote and battleRemote:IsA("RemoteEvent") then
        Core.TrackConn(battleRemote.OnClientEvent:Connect(function(kind, payload)
            if not Core.IsAlive() then return end
            if kind == "state" and type(payload) == "table" then
                Stats.BattleState.state = tostring(payload.state or "idle")
                Stats.BattleState.wave = tonumber(payload.wave) or Stats.BattleState.wave
                Stats.BattleState.best = tonumber(payload.best) or Stats.BattleState.best
                Stats.BattleState.speed = tonumber(payload.speed) or Stats.BattleState.speed
                Stats.BattleState.boss = payload.boss == true
                Stats.BattleState.foes = Helpers.CountKeys(payload.foes)
                Stats.BattleState.team = Helpers.CountKeys(payload.team)
                local wbKey = (GameData.Shared.WorldBoss and GameData.Shared.WorldBoss.Key) or "wb_devil"
                local hasWbFoe = false
                if type(payload.foes) == "table" then
                    for _, foe in pairs(payload.foes) do
                        if type(foe) == "table" and foe.key == wbKey then
                            hasWbFoe = true
                            break
                        end
                    end
                end
                Stats.BattleState.inWorldBoss = hasWbFoe
                if type(payload.story) == "table" then
                    Stats.BattleState.inStory = true
                    Stats.BattleState.storyStage = tonumber(payload.story.stage) or 0
                    Stats.BattleState.storyWave = tonumber(payload.story.wave) or 0
                    Stats.BattleState.storyDiff = tonumber(payload.story.diff) or Stats.BattleState.storyDiff or 1
                else
                    Stats.BattleState.inStory = false
                    Stats.BattleState.storyStage = 0
                    Stats.BattleState.storyWave = 0
                end
                notifyStateChanged()
            elseif kind == "wave" and type(payload) == "table" then
                if type(payload.story) == "table" then
                    Stats.BattleState.inStory = true
                    Stats.BattleState.storyStage = tonumber(payload.story.stage) or Stats.BattleState.storyStage
                    Stats.BattleState.storyWave = tonumber(payload.story.wave) or Stats.BattleState.storyWave
                    Stats.BattleState.storyDiff = tonumber(payload.story.diff) or Stats.BattleState.storyDiff or 1
                end
            elseif kind == "worldboss" and type(payload) == "table" then
                if payload.fell then
                    Stats.LiveMap.WorldBossDead = true
                    Stats.BattleState.inWorldBoss = false
                    logAction("WBOSS", "World Boss defeated!")
                elseif payload.spawn then
                    Stats.LiveMap.WorldBossUp = true
                    Stats.LiveMap.WorldBossDead = false
                    Stats.LiveMap.WorldBossMine = 0
                    Stats.LiveMap.WorldBossBags = 0
                    logAction("WBOSS", "World Boss appeared!")
                elseif payload.left then
                    Stats.LiveMap.WorldBossUp = false
                    Stats.BattleState.inWorldBoss = false
                    logAction("WBOSS", "World Boss left")
                end
                if type(payload.paid) == "table" then
                    local earned = tonumber(payload.paid.bags) or 0
                    logAction("WBOSS", string.format("Reward: %d Loot Bags (Place #%s)", earned, tostring(payload.paid.place or "-")))
                end
                notifyStateChanged()
            elseif kind == "storyend" or kind == "story_end" then
                Stats.BattleState.inStory = false
                local storyMod = GameData.Shared.Story
                local endStage = (type(payload) == "table" and tonumber(payload.stage)) or Stats.BattleState.storyStage or 0
                local rawDiff = (type(payload) == "table" and tonumber(payload.diff)) or Stats.BattleState.storyDiff or 1
                local endDiff = rawDiff
                if storyMod and type(storyMod.DiffId) == "function" then
                    local okD, dId = pcall(storyMod.DiffId, rawDiff)
                    if okD and tonumber(dId) then
                        endDiff = tonumber(dId)
                    end
                end
                local endWin = type(payload) == "table" and payload.win == true
                local endStars = (type(payload) == "table" and tonumber(payload.stars)) or 0
                if endWin and endStage >= 1 and endStars > 0 and storyMod and type(storyMod.Diff) == "function" then
                    local okObj, diffObj = pcall(storyMod.Diff, endDiff)
                    if okObj and type(diffObj) == "table" and diffObj.key then
                        if type(Stats.PlayerData[diffObj.key]) ~= "table" then
                            Stats.PlayerData[diffObj.key] = {}
                        end
                        local curS = tonumber(Stats.PlayerData[diffObj.key][endStage]) or 0
                        if endStars > curS then
                            Stats.PlayerData[diffObj.key][endStage] = endStars
                        end
                    end
                end
                Stats.StoryFarm.LastResult = {
                    stage = endStage,
                    diff = endDiff,
                    win = endWin,
                    stars = endStars,
                    at = os.clock(),
                    handled = false,
                }
                notifyStateChanged()
            end
        end))
    end

    -- 3. Live ReplicatedStorage Attribute Listeners (Auto-Adapts on Map/Banner Updates)
    local repAttrs = { "FeaturedMythic", "FeaturedNext", "FeaturedEnds", "ThemedEnds", "UpdateStart" }
    for _, attrName in ipairs(repAttrs) do
        Core.TrackConn(ReplicatedStorage:GetAttributeChangedSignal(attrName):Connect(function()
            if not Core.IsAlive() then return end
            local val = ReplicatedStorage:GetAttribute(attrName)
            Stats.LiveMap[attrName] = val
            if attrName == "UpdateStart" or attrName == "FeaturedMythic" then
                logAction("SYNC", "Map update/banner shift detected: " .. attrName .. "=" .. tostring(val))
                GameData.Refresh()
            else
                notifyStateChanged()
            end
        end))
    end

    -- 4. Live LocalPlayer Attribute Listeners
    local lpAttrs = { "Level", "Power", "Spirit", "VIP" }
    for _, attrName in ipairs(lpAttrs) do
        Core.TrackConn(LocalPlayer:GetAttributeChangedSignal(attrName):Connect(function()
            if not Core.IsAlive() then return end
            notifyStateChanged()
        end))
    end

    -- 5. Dynamic Remote Addition Listener
    if Net.RemotesFolder then
        Core.TrackConn(Net.RemotesFolder.ChildAdded:Connect(function(child)
            if not Core.IsAlive() then return end
            Net.Cache[child.Name] = child
            logAction("SYNC", "Detected new remote: " .. child.Name)
        end))
    end

    -- 6. Anti-AFK Layer 1 (Roblox 20m Idled Event)
    Core.TrackConn(LocalPlayer.Idled:Connect(function()
        if not Core.IsAlive() or not Config.State.AntiAFK then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end))
end

-- ============================================================================
-- 8. AUTOMATED LOOPS (SEPARATE task.spawn WORKERS)
-- ============================================================================
-- ============================================================================
-- 6C. REAL-TIME SMART GEM FARM ORCHESTRATOR (ACCOUNT-ADAPTIVE)
-- ============================================================================
function Helpers.GetSmartGemWBOptions()
    return {
        { value = 1, label = "1 Bag (500K Dmg)" },
        { value = 2, label = "2 Bags (5M Dmg)" },
        { value = 3, label = "3 Bags (25M Dmg)" },
        { value = 5, label = "All Bags (250M+)" },
    }
end

function Helpers.IsDungeonUnlocked()
    local dUI = GameData.Client.DungeonUI
    if dUI and type(dUI.Allowed) == "function" then
        local ok, allowed = pcall(dUI.Allowed)
        return ok and allowed == true
    end
    return false
end

function Helpers.ResetSmartGemSession()
    local pData = Helpers.GetLivePlayerData()
    Stats.GemFarm.StartGems = tonumber(pData.gems) or 0
    Stats.GemFarm.SessionGained = 0
    Stats.GemFarm.StartTime = os.clock()
    Stats.GemFarm.ActiveMode = "SCANNING"
    Stats.GemFarm.Reason = "Evaluating account state"
    Stats.GemFarm.NextDungeonTry = 0
    Stats.GemFarm.NextRushTry = 0
    Stats.GemFarm.NextStoryTry = 0
    Stats.GemFarm.NextClaimTry = 0
    Stats.GemFarm.LastPower = tonumber(LocalPlayer:GetAttribute("Power")) or 0
end

function Helpers.UpdateGemTelemetry(pData)
    local curGems = tonumber(pData and pData.gems) or 0
    if Stats.GemFarm.StartGems == nil then
        Stats.GemFarm.StartGems = curGems
        Stats.GemFarm.StartTime = os.clock()
    end
    if curGems > Stats.GemFarm.StartGems then
        Stats.GemFarm.SessionGained = curGems - Stats.GemFarm.StartGems
    elseif curGems < Stats.GemFarm.StartGems then
        -- Player spent gems (e.g. rolling); rebase baseline without losing tracked gain
        Stats.GemFarm.StartGems = curGems - Stats.GemFarm.SessionGained
    end
    local elapsed = math.max(1, os.clock() - (Stats.GemFarm.StartTime or os.clock()))
    return math.floor((Stats.GemFarm.SessionGained / elapsed) * 3600)
end

function Helpers.SetSmartGemMode(mode, reason)
    local changed = (Stats.GemFarm.ActiveMode ~= mode)
    Stats.GemFarm.ActiveMode = mode
    Stats.GemFarm.Reason = reason or ""
    if changed then
        logAction("GEMFARM", string.format("Mode -> %s (%s)", tostring(mode), tostring(reason or "")))
        notifyStateChanged()
    end
end

function Helpers.StepSmartGemFarm(pData)
    local nowClock = os.clock()
    local power = tonumber(LocalPlayer:GetAttribute("Power")) or 0
    Helpers.UpdateGemTelemetry(pData)

    -- Auto-reset skipped Story stages if account Power grew significantly (+5,000+)
    if Stats.GemFarm.LastPower > 0 and (power - Stats.GemFarm.LastPower) >= 5000 then
        Stats.GemFarm.LastPower = power
        if Helpers.CountKeys(Stats.StoryFarm.Skipped) > 0 then
            Helpers.ResetStory3StarSkipped(true)
            logAction("GEMFARM", "Power grew to " .. Helpers.FormatNumber(power) .. " -> re-checking Story 3★")
        end
    elseif Stats.GemFarm.LastPower == 0 and power > 0 then
        Stats.GemFarm.LastPower = power
    end

    -- 0. Background passive gem boosters: AutoBattle, MaxSpeed, Periodic Claims, DungeonPick
    if pData.auto ~= true then
        Net.Fire("Setting", "auto", true)
        pData.auto = true
    end
    if pData.hold == true then
        Net.Fire("Setting", "hold", false)
        pData.hold = false
    end
    local targetSpd = Helpers.GetSafeMaxSpeed()
    if (tonumber(pData.speed) ~= targetSpd or tonumber(Stats.BattleState.speed) ~= targetSpd) and (nowClock >= Stats.GemFarm.NextSpeedTry) then
        Stats.GemFarm.NextSpeedTry = nowClock + 3
        Net.Fire("Setting", "speed", targetSpd)
        pData.speed = targetSpd
    end

    if nowClock >= Stats.GemFarm.NextClaimTry then
        Stats.GemFarm.NextClaimTry = nowClock + 20
        task.spawn(function()
            if not Core.IsAlive() or not Config.State.AutoSmartGemFarm then return end
            Helpers.ClaimAllNow()
            task.wait(0.25)
            Helpers.ClaimDailyNow()
            task.wait(0.25)
            Helpers.ClaimIndexRewardsNow()
            task.wait(0.25)
            Helpers.ClaimAchievementsNow()
            task.wait(0.25)
            Helpers.ClaimOtherNow()
        end)
    end

    -- If currently inside Dungeon, auto-pick Draft / Boon
    if GameData.Client.DungeonUI and type(GameData.Client.DungeonUI.InFight) == "function" then
        local okInD, inD = pcall(GameData.Client.DungeonUI.InFight)
        if okInD and inD then
            Helpers.SetSmartGemMode("DUNGEON", "In Dungeon fight (Auto-Pick active)")
            Net.Invoke("Dungeon", 2.5, "pick", 1)
            return
        end
    end

    -- 1. Priority 1: World Boss (5,000 gems/bag) when UP & below target bags
    local wbUp, wbDead = Helpers.RefreshWorldBossState(false)
    local targetBags = tonumber(Config.State.SmartGemWBTargetBags) or 2
    local curBags = tonumber(Stats.LiveMap.WorldBossBags) or 0
    if wbUp and not wbDead and curBags < targetBags then
        if Stats.BattleState.inWorldBoss then
            Helpers.SetSmartGemMode("WORLD_BOSS", string.format("Fighting (%d/%d Bags)", curBags, targetBags))
            return
        elseif not Helpers.IsInSpecialMode() then
            local okWb, resWb = Net.Invoke("WorldBoss", 3.5, "fight")
            if okWb and type(resWb) == "table" and resWb.ok then
                Stats.BattleState.inWorldBoss = true
                Stats.Counters.Fights += 1
                Helpers.SetSmartGemMode("WORLD_BOSS", string.format("Joined WB (%d/%d Bags)", curBags, targetBags))
                return
            end
        end
    end

    -- 2. Priority 2: The Dungeon (Draft Mode: 5k / 15k / 50k gem chests) if unlocked
    if Helpers.IsDungeonUnlocked() and not Helpers.IsInSpecialMode() and nowClock >= Stats.GemFarm.NextDungeonTry then
        local act = math.clamp(tonumber(Config.State.DungeonAct) or 1, 1, Stats.LiveMap.DungeonActs or 4)
        local okDng, resDng = Net.Invoke("Dungeon", 3.5, "solo", act)
        if okDng and type(resDng) == "table" and resDng.ok then
            Stats.Counters.Fights += 1
            Helpers.SetSmartGemMode("DUNGEON", "Solo Act " .. tostring(act) .. " (5k-50k chests)")
            return
        else
            Stats.GemFarm.NextDungeonTry = nowClock + 30
        end
    end

    -- 3. Priority 3: Story 3★ / Hard-Nightmare First-Clear Push (2x-4x gems)
    Helpers.ProcessStory3StarResult()
    if Helpers.IsInStory() then
        Helpers.SetSmartGemMode("STORY_3STAR", "Clearing unlocked <3★ stages")
        return
    end
    if not Helpers.IsInSpecialMode() and not Stats.StoryFarm.DoneNotified and nowClock >= Stats.GemFarm.NextStoryTry then
        Stats.GemFarm.NextStoryTry = nowClock + 3
        if pData.storyAuto ~= false then
            Net.Fire("Setting", "storyAuto", false)
            pData.storyAuto = false
        end
        if Helpers.TryStartStory3Star(pData) then
            Helpers.SetSmartGemMode("STORY_3STAR", "Pushing Hard/Nightmare & <3★")
            return
        end
    end

    -- 4. Priority 4: Boss Rush (7,650 gems/run) only when Power >= MinRushPower & off cooldown
    local minRushPwr = tonumber(Config.State.SmartGemMinRushPower) or 120000
    if power >= minRushPwr and not Helpers.IsInSpecialMode() and nowClock >= Stats.GemFarm.NextRushTry then
        local brMod = GameData.Shared.BossRush
        local rushCd = (brMod and tonumber(brMod.Cooldown)) or 3600
        local lastClear = tonumber(pData.rushClearAt) or 0
        local srvNow = tonumber(pData.now) or os.time()
        if lastClear == 0 or (srvNow - lastClear) >= rushCd then
            Stats.GemFarm.NextRushTry = nowClock + 15
            local rushId = (brMod and type(brMod.Rushes) == "table" and brMod.Rushes[1] and brMod.Rushes[1].id) or "bijuu"
            Net.Fire("Setting", "opt", { "rushAuto", true })
            local okRush, resRush = Net.Invoke("Rush", 3.5, "start", tostring(rushId))
            if okRush and type(resRush) == "table" and resRush.ok then
                Stats.Counters.Fights += 1
                Helpers.SetSmartGemMode("BOSS_RUSH", "Power " .. Helpers.FormatNumber(power) .. " (7.6k gems)")
                return
            end
        end
    end

    -- 5. Priority 5: Infinite Waves (WaveGems continuous farm + Auto Revive/Again)
    if not Helpers.IsInSpecialMode() then
        if pData.storyAuto ~= false then
            Net.Fire("Setting", "storyAuto", false)
            pData.storyAuto = false
        end
        Helpers.SetSmartGemMode("INFINITE", string.format("Wave %d / Best %d (Auto WaveGems)", tonumber(Stats.BattleState.wave) or 0, tonumber(pData.best) or 0))
        if Stats.BattleState.state ~= "fight" and nowClock >= Stats.GemFarm.NextReviveTry then
            Stats.GemFarm.NextReviveTry = nowClock + 6
            Net.Invoke("Revive", 3.0, "again")
        end
    end
end

local Loops = {}

function Loops.StartAll()
    -- Loop 1: Anti-AFK Heartbeat & 3D Render Manager
    task.spawn(function()
        local lastRenderState = nil
        local lastAfkTick = os.clock()
        while Core.IsAlive() do
            local want3D = not Config.State.Disable3DRender
            if lastRenderState ~= want3D then
                lastRenderState = want3D
                pcall(function()
                    RunService:Set3dRenderingEnabled(want3D)
                end)
            end

            if Config.State.AntiAFK and (os.clock() - lastAfkTick >= 45) then
                lastAfkTick = os.clock()
                pcall(function()
                    VirtualUser:CaptureController()
                    VirtualUser:ClickButton2(Vector2.new(0, 0))
                end)
            end

            task.wait(1)
        end
    end)

    -- Loop 2: Combat Settings Sync + Story, Raid & BossRush Auto-Starter
    task.spawn(function()
        local lastStoryTry = 0
        local lastRaidTry = 0
        local raidBossCursor = 0
        local lastRushTry = 0
        local lastSpeedSent = 0
        while Core.IsAlive() do
            local pData = Helpers.GetLivePlayerData()

            if Config.State.AutoSmartGemFarm then
                Helpers.StepSmartGemFarm(pData)
                task.wait(2.5)
                continue
            end

            if Config.State.AutoBattle then
                if pData.auto ~= true then
                    Net.Fire("Setting", "auto", true)
                end
                if pData.hold == true then
                    Net.Fire("Setting", "hold", false)
                end
            end

            if Config.State.AutoMaxSpeed then
                local targetSpd = Helpers.GetSafeMaxSpeed()
                if tonumber(pData.speed) ~= targetSpd or tonumber(Stats.BattleState.speed) ~= targetSpd then
                    if os.clock() - lastSpeedSent >= 3 then
                        lastSpeedSent = os.clock()
                        Net.Fire("Setting", "speed", targetSpd)
                        pData.speed = targetSpd
                    end
                end
            end

            if Config.State.AutoStory3Star then
                if pData.storyAuto ~= false then
                    Net.Fire("Setting", "storyAuto", false)
                    pData.storyAuto = false
                end
                Helpers.ProcessStory3StarResult()
                if not Helpers.IsInSpecialMode() and (os.clock() - lastStoryTry >= 2.5) then
                    lastStoryTry = os.clock()
                    Helpers.TryStartStory3Star(pData)
                end
            elseif Config.State.AutoStory then
                local wantStory = (Config.State.StoryMode == "repeat") and "repeat" or true
                if pData.storyAuto ~= wantStory then
                    Net.Fire("Setting", "storyAuto", wantStory)
                    pData.storyAuto = wantStory
                end
                if not Helpers.IsInSpecialMode() and (os.clock() - lastStoryTry >= 8) then
                    lastStoryTry = os.clock()
                    local diffId = 1
                    local stageIdx = 1
                    local storyMod = GameData.Shared.Story
                    if storyMod and type(storyMod.Prog) == "function" and type(storyMod.Next) == "function" then
                        local okS, nextStage = pcall(function()
                            return storyMod.Next(storyMod.Prog(pData, diffId))
                        end)
                        if okS and tonumber(nextStage) and tonumber(nextStage) >= 1 then
                            stageIdx = tonumber(nextStage)
                        end
                    end
                    local okStart, resStart = Net.Invoke("Story", 3.5, "start", stageIdx, diffId)
                    if okStart and type(resStart) == "table" and resStart.ok then
                        Stats.BattleState.inStory = true
                        Stats.Counters.Fights += 1
                        logAction("STORY", "Started Stage #" .. tostring(stageIdx))
                        notifyStateChanged()
                    end
                end
            end

            if Config.State.AutoRaid then
                local isMulti = Helpers.IsMultiRaidBoss()
                local wantAuto = not isMulti
                if pData.raidAuto ~= wantAuto then
                    Net.Fire("Setting", "raidAuto", wantAuto)
                    pData.raidAuto = wantAuto
                end

                if Helpers.IsRaidResultVisible() then
                    if isMulti then
                        local okBack, resBack = Net.Invoke("Raid", 3.5, "back")
                        if okBack and type(resBack) == "table" and resBack.ok then
                            logAction("RAID", "Round finished -> rotating to next boss")
                        end
                        lastRaidTry = 0
                        task.wait(0.8)
                    end
                elseif not Helpers.IsInSpecialMode() and (os.clock() - lastRaidTry >= 6) then
                    lastRaidTry = os.clock()
                    local raidMod = GameData.Shared.Raid
                    local maxDiff = (raidMod and type(raidMod.Diffs) == "table" and #raidMod.Diffs > 0) and #raidMod.Diffs or 3
                    local diffIdx = math.clamp(math.floor(tonumber(Config.State.RaidDiff) or 1), 1, maxDiff)
                    local bossKey, nextCursor = Helpers.GetNextRaidBoss(raidBossCursor)
                    local okCreate, resCreate = Net.Invoke("Raid", 3.5, "create", diffIdx, bossKey)
                    if okCreate and type(resCreate) == "table" and resCreate.ok then
                        task.wait(0.2)
                        local okStart, resStart = Net.Invoke("Raid", 3.5, "start")
                        if okStart and type(resStart) == "table" and resStart.ok then
                            raidBossCursor = nextCursor
                            Stats.Counters.Fights += 1
                            local diffName = (raidMod and type(raidMod.Diffs) == "table" and raidMod.Diffs[diffIdx] and raidMod.Diffs[diffIdx].name) or ("Diff " .. tostring(diffIdx))
                            local bossName = (raidMod and type(raidMod.Bosses) == "table" and raidMod.Bosses[bossKey] and raidMod.Bosses[bossKey].name) or bossKey
                            logAction("RAID", "Started " .. tostring(bossName) .. " [" .. tostring(diffName) .. "]")
                            notifyStateChanged()
                        end
                    end
                end
            end

            if Config.State.AutoBossRush then
                local opts = type(pData.opts) == "table" and pData.opts or nil
                if not opts or opts.rushAuto ~= true then
                    Net.Fire("Setting", "opt", { "rushAuto", true })
                end
                if not Helpers.IsInSpecialMode() and (os.clock() - lastRushTry >= 10) then
                    lastRushTry = os.clock()
                    local rushId = "bijuu"
                    local brMod = GameData.Shared.BossRush
                    if brMod and type(brMod.Rushes) == "table" and brMod.Rushes[1] and brMod.Rushes[1].id then
                        rushId = tostring(brMod.Rushes[1].id)
                    end
                    local okRush, resRush = Net.Invoke("Rush", 3.5, "start", rushId)
                    if okRush and type(resRush) == "table" and resRush.ok then
                        Stats.Counters.Fights += 1
                        logAction("RUSH", "Started Boss Rush: " .. rushId)
                        notifyStateChanged()
                    end
                end
            end

            task.wait(2.5)
        end
    end)

    -- Loop 3: Active Modes (WorldBoss, Secret Fight, Dungeon Solo, Auto Revive)
    task.spawn(function()
        while Core.IsAlive() do
            if Config.State.AutoWorldBoss then
                local wbUp, wbDead = Helpers.RefreshWorldBossState(false)
                local targetDmg = tonumber(Config.State.WorldBossTargetDmg) or 0
                local curMine = tonumber(Stats.LiveMap.WorldBossMine) or 0
                local reachedGoal = targetDmg > 0 and curMine >= targetDmg

                if wbUp and not wbDead and not reachedGoal and not Stats.BattleState.inWorldBoss then
                    local okWb, resWb = Net.Invoke("WorldBoss", 3.5, "fight")
                    if okWb and type(resWb) == "table" then
                        if resWb.ok then
                            Stats.BattleState.inWorldBoss = true
                            Stats.Counters.Fights += 1
                            logAction("WBOSS", string.format("Joined World Boss (Dmg: %s | Bags: %d)", Helpers.FormatNumber(curMine), Stats.LiveMap.WorldBossBags or 0))
                            notifyStateChanged()
                        elseif resWb.msg then
                            local lowMsg = string.lower(tostring(resWb.msg))
                            if string.find(lowMsg, "fell", 1, true) or string.find(lowMsg, "dead", 1, true) or string.find(lowMsg, "defeat", 1, true) then
                                Stats.LiveMap.WorldBossDead = true
                                notifyStateChanged()
                            end
                        end
                    end
                end
            end

            if Config.State.AutoSecretFight then
                local okSec, resSec = Net.Invoke("Secret", 3.5, "fight")
                if okSec and type(resSec) == "table" and resSec.ok then
                    Stats.Counters.Fights += 1
                    logAction("SECRET", "Started Secret Fight")
                    notifyStateChanged()
                end
            end

            if Config.State.AutoDungeonSolo then
                local act = math.clamp(tonumber(Config.State.DungeonAct) or 1, 1, Stats.LiveMap.DungeonActs or 4)
                local okDng, resDng = Net.Invoke("Dungeon", 3.5, "solo", act)
                if okDng and type(resDng) == "table" and resDng.ok then
                    Stats.Counters.Fights += 1
                    logAction("DUNGEON", "Started Solo Dungeon Act " .. tostring(act))
                    notifyStateChanged()
                end
            end

            if Config.State.AutoDungeonPick then
                local okPick, resPick = Net.Invoke("Dungeon", 2.5, "pick", 1)
                if okPick and type(resPick) == "table" and resPick.ok then
                    logAction("DUNGEON", "Auto-picked Dungeon draft/boon #1")
                end
            end

            if Config.State.AutoElemRush and Stats.BattleState.state ~= "fight" then
                local bossKey = tostring(Config.State.ElemRushBoss or "er_puck")
                local okElem, resElem = Net.Invoke("Elem", 3.5, "start", bossKey)
                if okElem and type(resElem) == "table" and resElem.ok then
                    Stats.Counters.Fights += 1
                    logAction("ELEM", "Started ElemRush: " .. bossKey)
                    notifyStateChanged()
                end
            end

            if Config.State.AutoRevive then
                local mode = (Config.State.ReviveMode == "token") and "token" or "again"
                local okRev, resRev = Net.Invoke("Revive", 3.0, mode)
                if okRev and type(resRev) == "table" and resRev.ok then
                    logAction("REVIVE", "Triggered Revive (" .. mode .. ")")
                end
            end

            task.wait(5)
        end
    end)

    -- Loop 4: Rewards, Tavern, Ramen & Dynamic TokenShop Auto-Buyer
    task.spawn(function()
        local lastTavernTick = 0
        local lastRamenTick = 0
        local lastAchTick = 0
        local lastIndexTick = 0
        local lastGuildTick = 0
        local lastOtherTick = 0
        while Core.IsAlive() do
            if Config.State.AutoClaimAll then
                Helpers.ClaimAllNow()
                if os.clock() - lastAchTick >= 15 then
                    lastAchTick = os.clock()
                    Helpers.ClaimAchievementsNow()
                end
                task.wait(0.6)
            end

            if Config.State.AutoClaimDaily then
                Helpers.ClaimDailyNow()
                task.wait(0.6)
            end

            if Config.State.AutoClaimIndex and (os.clock() - lastIndexTick >= 10) then
                lastIndexTick = os.clock()
                Helpers.ClaimIndexRewardsNow()
                task.wait(0.4)
            end

            if Config.State.AutoClaimGuild and (os.clock() - lastGuildTick >= 20) then
                lastGuildTick = os.clock()
                Helpers.ClaimGuildNow()
                task.wait(0.4)
            end

            if Config.State.AutoClaimOther and (os.clock() - lastOtherTick >= 15) then
                lastOtherTick = os.clock()
                Helpers.ClaimOtherNow()
                task.wait(0.4)
            end

            if Config.State.AutoTavernCollect and (os.clock() - lastTavernTick >= 20) then
                lastTavernTick = os.clock()
                local maxSlots = (GameData.Shared.Tavern and tonumber(GameData.Shared.Tavern.VipSlots)) or 4
                for slotIdx = 1, maxSlots do
                    if not Core.IsAlive() then break end
                    local okTav, resTav = Net.Invoke("Tavern", 3.0, "collect", slotIdx)
                    if okTav and type(resTav) == "table" and resTav.ok then
                        Stats.Counters.Claims += 1
                        logAction("TAVERN", "Collected Tavern slot #" .. tostring(slotIdx))
                        notifyStateChanged()
                    end
                    task.wait(0.3)
                end
            end

            if Config.State.AutoRamenEat and (os.clock() - lastRamenTick >= 60) then
                lastRamenTick = os.clock()
                local mealId = tostring(Config.State.RamenMeal or "parfait")
                local okRam, resRam = Net.Invoke("Ramen", 3.0, "eat", mealId, 1)
                if okRam and type(resRam) == "table" and resRam.ok then
                    logAction("RAMEN", "Ate Ramen buff: " .. mealId)
                end
            end

            local tokenShopMod = GameData.Shared.TokenShop
            if tokenShopMod and type(tokenShopMod.Shops) == "table" then
                local shopList = {}
                if Config.State.AutoTokenShopGuild then
                    table.insert(shopList, "guild")
                end
                if Config.State.AutoTokenShopArena then
                    table.insert(shopList, "arena")
                end

                for _, shopId in ipairs(shopList) do
                    local shopDef = tokenShopMod.Shops[shopId]
                    if shopDef and type(shopDef.items) == "table" then
                        for _, item in ipairs(shopDef.items) do
                            if not Core.IsAlive() then break end
                            if item and item.id then
                                local canBuy = true
                                if type(tokenShopMod.Left) == "function" then
                                    local okLeft, left = pcall(tokenShopMod.Left, Stats.PlayerData, shopId, item.id)
                                    if okLeft and tonumber(left) and tonumber(left) <= 0 then
                                        canBuy = false
                                    end
                                end
                                if canBuy then
                                    local okBuy, resBuy = Net.Invoke("TokenShop", 3.5, "buy", shopId, item.id)
                                    if okBuy and type(resBuy) == "table" and resBuy.ok then
                                        Stats.Counters.Purchases += 1
                                        logAction("SHOP", string.format("Bought [%s] %s", shopId, tostring(item.name or item.id)))
                                        notifyStateChanged()
                                        task.wait(0.35)
                                    end
                                end
                            end
                        end
                    end
                end
            end

            task.wait(8)
        end
    end)

    -- Loop 5: Auto Roll / Summon (Dynamic SummonWait, FeaturedNow & Banner Tier + 10s Post-Roll Auto Setup)
    task.spawn(function()
        local lastRollErrLog = 0
        local wasRolling = false
        local rollStoppedAt = nil
        local lastRollOkAt = 0
        local postRollTriggered = false
        while Core.IsAlive() do
            if Config.State.AutoRoll then
                wasRolling = true
                rollStoppedAt = nil
                local bigPulls = (GameData.Shared.Defs and tonumber(GameData.Shared.Defs.BigPulls)) or 50
                local rawCount = tonumber(Config.State.RollCount) or 10
                local count = (rawCount == 1 and 1) or (rawCount == bigPulls and bigPulls) or 10
                local waitGap = 1.2
                if GameData.Shared.Defs and type(GameData.Shared.Defs.SummonWait) == "function" then
                    local okW, w = pcall(GameData.Shared.Defs.SummonWait, count)
                    if okW and tonumber(w) then
                        waitGap = math.max(0.4, tonumber(w))
                    end
                end

                local featuredKey = nil
                local tierId = nil
                if GameData.Client.BannerUI then
                    if type(GameData.Client.BannerUI.FeaturedNow) == "function" then
                        local okF, fk = pcall(GameData.Client.BannerUI.FeaturedNow)
                        if okF then featuredKey = fk end
                    end
                    if type(GameData.Client.BannerUI.TierId) == "function" then
                        local okT, tid = pcall(GameData.Client.BannerUI.TierId)
                        if okT then tierId = tid end
                    end
                end

                local okRoll, resRoll = Net.Invoke("Roll", 4.0, count, nil, nil, featuredKey, tierId)
                if okRoll and type(resRoll) == "table" then
                    if resRoll.ok then
                        Stats.Counters.Rolls += count
                        lastRollOkAt = os.clock()
                        postRollTriggered = false
                        logAction("ROLL", "Summoned x" .. tostring(count))
                        notifyStateChanged()
                    else
                        if resRoll.msg and (os.clock() - lastRollErrLog >= 8) then
                            lastRollErrLog = os.clock()
                            logAction("ROLL", tostring(resRoll.msg))
                        end
                        -- If AutoRoll stayed ON but cannot roll for 10s (e.g. out of gems in 24/7 mode), trigger setup once
                        if Config.State.AutoPostRollSetup and lastRollOkAt > 0 and not postRollTriggered and (os.clock() - lastRollOkAt >= 10) then
                            postRollTriggered = true
                            task.spawn(Helpers.RunPostRollSetup)
                        end
                    end
                end
                task.wait(waitGap)
            else
                if wasRolling then
                    wasRolling = false
                    rollStoppedAt = os.clock()
                    postRollTriggered = false
                    if Config.State.AutoPostRollSetup then
                        logAction("SETUP", "Roll stopped -> Auto Best Team/Gear/Lv in 10s...")
                    end
                end
                if Config.State.AutoPostRollSetup and rollStoppedAt and not postRollTriggered and (os.clock() - rollStoppedAt >= 10) then
                    postRollTriggered = true
                    task.spawn(Helpers.RunPostRollSetup)
                end
                task.wait(0.6)
            end
        end
    end)

    -- Loop 6: Auto Pets (Direct Pet Remote — No UI Popup / Animation Lock)
    task.spawn(function()
        while Core.IsAlive() do
            if Config.State.AutoHatchPet then
                local eggAction = (Config.State.PetEggMode == "beast") and "beast" or "hatch"
                local hatchQty = (GameData.Shared.Pets and tonumber(GameData.Shared.Pets.HatchMany)) or 10
                if GameData.Shared.Pets and type(GameData.Shared.Pets.Eggs) == "function" then
                    local eggKind = (eggAction == "beast") and "beast" or "egg"
                    local okE, eggCount = pcall(GameData.Shared.Pets.Eggs, Stats.PlayerData, eggKind)
                    if okE and tonumber(eggCount) and tonumber(eggCount) > 0 then
                        hatchQty = math.clamp(math.floor(tonumber(eggCount)), 1, hatchQty)
                    elseif okE and tonumber(eggCount) == 0 then
                        hatchQty = 0
                    end
                end
                if hatchQty > 0 then
                    local okP, resP = Net.Invoke("Pet", 3.5, eggAction, hatchQty)
                    if okP and type(resP) == "table" and (resP.ok or resP.results) then
                        Stats.Counters.Hatches += hatchQty
                        logAction("PET", "Hatched x" .. tostring(hatchQty) .. " (" .. eggAction .. ")")
                        notifyStateChanged()
                    end
                end
                task.wait(2.5)
            end

            if Config.State.AutoSellExtraPets then
                local okSell, resSell = Net.Invoke("Pet", 3.5, "extras")
                if okSell and type(resSell) == "table" and resSell.ok and (tonumber(resSell.sold) or 0) > 0 then
                    logAction("PET", "Sold " .. tostring(resSell.sold) .. " extra pets")
                    notifyStateChanged()
                end
                task.wait(5)
            end

            task.wait(1)
        end
    end)

    -- Loop 7: Periodic Real-Time Map Data & Countdown Refresh
    task.spawn(function()
        while Core.IsAlive() do
            if os.time() - (Stats.LiveMap.LastSync or 0) >= 60 then
                GameData.Refresh()
            else
                notifyStateChanged()
            end
            task.wait(1)
        end
    end)

    -- Loop 8: 24/7 Auto Roll Crests (Legendary+ & Lock per Team Unit)
    task.spawn(function()
        while Core.IsAlive() do
            if Config.State.AutoCrestLegend and not Helpers._postRollBusy then
                local status = Helpers.ProcessAutoCrestsStep()
                if status == "rolled" or status == "acted" then
                    task.wait(0.35)
                elseif status == "all_locked" or status == "no_tokens" then
                    task.wait(5)
                else
                    task.wait(2)
                end
            else
                task.wait(1.5)
            end
        end
    end)
end

-- ============================================================================
-- 9. SELF-CONTAINED RESPONSIVE UI (KUYKUY HUB THEME)
-- ============================================================================
local UI = {
    Root = nil,
    MainFrame = nil,
    FloatBtn = nil,
    Pages = {},
    TabButtons = {},
    RefreshCallbacks = {},
    Theme = {
        Bg = Color3.fromRGB(16, 19, 28),
        Sidebar = Color3.fromRGB(22, 26, 38),
        Card = Color3.fromRGB(28, 33, 48),
        CardHover = Color3.fromRGB(36, 42, 60),
        Accent = Color3.fromRGB(56, 189, 248),
        AccentDark = Color3.fromRGB(24, 96, 140),
        Success = Color3.fromRGB(34, 197, 94),
        Danger = Color3.fromRGB(239, 68, 68),
        Text = Color3.fromRGB(240, 244, 250),
        SubText = Color3.fromRGB(148, 163, 184),
        Stroke = Color3.fromRGB(48, 56, 78),
    },
}

local function makeCorner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = parent
    return c
end

local function makeStroke(parent, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or UI.Theme.Stroke
    s.Thickness = thickness or 1
    s.Parent = parent
    return s
end

local function makeDraggable(dragHandle, targetFrame)
    local dragging = false
    local dragStart, startPos

    Core.TrackConn(dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = targetFrame.Position
        end
    end))

    Core.TrackConn(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            targetFrame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))

    Core.TrackConn(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

local function addSectionHeader(parent, titleText)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -8, 0, 22)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.Text = "  " .. titleText
    lbl.TextColor3 = UI.Theme.Accent
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = parent
    return lbl
end

local function addToggle(parent, title, subtitle, configKey, onChanged)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -8, 0, 46)
    row.BackgroundColor3 = UI.Theme.Card
    row.Parent = parent
    makeCorner(row, 8)
    makeStroke(row, UI.Theme.Stroke, 1)

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(1, -76, 0, 20)
    titleLbl.Position = UDim2.new(0, 12, 0, 6)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Font = Enum.Font.GothamSemibold
    titleLbl.Text = title
    titleLbl.TextColor3 = UI.Theme.Text
    titleLbl.TextSize = 13
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Parent = row

    local subLbl = Instance.new("TextLabel")
    subLbl.Size = UDim2.new(1, -76, 0, 16)
    subLbl.Position = UDim2.new(0, 12, 0, 25)
    subLbl.BackgroundTransparency = 1
    subLbl.Font = Enum.Font.Gotham
    subLbl.Text = subtitle or ""
    subLbl.TextColor3 = UI.Theme.SubText
    subLbl.TextSize = 11
    subLbl.TextXAlignment = Enum.TextXAlignment.Left
    subLbl.Parent = row

    local pill = Instance.new("TextButton")
    pill.Size = UDim2.new(0, 46, 0, 24)
    pill.Position = UDim2.new(1, -58, 0.5, -12)
    pill.AutoButtonColor = false
    pill.Text = ""
    pill.Parent = row
    makeCorner(pill, 12)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 18, 0, 18)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.Parent = pill
    makeCorner(knob, 9)

    local function syncVisual(instant)
        local isOn = Config.State[configKey] == true
        local targetColor = isOn and UI.Theme.Success or Color3.fromRGB(65, 74, 96)
        local targetPos = isOn and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
        if instant then
            pill.BackgroundColor3 = targetColor
            knob.Position = targetPos
        else
            TweenService:Create(pill, TweenInfo.new(0.15), { BackgroundColor3 = targetColor }):Play()
            TweenService:Create(knob, TweenInfo.new(0.15), { Position = targetPos }):Play()
        end
    end

    syncVisual(true)
    table.insert(UI.RefreshCallbacks, function()
        syncVisual(true)
    end)

    pill.MouseButton1Click:Connect(function()
        local newVal = not (Config.State[configKey] == true)
        Config.Set(configKey, newVal)
        syncVisual(false)
        logAction("CONFIG", title .. " -> " .. (newVal and "ON" or "OFF"))
        if type(onChanged) == "function" then
            pcall(onChanged, newVal)
        end
    end)

    return row
end

local function addCycleSelector(parent, title, configKey, options, onChanged)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -8, 0, 38)
    row.BackgroundColor3 = UI.Theme.Card
    row.Parent = parent
    makeCorner(row, 8)
    makeStroke(row, UI.Theme.Stroke, 1)

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(0.55, -12, 1, 0)
    titleLbl.Position = UDim2.new(0, 12, 0, 0)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Font = Enum.Font.GothamSemibold
    titleLbl.Text = title
    titleLbl.TextColor3 = UI.Theme.Text
    titleLbl.TextSize = 12
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Parent = row

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0.42, -12, 0, 26)
    btn.Position = UDim2.new(0.58, 0, 0.5, -13)
    btn.BackgroundColor3 = UI.Theme.AccentDark
    btn.Font = Enum.Font.GothamBold
    btn.TextColor3 = UI.Theme.Text
    btn.TextSize = 12
    btn.Parent = row
    makeCorner(btn, 6)

    local function syncText()
        btn.Text = tostring(Config.State[configKey]) .. " ▸"
    end
    syncText()
    table.insert(UI.RefreshCallbacks, syncText)

    btn.MouseButton1Click:Connect(function()
        local list = (type(options) == "function") and options() or options
        if type(list) ~= "table" or #list == 0 then return end
        local cur = Config.State[configKey]
        local idx = 1
        for i, v in ipairs(list) do
            if v == cur then
                idx = i
                break
            end
        end
        local nextVal = list[(idx % #list) + 1]
        Config.Set(configKey, nextVal)
        syncText()
        logAction("CONFIG", title .. " -> " .. tostring(nextVal))
        if type(onChanged) == "function" then
            pcall(onChanged, nextVal)
        end
    end)

    return row
end

local function normalizeOptions(optionsProvider)
    local raw = optionsProvider
    if type(optionsProvider) == "function" then
        local ok, res = pcall(optionsProvider)
        raw = ok and res or nil
    end
    local list = {}
    if type(raw) ~= "table" then return list end
    for _, item in ipairs(raw) do
        if type(item) == "table" and item.value ~= nil then
            table.insert(list, { value = item.value, label = tostring(item.label or item.value) })
        else
            table.insert(list, { value = item, label = tostring(item) })
        end
    end
    return list
end

local function addDropdown(parent, title, configKey, optionsProvider, onChanged)
    local expanded = false
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -8, 0, 38)
    row.BackgroundColor3 = UI.Theme.Card
    row.ClipsDescendants = true
    row.Parent = parent
    makeCorner(row, 8)
    makeStroke(row, UI.Theme.Stroke, 1)

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(0.46, -12, 0, 38)
    titleLbl.Position = UDim2.new(0, 12, 0, 0)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Font = Enum.Font.GothamSemibold
    titleLbl.Text = title
    titleLbl.TextColor3 = UI.Theme.Text
    titleLbl.TextSize = 12
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Parent = row

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0.52, -12, 0, 26)
    btn.Position = UDim2.new(0.48, 0, 0, 6)
    btn.BackgroundColor3 = UI.Theme.AccentDark
    btn.Font = Enum.Font.GothamBold
    btn.TextColor3 = UI.Theme.Text
    btn.TextSize = 11
    btn.TextTruncate = Enum.TextTruncate.AtEnd
    btn.Parent = row
    makeCorner(btn, 6)

    local listHolder = Instance.new("ScrollingFrame")
    listHolder.Size = UDim2.new(1, -16, 0, 0)
    listHolder.Position = UDim2.new(0, 8, 0, 40)
    listHolder.BackgroundColor3 = UI.Theme.Sidebar
    listHolder.BorderSizePixel = 0
    listHolder.ScrollBarThickness = 3
    listHolder.ScrollBarImageColor3 = UI.Theme.Accent
    listHolder.AutomaticCanvasSize = Enum.AutomaticSize.Y
    listHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
    listHolder.Visible = false
    listHolder.Parent = row
    makeCorner(listHolder, 6)

    local listPad = Instance.new("UIPadding")
    listPad.PaddingTop = UDim.new(0, 4)
    listPad.PaddingBottom = UDim.new(0, 4)
    listPad.PaddingLeft = UDim.new(0, 4)
    listPad.PaddingRight = UDim.new(0, 4)
    listPad.Parent = listHolder

    local listLayout = Instance.new("UIListLayout")
    listLayout.Padding = UDim.new(0, 4)
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Parent = listHolder

    local function syncText()
        local cur = Config.State[configKey]
        local opts = normalizeOptions(optionsProvider)
        local display = tostring(cur)
        for _, opt in ipairs(opts) do
            if opt.value == cur then
                display = opt.label
                break
            end
        end
        btn.Text = display .. (expanded and " ▴" or " ▾")
    end

    local function rebuildItems()
        for _, ch in ipairs(listHolder:GetChildren()) do
            if ch:IsA("TextButton") then
                ch:Destroy()
            end
        end
        local opts = normalizeOptions(optionsProvider)
        local cur = Config.State[configKey]
        for _, opt in ipairs(opts) do
            local isSel = (opt.value == cur)
            local itemBtn = Instance.new("TextButton")
            itemBtn.Size = UDim2.new(1, -4, 0, 26)
            itemBtn.BackgroundColor3 = isSel and UI.Theme.AccentDark or UI.Theme.Card
            itemBtn.Font = isSel and Enum.Font.GothamBold or Enum.Font.Gotham
            itemBtn.Text = (isSel and "● " or "○ ") .. opt.label
            itemBtn.TextColor3 = isSel and Color3.fromRGB(255, 255, 255) or UI.Theme.Text
            itemBtn.TextSize = 11
            itemBtn.TextXAlignment = Enum.TextXAlignment.Left
            itemBtn.Parent = listHolder
            makeCorner(itemBtn, 5)

            local pad = Instance.new("UIPadding")
            pad.PaddingLeft = UDim.new(0, 8)
            pad.Parent = itemBtn

            itemBtn.MouseButton1Click:Connect(function()
                Config.Set(configKey, opt.value)
                expanded = false
                listHolder.Visible = false
                row.Size = UDim2.new(1, -8, 0, 38)
                syncText()
                logAction("CONFIG", title .. " -> " .. opt.label)
                if type(onChanged) == "function" then
                    pcall(onChanged, opt.value)
                end
            end)
        end
        local h = math.min(130, math.max(34, (#opts * 30) + 8))
        listHolder.Size = UDim2.new(1, -16, 0, h)
        row.Size = UDim2.new(1, -8, 0, 44 + h)
    end

    btn.MouseButton1Click:Connect(function()
        expanded = not expanded
        if expanded then
            listHolder.Visible = true
            rebuildItems()
        else
            listHolder.Visible = false
            row.Size = UDim2.new(1, -8, 0, 38)
        end
        syncText()
    end)

    syncText()
    table.insert(UI.RefreshCallbacks, function()
        syncText()
        if expanded then
            rebuildItems()
        end
    end)

    return row
end

local function addMultiDropdown(parent, title, configKey, optionsProvider, onChanged)
    local expanded = false
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -8, 0, 38)
    row.BackgroundColor3 = UI.Theme.Card
    row.ClipsDescendants = true
    row.Parent = parent
    makeCorner(row, 8)
    makeStroke(row, UI.Theme.Stroke, 1)

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(0.46, -12, 0, 38)
    titleLbl.Position = UDim2.new(0, 12, 0, 0)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Font = Enum.Font.GothamSemibold
    titleLbl.Text = title
    titleLbl.TextColor3 = UI.Theme.Text
    titleLbl.TextSize = 12
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Parent = row

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0.52, -12, 0, 26)
    btn.Position = UDim2.new(0.48, 0, 0, 6)
    btn.BackgroundColor3 = UI.Theme.AccentDark
    btn.Font = Enum.Font.GothamBold
    btn.TextColor3 = UI.Theme.Text
    btn.TextSize = 11
    btn.TextTruncate = Enum.TextTruncate.AtEnd
    btn.Parent = row
    makeCorner(btn, 6)

    local listHolder = Instance.new("ScrollingFrame")
    listHolder.Size = UDim2.new(1, -16, 0, 0)
    listHolder.Position = UDim2.new(0, 8, 0, 40)
    listHolder.BackgroundColor3 = UI.Theme.Sidebar
    listHolder.BorderSizePixel = 0
    listHolder.ScrollBarThickness = 3
    listHolder.ScrollBarImageColor3 = UI.Theme.Accent
    listHolder.AutomaticCanvasSize = Enum.AutomaticSize.Y
    listHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
    listHolder.Visible = false
    listHolder.Parent = row
    makeCorner(listHolder, 6)

    local listPad = Instance.new("UIPadding")
    listPad.PaddingTop = UDim.new(0, 4)
    listPad.PaddingBottom = UDim.new(0, 4)
    listPad.PaddingLeft = UDim.new(0, 4)
    listPad.PaddingRight = UDim.new(0, 4)
    listPad.Parent = listHolder

    local listLayout = Instance.new("UIListLayout")
    listLayout.Padding = UDim.new(0, 4)
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Parent = listHolder

    local function getSelectedMap()
        local map = {}
        local arr = Config.State[configKey]
        if type(arr) == "table" then
            for _, v in ipairs(arr) do
                map[v] = true
            end
        end
        return map
    end

    local function syncText()
        local opts = normalizeOptions(optionsProvider)
        local selMap = getSelectedMap()
        local count = 0
        local firstLabel = nil
        for _, opt in ipairs(opts) do
            if selMap[opt.value] then
                count += 1
                if not firstLabel then
                    firstLabel = opt.label
                end
            end
        end
        local summary
        if count == 0 then
            summary = "Default / Auto"
        elseif count == 1 then
            summary = firstLabel
        else
            summary = tostring(count) .. " Selected"
        end
        btn.Text = summary .. (expanded and " ▴" or " ▾")
    end

    local function rebuildItems()
        for _, ch in ipairs(listHolder:GetChildren()) do
            if ch:IsA("TextButton") or ch:IsA("Frame") then
                ch:Destroy()
            end
        end

        local opts = normalizeOptions(optionsProvider)
        local selMap = getSelectedMap()

        -- Quick action bar: Select All / Clear
        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(1, -4, 0, 24)
        bar.BackgroundTransparency = 1
        bar.Parent = listHolder

        local allBtn = Instance.new("TextButton")
        allBtn.Size = UDim2.new(0.49, 0, 1, 0)
        allBtn.BackgroundColor3 = UI.Theme.CardHover
        allBtn.Font = Enum.Font.GothamBold
        allBtn.Text = "Select All"
        allBtn.TextColor3 = UI.Theme.Accent
        allBtn.TextSize = 11
        allBtn.Parent = bar
        makeCorner(allBtn, 5)
        allBtn.MouseButton1Click:Connect(function()
            local nextArr = {}
            for _, opt in ipairs(opts) do
                table.insert(nextArr, opt.value)
            end
            Config.Set(configKey, nextArr)
            syncText()
            rebuildItems()
            logAction("CONFIG", title .. " -> All (" .. tostring(#nextArr) .. ")")
            if type(onChanged) == "function" then
                pcall(onChanged, nextArr)
            end
        end)

        local clearBtn = Instance.new("TextButton")
        clearBtn.Size = UDim2.new(0.49, 0, 1, 0)
        clearBtn.Position = UDim2.new(0.51, 0, 0, 0)
        clearBtn.BackgroundColor3 = UI.Theme.CardHover
        clearBtn.Font = Enum.Font.GothamBold
        clearBtn.Text = "Clear"
        clearBtn.TextColor3 = UI.Theme.SubText
        clearBtn.TextSize = 11
        clearBtn.Parent = bar
        makeCorner(clearBtn, 5)
        clearBtn.MouseButton1Click:Connect(function()
            Config.Set(configKey, {})
            syncText()
            rebuildItems()
            logAction("CONFIG", title .. " -> Cleared")
            if type(onChanged) == "function" then
                pcall(onChanged, {})
            end
        end)

        for _, opt in ipairs(opts) do
            local isSel = selMap[opt.value] == true
            local itemBtn = Instance.new("TextButton")
            itemBtn.Size = UDim2.new(1, -4, 0, 26)
            itemBtn.BackgroundColor3 = isSel and UI.Theme.AccentDark or UI.Theme.Card
            itemBtn.Font = isSel and Enum.Font.GothamBold or Enum.Font.Gotham
            itemBtn.Text = (isSel and "[✓] " or "[  ] ") .. opt.label
            itemBtn.TextColor3 = isSel and Color3.fromRGB(255, 255, 255) or UI.Theme.Text
            itemBtn.TextSize = 11
            itemBtn.TextXAlignment = Enum.TextXAlignment.Left
            itemBtn.Parent = listHolder
            makeCorner(itemBtn, 5)

            local pad = Instance.new("UIPadding")
            pad.PaddingLeft = UDim.new(0, 8)
            pad.Parent = itemBtn

            itemBtn.MouseButton1Click:Connect(function()
                local nextMap = getSelectedMap()
                nextMap[opt.value] = not nextMap[opt.value]
                local nextArr = {}
                for _, o in ipairs(opts) do
                    if nextMap[o.value] then
                        table.insert(nextArr, o.value)
                    end
                end
                Config.Set(configKey, nextArr)
                syncText()
                rebuildItems()
                logAction("CONFIG", title .. " -> " .. tostring(#nextArr) .. " selected")
                if type(onChanged) == "function" then
                    pcall(onChanged, nextArr)
                end
            end)
        end

        local h = math.min(160, math.max(58, ((#opts + 1) * 30) + 8))
        listHolder.Size = UDim2.new(1, -16, 0, h)
        row.Size = UDim2.new(1, -8, 0, 44 + h)
    end

    btn.MouseButton1Click:Connect(function()
        expanded = not expanded
        if expanded then
            listHolder.Visible = true
            rebuildItems()
        else
            listHolder.Visible = false
            row.Size = UDim2.new(1, -8, 0, 38)
        end
        syncText()
    end)

    syncText()
    table.insert(UI.RefreshCallbacks, function()
        syncText()
        if expanded then
            rebuildItems()
        end
    end)

    return row
end

local function addActionButton(parent, title, color, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -8, 0, 34)
    btn.BackgroundColor3 = color or UI.Theme.AccentDark
    btn.Font = Enum.Font.GothamBold
    btn.Text = title
    btn.TextColor3 = UI.Theme.Text
    btn.TextSize = 13
    btn.Parent = parent
    makeCorner(btn, 8)
    btn.MouseButton1Click:Connect(function()
        pcall(callback)
    end)
    return btn
end

function UI.Build()
    local parentGui = nil
    pcall(function()
        if typeof(gethui) == "function" then
            parentGui = gethui()
        else
            parentGui = CoreGui
        end
    end)
    if not parentGui then
        parentGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 10)
    end

    if parentGui then
        local old = parentGui:FindFirstChild(Core.GuiName)
        if old then old:Destroy() end
    end

    local sg = Instance.new("ScreenGui")
    sg.Name = Core.GuiName
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local parentOk = pcall(function()
        sg.Parent = parentGui
    end)
    if not parentOk or not sg.Parent then
        local fallbackGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 10)
        if fallbackGui then
            local oldFb = fallbackGui:FindFirstChild(Core.GuiName)
            if oldFb then oldFb:Destroy() end
            sg.Parent = fallbackGui
        end
    end
    UI.Root = sg

    -- Main Window
    local main = Instance.new("Frame")
    main.Name = "MainWindow"
    main.Size = UDim2.new(0, 560, 0, 390)
    main.Position = UDim2.new(0.5, -280, 0.5, -195)
    main.BackgroundColor3 = UI.Theme.Bg
    main.Visible = not Config.State.Minimized
    main.Parent = sg
    makeCorner(main, 12)
    makeStroke(main, UI.Theme.Accent, 1.2)
    UI.MainFrame = main

    -- Mobile-friendly auto scaling
    local uiScale = Instance.new("UIScale")
    local cam = workspace.CurrentCamera
    if cam and cam.ViewportSize.X < 640 then
        uiScale.Scale = math.clamp(cam.ViewportSize.X / 620, 0.65, 1)
    end
    uiScale.Parent = main

    -- Top Header
    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 42)
    header.BackgroundColor3 = UI.Theme.Sidebar
    header.Parent = main
    makeCorner(header, 12)

    local headerTitle = Instance.new("TextLabel")
    headerTitle.Size = UDim2.new(1, -130, 1, 0)
    headerTitle.Position = UDim2.new(0, 14, 0, 0)
    headerTitle.BackgroundTransparency = 1
    headerTitle.Font = Enum.Font.GothamBlack
    headerTitle.Text = "⚡ KUYKUY HUB  |  PICXEL LEGENDS"
    headerTitle.TextColor3 = UI.Theme.Accent
    headerTitle.TextSize = 14
    headerTitle.TextXAlignment = Enum.TextXAlignment.Left
    headerTitle.Parent = header

    local minBtn = Instance.new("TextButton")
    minBtn.Size = UDim2.new(0, 28, 0, 26)
    minBtn.Position = UDim2.new(1, -68, 0.5, -13)
    minBtn.BackgroundColor3 = UI.Theme.Card
    minBtn.Font = Enum.Font.GothamBold
    minBtn.Text = "—"
    minBtn.TextColor3 = UI.Theme.Text
    minBtn.TextSize = 14
    minBtn.Parent = header
    makeCorner(minBtn, 6)

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 28, 0, 26)
    closeBtn.Position = UDim2.new(1, -34, 0.5, -13)
    closeBtn.BackgroundColor3 = UI.Theme.Danger
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.Text = "✕"
    closeBtn.TextColor3 = UI.Theme.Text
    closeBtn.TextSize = 13
    closeBtn.Parent = header
    makeCorner(closeBtn, 6)

    makeDraggable(header, main)

    -- Floating Toggle Button
    local floatBtn = Instance.new("TextButton")
    floatBtn.Name = "FloatingToggle"
    floatBtn.Size = UDim2.new(0, 88, 0, 34)
    floatBtn.Position = UDim2.new(0, 18, 0.25, 0)
    floatBtn.BackgroundColor3 = UI.Theme.Sidebar
    floatBtn.Font = Enum.Font.GothamBlack
    floatBtn.Text = "⚡ PICXEL"
    floatBtn.TextColor3 = UI.Theme.Accent
    floatBtn.TextSize = 12
    floatBtn.Visible = Config.State.Minimized
    floatBtn.Parent = sg
    makeCorner(floatBtn, 17)
    makeStroke(floatBtn, UI.Theme.Accent, 1.5)
    makeDraggable(floatBtn, floatBtn)
    UI.FloatBtn = floatBtn

    local function setMinimized(state)
        main.Visible = not state
        floatBtn.Visible = state
        Config.Set("Minimized", state)
    end

    minBtn.MouseButton1Click:Connect(function()
        setMinimized(true)
    end)

    floatBtn.MouseButton1Click:Connect(function()
        setMinimized(false)
    end)

    closeBtn.MouseButton1Click:Connect(function()
        Config.SaveImmediate()
        Core.Cleanup()
    end)

    Core.TrackConn(UserInputService.InputBegan:Connect(function(input, gp)
        if gp then return end
        if input.KeyCode == Enum.KeyCode.RightControl then
            setMinimized(main.Visible)
        end
    end))

    -- Sidebar Tabs
    local sidebar = Instance.new("Frame")
    sidebar.Size = UDim2.new(0, 126, 1, -50)
    sidebar.Position = UDim2.new(0, 8, 0, 46)
    sidebar.BackgroundColor3 = UI.Theme.Sidebar
    sidebar.Parent = main
    makeCorner(sidebar, 10)

    local sideList = Instance.new("UIListLayout")
    sideList.Padding = UDim.new(0, 6)
    sideList.HorizontalAlignment = Enum.HorizontalAlignment.Center
    sideList.Parent = sidebar

    local sidePad = Instance.new("UIPadding")
    sidePad.PaddingTop = UDim.new(0, 8)
    sidePad.Parent = sidebar

    -- Content Container
    local content = Instance.new("Frame")
    content.Size = UDim2.new(1, -148, 1, -50)
    content.Position = UDim2.new(0, 140, 0, 46)
    content.BackgroundTransparency = 1
    content.Parent = main

    local tabDefs = {
        { id = "Home", label = "🏠 Home" },
        { id = "Combat", label = "⚔️ Combat" },
        { id = "Summon", label = "🎲 Summon" },
        { id = "PetsShop", label = "🐾 Pets & Shop" },
        { id = "Settings", label = "⚙️ Settings" },
    }

    local function switchTab(tabId)
        for id, page in pairs(UI.Pages) do
            page.Visible = (id == tabId)
        end
        for id, btn in pairs(UI.TabButtons) do
            local active = (id == tabId)
            btn.BackgroundColor3 = active and UI.Theme.AccentDark or UI.Theme.Card
            btn.TextColor3 = active and Color3.fromRGB(255, 255, 255) or UI.Theme.SubText
        end
        Config.Set("ActiveTab", tabId)
    end

    for _, def in ipairs(tabDefs) do
        local tBtn = Instance.new("TextButton")
        tBtn.Size = UDim2.new(1, -14, 0, 34)
        tBtn.BackgroundColor3 = UI.Theme.Card
        tBtn.Font = Enum.Font.GothamBold
        tBtn.Text = def.label
        tBtn.TextColor3 = UI.Theme.SubText
        tBtn.TextSize = 12
        tBtn.Parent = sidebar
        makeCorner(tBtn, 8)
        UI.TabButtons[def.id] = tBtn

        local scroll = Instance.new("ScrollingFrame")
        scroll.Size = UDim2.new(1, 0, 1, 0)
        scroll.BackgroundTransparency = 1
        scroll.BorderSizePixel = 0
        scroll.ScrollBarThickness = 4
        scroll.ScrollBarImageColor3 = UI.Theme.Accent
        scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
        scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
        scroll.Visible = false
        scroll.Parent = content

        local layout = Instance.new("UIListLayout")
        layout.Padding = UDim.new(0, 7)
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Parent = scroll

        UI.Pages[def.id] = scroll
        tBtn.MouseButton1Click:Connect(function()
            switchTab(def.id)
        end)
    end

    -- ========================================================================
    -- TAB 1: HOME (REAL-TIME DASHBOARD + LIVE LOGS)
    -- ========================================================================
    local pHome = UI.Pages.Home
    addSectionHeader(pHome, "LIVE REAL-TIME STATUS (AUTO-SYNCED)")

    local statusCard = Instance.new("Frame")
    statusCard.Size = UDim2.new(1, -8, 0, 114)
    statusCard.BackgroundColor3 = UI.Theme.Card
    statusCard.Parent = pHome
    makeCorner(statusCard, 8)
    makeStroke(statusCard, UI.Theme.Stroke, 1)

    local statusLbl = Instance.new("TextLabel")
    statusLbl.Size = UDim2.new(1, -16, 1, -12)
    statusLbl.Position = UDim2.new(0, 8, 0, 6)
    statusLbl.BackgroundTransparency = 1
    statusLbl.Font = Enum.Font.Code
    statusLbl.TextColor3 = UI.Theme.Text
    statusLbl.TextSize = 12
    statusLbl.TextXAlignment = Enum.TextXAlignment.Left
    statusLbl.TextYAlignment = Enum.TextYAlignment.Top
    statusLbl.TextWrapped = true
    statusLbl.Parent = statusCard

    addSectionHeader(pHome, "SMART GEM FARM (REAL-TIME AUTO)")
    addToggle(pHome, "💎 Smart Gem Farm (Real-Time)", "วิเคราะห์รหัสอัตโนมัติ: WB -> Dungeon -> Story 3★/Hard -> BossRush -> Infinite + Claim", "AutoSmartGemFarm", function(on)
        if on then
            Helpers.ResetSmartGemSession()
            logAction("GEMFARM", "Smart Gem Farm ENABLED (Power " .. Helpers.FormatNumber(LocalPlayer:GetAttribute("Power") or 0) .. ")")
        else
            Stats.GemFarm.ActiveMode = "IDLE"
            Stats.GemFarm.Reason = "Stopped"
            logAction("GEMFARM", "Smart Gem Farm DISABLED")
        end
        notifyStateChanged()
    end)
    addDropdown(pHome, "Smart Gem WB Target", "SmartGemWBTargetBags", Helpers.GetSmartGemWBOptions)

    addSectionHeader(pHome, "QUICK ACTIONS")
    addActionButton(pHome, "🎁 Claim All Rewards (Now)", UI.Theme.Success, function()
        task.spawn(function()
            Helpers.ClaimEverythingNow()
        end)
    end)
    addActionButton(pHome, "🎟️ Redeem Known Update Codes", UI.Theme.CardHover, function()
        Helpers.RedeemKnownCodes()
    end)
    addActionButton(pHome, "🔄 Force Sync Map Update Data", UI.Theme.AccentDark, function()
        GameData.Refresh()
        logAction("SYNC", "Manual map data refresh completed")
    end)

    addSectionHeader(pHome, "LIVE ACTIVITY LOG")
    local logCard = Instance.new("Frame")
    logCard.Size = UDim2.new(1, -8, 0, 118)
    logCard.BackgroundColor3 = Color3.fromRGB(12, 15, 22)
    logCard.Parent = pHome
    makeCorner(logCard, 8)
    makeStroke(logCard, UI.Theme.Stroke, 1)

    local logLbl = Instance.new("TextLabel")
    logLbl.Size = UDim2.new(1, -12, 1, -10)
    logLbl.Position = UDim2.new(0, 6, 0, 5)
    logLbl.BackgroundTransparency = 1
    logLbl.Font = Enum.Font.Code
    logLbl.TextColor3 = Color3.fromRGB(165, 243, 252)
    logLbl.TextSize = 11
    logLbl.TextXAlignment = Enum.TextXAlignment.Left
    logLbl.TextYAlignment = Enum.TextYAlignment.Top
    logLbl.TextWrapped = true
    logLbl.Parent = logCard

    Stats.OnLogUpdate = function()
        local preview = {}
        for i = 1, math.min(7, #Stats.Logs) do
            table.insert(preview, Stats.Logs[i])
        end
        logLbl.Text = table.concat(preview, "\n")
    end

    Stats.OnStateUpdate = function()
        local lv = LocalPlayer:GetAttribute("Level") or 0
        local pwr = Helpers.FormatNumber(LocalPlayer:GetAttribute("Power") or 0)
        local gems = Helpers.FormatNumber(Stats.PlayerData.gems or 0)
        local ore = Helpers.FormatNumber(Stats.PlayerData.ore or 0)
        local mythic = tostring(Stats.LiveMap.FeaturedMythic)
        local nextM = tostring(Stats.LiveMap.FeaturedNext)
        local endsIn = Helpers.FormatCountdown(Stats.LiveMap.FeaturedEnds)
        local wbStatus = Stats.LiveMap.WorldBossDead and "DEFEATED" or (Stats.LiveMap.WorldBossUp and "UP" or "WAIT")
        local wbTxt = (Stats.LiveMap.WorldBossMine or 0) > 0
            and string.format("%s (%s / %dB)", wbStatus, Helpers.FormatNumber(Stats.LiveMap.WorldBossMine), Stats.LiveMap.WorldBossBags or 0)
            or wbStatus

        local gemHr = Config.State.AutoSmartGemFarm and Helpers.UpdateGemTelemetry(Stats.PlayerData) or 0
        local smartTxt = Config.State.AutoSmartGemFarm
            and string.format("%s (+%s | %s/h)", tostring(Stats.GemFarm.ActiveMode), Helpers.FormatNumber(Stats.GemFarm.SessionGained or 0), Helpers.FormatNumber(gemHr))
            or "OFF"

        statusLbl.Text = string.format(
            "Lv: %s | Power: %s | Gems: %s | Ore: %s\nWave: %d (%s) | Speed: %sx | Foes: %d\nBanner: %s -> %s (%s)\nWorldBoss: %s | Config: %s | Claims: %d\nSmartGem: %s",
            tostring(lv), pwr, gems, ore,
            Stats.BattleState.wave or 0, tostring(Stats.BattleState.state),
            tostring(Stats.BattleState.speed or 1), Stats.BattleState.foes or 0,
            mythic, nextM, endsIn,
            wbTxt, Config.StorageMode, Stats.Counters.Claims,
            smartTxt
        )
    end

    -- ========================================================================
    -- TAB 2: COMBAT & MODES
    -- ========================================================================
    local pCombat = UI.Pages.Combat
    addSectionHeader(pCombat, "BATTLE AUTOMATION")
    addToggle(pCombat, "Auto Battle (Keep Active)", "เปิด Auto Fight และปลดล็อก Hold อัตโนมัติ", "AutoBattle", function(on)
        Net.Fire("Setting", "auto", on)
    end)
    addToggle(pCombat, "Auto Max Speed", "ปรับความเร็วสูงสุดตามสิทธิ์ของแมพอัตโนมัติ", "AutoMaxSpeed", function(on)
        if on then
            Net.Fire("Setting", "speed", Helpers.GetSafeMaxSpeed())
        end
    end)
    addToggle(pCombat, "Auto Story", "เล่นเนื้อเรื่องต่อเนื่อง + กดเข้าด่านอัตโนมัติ", "AutoStory", function(on)
        local mode = (Config.State.StoryMode == "repeat") and "repeat" or true
        Net.Fire("Setting", "storyAuto", on and mode or false)
        if on and not Helpers.IsInSpecialMode() then
            task.spawn(function()
                local stageIdx = 1
                local storyMod = GameData.Shared.Story
                if storyMod and type(storyMod.Prog) == "function" and type(storyMod.Next) == "function" then
                    local okS, nextStage = pcall(function()
                        return storyMod.Next(storyMod.Prog(Stats.PlayerData, 1))
                    end)
                    if okS and tonumber(nextStage) and tonumber(nextStage) >= 1 then
                        stageIdx = tonumber(nextStage)
                    end
                end
                local okStart, resStart = Net.Invoke("Story", 3.5, "start", stageIdx, 1)
                if okStart and type(resStart) == "table" and resStart.ok then
                    Stats.BattleState.inStory = true
                    Stats.Counters.Fights += 1
                    logAction("STORY", "Started Stage #" .. tostring(stageIdx))
                    notifyStateChanged()
                end
            end)
        end
    end)
    addCycleSelector(pCombat, "Story Mode", "StoryMode", { "next", "repeat" }, function(val)
        if Config.State.AutoStory and not Config.State.AutoStory3Star then
            Net.Fire("Setting", "storyAuto", val == "repeat" and "repeat" or true)
        end
    end)
    addToggle(pCombat, "Auto Story 3★ Farm", "ไล่ฟาร์มเก็บ 3 ดาวทุกด่านจากด่านแรกสุด (ไม่ผ่าน/ไม่ครบข้ามก่อน)", "AutoStory3Star", function(on)
        if on then
            Stats.StoryFarm.DoneNotified = false
            Net.Fire("Setting", "storyAuto", false)
            Stats.PlayerData.storyAuto = false
            if not Helpers.IsInSpecialMode() then
                task.spawn(function()
                    local liveData = Helpers.GetLivePlayerData()
                    Helpers.TryStartStory3Star(liveData)
                end)
            end
        elseif Config.State.AutoStory then
            local mode = (Config.State.StoryMode == "repeat") and "repeat" or true
            Net.Fire("Setting", "storyAuto", mode)
        end
    end)
    addDropdown(pCombat, "Story 3★ Difficulty", "Story3StarDiff", Helpers.GetStoryDiffOptions, function()
        Stats.StoryFarm.DoneNotified = false
    end)
    addActionButton(pCombat, "🔄 Reset Skipped Story 3★ Stages", UI.Theme.CardHover, function()
        Helpers.ResetStory3StarSkipped(false)
    end)
    addToggle(pCombat, "Auto Raid", "เปิดระบบลง Raid อัตโนมัติ (ตามระดับและบอสที่เลือก)", "AutoRaid", function(on)
        local wantAuto = on and (not Helpers.IsMultiRaidBoss()) or false
        Net.Fire("Setting", "raidAuto", wantAuto)
        Stats.PlayerData.raidAuto = wantAuto
    end)
    addDropdown(pCombat, "Raid Difficulty", "RaidDiff", Helpers.GetRaidDiffOptions)
    addMultiDropdown(pCombat, "Raid Bosses", "RaidBosses", Helpers.GetRaidBossOptions, function()
        if Config.State.AutoRaid then
            local wantAuto = not Helpers.IsMultiRaidBoss()
            Net.Fire("Setting", "raidAuto", wantAuto)
            Stats.PlayerData.raidAuto = wantAuto
        end
    end)
    addToggle(pCombat, "Auto Boss Rush", "เปิดระบบ Boss Rush อัตโนมัติ", "AutoBossRush", function(on)
        Net.Fire("Setting", "opt", { "rushAuto", on })
    end)

    addSectionHeader(pCombat, "ACTIVE BOSS & DUNGEON WORKERS")
    addToggle(pCombat, "Auto World Boss", "เข้าร่วม World Boss อัตโนมัติเมื่อบอสเกิด (ลงซ้ำสะสมดาเมจ)", "AutoWorldBoss", function(on)
        if on then
            task.spawn(function()
                Helpers.RefreshWorldBossState(true)
            end)
        end
    end)
    addDropdown(pCombat, "World Boss Target", "WorldBossTargetDmg", Helpers.GetWorldBossTargetOptions)
    addToggle(pCombat, "Auto Secret Fight", "เข้าต่อสู้ Secret Fight อัตโนมัติ", "AutoSecretFight")
    addToggle(pCombat, "Auto Dungeon Solo", "ลง Dungeon โซโล่ตาม Act ที่เลือก", "AutoDungeonSolo")
    addToggle(pCombat, "Auto Dungeon Pick", "เลือก Draft / Boon ใน Dungeon อัตโนมัติ", "AutoDungeonPick")
    addCycleSelector(pCombat, "Dungeon Act (Dynamic)", "DungeonAct", function()
        local acts = {}
        local total = math.max(1, tonumber(Stats.LiveMap.DungeonActs) or 4)
        for i = 1, total do
            table.insert(acts, i)
        end
        return acts
    end)
    addToggle(pCombat, "Auto ElemRush (7★ Gear)", "ลง ElemRush เก็บโควต้า 3 รอบ/วัน ล่าเกียร์ 7★ ธาตุ", "AutoElemRush")
    addCycleSelector(pCombat, "ElemRush Boss", "ElemRushBoss", function()
        return Helpers.GetElemBossList()
    end)
    addToggle(pCombat, "Auto Revive / Retry", "กดฟื้นคืนชีพหรือเริ่มรอบใหม่อัตโนมัติ", "AutoRevive")
    addCycleSelector(pCombat, "Revive Mode", "ReviveMode", { "again", "token" })

    -- ========================================================================
    -- TAB 3: SUMMON & CODES
    -- ========================================================================
    local pSummon = UI.Pages.Summon
    addSectionHeader(pSummon, "AUTO SUMMON (BANNER SYNCED)")
    addToggle(pSummon, "Auto Roll / Summon", "สุ่มตามคูลดาวน์จริงจาก Shared.Defs.SummonWait", "AutoRoll")
    addCycleSelector(pSummon, "Roll Quantity", "RollCount", function()
        local bigPulls = (GameData.Shared.Defs and tonumber(GameData.Shared.Defs.BigPulls)) or 50
        return { 1, 10, bigPulls }
    end)

    addSectionHeader(pSummon, "24/7 AUTO SETUP & CREST LOCK")
    addToggle(pSummon, "Auto Best Team/Gear/Lv (10s หลังหยุดสุ่ม)", "ใส่ตัว+เกียร์ดีสุดและอัพเลเวลเต็มอัตโนมัติหลังหยุดสุ่ม 10 วิ", "AutoPostRollSetup")
    addActionButton(pSummon, "⚡ Run Best Team + Gear + Max Lv Now", UI.Theme.AccentDark, function()
        task.spawn(Helpers.RunPostRollSetup)
    end)
    addToggle(pSummon, "Auto Roll Crests (Legendary+ & Lock)", "สุ่มหา Crest ระดับ Legendary+ ให้ทีมและล็อคตัวที่ผ่านเกณฑ์ 24/7", "AutoCrestLegend")
    addDropdown(pSummon, "Min Crest Rarity", "CrestMinRarity", Helpers.GetCrestRarityOptions, function()
        Helpers._crestSkipSyncedRarity = nil
    end)

    addSectionHeader(pSummon, "PROMO CODE REDEEMER")
    local codeBox = Instance.new("TextBox")
    codeBox.Size = UDim2.new(1, -8, 0, 34)
    codeBox.BackgroundColor3 = UI.Theme.Card
    codeBox.Font = Enum.Font.Gotham
    codeBox.PlaceholderText = "ใส่โค้ดอัปเดตใหม่ที่นี่..."
    codeBox.Text = ""
    codeBox.TextColor3 = UI.Theme.Text
    codeBox.TextSize = 13
    codeBox.ClearTextOnFocus = false
    codeBox.Parent = pSummon
    makeCorner(codeBox, 8)
    makeStroke(codeBox, UI.Theme.Stroke, 1)

    addActionButton(pSummon, "🎟️ Redeem Input Code", UI.Theme.AccentDark, function()
        Helpers.RedeemCode(codeBox.Text)
    end)
    addActionButton(pSummon, "🎟️ Redeem Known Update Codes", UI.Theme.CardHover, function()
        Helpers.RedeemKnownCodes()
    end)

    -- ========================================================================
    -- TAB 4: PETS & TOKEN SHOP
    -- ========================================================================
    local pPets = UI.Pages.PetsShop
    addSectionHeader(pPets, "PETS AUTOMATION")
    addToggle(pPets, "Auto Hatch Eggs", "สุ่มไข่สัตว์เลี้ยงอัตโนมัติ (ดึงจำนวนจาก Shared.Pets)", "AutoHatchPet")
    addCycleSelector(pPets, "Egg Type", "PetEggMode", { "normal", "beast" })
    addToggle(pPets, "Auto Sell Extra Pets", "ขายสัตว์เลี้ยงตัวซ้ำอัตโนมัติป้องกันกระเป๋าเต็ม", "AutoSellExtraPets")

    addSectionHeader(pPets, "REWARDS, TAVERN, RAMEN & TOKEN SHOP")
    addToggle(pPets, "Auto Claim All", "รับของรางวัลทั้งหมด (Bags/Quests/AFK) อัตโนมัติ", "AutoClaimAll")
    addToggle(pPets, "Auto Claim Daily", "รับของรางวัลรายวันอัตโนมัติ", "AutoClaimDaily")
    addToggle(pPets, "Auto Claim Index", "รับรางวัลสะสมตัวละครใน Index (Collection Milestones) อัตโนมัติ", "AutoClaimIndex")
    addToggle(pPets, "Auto Claim Guild", "รับ Guild Chest, Guild Quests และ Guild Milestones อัตโนมัติ", "AutoClaimGuild")
    addToggle(pPets, "Auto Claim Other & Bags", "รับ Group Reward, Auction Mail และเปิด Guild/WorldBoss Bags อัตโนมัติ", "AutoClaimOther")
    addToggle(pPets, "Auto Tavern Collect", "รับ XP/รางวัลจาก Tavern ที่ครบเวลาอัตโนมัติ", "AutoTavernCollect")
    addToggle(pPets, "Auto Eat Ramen Buff", "กินบัฟ Ramen อัตโนมัติทุก 60 วิ (ถ้ามีในกระเป๋า)", "AutoRamenEat")
    addCycleSelector(pPets, "Ramen Meal", "RamenMeal", { "parfait", "dragonbun", "shavedice", "firecurry", "sushi" })
    addToggle(pPets, "Auto Buy Guild TokenShop", "ดึงรายการสินค้าจาก Shared.TokenShop.Shops.guild อัตโนมัติ", "AutoTokenShopGuild")
    addToggle(pPets, "Auto Buy Arena TokenShop", "ดึงรายการสินค้าจาก Shared.TokenShop.Shops.arena อัตโนมัติ", "AutoTokenShopArena")

    -- ========================================================================
    -- TAB 5: SETTINGS & CONFIG
    -- ========================================================================
    local pSet = UI.Pages.Settings
    addSectionHeader(pSet, "PROTECTION & PERFORMANCE")
    addToggle(pSet, "Anti-AFK (2-Layer)", "ป้องกันเด้งออกเมื่อเปิดฟาร์มทิ้งไว้", "AntiAFK")
    addToggle(pSet, "Disable 3D Rendering", "ปิดภาพ 3D ลดกินเครื่องตอนเปิด AFK ยาว", "Disable3DRender")

    addSectionHeader(pSet, "CONFIG PERSISTENCE")
    addActionButton(pSet, "💾 Save Config Now", UI.Theme.Success, function()
        local savedToFile = Config.SaveImmediate()
        logAction("CONFIG", savedToFile and ("Saved to " .. Core.ConfigFile) or "Saved to Memory Cache")
        notifyStateChanged()
    end)
    addActionButton(pSet, "♻️ Reset All Toggles to Default", UI.Theme.CardHover, function()
        Config.Reset()
        for _, fn in ipairs(UI.RefreshCallbacks) do
            pcall(fn)
        end
        logAction("CONFIG", "Reset all settings to defaults")
        notifyStateChanged()
    end)
    addActionButton(pSet, "🛑 Unload Script Cleanly", UI.Theme.Danger, function()
        Config.SaveImmediate()
        Core.Cleanup()
    end)

    -- Restore Last Active Tab
    local startTab = UI.Pages[Config.State.ActiveTab] and Config.State.ActiveTab or "Home"
    switchTab(startTab)
end

-- ============================================================================
-- 10. BOOTSTRAP
-- ============================================================================
local uiOk, uiErr = xpcall(UI.Build, debug.traceback)
if not uiOk then
    warn("[Kuykuy Picxel] UI.Build failed:", uiErr)
end

task.spawn(function()
    local okRef, errRef = pcall(GameData.Refresh)
    if not okRef then
        warn("[Kuykuy Picxel] GameData.Refresh failed:", errRef)
    end
    for _, fn in ipairs(UI.RefreshCallbacks) do
        pcall(fn)
    end
    notifyStateChanged()
end)

local okBind, errBind = pcall(bindRealtimeListeners)
if not okBind then
    warn("[Kuykuy Picxel] bindRealtimeListeners failed:", errBind)
end

local okLoops, errLoops = pcall(Loops.StartAll)
if not okLoops then
    warn("[Kuykuy Picxel] Loops.StartAll failed:", errLoops)
end

logAction("INIT", "Loaded Picxel Legends v" .. Core.Version .. " | Config: " .. Config.StorageMode)
notifyStateChanged()
