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
