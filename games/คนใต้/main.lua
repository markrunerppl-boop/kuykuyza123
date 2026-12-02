--[[
    ============================================================================
    KUYKUY HUB — คนใต้เนทีฟ - ชาวใต้แท้ [เปิดแล้ว!] (PlaceId: 129481103505596)
    Architecture: Kuykuy Hub Universal 10 Core Pillars (Zero-Guess Edition)
    ============================================================================
]]

local function main()
    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local Workspace = game:GetService("Workspace")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local HttpService = game:GetService("HttpService")
    local CoreGui = game:GetService("CoreGui")
    local VirtualUser = game:GetService("VirtualUser")

    local LocalPlayer = Players.LocalPlayer
    local PLACE_ID = 129481103505596
    local env = (getgenv and getgenv()) or _G

    -- Cleanup previous instance cleanly
    if env.__KUY_KONTAI_HUB and type(env.__KUY_KONTAI_HUB.Destroy) == "function" then
        pcall(env.__KUY_KONTAI_HUB.Destroy)
    end

    -- ========================================================================
    -- NAMESPACE TABLES (Register Budget Controlled <= 110 Locals)
    -- ========================================================================
    local Core = {
        Alive = true,
        Busy = false,
        Connections = {},
        Threads = {},
        Gui = nil,
        ConfigPath = "kuykuy_hub/configs/" .. tostring(PLACE_ID) .. ".json",
    }

    local Config = {
        -- Fishing
        AutoFish = false,
        FishZone = "OpenSea", -- "Current" | "OpenSea" | "Mangrove" | "RockIsland" | "Illegal" | "DeepSea" | "FarDeep"
        LegitReelDelay = true,
        CastPower = 0.85,
        AutoPutBucket = true,
        AutoSellFish = false,
        IllegalMode = "Release", -- "Release" | "Keep"
        -- Orchard & Rubber
        AutoPickupFruit = false,
        AutoRubberCups = false,
        AutoSellFruit = false,
        -- Progression
        AutoUpgradeRaft = false,
        AutoClaimDaily = false,
        -- System
        AntiAFK = true,
    }

    local Stats = {
        FishCaught = 0,
        FishSold = 0,
        FruitsPicked = 0,
        RubberTapped = 0,
        RaftUpgrades = 0,
        StatusText = "พร้อมทำงาน",
        Logs = {},
        MaxLogs = 80,
    }

    local POIs = {
        { Name = "ฐานของฉัน (My Plot)", Dynamic = "Plot" },
        { Name = "ตลาดปลา (FishMarket)", Pos = Vector3.new(-24.0, 5.5, -30.0) },
        { Name = "จุดเกิด (SpawnLocation)", Pos = Vector3.new(0.0, 5.5, -15.0) },
        { Name = "หัวสะพานท่าเรือ 1 (HeadPlatform)", Pos = Vector3.new(0.0, 5.5, -25.0) },
        { Name = "ปั๊มน้ำมันท่าเรือ (FuelStall)", Pos = Vector3.new(28.0, 5.5, -30.0) },
        { Name = "ท่าเรือ 2 (Pier2Head)", Pos = Vector3.new(418.0, 5.5, -20.0) },
        { Name = "ลานขึ้นเกาะ (LandingPlaza)", Pos = Vector3.new(0.0, 9.0, 468.0) },
        { Name = "ร้านเหยื่อ (ShopBaitStall)", Pos = Vector3.new(-45.0, 9.5, 533.4) },
        { Name = "จุดรับซื้อผลไม้ (GardenBuyer)", Pos = Vector3.new(36.6, 9.5, 543.4) },
        { Name = "ร้านเมล็ดพันธุ์ (GardenSeedShop)", Pos = Vector3.new(144.0, 12.5, 585.6) },
        { Name = "สวนยางพารา (Garden_Rubber)", Pos = Vector3.new(226.0, 22.0, 749.2) },
        { Name = "ร้านอุปกรณ์สวน (FarmShop)", Pos = Vector3.new(130.0, 9.5, 603.0) },
        { Name = "ร้านบ่าววิน (BaoWinShop)", Pos = Vector3.new(96.0, 9.5, 603.0) },
        { Name = "ร้านตัดผม (BarberShop)", Pos = Vector3.new(58.9, 9.5, 603.0) },
        { Name = "ร้านเสื้อผ้า (OutfitShop)", Pos = Vector3.new(73.0, 9.5, 603.0) },
        { Name = "ปั๊มน้ำมันบนบก (LandFuel)", Pos = Vector3.new(-179.0, 9.5, 599.8) },
        { Name = "บุฟเฟ่ต์ซีฟู้ด (SeafoodBuffet)", Pos = Vector3.new(-361.0, 9.5, 581.5) },
        { Name = "อู่เรือ (BoatGarage)", Pos = Vector3.new(-305.0, 5.0, 335.0) },
        { Name = "อู่มอเตอร์ไซค์ (BikeGarage)", Pos = Vector3.new(-330.3, 14.5, 514.0) },
        { Name = "สถานีตำรวจ (PoliceStation)", Pos = Vector3.new(305.0, 9.5, 540.0) },
        { Name = "ตำรวจน้ำ (SeaPoliceStation)", Pos = Vector3.new(526.0, 5.5, 495.0) },
        { Name = "เกาะหินดำน้ำ (SpearDiveRockIsland)", Pos = Vector3.new(230.0, 5.0, -760.0) },
    }

    local Helpers = {}
    local Net = {
        Cache = {},
        FireCooldowns = {},
        TimeoutSec = 3.5,
    }
    local Loops = {
        CurrentCastId = nil,
        BiteReceived = false,
        CastEnded = false,
    }
    local UI = {
        Controls = {},
        LogLabels = {},
        StatusLabel = nil,
        StatsLabel = nil,
    }

    -- ========================================================================
    -- CORE LIFECYCLE & LOGGING
    -- ========================================================================
    function Core.Log(msg)
        local t = os.date("%H:%M:%S")
        local entry = string.format("[%s] %s", t, tostring(msg))
        table.insert(Stats.Logs, 1, entry)
        if #Stats.Logs > Stats.MaxLogs then
            table.remove(Stats.Logs)
        end
        if UI.RefreshLogs then
            pcall(UI.RefreshLogs)
        end
    end

    function Core.SetStatus(text)
        Stats.StatusText = tostring(text)
        if UI.StatusLabel then
            pcall(function()
                UI.StatusLabel.Text = "สถานะ: " .. Stats.StatusText
            end)
        end
    end

    function Core.Connect(signal, fn)
        local conn = signal:Connect(fn)
        table.insert(Core.Connections, conn)
        return conn
    end

    function Core.Loop(interval, fn)
        local th = task.spawn(function()
            while Core.Alive do
                local ok, err = pcall(fn)
                if not ok then
                    Core.Log("LoopErr: " .. tostring(err))
                end
                task.wait(interval)
            end
        end)
        table.insert(Core.Threads, th)
        return th
    end

    function Core.SaveConfig()
        pcall(function()
            if type(writefile) ~= "function" then
                env.__KUY_KONTAI_CFG = HttpService:JSONEncode(Config)
                return
            end
            if type(isfolder) == "function" and type(makefolder) == "function" then
                if not isfolder("kuykuy_hub") then makefolder("kuykuy_hub") end
                if not isfolder("kuykuy_hub/configs") then makefolder("kuykuy_hub/configs") end
            end
            writefile(Core.ConfigPath, HttpService:JSONEncode(Config))
        end)
    end

    function Core.LoadConfig()
        pcall(function()
            local raw = nil
            if type(readfile) == "function" and (type(isfile) ~= "function" or isfile(Core.ConfigPath)) then
                raw = readfile(Core.ConfigPath)
            elseif type(env.__KUY_KONTAI_CFG) == "string" then
                raw = env.__KUY_KONTAI_CFG
            end
            if type(raw) == "string" and #raw > 2 then
                local decoded = HttpService:JSONDecode(raw)
                if type(decoded) == "table" then
                    for k, v in pairs(decoded) do
                        if Config[k] ~= nil and type(v) == type(Config[k]) then
                            Config[k] = v
                        end
                    end
                end
            end
        end)
    end

    function Core.Destroy()
        Core.Alive = false
        Core.Busy = false
        for _, c in ipairs(Core.Connections) do
            pcall(function() c:Disconnect() end)
        end
        table.clear(Core.Connections)
        for _, th in ipairs(Core.Threads) do
            pcall(task.cancel, th)
        end
        table.clear(Core.Threads)
        if Core.Gui then
            pcall(function() Core.Gui:Destroy() end)
            Core.Gui = nil
        end
        if env.__KUY_KONTAI_HUB == Core then
            env.__KUY_KONTAI_HUB = nil
        end
    end

    env.__KUY_KONTAI_HUB = Core
    Core.LoadConfig()

    -- ========================================================================
    -- NETWORK LAYER (S-Tier Timeout Guard 3.5s + Debounce)
    -- ========================================================================
    function Net.GetRemote(name)
        if Net.Cache[name] and Net.Cache[name].Parent then
            return Net.Cache[name]
        end
        local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
        local r = remotesFolder and remotesFolder:FindFirstChild(name)
        if not r then
            r = ReplicatedStorage:FindFirstChild(name, true)
        end
        if r then
            Net.Cache[name] = r
        end
        return r
    end

    function Net.Invoke(name, ...)
        local r = Net.GetRemote(name)
        if not r or not r:IsA("RemoteFunction") then
            return false, "MISSING_REMOTE:" .. tostring(name)
        end
        local args = table.pack(...)
        local done = false
        local okCall, res = false, nil
        task.spawn(function()
            local s, ret = pcall(function()
                return r:InvokeServer(table.unpack(args, 1, args.n))
            end)
            okCall = s
            res = ret
            done = true
        end)
        local t0 = os.clock()
        while not done and (os.clock() - t0) < Net.TimeoutSec do
            if not Core.Alive then
                return false, "DESTROYED"
            end
            task.wait(0.05)
        end
        if not done then
            return false, "TIMEOUT"
        end
        return okCall, res
    end

    function Net.Fire(name, cooldown, ...)
        local now = os.clock()
        local cd = cooldown or 0.25
        if Net.FireCooldowns[name] and (now - Net.FireCooldowns[name]) < cd then
            return false
        end
        local r = Net.GetRemote(name)
        if not r or not (r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent")) then
            return false
        end
        Net.FireCooldowns[name] = now
        local args = table.pack(...)
        local ok = pcall(function()
            r:FireServer(table.unpack(args, 1, args.n))
        end)
        return ok
    end

    -- ========================================================================
    -- HELPERS (Character, Plot, Streaming, Tool Equip, ReelSim Solver)
    -- ========================================================================
    function Helpers.GetRoot()
        local char = LocalPlayer.Character
        if not char then return nil, nil, nil end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        return char, hrp, hum
    end

    function Helpers.IsAlive()
        local _, hrp, hum = Helpers.GetRoot()
        return hrp ~= nil and hum ~= nil and hum.Health > 0
    end

    function Helpers.GetMyPlotPosition()
        local idx = LocalPlayer:GetAttribute("PlotIndex")
        local map = Workspace:FindFirstChild("Map")
        local plots = map and map:FindFirstChild("Plots")
        if plots and idx ~= nil then
            local plot = plots:FindFirstChild("Plot_" .. tostring(idx))
            if plot then
                local cf = plot:GetPivot()
                return cf.Position + Vector3.new(0, 5, 0)
            end
        end
        return nil
    end

    function Helpers.SafeTeleport(targetPos)
        if typeof(targetPos) ~= "Vector3" then return false end
        local _, hrp = Helpers.GetRoot()
        if not hrp then return false end
        local dist = (hrp.Position - targetPos).Magnitude
        if dist > 400 then
            pcall(function()
                LocalPlayer:RequestStreamAroundAsync(targetPos, 2.0)
            end)
        end
        pcall(function()
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(targetPos)
        end)
        return true
    end

    function Helpers.GetAllTools()
        local tools = {}
        local char = LocalPlayer.Character
        if char then
            for _, c in ipairs(char:GetChildren()) do
                if c:IsA("Tool") then table.insert(tools, c) end
            end
        end
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        if bp then
            for _, c in ipairs(bp:GetChildren()) do
                if c:IsA("Tool") then table.insert(tools, c) end
            end
        end
        return tools
    end

    function Helpers.EquipToolByPredicate(pred)
        local char, _, hum = Helpers.GetRoot()
        if not char or not hum then return nil end
        for _, t in ipairs(char:GetChildren()) do
            if t:IsA("Tool") and pred(t) then
                return t
            end
        end
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        if bp then
            for _, t in ipairs(bp:GetChildren()) do
                if t:IsA("Tool") and pred(t) then
                    pcall(function() hum:EquipTool(t) end)
                    task.wait(0.15)
                    return t
                end
            end
        end
        return nil
    end

    function Helpers.EquipFishingRod()
        return Helpers.EquipToolByPredicate(function(t)
            if t:GetAttribute("RodId") ~= nil or t:GetAttribute("FishingRod") ~= nil then
                return true
            end
            local n = string.lower(t.Name)
            return n:find("rod") ~= nil or n:find("เบ็ด") ~= nil or n:find("pole") ~= nil and not n:find("durian")
        end)
    end

    function Helpers.EquipRubberCan()
        return Helpers.EquipToolByPredicate(function(t)
            return t:GetAttribute("HarvestTool") == "Can" or string.lower(t.Name):find("rubber can") ~= nil
        end)
    end

    -- Fishing Zones & Auto-Sail Helpers
    Helpers.FishZoneOrder = { "Current", "OpenSea", "Mangrove", "RockIsland", "Illegal", "DeepSea", "FarDeep" }
    Helpers.FishZones = {
        Current = { Label = "อยู่ที่เดิม (Current)", NeedsBoat = 0 },
        OpenSea = { Label = "ทะเลเปิด (OpenSea)", NeedsBoat = 0, Pos = Vector3.new(-200, 5, -450) },
        Mangrove = { Label = "ป่าชายเลน (Mangrove)", NeedsBoat = 1, Pos = Vector3.new(-700, 5, 760) },
        RockIsland = { Label = "เกาะหิน (RockIsland)", NeedsBoat = 1, Pos = Vector3.new(230, 5, -760) },
        Illegal = { Label = "น่านน้ำหวงห้าม (Illegal)", NeedsBoat = 1, Pos = Vector3.new(-520, 5, -620) },
        DeepSea = { Label = "ทะเลลึก (DeepSea)", NeedsBoat = 2, Pos = Vector3.new(220, 5, -1650) },
        FarDeep = { Label = "ทะเลลึกไกล (FarDeep)", NeedsBoat = 3, Pos = Vector3.new(220, 5, -1950) },
    }

    function Helpers.GetZoneTargetPos(zoneId)
        local info = Helpers.FishZones[zoneId]
        if not info then return nil, nil end
        if zoneId == "RockIsland" then
            local pt = Workspace:FindFirstChild("LabelPoint_RockIsland", true)
            if pt and pt:IsA("BasePart") then
                return Vector3.new(pt.Position.X, 5, pt.Position.Z), info
            end
        elseif zoneId == "Illegal" then
            local part = Workspace:FindFirstChild("Zone_Illegal", true)
            if part and part:IsA("BasePart") then
                return Vector3.new(part.Position.X, 5, part.Position.Z), info
            end
        end
        return info.Pos, info
    end

    function Helpers.IsInFishingZone(pos, zoneId)
        if zoneId == "Current" or not Helpers.FishZones[zoneId] then
            return true
        end
        if typeof(pos) ~= "Vector3" then return false end
        local dxC = pos.X - 220
        local dzC = pos.Z - 1700
        local distCircle = math.sqrt(dxC * dxC + dzC * dzC)
        if zoneId == "FarDeep" then
            return distCircle > 3460
        elseif zoneId == "DeepSea" then
            return distCircle > 3210 and distCircle <= 3440
        elseif zoneId == "OpenSea" then
            local rockPos = Helpers.GetZoneTargetPos("RockIsland") or Vector3.new(230, 5, -760)
            local distRock = (Vector2.new(pos.X, pos.Z) - Vector2.new(rockPos.X, rockPos.Z)).Magnitude
            return pos.Z <= -220 and distCircle <= 3180 and distRock > 185
        end
        local targetPos = Helpers.GetZoneTargetPos(zoneId)
        if not targetPos then return true end
        local radiusMap = { RockIsland = 155, Mangrove = 160, Illegal = 140 }
        local maxDist = radiusMap[zoneId] or 130
        local distXZ = (Vector2.new(pos.X, pos.Z) - Vector2.new(targetPos.X, targetPos.Z)).Magnitude
        return distXZ <= maxDist
    end

    function Helpers.GetBucketCount()
        local attrCount = tonumber(LocalPlayer:GetAttribute("BucketCount")) or 0
        local attrCap = tonumber(LocalPlayer:GetAttribute("BucketCap")) or 6
        local toolCount = 0
        for _, t in ipairs(Helpers.GetAllTools()) do
            if t:GetAttribute("FishBucketItem") == true or string.lower(t.Name):find("bucket") ~= nil then
                local c = tonumber(t:GetAttribute("Count"))
                if c and c > toolCount then
                    toolCount = c
                end
            end
        end
        return math.max(attrCount, toolCount), attrCap
    end

    function Helpers.EquipFishBucket()
        return Helpers.EquipToolByPredicate(function(t)
            return t:GetAttribute("FishBucketItem") == true or string.lower(t.Name):find("bucket") ~= nil
        end)
    end

    function Helpers.GetBoatCrateCount()
        local boat = Helpers.GetMyBoat()
        if not boat then
            return 0, 0, nil
        end
        local count = tonumber(boat:GetAttribute("CrateFish")) or 0
        local cap = tonumber(boat:GetAttribute("CrateCap")) or 8
        return count, cap, boat
    end

    function Helpers.IsAllFishStorageFull()
        local bCount, bCap = Helpers.GetBucketCount()
        if bCap <= 0 or bCount < bCap then
            return false
        end
        local crateCount, crateCap, boat = Helpers.GetBoatCrateCount()
        if boat and crateCap > 0 then
            return crateCount >= crateCap
        end
        return true
    end

    function Helpers.PourBucketToBoat()
        local bCount = Helpers.GetBucketCount()
        if bCount <= 0 then return false end

        local crateCount, crateCap, boat = Helpers.GetBoatCrateCount()
        if not boat or (crateCap > 0 and crateCount >= crateCap) then
            return false
        end

        local _, hrp, hum = Helpers.GetRoot()
        if not hrp or not hum or hum.Health <= 0 then return false end

        local crateObj = boat:FindFirstChild("BoatCrate") or boat:FindFirstChild("BoatCrate1")
        local cratePos = (crateObj and crateObj:IsA("PVInstance")) and crateObj:GetPivot().Position or boat:GetPivot().Position

        if hum.SeatPart then
            pcall(function() hum.Sit = false end)
            task.wait(0.2)
        end

        if (hrp.Position - cratePos).Magnitude > 10 or LocalPlayer:GetAttribute("BucketPourTarget") ~= "crate" then
            Core.SetStatus("กำลังเดินไปเทปลาลงถังเรือ...")
            Helpers.SafeTeleport(cratePos + Vector3.new(0, 2.5, 0))
            task.wait(0.25)
        end

        Helpers.EquipFishBucket()
        local tWait = os.clock()
        while Core.Alive and LocalPlayer:GetAttribute("BucketPourTarget") ~= "crate" and (os.clock() - tWait) < 0.8 do
            task.wait(0.1)
        end

        local okPour, resPour = Net.Invoke("FishBucket", "Pour")
        task.wait(0.25)
        local afterCount = Helpers.GetBucketCount()
        local afterCrate, afterCap = Helpers.GetBoatCrateCount()
        if (okPour and type(resPour) == "table" and resPour.ok) or afterCount < bCount then
            Core.Log(string.format("เทปลาลงถังเรือสำเร็จ (เรือ %d/%d)", afterCrate, afterCap))
            return true
        end
        return false
    end

    function Helpers.PutHeldFishInBucket(waitForFish)
        local char = LocalPlayer.Character
        if not char then return false end
        local held = char:FindFirstChild("HeldFish")
        if not held and waitForFish then
            local t0 = os.clock()
            while Core.Alive and not held and (os.clock() - t0) < 1.3 do
                task.wait(0.1)
                char = LocalPlayer.Character
                held = char and char:FindFirstChild("HeldFish") or nil
            end
        end
        if not held then
            local bCount, bCap = Helpers.GetBucketCount()
            if bCap > 0 and bCount >= bCap then
                return Helpers.PourBucketToBoat()
            end
            return false
        end

        local bCount, bCap = Helpers.GetBucketCount()
        if held:GetAttribute("BucketOk") ~= false then
            if bCap > 0 and bCount >= bCap then
                Helpers.PourBucketToBoat()
                bCount, bCap = Helpers.GetBucketCount()
            end

            if bCount < bCap then
                local okPut, resPut = Net.Invoke("FishBucket", "Put")
                if okPut and type(resPut) == "table" and resPut.ok then
                    task.wait(0.15)
                    local nowCount, nowCap = Helpers.GetBucketCount()
                    local shownCount = math.max(nowCount, math.min(bCount + 1, bCap))
                    Core.Log(string.format("เก็บปลาลงถังสำเร็จ (%d/%d)", shownCount, nowCap))
                    if nowCap > 0 and shownCount >= nowCap then
                        Helpers.PourBucketToBoat()
                    end
                    return true
                end
            end
        end

        char = LocalPlayer.Character
        if char and char:FindFirstChild("HeldFish") then
            local okCrate, resCrate = Net.Invoke("BoatCrate", "Put")
            if okCrate and type(resCrate) == "table" and resCrate.ok then
                Core.Log("เก็บปลาใหญ่ลงลังเรือสำเร็จ")
                return true
            end
        end
        return false
    end

    function Helpers.SellAllFish(forceMarket)
        local char, hrp, hum = Helpers.GetRoot()
        if not char or not hrp or not hum or hum.Health <= 0 then return false end

        local bCountBefore = Helpers.GetBucketCount()
        local crateBefore, _, boat = Helpers.GetBoatCrateCount()
        local hasHeld = char:FindFirstChild("HeldFish") ~= nil
        local carryingCrate = LocalPlayer:GetAttribute("Carrying") == "FishCrate" or LocalPlayer:GetAttribute("CrateInArms") == true
        local crabCount = tonumber(LocalPlayer:GetAttribute("CrabBagCount")) or 0

        if bCountBefore <= 0 and crateBefore <= 0 and not hasHeld and not carryingCrate and crabCount <= 0 then
            Core.Log("ไม่มีปลา/ลังปลาให้ขาย (ไม่ไปร้านตัวเปล่า)")
            return false
        end

        -- หาตำแหน่งจอดเรือ (BoatSellPoint) และ NPC ร้านขายปลา (NPC_fish_buyer)
        local boatDockPos = Vector3.new(-39.6, 3.0, -30.0)
        local marketPos = Vector3.new(-20.65, 6.19, -28.55)
        local map = Workspace:FindFirstChild("Map")
        local village = map and map:FindFirstChild("Village")
        local fm = village and village:FindFirstChild("FishMarket")
        local anchor = fm and fm:FindFirstChild("Anchor")
        local bsp = anchor and anchor:FindFirstChild("BoatSellPoint")
        if bsp and bsp:IsA("Attachment") then
            boatDockPos = bsp.WorldPosition
        end
        local roleNPCs = Workspace:FindFirstChild("RoleNPCs")
        local npcMain = roleNPCs and roleNPCs:FindFirstChild("NPC_fish_buyer")
        local npcRoot = npcMain and npcMain:FindFirstChild("HumanoidRootPart")
        if npcRoot and npcRoot:IsA("BasePart") then
            marketPos = npcRoot.Position + Vector3.new(0, 0.5, 3)
        end

        -- 1. ขับเรือมาจอดใกล้ร้านค้าก่อน (หากมีเรือและยังอยู่ห่างจากร้าน)
        if boat and not carryingCrate then
            local boatPos = boat:GetPivot().Position
            local dx = boatDockPos.X - boatPos.X
            local dz = boatDockPos.Z - boatPos.Z
            local distBoat = math.sqrt(dx * dx + dz * dz)
            if distBoat > 45 then
                local sailed = Helpers.SailBoatToPos(boatDockPos, "ตลาดปลา (FishMarket)", 20, function()
                    return Core.Alive
                end)
                if not sailed then
                    Core.Log("ขับเรือไปใกล้ตลาดปลาไม่สำเร็จ ยกเลิกการขายรอบนี้")
                    return false
                end
                task.wait(0.3)
            end
        end

        char, hrp, hum = Helpers.GetRoot()
        if not char or not hrp or not hum or hum.Health <= 0 then return false end
        if hum.SeatPart then
            pcall(function() hum.Sit = false end)
            task.wait(0.25)
        end

        -- 2. ยกลังปลาจากเรือเมื่อเรือจอดใกล้ร้านแล้ว (หยุดความเร็วเรือ + ลองซ้ำหาก TOO_FAR/TOO_FAST)
        crateBefore, _, boat = Helpers.GetBoatCrateCount()
        carryingCrate = LocalPlayer:GetAttribute("Carrying") == "FishCrate" or LocalPlayer:GetAttribute("CrateInArms") == true
        if boat and crateBefore > 0 and not carryingCrate then
            pcall(function() hum:UnequipTools() end)
            task.wait(0.15)
            for _, part in ipairs(boat:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.AssemblyLinearVelocity = Vector3.zero
                    part.AssemblyAngularVelocity = Vector3.zero
                end
            end

            local crateObj = boat:FindFirstChild("BoatCrate") or boat:FindFirstChild("BoatCrate1")
            local crateIndex = (crateObj and tonumber(crateObj:GetAttribute("CrateIndex"))) or 1
            Core.SetStatus("กำลังยกลังปลาจากเรือ...")

            for liftTry = 1, 3 do
                if not Core.Alive then break end
                local curCratePos = (crateObj and crateObj:IsA("PVInstance")) and crateObj:GetPivot().Position or boat:GetPivot().Position
                if (hrp.Position - curCratePos).Magnitude > 5 or liftTry > 1 then
                    Helpers.SafeTeleport(curCratePos + Vector3.new(0, 2.0, 0))
                    task.wait(0.35)
                end

                local okLift, resLift = Net.Invoke("BoatCrate", "Lift", crateIndex)
                task.wait(0.45)
                carryingCrate = LocalPlayer:GetAttribute("Carrying") == "FishCrate" or (tonumber(LocalPlayer:GetAttribute("CrateFromBoat")) or 0) > 0
                if (okLift and type(resLift) == "table" and resLift.ok) or carryingCrate then
                    Core.Log(string.format("ยกลังปลาจากเรือสำเร็จ (%d ตัว)", crateBefore))
                    break
                end

                local errKey = type(resLift) == "table" and (resLift.key or resLift.err) or resLift
                Core.Log(string.format("ยกลังปลาจากเรือไม่สำเร็จ (รอบ %d): %s", liftTry, tostring(errKey)))
                if tostring(errKey) == "TOO_FAST" then
                    task.wait(1.6)
                else
                    task.wait(0.4)
                end
            end
        end

        -- 3. ขึ้นท่าไปหน้าร้าน NPC_fish_buyer (ระยะสั้น) และรอพ้น Shield.GATE_SECONDS
        local didTeleport = false
        if forceMarket or (hrp.Position - marketPos).Magnitude > 8 then
            Core.SetStatus("กำลังแบกลังปลาไปหน้าร้าน...")
            Helpers.SafeTeleport(marketPos)
            didTeleport = true
        end

        if didTeleport then
            Core.SetStatus("รอระบบร้านพร้อมขาย (3.8s)...")
            local tGate = os.clock()
            while Core.Alive and (os.clock() - tGate) < 3.8 do
                task.wait(0.1)
            end
        else
            task.wait(0.4)
        end

        -- 4. ยิงคำสั่งขายและรับเงิน พร้อมตรวจซ้ำจนสำเร็จ (สูงสุด 3 รอบ)
        local soldAny = false
        for attempt = 1, 3 do
            if not Core.Alive then break end

            local okQ, resQ = Net.Invoke("FishFlow", "SellQuote")
            if okQ and type(resQ) == "table" and resQ.ok and type(resQ.data) == "table" and type(resQ.data.sources) == "table" then
                local fishIds = {}
                local crabKeys = {}
                for _, src in ipairs(resQ.data.sources) do
                    if type(src) == "table" and type(src.items) == "table" then
                        for _, item in ipairs(src.items) do
                            if src.kind == "crab" and item.key ~= nil then
                                table.insert(crabKeys, item.key)
                            elseif item.id ~= nil then
                                table.insert(fishIds, item.id)
                            end
                        end
                    end
                end
                if #fishIds > 0 or #crabKeys > 0 then
                    local okAll, resAll = Net.Invoke("FishFlow", "SellAll", fishIds, crabKeys)
                    if okAll and type(resAll) == "table" and resAll.ok then
                        soldAny = true
                        Stats.FishSold = Stats.FishSold + #fishIds
                        Core.Log(string.format("ขายปลาทั้งหมดที่ร้านสำเร็จ (%d ตัว)", #fishIds))
                    else
                        local errAll = type(resAll) == "table" and (resAll.key or resAll.err) or resAll
                        Core.Log("FishFlow SellAll ไม่ผ่าน: " .. tostring(errAll))
                        if tostring(errAll) == "TOO_FAST" then
                            task.wait(1.5)
                        end
                    end
                end
            else
                Core.Log("FishFlow SellQuote ไม่ผ่าน: " .. tostring(type(resQ) == "table" and (resQ.key or resQ.err) or resQ))
            end

            if LocalPlayer:GetAttribute("CrateInArms") == true or LocalPlayer:GetAttribute("Carrying") == "FishCrate" then
                local mode = (tonumber(LocalPlayer:GetAttribute("CrateFromBoat")) or 0) > 0 and "boat" or nil
                local okS, resS = Net.Invoke("CounterSale", "Start", mode)
                if okS and type(resS) == "table" and resS.ok then
                    task.wait(0.9)
                    local okC, resC = Net.Invoke("CounterSale", "Confirm")
                    if okC and type(resC) == "table" and resC.ok then
                        soldAny = true
                        Stats.FishSold = Stats.FishSold + math.max(crateBefore, 1)
                        Core.Log("ขายปลาในลังที่แบกสำเร็จ (CounterSale)")
                    else
                        Core.Log("CounterSale Confirm ไม่ผ่าน: " .. tostring(type(resC) == "table" and (resC.key or resC.err) or resC))
                    end
                else
                    Core.Log("CounterSale Start ไม่ผ่าน: " .. tostring(type(resS) == "table" and (resS.key or resS.err) or resS))
                end
            end

            if Helpers.GetBucketCount() > 0 then
                local bNow = Helpers.GetBucketCount()
                local okB, resB = Net.Invoke("FishBucket", "Sell")
                if okB and type(resB) == "table" and resB.ok then
                    soldAny = true
                    Stats.FishSold = Stats.FishSold + bNow
                    Core.Log("ขายปลาในถังสำเร็จ (FishBucket Sell)")
                else
                    Core.Log("FishBucket Sell ไม่ผ่าน: " .. tostring(type(resB) == "table" and (resB.key or resB.err) or resB))
                end
            end

            char = LocalPlayer.Character
            local held = char and char:FindFirstChild("HeldFish") or nil
            if held then
                local fishId = held:GetAttribute("FishId") or held:GetAttribute("Id") or held:GetAttribute("UID")
                if not fishId then
                    local okSt, resSt = Net.Invoke("GetState")
                    if okSt and type(resSt) == "table" and type(resSt.data) == "table" and type(resSt.data.held) == "table" then
                        fishId = resSt.data.held.id
                    end
                end
                if fishId then
                    local okH, resH = Net.Invoke("SellFish", fishId)
                    if okH and type(resH) == "table" and resH.ok then
                        soldAny = true
                        Stats.FishSold = Stats.FishSold + 1
                        Core.Log("ขายปลาในมือสำเร็จ (SellFish)")
                    end
                end
            end

            if (tonumber(LocalPlayer:GetAttribute("CrabBagCount")) or 0) > 0 then
                local okT, resT = Net.Invoke("TrapSellBag")
                if okT and type(resT) == "table" and resT.ok then
                    soldAny = true
                    Core.Log("ขายปูในถุงสำเร็จ (TrapSellBag)")
                end
            end

            task.wait(0.35)
            local remBucket = Helpers.GetBucketCount()
            local remCrate = Helpers.GetBoatCrateCount()
            local stillCarrying = LocalPlayer:GetAttribute("Carrying") == "FishCrate" or LocalPlayer:GetAttribute("CrateInArms") == true
            if remBucket <= 0 and remCrate <= 0 and not stillCarrying then
                Core.Log("ยืนยันการขายและรับเงินครบทั้งหมดแล้ว")
                return true
            end
            if attempt < 3 then
                Core.SetStatus(string.format("ยังขายไม่ครบ (ถัง %d / เรือ %d) ลองขายซ้ำรอบ %d...", remBucket, remCrate, attempt + 1))
                task.wait(1.0)
            end
        end

        return soldAny and not Helpers.IsAllFishStorageFull()
    end

    function Helpers.GetMyBoat()
        local vehicles = Workspace:FindFirstChild("Vehicles")
        if not vehicles then return nil end
        local direct = vehicles:FindFirstChild("Boat_" .. tostring(LocalPlayer.UserId))
        if direct and direct:IsA("Model") then
            return direct
        end
        for _, v in ipairs(vehicles:GetChildren()) do
            if v:IsA("Model") and v:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                local vType = tostring(v:GetAttribute("VehicleType") or "")
                if vType ~= "Motorbike" and v:FindFirstChild("DriverSeat", true) then
                    return v
                end
            end
        end
        return nil
    end

    function Helpers.SailBoatToPos(targetPos, label, stopDist, checkContinue)
        local _, hrp, hum = Helpers.GetRoot()
        if not hrp or not hum or hum.Health <= 0 then return false end
        local shouldContinue = checkContinue or function() return Core.Alive end
        local arrivalDist = tonumber(stopDist) or 25

        local boat = Helpers.GetMyBoat()
        if not boat then
            Core.SetStatus("กำลังเรียกเรือ (CallBoat)...")
            Net.Invoke("CallBoat")
            local tWait = os.clock()
            while Core.Alive and shouldContinue() and not boat and (os.clock() - tWait) < 3.5 do
                task.wait(0.25)
                boat = Helpers.GetMyBoat()
            end
        end
        if not boat then
            Core.Log("ไม่พบเรือของคุณ กรุณาเรียกเรือหรือตรวจอู่เรือ")
            return false
        end

        local driverSeat = boat:FindFirstChild("DriverSeat", true)
        local boatRoot = boat.PrimaryPart or boat:FindFirstChild("Root") or driverSeat
        if not driverSeat or not boatRoot then
            Core.Log("ไม่พบที่นั่งคนขับเรือ (DriverSeat)")
            return false
        end

        if hum.SeatPart ~= driverSeat then
            Core.SetStatus("กำลังขึ้นเรือ...")
            Helpers.SafeTeleport(driverSeat.Position + Vector3.new(0, 3.5, 0))
            task.wait(0.25)
            Net.Invoke("VehicleMount", driverSeat, "Drive")
            local tMount = os.clock()
            while Core.Alive and shouldContinue() and hum.SeatPart ~= driverSeat and (os.clock() - tMount) < 2.2 do
                task.wait(0.1)
            end
            if hum.SeatPart ~= driverSeat and type(fireproximityprompt) == "function" then
                local prompt = driverSeat:FindFirstChild("VehicleMountPrompt")
                if prompt and prompt:IsA("ProximityPrompt") then
                    pcall(fireproximityprompt, prompt)
                    task.wait(0.6)
                end
            end
            if hum.SeatPart ~= driverSeat then
                Core.Log("ขึ้นขับเรือไม่สำเร็จ")
                return false
            end
        end

        if boat:GetAttribute("MooredAt") ~= nil and type(fireproximityprompt) == "function" then
            local untieAtt = boat:FindFirstChild("UntiePrompt", true)
            local untiePrompt = untieAtt and untieAtt:FindFirstChildOfClass("ProximityPrompt")
            if untiePrompt then
                pcall(fireproximityprompt, untiePrompt)
                task.wait(0.2)
            end
        end

        Core.SetStatus("กำลังขับเรือไป " .. tostring(label or "เป้าหมาย") .. "...")
        local sailStart = os.clock()
        local lastStream = 0
        local arrived = false
        while Core.Alive and shouldContinue() and boat.Parent and boatRoot.Parent and hum.Health > 0 and (os.clock() - sailStart) < 45 do
            local cur = boat:GetPivot().Position
            local dx = targetPos.X - cur.X
            local dz = targetPos.Z - cur.Z
            local dist = math.sqrt(dx * dx + dz * dz)
            if dist <= arrivalDist then
                arrived = true
                break
            end
            if dist > 400 and (os.clock() - lastStream) > 2.5 then
                lastStream = os.clock()
                pcall(function()
                    LocalPlayer:RequestStreamAroundAsync(targetPos, 1.0)
                end)
            end
            local dt = task.wait(0.05)
            local stepDist = math.min(dist, 120 * dt)
            local nx = cur.X + (dx / dist) * stepDist
            local nz = cur.Z + (dz / dist) * stepDist
            local ny = math.max(cur.Y, 0.5)
            local lookCf = CFrame.lookAt(Vector3.new(nx, ny, nz), Vector3.new(nx + dx, ny, nz + dz))
            pcall(function()
                boat:PivotTo(lookCf)
                boatRoot.AssemblyLinearVelocity = Vector3.zero
                boatRoot.AssemblyAngularVelocity = Vector3.zero
            end)
        end

        if not boat or not boat.Parent then
            return false
        end
        pcall(function()
            if boatRoot and boatRoot.Parent then
                boatRoot.AssemblyLinearVelocity = Vector3.zero
                boatRoot.AssemblyAngularVelocity = Vector3.zero
            end
        end)

        pcall(function() hum.Sit = false end)
        local tExit = os.clock()
        while hum.SeatPart ~= nil and (os.clock() - tExit) < 1.5 do
            pcall(function()
                hum.Sit = false
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
            end)
            task.wait(0.1)
        end
        task.wait(0.2)

        local standAnchor = (driverSeat and driverSeat.Parent) and driverSeat.Position or boat:GetPivot().Position
        Helpers.SafeTeleport(standAnchor + Vector3.new(0, 3.2, 0))
        task.wait(0.3)

        return arrived
    end

    function Helpers.SailToFishingZone(zoneId)
        if zoneId == "Current" or not Helpers.FishZones[zoneId] then
            return true
        end
        local _, hrp, hum = Helpers.GetRoot()
        if not hrp or not hum or hum.Health <= 0 then return false end

        local targetPos, info = Helpers.GetZoneTargetPos(zoneId)
        if not targetPos or not info then return true end

        if Helpers.IsInFishingZone(hrp.Position, zoneId) then
            if hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
                local seatPos = hum.SeatPart.Position
                pcall(function() hum.Sit = false end)
                local tStand = os.clock()
                while hum.SeatPart ~= nil and (os.clock() - tStand) < 1.2 do
                    pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
                    task.wait(0.1)
                end
                Helpers.SafeTeleport(seatPos + Vector3.new(0, 3.2, 0))
                task.wait(0.2)
            end
            return true
        end

        local boat = Helpers.GetMyBoat()
        if boat then
            local boatLv = tonumber(boat:GetAttribute("BoatLevel")) or 1
            if info.NeedsBoat > boatLv then
                Core.Log(string.format("เรือ Lv.%d ไม่พอสำหรับ %s (ต้องการ Lv.%d)", boatLv, info.Label, info.NeedsBoat))
                return false
            end
        end

        local sailed = Helpers.SailBoatToPos(targetPos, info.Label, 25, function()
            return Core.Alive and Config.AutoFish
        end)
        if not sailed then
            return false
        end

        local _, newHrp = Helpers.GetRoot()
        if newHrp and Helpers.IsInFishingZone(newHrp.Position, zoneId) then
            Core.Log("ขับเรือถึงเขต " .. info.Label .. " พร้อมตกปลา")
            return true
        end
        return false
    end

    -- Deterministic ReelSim Replay Solver (Pre-computed Trajectory + MPC Lookahead + Replay Verify)
    function Helpers.SolveReelSim(params)
        if type(params) ~= "table" then
            return false, {}, 0, false
        end
        local okReq, ReelSim = pcall(function()
            return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ReelSim"))
        end)
        if not okReq or type(ReelSim) ~= "table" or type(ReelSim.new) ~= "function" then
            return true, { 1 }, 60, false
        end

        local STEP = tonumber(ReelSim.STEP) or (1 / 60)
        local ACCEL = tonumber(ReelSim.ACCEL) or 2.6
        local DAMPING = tonumber(ReelSim.DAMPING) or 0.92
        local TOLERANCE = tonumber(ReelSim.TOLERANCE) or 0.04
        local maxToggles = tonumber(ReelSim.MAX_TOGGLES) or 1500
        local maxSteps = type(ReelSim.maxSteps) == "function"
            and ReelSim.maxSteps(params)
            or math.ceil((tonumber(params.timeout) or 60) / STEP)
        maxSteps = math.clamp(maxSteps, 60, 7200)

        local isV2 = params.v2 == true
        local defaultZone = tonumber(params.zoneSize) or 0.2

        -- 1. Pre-compute deterministic fish trajectory (independent of player holding input)
        local trajShown = table.create(maxSteps)
        local trajZs = table.create(maxSteps)
        local trajLen = 0
        do
            local probe = ReelSim.new(params)
            for i = 1, maxSteps do
                ReelSim.step(probe, false)
                trajShown[i] = isV2 and probe.shown or probe.fishPos
                trajZs[i] = isV2 and (probe.zs or defaultZone) or defaultZone
                trajLen = i
                if probe.broken then
                    break
                end
            end
        end

        if trajLen == 0 then
            return false, {}, 0, true
        end

        local winTarget = 1 - TOLERANCE + 0.005
        local loseTarget = -TOLERANCE

        local function evalRollout(zPos, zVel, startIdx, firstHold, horizon)
            local score = 0
            local endIdx = math.min(startIdx + horizon - 1, trajLen)
            for idx = startIdx, endIdx do
                local zs = trajZs[idx]
                local target = trajShown[idx]
                local act
                if idx == startIdx then
                    act = firstHold
                else
                    local center = zPos + zs * 0.5
                    act = (center + zVel * 0.12) < target
                end

                zVel = (zVel + (act and ACCEL or -ACCEL) * STEP) * DAMPING
                zPos = zPos + zVel * STEP
                if zPos < 0 then
                    zPos = 0
                    zVel = 0
                elseif zPos > 1 - zs then
                    zPos = 1 - zs
                    zVel = 0
                end

                local inside = (target >= zPos) and (target <= zPos + zs)
                local dist = target - (zPos + zs * 0.5)
                score = score + (inside and 1.0 or 0.0) - (dist * dist * 4.0)
            end
            return score
        end

        local function runPass(horizon, togglePenalty)
            local sim = ReelSim.new(params)
            local toggles = {}
            local holding = false

            while sim.steps < trajLen do
                local nextIdx = sim.steps + 1
                local scoreTrue = evalRollout(sim.zonePos, sim.zoneVel, nextIdx, true, horizon)
                local scoreFalse = evalRollout(sim.zonePos, sim.zoneVel, nextIdx, false, horizon)

                if holding then
                    scoreFalse = scoreFalse - togglePenalty
                else
                    scoreTrue = scoreTrue - togglePenalty
                end

                local wantHold = scoreTrue > scoreFalse
                if wantHold ~= holding and #toggles < maxToggles then
                    holding = wantHold
                    table.insert(toggles, sim.steps)
                end

                ReelSim.step(sim, holding)

                if sim.broken then
                    return false, toggles, sim.steps, true
                elseif sim.progress >= winTarget then
                    return true, toggles, sim.steps, false
                elseif sim.progress <= loseTarget then
                    return false, toggles, sim.steps, false
                end
            end

            return sim.progress >= (1 - TOLERANCE), toggles, sim.steps, sim.broken == true
        end

        -- 2. Run MPC passes & verify with ReelSim.replay before returning
        local passes = {
            { 8, 0.002 },
            { 12, 0.001 },
            { 6, 0.0002 },
            { 4, 0 },
        }

        local bestToggles, bestSteps, bestBroken = {}, 0, false
        for _, cfg in ipairs(passes) do
            local won, toggles, steps, broken = runPass(cfg[1], cfg[2])
            if won then
                local traceOk = type(ReelSim.validTrace) ~= "function" or ReelSim.validTrace(toggles, steps)
                if traceOk and type(ReelSim.replay) == "function" then
                    local repWon, repSteps = ReelSim.replay(params, toggles, steps)
                    if repWon then
                        return true, toggles, repSteps or steps, false
                    end
                elseif traceOk then
                    return true, toggles, steps, false
                end
            end
            if steps > bestSteps then
                bestToggles, bestSteps, bestBroken = toggles, steps, broken
            end
        end

        return false, bestToggles, bestSteps, bestBroken
    end

    -- ========================================================================
    -- FISHING EVENT LISTENER
    -- ========================================================================
    local fishingEvent = Net.GetRemote("FishingEvent")
    if fishingEvent and fishingEvent:IsA("RemoteEvent") then
        Core.Connect(fishingEvent.OnClientEvent, function(evName, payload)
            if not Core.Alive then return end
            local data = type(payload) == "table" and payload or {}
            if evName == "Bite" and Loops.CurrentCastId ~= nil and data.castId == Loops.CurrentCastId then
                Loops.BiteReceived = true
            elseif (evName == "Lost" or evName == "Ended") and Loops.CurrentCastId ~= nil and data.castId == Loops.CurrentCastId then
                Loops.CastEnded = true
            elseif evName == "Caught" and type(data.fish) == "table" then
                Stats.FishCaught = Stats.FishCaught + 1
                if data.fish.illegal and data.fish.id ~= nil then
                    task.spawn(function()
                        local choice = Config.IllegalMode == "Keep" and "Keep" or "Release"
                        Net.Invoke("IllegalChoice", data.fish.id, choice)
                        Core.Log("ปลาผิดกฎหมาย -> " .. choice)
                    end)
                end
            end
        end)
    end

    -- ========================================================================
    -- AUTOMATION LOOPS
    -- ========================================================================
    -- 1. Auto Fish Loop
    Core.Loop(0.35, function()
        if not Config.AutoFish or Core.Busy or not Helpers.IsAlive() then return end
        local _, hrp = Helpers.GetRoot()
        if not hrp then return end

        Core.Busy = true
        local okRun, errRun = pcall(function()
            if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HeldFish") then
                if Config.AutoPutBucket then
                    Helpers.PutHeldFishInBucket(false)
                end
            end
            if Config.AutoSellFish and (Helpers.IsAllFishStorageFull() or LocalPlayer:GetAttribute("Carrying") == "FishCrate" or (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HeldFish") ~= nil)) then
                local soldOk = Helpers.SellAllFish(true)
                if not soldOk and Helpers.IsAllFishStorageFull() then
                    task.wait(1.5)
                    return
                end
            end

            if Config.FishZone and Config.FishZone ~= "Current" then
                if not Helpers.SailToFishingZone(Config.FishZone) then
                    task.wait(1.5)
                    return
                end
            end

            Helpers.EquipFishingRod()
            Loops.BiteReceived = false
            Loops.CastEnded = false
            Loops.CurrentCastId = nil

            local aimDir = hrp.CFrame.LookVector
            local power = math.clamp(tonumber(Config.CastPower) or 0.85, 0.1, 1.0)
            Core.SetStatus("กำลังเหวี่ยงเบ็ด...")
            local okCast, resCast = Net.Invoke("CastLine", power, aimDir)
            if not okCast or type(resCast) ~= "table" or not resCast.ok or type(resCast.args) ~= "table" then
                Core.Log("เหวี่ยงเบ็ดไม่ผ่าน: " .. tostring(type(resCast) == "table" and (resCast.key or resCast.err) or resCast))
                task.wait(0.9)
                return
            end

            local castId = resCast.args.castId
            Loops.CurrentCastId = castId
            Core.SetStatus("รอปลากินเบ็ด...")

            local waitStart = os.clock()
            while Core.Alive and Config.AutoFish and not Loops.BiteReceived and not Loops.CastEnded and (os.clock() - waitStart) < 20 do
                task.wait(0.08)
            end

            if not Loops.BiteReceived or not Core.Alive or not Config.AutoFish then
                if not Loops.CastEnded then
                    Net.Invoke("CancelCast")
                end
                Loops.CurrentCastId = nil
                return
            end

            Core.SetStatus("ปลากินเบ็ด! กำลังวัดเบ็ด...")
            local okHook, resHook = Net.Invoke("HookFish", castId)
            if not okHook or type(resHook) ~= "table" or not resHook.ok or type(resHook.args) ~= "table" or type(resHook.args.params) ~= "table" then
                Loops.CurrentCastId = nil
                return
            end

            local won, toggles, steps, isBroken = Helpers.SolveReelSim(resHook.args.params)
            if Config.LegitReelDelay then
                local waitSec = math.clamp(steps * (1 / 60), 0.9, 5.0)
                Core.SetStatus(string.format("กำลังเย่อปลา (%.1fs)...", waitSec))
                local t0 = os.clock()
                while Core.Alive and Config.AutoFish and (os.clock() - t0) < waitSec do
                    task.wait(0.1)
                end
            else
                task.wait(0.25)
            end

            local okRes, resMini = Net.Invoke("MinigameResult", castId, won, toggles, steps)
            Loops.CurrentCastId = nil
            if okRes and type(resMini) == "table" and resMini.ok then
                if won then
                    Core.Log(string.format("ตกปลาสำเร็จ (steps=%d, toggles=%d)", steps, #toggles))
                elseif isBroken then
                    Core.Log(string.format("สายเบ็ดขาด: ปลาเกินพลังเบ็ด (steps=%d)", steps))
                else
                    Core.Log(string.format("ปลาหลุด (steps=%d, toggles=%d)", steps, #toggles))
                end
            else
                Core.Log("ผลมินิเกม: " .. tostring(type(resMini) == "table" and (resMini.key or resMini.err) or resMini))
            end

            if Config.AutoPutBucket then
                Helpers.PutHeldFishInBucket(true)
            end
            if Config.AutoSellFish and Helpers.IsAllFishStorageFull() then
                Helpers.SellAllFish(true)
            end
        end)
        Core.Busy = false
        if not okRun then
            Core.Log("AutoFishErr: " .. tostring(errRun))
        end
    end)

    -- 2. Auto Sell Fish / Bucket / Load Loop (Anti-Spam Pre-Check)
    Core.Loop(3.5, function()
        if Core.Busy or not Helpers.IsAlive() then return end
        local bCount, bCap = Helpers.GetBucketCount()
        local crateCount, crateCap, boat = Helpers.GetBoatCrateCount()
        local hasHeld = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HeldFish") ~= nil

        if Config.AutoPutBucket and bCap > 0 and bCount >= bCap and boat and crateCap > 0 and crateCount < crateCap then
            Core.Busy = true
            local okPour, errPour = pcall(function()
                Helpers.PourBucketToBoat()
            end)
            Core.Busy = false
            if not okPour then
                Core.Log("AutoPourErr: " .. tostring(errPour))
            end
            return
        end

        if not Config.AutoSellFish then return end
        local allFull = Helpers.IsAllFishStorageFull()
        if not allFull and not (not Config.AutoFish and (bCount > 0 or crateCount > 0 or hasHeld)) then
            return
        end

        Core.Busy = true
        local okSell, errSell = pcall(function()
            Helpers.SellAllFish(true)
        end)
        Core.Busy = false
        if not okSell then
            Core.Log("AutoSellErr: " .. tostring(errSell))
        end
    end)

    -- 3. Auto Pickup Dropped Fruit Loop
    Core.Loop(0.8, function()
        if not Config.AutoPickupFruit or Core.Busy or not Helpers.IsAlive() then return end
        local folder = Workspace:FindFirstChild("OrchardDropped")
        if not folder then return end
        local items = folder:GetChildren()
        if #items == 0 then return end

        local _, hrp = Helpers.GetRoot()
        if not hrp then return end

        local nearest, bestDist = nil, math.huge
        for _, m in ipairs(items) do
            local pos = nil
            if m:IsA("Model") then
                pos = m:GetPivot().Position
            elseif m:IsA("BasePart") then
                pos = m.Position
            end
            if pos then
                local d = (hrp.Position - pos).Magnitude
                if d < bestDist then
                    bestDist = d
                    nearest = m
                end
            end
        end

        if not nearest then return end
        Core.Busy = true
        pcall(function()
            local pos = nearest:IsA("Model") and nearest:GetPivot().Position or nearest.Position
            Core.SetStatus("เก็บผลไม้: " .. nearest.Name)
            Helpers.SafeTeleport(pos + Vector3.new(0, 3, 0))
            task.wait(0.18)
            local okPick, resPick = Net.Invoke("PickUpFruit", nearest.Name)
            if okPick and type(resPick) == "table" and resPick.ok then
                Stats.FruitsPicked = Stats.FruitsPicked + 1
                Core.Log("เก็บผลไม้สำเร็จ: " .. nearest.Name)
                task.wait(0.15)
                Net.Invoke("PutInBasket")
            end
        end)
        Core.Busy = false
    end)

    -- 4. Auto Tap Rubber Cups Loop
    Core.Loop(1.0, function()
        if not Config.AutoRubberCups or Core.Busy or not Helpers.IsAlive() then return end
        local folder = Workspace:FindFirstChild("OrchardFruit")
        if not folder then return end

        local _, hrp = Helpers.GetRoot()
        if not hrp then return end

        local targetModel, targetPos, bestDist = nil, nil, math.huge
        for _, m in ipairs(folder:GetChildren()) do
            local promptSpot = m:FindFirstChild("PromptSpot")
            local prompt = promptSpot and promptSpot:FindFirstChild("LatexPrompt")
            if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled then
                local pPos = promptSpot:IsA("BasePart") and promptSpot.Position or m:GetPivot().Position
                local d = (hrp.Position - pPos).Magnitude
                if d < bestDist then
                    bestDist = d
                    targetModel = m
                    targetPos = pPos
                end
            end
        end

        if not targetModel or not targetPos then return end

        Core.Busy = true
        pcall(function()
            local can = Helpers.EquipRubberCan()
            if not can then
                Core.SetStatus("ไม่พบถังยาง (Rubber Can)")
                return
            end
            Core.SetStatus("เคาะยางก้อน: " .. targetModel.Name)
            Helpers.SafeTeleport(targetPos + Vector3.new(0, 2.5, 2.5))
            task.wait(0.2)
            local okStart, resStart = Net.Invoke("StartCut", targetModel.Name)
            if okStart and type(resStart) == "table" and resStart.ok then
                task.wait(1.1)
                local okFin, resFin = Net.Invoke("FinishCut", targetModel.Name)
                if okFin and type(resFin) == "table" and resFin.ok then
                    Stats.RubberTapped = Stats.RubberTapped + 1
                    Core.Log("เคาะยางก้อนสำเร็จ: " .. targetModel.Name)
                end
            end
        end)
        Core.Busy = false
    end)

    -- 5. Auto Sell Fruit Loop
    Core.Loop(6.0, function()
        if not Config.AutoSellFruit or not Helpers.IsAlive() then return end
        local ok, res = Net.Invoke("SellFruit")
        if ok and type(res) == "table" and res.ok then
            Core.Log("ขายผลไม้/ยางสำเร็จ")
        end
    end)

    -- 6. Auto Upgrade Raft & Daily Claim (Anti-Spam Pre-Check)
    Core.Loop(5.0, function()
        if Config.AutoUpgradeRaft and LocalPlayer:GetAttribute("RaftUpgradeReady") == true then
            local ok, res = Net.Invoke("UpgradeRaft")
            if ok and type(res) == "table" and res.ok then
                Stats.RaftUpgrades = Stats.RaftUpgrades + 1
                Core.Log("อัปเกรดแพสำเร็จ! Lv." .. tostring(LocalPlayer:GetAttribute("RaftLevel")))
            end
        end
    end)

    Core.Loop(45.0, function()
        if Config.AutoClaimDaily and LocalPlayer:GetAttribute("DailyOn") == true then
            local ok1, res1 = Net.Invoke("DailyAction", "ClaimDaily")
            if ok1 and type(res1) == "table" and res1.ok then
                Core.Log("รับรางวัลรายวันสำเร็จ")
            end
            local ok2, res2 = Net.Invoke("DailyAction", "ClaimPlay")
            if ok2 and type(res2) == "table" and res2.ok then
                Core.Log("รับรางวัลเวลาออนไลน์สำเร็จ")
            end
        end
    end)

    -- 7. Anti-AFK
    Core.Connect(LocalPlayer.Idled, function()
        if Config.AntiAFK then
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
            end)
        end
    end)

    -- ========================================================================
    -- UI BUILDER (Kuykuy Hub Modern Dark Theme)
    -- ========================================================================
    local guiParent = (gethui and gethui()) or CoreGui
    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "KuykuyHub_KonTai"
    ScreenGui.ResetOnSpawn = false
    ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    pcall(function() ScreenGui.Parent = guiParent end)
    if not ScreenGui.Parent then
        ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
    Core.Gui = ScreenGui

    local MainFrame = Instance.new("Frame")
    MainFrame.Size = UDim2.fromOffset(520, 360)
    MainFrame.Position = UDim2.new(0.5, -260, 0.5, -180)
    MainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
    MainFrame.BorderSizePixel = 0
    MainFrame.Active = true
    MainFrame.Draggable = true
    MainFrame.Parent = ScreenGui
    Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 10)

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(60, 175, 130)
    Stroke.Thickness = 1.2
    Stroke.Transparency = 0.35
    Stroke.Parent = MainFrame

    -- Top Bar
    local TopBar = Instance.new("Frame")
    TopBar.Size = UDim2.new(1, 0, 0, 38)
    TopBar.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
    TopBar.BorderSizePixel = 0
    TopBar.Parent = MainFrame
    Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 10)

    local Title = Instance.new("TextLabel")
    Title.Size = UDim2.new(1, -110, 1, 0)
    Title.Position = UDim2.fromOffset(14, 0)
    Title.BackgroundTransparency = 1
    Title.Font = Enum.Font.GothamBold
    Title.TextSize = 14
    Title.TextColor3 = Color3.fromRGB(110, 240, 185)
    Title.TextXAlignment = Enum.TextXAlignment.Left
    Title.Text = "⚡ KUYKUY HUB | คนใต้เนทีฟ - ชาวใต้แท้"
    Title.Parent = TopBar

    local MinBtn = Instance.new("TextButton")
    MinBtn.Size = UDim2.fromOffset(28, 24)
    MinBtn.Position = UDim2.new(1, -68, 0.5, -12)
    MinBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 62)
    MinBtn.Font = Enum.Font.GothamBold
    MinBtn.TextSize = 14
    MinBtn.TextColor3 = Color3.fromRGB(235, 235, 235)
    MinBtn.Text = "-"
    MinBtn.Parent = TopBar
    Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 6)

    local CloseBtn = Instance.new("TextButton")
    CloseBtn.Size = UDim2.fromOffset(28, 24)
    CloseBtn.Position = UDim2.new(1, -34, 0.5, -12)
    CloseBtn.BackgroundColor3 = Color3.fromRGB(175, 55, 65)
    CloseBtn.Font = Enum.Font.GothamBold
    CloseBtn.TextSize = 13
    CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    CloseBtn.Text = "X"
    CloseBtn.Parent = TopBar
    Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 6)

    -- Floating Toggle Pill
    local OpenPill = Instance.new("TextButton")
    OpenPill.Size = UDim2.fromOffset(116, 30)
    OpenPill.Position = UDim2.fromOffset(18, 120)
    OpenPill.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
    OpenPill.Font = Enum.Font.GothamBold
    OpenPill.TextSize = 12
    OpenPill.TextColor3 = Color3.fromRGB(110, 240, 185)
    OpenPill.Text = "⚡ Kuykuy Hub"
    OpenPill.Visible = false
    OpenPill.Active = true
    OpenPill.Draggable = true
    OpenPill.Parent = ScreenGui
    Instance.new("UICorner", OpenPill).CornerRadius = UDim.new(0, 8)
    local PillStroke = Instance.new("UIStroke")
    PillStroke.Color = Color3.fromRGB(60, 175, 130)
    PillStroke.Parent = OpenPill

    MinBtn.MouseButton1Click:Connect(function()
        MainFrame.Visible = false
        OpenPill.Visible = true
    end)
    OpenPill.MouseButton1Click:Connect(function()
        MainFrame.Visible = true
        OpenPill.Visible = false
    end)
    CloseBtn.MouseButton1Click:Connect(function()
        Core.Destroy()
    end)

    Core.Connect(UserInputService.InputBegan, function(input, gp)
        if not gp and input.KeyCode == Enum.KeyCode.RightControl then
            MainFrame.Visible = not MainFrame.Visible
            OpenPill.Visible = not MainFrame.Visible
        end
    end)

    -- Status Footer
    local Footer = Instance.new("Frame")
    Footer.Size = UDim2.new(1, -20, 0, 24)
    Footer.Position = UDim2.new(0, 10, 1, -30)
    Footer.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
    Footer.BorderSizePixel = 0
    Footer.Parent = MainFrame
    Instance.new("UICorner", Footer).CornerRadius = UDim.new(0, 6)

    local StatusLbl = Instance.new("TextLabel")
    StatusLbl.Size = UDim2.new(1, -12, 1, 0)
    StatusLbl.Position = UDim2.fromOffset(8, 0)
    StatusLbl.BackgroundTransparency = 1
    StatusLbl.Font = Enum.Font.Gotham
    StatusLbl.TextSize = 11
    StatusLbl.TextColor3 = Color3.fromRGB(190, 210, 205)
    StatusLbl.TextXAlignment = Enum.TextXAlignment.Left
    StatusLbl.Text = "สถานะ: พร้อมทำงาน"
    StatusLbl.Parent = Footer
    UI.StatusLabel = StatusLbl

    -- Left Sidebar Tabs
    local TabBar = Instance.new("Frame")
    TabBar.Size = UDim2.new(0, 118, 1, -80)
    TabBar.Position = UDim2.fromOffset(10, 44)
    TabBar.BackgroundColor3 = Color3.fromRGB(24, 27, 34)
    TabBar.BorderSizePixel = 0
    TabBar.Parent = MainFrame
    Instance.new("UICorner", TabBar).CornerRadius = UDim.new(0, 8)
    local TabLayout = Instance.new("UIListLayout")
    TabLayout.Padding = UDim.new(0, 6)
    TabLayout.Parent = TabBar
    local TabPad = Instance.new("UIPadding")
    TabPad.PaddingTop = UDim.new(0, 8)
    TabPad.PaddingLeft = UDim.new(0, 6)
    TabPad.PaddingRight = UDim.new(0, 6)
    TabPad.Parent = TabBar

    local ContentHolder = Instance.new("Frame")
    ContentHolder.Size = UDim2.new(1, -146, 1, -80)
    ContentHolder.Position = UDim2.fromOffset(136, 44)
    ContentHolder.BackgroundColor3 = Color3.fromRGB(24, 27, 34)
    ContentHolder.BorderSizePixel = 0
    ContentHolder.Parent = MainFrame
    Instance.new("UICorner", ContentHolder).CornerRadius = UDim.new(0, 8)

    local TabPages = {}
    local TabButtons = {}

    local function createTab(id, label)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 0, 30)
        btn.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
        btn.Font = Enum.Font.GothamSemibold
        btn.TextSize = 12
        btn.TextColor3 = Color3.fromRGB(200, 205, 215)
        btn.Text = label
        btn.Parent = TabBar
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

        local page = Instance.new("ScrollingFrame")
        page.Size = UDim2.new(1, -12, 1, -12)
        page.Position = UDim2.fromOffset(6, 6)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.ScrollBarThickness = 4
        page.AutomaticCanvasSize = Enum.AutomaticSize.Y
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.Visible = false
        page.Parent = ContentHolder

        local layout = Instance.new("UIListLayout")
        layout.Padding = UDim.new(0, 6)
        layout.Parent = page

        TabPages[id] = page
        TabButtons[id] = btn

        btn.MouseButton1Click:Connect(function()
            for k, p in pairs(TabPages) do
                p.Visible = (k == id)
                TabButtons[k].BackgroundColor3 = (k == id) and Color3.fromRGB(50, 155, 115) or Color3.fromRGB(34, 38, 48)
                TabButtons[k].TextColor3 = (k == id) and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(200, 205, 215)
            end
        end)

        return page
    end

    local function addToggle(page, label, configKey)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -6, 0, 32)
        row.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
        row.BorderSizePixel = 0
        row.Parent = page
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

        local txt = Instance.new("TextLabel")
        txt.Size = UDim2.new(1, -76, 1, 0)
        txt.Position = UDim2.fromOffset(10, 0)
        txt.BackgroundTransparency = 1
        txt.Font = Enum.Font.Gotham
        txt.TextSize = 12
        txt.TextColor3 = Color3.fromRGB(230, 235, 240)
        txt.TextXAlignment = Enum.TextXAlignment.Left
        txt.Text = label
        txt.Parent = row

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.fromOffset(58, 22)
        btn.Position = UDim2.new(1, -66, 0.5, -11)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Parent = row
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

        local function refresh()
            local on = Config[configKey] == true
            btn.Text = on and "ON" or "OFF"
            btn.BackgroundColor3 = on and Color3.fromRGB(48, 170, 115) or Color3.fromRGB(95, 52, 58)
        end
        refresh()

        btn.MouseButton1Click:Connect(function()
            Config[configKey] = not Config[configKey]
            refresh()
            Core.SaveConfig()
            Core.Log(label .. " -> " .. (Config[configKey] and "ON" or "OFF"))
        end)
    end

    local function addButton(page, label, callback)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -6, 0, 30)
        btn.BackgroundColor3 = Color3.fromRGB(40, 95, 130)
        btn.Font = Enum.Font.GothamSemibold
        btn.TextSize = 12
        btn.TextColor3 = Color3.fromRGB(245, 248, 250)
        btn.Text = label
        btn.Parent = page
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
        btn.MouseButton1Click:Connect(function()
            task.spawn(function()
                local ok, err = pcall(callback)
                if not ok then Core.Log("BtnErr: " .. tostring(err)) end
            end)
        end)
        return btn
    end

    local function addDropdown(page, label, options, getCurrentId, onSelect)
        local wrap = Instance.new("Frame")
        wrap.Size = UDim2.new(1, -6, 0, 32)
        wrap.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
        wrap.BorderSizePixel = 0
        wrap.ClipsDescendants = true
        wrap.Parent = page
        Instance.new("UICorner", wrap).CornerRadius = UDim.new(0, 6)

        local header = Instance.new("TextButton")
        header.Size = UDim2.new(1, 0, 0, 32)
        header.BackgroundColor3 = Color3.fromRGB(40, 95, 130)
        header.BorderSizePixel = 0
        header.Font = Enum.Font.GothamSemibold
        header.TextSize = 12
        header.TextColor3 = Color3.fromRGB(245, 248, 250)
        header.Parent = wrap
        Instance.new("UICorner", header).CornerRadius = UDim.new(0, 6)

        local listFrame = Instance.new("Frame")
        listFrame.Size = UDim2.new(1, -8, 0, #options * 28 + 4)
        listFrame.Position = UDim2.fromOffset(4, 34)
        listFrame.BackgroundTransparency = 1
        listFrame.Parent = wrap

        local listLayout = Instance.new("UIListLayout")
        listLayout.Padding = UDim.new(0, 2)
        listLayout.Parent = listFrame

        local expanded = false
        local optionButtons = {}

        local function refreshHeader()
            local curId = getCurrentId()
            local curLabel = tostring(curId)
            for _, opt in ipairs(options) do
                if opt.Id == curId then
                    curLabel = opt.Label
                    break
                end
            end
            header.Text = string.format("%s: %s  %s", label, curLabel, expanded and "▲" or "▼")
            for id, b in pairs(optionButtons) do
                b.BackgroundColor3 = (id == curId) and Color3.fromRGB(48, 170, 115) or Color3.fromRGB(26, 30, 39)
            end
        end

        for _, opt in ipairs(options) do
            local optBtn = Instance.new("TextButton")
            optBtn.Size = UDim2.new(1, 0, 0, 26)
            optBtn.BorderSizePixel = 0
            optBtn.Font = Enum.Font.Gotham
            optBtn.TextSize = 11
            optBtn.TextColor3 = Color3.fromRGB(235, 240, 245)
            optBtn.Text = opt.Label
            optBtn.Parent = listFrame
            Instance.new("UICorner", optBtn).CornerRadius = UDim.new(0, 5)
            optionButtons[opt.Id] = optBtn

            optBtn.MouseButton1Click:Connect(function()
                onSelect(opt.Id, opt.Label)
                expanded = false
                wrap.Size = UDim2.new(1, -6, 0, 32)
                refreshHeader()
            end)
        end

        header.MouseButton1Click:Connect(function()
            expanded = not expanded
            wrap.Size = UDim2.new(1, -6, 0, expanded and (36 + #options * 28 + 4) or 32)
            refreshHeader()
        end)

        refreshHeader()
        return wrap
    end

    -- Create 5 Tabs
    local pageFish = createTab("Fish", "🎣 ประมง")
    local pageOrchard = createTab("Orchard", "🌴 สวน & ยาง")
    local pageTeleport = createTab("Teleport", "🗺️ วาร์ป")
    local pageShop = createTab("Shop", "⭐ พัฒนา")
    local pageSys = createTab("System", "⚙️ ระบบ & Logs")

    -- Tab 1: Fishing
    addToggle(pageFish, "ออโต้ตกปลา (ReelSim Replay)", "AutoFish")
    local zoneOptions = {}
    for _, zId in ipairs(Helpers.FishZoneOrder) do
        local info = Helpers.FishZones[zId]
        table.insert(zoneOptions, { Id = zId, Label = info and info.Label or zId })
    end
    addDropdown(pageFish, "เขตตกปลา", zoneOptions, function()
        return Config.FishZone
    end, function(newId, newLabel)
        Config.FishZone = newId
        Core.SaveConfig()
        Core.Log("เลือกเขตตกปลา -> " .. tostring(newLabel))
    end)
    addToggle(pageFish, "หน่วงเวลาเย่อแบบสมจริง (กันแบน)", "LegitReelDelay")
    addToggle(pageFish, "เก็บปลาลงถังอัตโนมัติ (FishBucket)", "AutoPutBucket")
    addToggle(pageFish, "ขายปลาอัตโนมัติ (Bucket / SellLoad)", "AutoSellFish")
    local illegalBtn
    illegalBtn = addButton(pageFish, "ปลาผิดกฎหมาย: " .. tostring(Config.IllegalMode), function()
        Config.IllegalMode = (Config.IllegalMode == "Release") and "Keep" or "Release"
        illegalBtn.Text = "ปลาผิดกฎหมาย: " .. tostring(Config.IllegalMode)
        Core.SaveConfig()
    end)
    addButton(pageFish, "ขายปลาในถัง/เรือทันที (ตลาดปลา)", function()
        if Core.Busy then
            Core.Log("ระบบกำลังทำงานอื่นอยู่ รอสักครู่")
            return
        end
        Core.Busy = true
        pcall(function() Helpers.SellAllFish(true) end)
        Core.Busy = false
    end)
    addButton(pageFish, "ขายปูในถุงทันที (TrapSellBag)", function()
        local ok, res = Net.Invoke("TrapSellBag")
        Core.Log("TrapSellBag -> " .. tostring(ok and type(res) == "table" and res.ok or res))
    end)

    -- Tab 2: Orchard & Rubber
    addToggle(pageOrchard, "ออโต้เก็บผลไม้ตกพื้น (OrchardDropped)", "AutoPickupFruit")
    addToggle(pageOrchard, "ออโต้เคาะยางก้อน (Rubber Can)", "AutoRubberCups")
    addToggle(pageOrchard, "ออโต้ขายผลไม้/ยาง (SellFruit)", "AutoSellFruit")
    addButton(pageOrchard, "ใส่ตะกร้าทันที (PutInBasket)", function()
        local ok, res = Net.Invoke("PutInBasket")
        Core.Log("PutInBasket -> " .. tostring(ok and type(res) == "table" and res.ok or res))
    end)
    addButton(pageOrchard, "ขายผลไม้ทันที (SellFruit)", function()
        local ok, res = Net.Invoke("SellFruit")
        Core.Log("SellFruit -> " .. tostring(ok and type(res) == "table" and res.ok or res))
    end)

    -- Tab 3: Teleports
    for _, poi in ipairs(POIs) do
        addButton(pageTeleport, "📍 " .. poi.Name, function()
            local target = poi.Pos
            if poi.Dynamic == "Plot" then
                target = Helpers.GetMyPlotPosition()
            end
            if target then
                Helpers.SafeTeleport(target)
                Core.Log("วาร์ปไปที่: " .. poi.Name)
            else
                Core.Log("ไม่พบพิกัดของ: " .. poi.Name)
            end
        end)
    end

    -- Tab 4: Progression & Upgrades
    addToggle(pageShop, "ออโต้อัปเกรดแพ (เช็คพร้อมอัปก่อน)", "AutoUpgradeRaft")
    addToggle(pageShop, "ออโต้รับรางวัลรายวัน / ออนไลน์", "AutoClaimDaily")
    addButton(pageShop, "อัปเกรดแพทันที (UpgradeRaft)", function()
        local ok, res = Net.Invoke("UpgradeRaft")
        Core.Log("UpgradeRaft -> " .. tostring(ok and type(res) == "table" and res.ok or res))
    end)
    addButton(pageShop, "เรียกเรือ (CallBoat)", function()
        local ok, res = Net.Invoke("CallBoat")
        Core.Log("CallBoat -> " .. tostring(ok and (type(res) == "table" and res.ok or res) or res))
    end)

    -- Tab 5: System & Real-time Logs
    addToggle(pageSys, "กันหลุด AFK (Anti-AFK)", "AntiAFK")
    addButton(pageSys, "ล้างบันทึกการทำงาน (Clear Logs)", function()
        table.clear(Stats.Logs)
        if UI.RefreshLogs then UI.RefreshLogs() end
    end)
    addButton(pageSys, "ปิดสคริปต์ทั้งหมด (Emergency Destroy)", function()
        Core.Destroy()
    end)

    local LogBox = Instance.new("TextLabel")
    LogBox.Size = UDim2.new(1, -6, 0, 180)
    LogBox.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
    LogBox.Font = Enum.Font.Code
    LogBox.TextSize = 11
    LogBox.TextColor3 = Color3.fromRGB(175, 225, 195)
    LogBox.TextXAlignment = Enum.TextXAlignment.Left
    LogBox.TextYAlignment = Enum.TextYAlignment.Top
    LogBox.TextWrapped = true
    LogBox.Text = "บันทึกการทำงานจะแสดงที่นี่..."
    LogBox.Parent = pageSys
    Instance.new("UICorner", LogBox).CornerRadius = UDim.new(0, 6)

    function UI.RefreshLogs()
        local lines = {}
        for i = 1, math.min(14, #Stats.Logs) do
            table.insert(lines, Stats.Logs[i])
        end
        LogBox.Text = #lines > 0 and table.concat(lines, "\n") or "ยังไม่มีบันทึก"
    end

    -- Default open Tab 1
    TabPages["Fish"].Visible = true
    TabButtons["Fish"].BackgroundColor3 = Color3.fromRGB(50, 155, 115)
    TabButtons["Fish"].TextColor3 = Color3.fromRGB(255, 255, 255)

    Core.Log("โหลด Kuykuy Hub คนใต้เนทีฟ สำเร็จ (RightCtrl พับ/เปิด)")
end

main()
