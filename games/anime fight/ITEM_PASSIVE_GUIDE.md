# 📊 ANIME FIGHT — คู่มือค่าบัพรองไอเทมสูงสุด (Perfect Roll Passive Reference)

> **แหล่งข้อมูล:** ดึงตรงจาก `ReplicatedStorage.Modules.Gameplay.ItemConfig` (`RollPassive`, `LivePassive`, `Passives`, `RarityRank`)

---

## 1. สูตรคำนวณค่าบัพรองสูงสุดจากโค้ดเกมจริง

```lua
local rank = ItemConfig.RarityRank[rarity] or 1
local passiveMult = 1 + (rank - 1) * 0.04
local maxPossible = math.floor(baseMax * passiveMult + 0.5)
```

- **หมายเหตุสำคัญ:** ไอเทมบางชิ้นมี `PassiveStat` บังคับสแตทประจำชิ้น (`ItemConfig.LivePassive(defId, passive)` จะแปลงค่าตามอัตราส่วน `v32.Max / v31.Max` ให้ตรงกับสแตทนั้นอัตโนมัติ)
- เกณฑ์ **Perfect Roll:** `liveVal >= maxPossible`
- เกณฑ์ **Near-Perfect Roll:** `liveVal >= maxPossible - 1`

---

## 2. ตัวคูณ Passive ตามระดับความหายาก (`RarityRank`)

| Rarity | Rank | PassiveMult |
| :--- | :---: | :---: |
| `Common` | 1 | `1.00x` |
| `Uncommon` | 2 | `1.04x` |
| `Rare` | 3 | `1.08x` |
| `Epic` | 4 | `1.12x` |
| `Legendary` | 5 | `1.16x` |
| `Mythic` | 6 | `1.20x` |
| `Heroic` | 7 | `1.24x` |
| `Radiant` | 8 | `1.28x` |
| `Divine` | 9 | `1.32x` |
| `Celestial` | 10 | `1.36x` |
| `Secret` | 11 | `1.40x` |
| `Bloodmoon` | 12 | `1.44x` |
| `Godly` | 13 | `1.48x` |

---

## 3. ตารางค่า Min–Max จริงแยกตาม Slot × Stat (ระดับสูง)

### ⚔️ Weapon
| Stat | Base (Min–Max) | Divine (`1.32x`) | Celestial (`1.36x`) | Secret (`1.40x`) | Bloodmoon (`1.44x`) | Godly (`1.48x`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **DamagePct** (`Damage`) | `8–15` | `11–20` | `11–20` | `11–21` | `12–22` | `12–22` |
| **AttackSpeed** (`Attack Speed`) | `6–12` | `8–16` | `8–16` | `8–17` | `9–17` | `9–18` |
| **CritChance** (`Crit Chance`) | `5–10` | `7–13` | `7–14` | `7–14` | `7–14` | `7–15` |

### 🎩 Hat
| Stat | Base (Min–Max) | Divine (`1.32x`) | Celestial (`1.36x`) | Secret (`1.40x`) | Bloodmoon (`1.44x`) | Godly (`1.48x`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **ManaGain** (`Mana Gain`) | `10–20` | `13–26` | `14–27` | `14–28` | `14–29` | `15–30` |
| **DamagePct** (`Damage`) | `5–10` | `7–13` | `7–14` | `7–14` | `7–14` | `7–15` |
| **HealthPct** (`Health`) | `5–10` | `7–13` | `7–14` | `7–14` | `7–14` | `7–15` |

### 👕 Clothing
| Stat | Base (Min–Max) | Divine (`1.32x`) | Celestial (`1.36x`) | Secret (`1.40x`) | Bloodmoon (`1.44x`) | Godly (`1.48x`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **HealthPct** (`Health`) | `8–15` | `11–20` | `11–20` | `11–21` | `12–22` | `12–22` |
| **Armor** (`Damage Taken`) | `4–8` | `5–11` | `5–11` | `6–11` | `6–12` | `6–12` |
| **Dodge** (`Dodge`) | `3–7` | `4–9` | `4–10` | `4–10` | `4–10` | `4–10` |

---

## 4. สูตร & ตารางค่าพลังหลัก (`MainStats` แยกตาม Slot × Rarity)

ดึงตรงจาก `ItemConfig.MainStats(defId, power)` และ `ItemConfig.RarityMultiplier(rarity)`:

```lua
-- Power ของไอเทมจะถูกคูณด้วย RarityMultiplier ตามระดับความหายาก
-- Weapon:   Damage = floor(Power * Mult),       Health = 0
-- Hat:      Damage = floor(Power * Mult * 0.5), Health = floor(Power * Mult * 3.0)
-- Clothing: Damage = 0,                         Health = floor(Power * Mult * 6.0)
```

| Rarity | Mult (`RarityMultiplier`) | Weapon DMG (`P=2785`) | Hat HP / DMG (`P=2785`) | Clothing HP (`P=2785`) |
| :--- | :---: | :---: | :---: | :---: |
| `Common` | `1.00x` | `2,785` | `8,355 / 1,392` | `16,710` |
| `Uncommon` | `1.12x` | `3,119` | `9,357 / 1,559` | `18,715` |
| `Rare` | `1.24x` | `3,453` | `10,360 / 1,726` | `20,720` |
| `Epic` | `1.36x` | `3,787` | `11,362 / 1,893` | `22,725` |
| `Legendary` | `1.48x` | `4,121` | `12,365 / 2,060` | `24,730` |
| `Mythic` | `1.60x` | `4,456` | `13,368 / 2,228` | `26,736` |
| `Heroic` | `1.72x` | `4,790` | `14,370 / 2,395` | `28,741` |
| `Radiant` | `1.84x` | `5,124` | `15,373 / 2,562` | `30,746` |
| `Divine` | `1.96x` | `5,458` | `16,375 / 2,729` | `32,751` |
| `Celestial` | `2.08x` | `5,792` | `17,378 / 2,896` | `34,756` |
| `Secret` | `2.20x` | `6,127` | `18,381 / 3,063` | `36,762` |
| `Bloodmoon` | `2.32x` | `6,461` | `19,383 / 3,230` | `38,767` |
| `Godly` | `2.5984x` | `7,236` | `21,709 / 3,618` | `43,419` |

---

## 5. ไอเทมที่มี `PassiveStat` บังคับประจำชิ้น & สูตรคราฟต์ Godly (`CraftRecipes`)

### ไอเทมที่ล็อกสแตท Passive ประจำชิ้น
- **`BerserkerHelmet`** *(Godly Hat)* → บังคับ **`PassiveStat = HealthPct`** (จะถูกแปลงเป็น `% Health` เสมอไม่ว่าจะสุ่มได้สแตทไหน)
- ไอเทมอีก `115` ชิ้นที่เหลือสุ่ม Passive ได้ทั้ง 3 สแตทตาม Slot ปกติ

### สูตรคราฟต์ไอเทมระดับ Godly (ใช้ `¥1,000,000,000` + `GemShard x2,500` ทุกชิ้น)
| ไอเทม Godly | Slot | ไอเทมวัตถุดิบ | วัสดุพิเศษ |
| :--- | :---: | :--- | :--- |
| **Kabutowari** | Weapon | `NightHawkGreatsword` x1 + `ThreeSectionStaff` x1 | `VitalInstrument` x100, `CursedFinger` x50 |
| **BerserkerHelmet** | Hat | `LimitlessBlindfold` x1 + `Celestial Hat` x1 | `VitalInstrument` x100, `CursedFinger` x50 |
| **AmestrisOfficerUniform** | Clothing | `SpiritReaperRobe` x1 + `IncineratorArms` x1 | `VitalInstrument` x100, `CursedFinger` x50 |
| **HisokasPlayingCards** | Weapon | `AntiMagicDemonSword` x1 | `DemonBlood` x50, `VitalInstrument` x50 |
| **PonzusBeehiveHat** | Hat | `Secret Hat` x1 | `DemonBlood` x50, `VitalInstrument` x50 |
| **Psyger0WhiteArmor** | Clothing | `Secret Clothing` x1 | `DemonBlood` x50, `VitalInstrument` x50 |

---

## 6. เมทริกซ์การจัดของตาม Archetype / สกิล × ประเภทด่าน

> อ้างอิงจาก `Roles.Info` + `UnitAbilities` + `ItemConfig` ใน [full_game_database.json](file:///c:/Users/markr/.gemini/antigravity/scratch/kuykuyza123/games/anime%20fight/full_game_database.json)

| สายยูนิต (`Archetype`) | จุดแข็งจากสกิล/สาย | Passive Roll ที่ควรเน้น (Weapon / Hat / Clothing) | เซ็ตแนะนำ: **Boss** | เซ็ตแนะนำ: **Raid (Wave สูง)** | เซ็ตแนะนำ: **Story / ฟาร์มไว** |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Caster** *(HitAll / AoE)* | เริ่มชั้นมี Mana 40%, สกิลแรง +20%, ยืนระยะ 22 | `AttackSpeed` / `ManaGain` / `HealthPct` | `ScissorBlade` + `StarPlatinumCap` + `GodspeedTop` | `ScissorBlade` + `StarPlatinumCap` + `GodspeedTop` | `ScissorBlade` / `FrierenRubyStaff` + `StarPlatinumCap` + `GodspeedTop` |
| **Bruiser** *(Single / Burst)* | `<50% HP` ดูดเลือด 10% + Dmg +20% | `DamagePct` or `AttackSpeed` / `DamagePct` / `HealthPct` | `ScissorBlade` / `AntiMagicDemonSword` + `StarPlatinumCap` + `GodspeedTop` | `ScissorBlade` / `RudoCleanerGloves` + `StarPlatinumCap` + `GodspeedTop` | `AntiMagicDemonSword` / `ScissorBlade` + `StarPlatinumCap` + `GodspeedTop` |
| **Assassin** *(Crit / Backline)* | กระโดดแนวหลัง, +15% Crit, +40% CritDmg | `AttackSpeed` or `CritChance` / `DamagePct` / `Dodge` | `ScissorBlade` / `TwinShadowFangs` + `StarPlatinumCap` + `GodspeedTop` | `ScissorBlade` + `StarPlatinumCap` + `GodspeedTop` | `SagiriExecutionerKatana` / `ScissorBlade` + `StarPlatinumCap` + `GodspeedTop` |
| **Duelist** *(Ramp ASPD)* | ตีเร่ง +6% Speed x8 (+48% ASPD) | `DamagePct` / `DamagePct` / `Dodge` or `Armor` | `TwinShadowFangs` / `ScissorBlade` + `StarPlatinumCap` + `GodspeedTop` | `ScissorBlade` + `StarPlatinumCap` + `GodspeedTop` | `ScissorBlade` + `StarPlatinumCap` + `GodspeedTop` |
| **Tank** *(Taunt / Bulwark)* | ดึง aggro, -10% Dmg Taken, โดนตีชาร์จสกิล 3x | `AttackSpeed` / `HealthPct` / `Armor` or `HealthPct` | `VerdantBulwark` / `ScissorBlade` + `BerserkerHelmet` / `StarPlatinumCap` + `AmestrisOfficerUniform` / `WraithKnightArmor` | `ScissorBlade` + `StarPlatinumCap` + `GodspeedTop` / `Psyger0WhiteArmor` | `VerdantBulwark` + `StarPlatinumCap` + `GodspeedTop` |
| **Support** *(Heal / Shield / CC)* | ฮีลแรง +25% พร้อมโล่, สตันนาน +25%, ระยะ 22 | `AttackSpeed` / `ManaGain` / `HealthPct` | `RoseprismBow` + `StarPlatinumCap` / `GrinningSkullMask` (บอสฮีล) + `MoonpetalBattleDress` | `RoseprismBow` + `StarPlatinumCap` (หรือ `GrinningSkullMask` Wave 70+) + `MoonpetalBattleDress` | ถอดออกใส่ DPS เต็มทีม หรือใส่ `RoseprismBow` + `StarPlatinumCap` + `MoonpetalBattleDress` |
