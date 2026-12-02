# 4_Fish_Bucket_Crate_Sell_Ref — ระบบถังปลา ลังเรือ และการขายปลาที่ตลาดปลา

เอกสารอ้างอิงนี้ดัมพ์และตรวจสอบจาก Client Scripts (`BucketButton`, `BucketPour`, `BoatCrate`, `MarketCounter`, `SellAll`, `Config.Boat`, `Config.FishBucket`) และ Live DataModel ของแมพ `คนใต้เนทีฟ - ชาวใต้แท้ [เปิดแล้ว!]` (`PlaceId: 129481103505596`)

---

## 1. Remotes ที่เกี่ยวข้อง

| Remote | Type | Arguments | หน้าที่และการใช้งานจริง |
| :--- | :--- | :--- | :--- |
| `ReplicatedStorage.Remotes.FishBucket` | `RemoteFunction` | `"Put"` | เก็บปลาเล็กในมือ (`HeldFish` ที่ `BucketOk == true`) ลงถังตัวละคร |
| `ReplicatedStorage.Remotes.FishBucket` | `RemoteFunction` | `"Pour"` | เทปลาจากถังตัวละครลงเป้าหมาย (`LocalPlayer:GetAttribute("BucketPourTarget") == "crate"` สำหรับลังเรือ) ต้องถือ Tool `Fish bucket` |
| `ReplicatedStorage.Remotes.FishBucket` | `RemoteFunction` | `"Quote"` / `"Sell"` | ดูราคาและขายปลาทั้งหมดในถังตัวละครที่หน้าร้าน |
| `ReplicatedStorage.Remotes.BoatCrate` | `RemoteFunction` | `"Put"` | วางปลาใหญ่ (`HeldFish`) ลงบนเรือ |
| `ReplicatedStorage.Remotes.BoatCrate` | `RemoteFunction` | `"Lift", crateIndex` | ยกลังปลาจากเรือขึ้นมาแบก (`CrateIndex` เริ่มที่ `1`) ต้องมือว่าง (`Carrying == nil`, ไม่ถือ Tool) และอยู่ใกล้ `BoatCrate` |
| `ReplicatedStorage.Remotes.FishFlow` | `RemoteFunction` | `"SellQuote"` | ขอรายการปลา/ปูที่ถือและแบกมาหน้าร้าน (`data.sources`: `bucket`, `crate`, `hand`, `crab`) |
| `ReplicatedStorage.Remotes.FishFlow` | `RemoteFunction` | `"SellAll", fishIds, crabKeys` | ขายปลาและปูทั้งหมดที่ถือ/แบกมาหน้าร้านในครั้งเดียว |
| `ReplicatedStorage.Remotes.CounterSale` | `RemoteFunction` | `"Start", "boat"` → `"Confirm"` | ขายลังปลาที่แบกมาจากเรือ (`Carrying == "FishCrate"`, `CrateFromBoat > 0`) แบบทีละลัง |
| `ReplicatedStorage.Remotes.SellFish` | `RemoteFunction` | `fishId` | ขายปลาที่ถืออยู่ในมือ (`HeldFish`) โดยต้องส่ง `fishId` |
| `ReplicatedStorage.Remotes.TrapSellBag` | `RemoteFunction` | `(none)` | ขายปูในถุงปู |

> **หมายเหตุสำคัญ:** `SellLoad` ใช้สำหรับ Load บนบก (`MyLoadPrompts`) ไม่ใช่ลังปลาบนเรือ และป้าที่ร้านขายปลา (`NPC_fish_buyer`) **ไม่รับขายตัวเปล่า** — ต้องถือถังปลา แบกลังปลา (`BoatCrate("Lift")`) หรือถือปลา/ถุงปูมาหน้าร้านเท่านั้น

---

## 2. Attributes ที่ตรวจสอบจาก Live DataModel

### LocalPlayer Attributes
- `BucketCount` (number): จำนวนปลาปัจจุบันในถังตัวละคร
- `BucketCap` (number): ความจุสูงสุดของถังตัวละคร (เช่น `6`)
- `BucketPourTarget` (string): เป้าหมายสำหรับเทถัง เช่น `"crate"`, `"cage"`, `"bike"`, `"partycrate"`
- `Carrying` (string | nil): สถานะสิ่งของที่แบกอยู่ เช่น `"FishCrate"` เมื่อยกลังจากเรือแล้ว
- `CrateFromBoat` (number | nil): จำนวนปลาในลังที่แบกมาจากเรือ
- `CrateInArms` (boolean | nil): สถานะถือลังบนแขน
- `CrabBagCount` (number | nil): จำนวนปูในถุง

### Boat Model Attributes (`Workspace.Vehicles.Boat_<UserId>`)
- `CrateFish` (number): จำนวนปลาปัจจุบันในลัง/ถังเรือ
- `CrateCap` (number): ความจุสูงสุดของลัง/ถังเรือ (เช่น `8`)
- `CrateTiedCount` (number): จำนวนปลาใหญ่ที่ผูกข้างเรือ
- Child Model: `BoatCrate` (หรือ `BoatCrate1`, `BoatCrate2`...) มี Attribute `CrateIndex` (number)

---

## 3. พิกัดจุดขายปลา (`NPC_fish_buyer`)

| จุด | Path | ตำแหน่ง (`Vector3`) | ระยะ Prompt |
| :--- | :--- | :--- | :--- |
| ร้านปลา ท่าเรือ 1 (หลัก) | `Workspace.RoleNPCs.NPC_fish_buyer.HumanoidRootPart.ShopPrompt` | `(-20.65, 6.19, -28.55)` | `9` studs |
| ร้านปลา ท่าเรือ 2 | `Workspace.RoleNPCs.NPC_fish_buyer#2.HumanoidRootPart.ShopPrompt` | `(397.35, 6.19, -23.55)` | `9` studs |
| จุด Anchor ตลาดปลา | `Workspace.Map.Village.FishMarket.Anchor.SellPoint` | `(-15.40, 3.00, -27.40)` | - |
| จุด Anchor เรือตลาดปลา | `Workspace.Map.Village.FishMarket.Anchor.BoatSellPoint` | `(-39.60, 3.00, -30.00)` | - |

---

## 4. ข้อจำกัดระบบป้องกัน (`ReplicatedStorage.Shared.Config.Shield`)
- **`GATE = true`, `GATE_SECONDS = 3`**: หลังวาร์ปหรือเปลี่ยนตำแหน่ง ระบบจะบล็อก `FishFlow`, `CounterSale`, `FishBucket`, `SellFish`, `TrapSellBag`, `BoatCrate` เป็นเวลา `3` วินาที (ต้องรอ `>= 3.2s` หลังวาร์ปถึงร้านก่อนยิง Remote ขาย)
- **`CounterSale`**: ใน `MarketCounter` หน่วงเวลา `0.8s` ระหว่าง `"Start"` และ `"Confirm"`
