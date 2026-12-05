# ANIME PIXEL LEGENDS — TIER LIST ANALYSIS & CODE CROSS-REFERENCE

> อ้างอิงจากการเทียบภาพ Community/Official Tier List (Unit, Team-Up, Item, Pet) กับข้อมูลโค้ดจริงจาก `ReplicatedStorage.Shared` (`Defs`, `Passives`, `Equip`, `Pets`)

---

## 1. UNIT TIER LIST (DPS / TANK / SUPPORT) — เทียบผลและเหตุผล

### DPS
| Tier | ยูนิตใน Tier List | เทียบกับข้อมูลจากโค้ดจริง (`Defs` / `Passives`) | เหตุผลเชิงกลไก |
| :--- | :--- | :--- | :--- |
| **S** | `Soul King` (Divine 9★), `Number One Hero` (`herox`, 8★), `Final Moon Fang` (`moonfang`, 8★) | **ตรงกัน 100%** | ทั้ง 3 ตัวมี Stat ระดับ 8★–9★ + **`+30%–35% vsBoss`** + **`first=1`** (`herox`, `moonfang`) หรือรี Energy ทีม + ชุบตัวเอง (`soulking`) เก่งครบทั้ง Boss และ Wave |
| **A** | `Crimson Lioness` (`lioness`, 8★), `Spirit Saint` (`windspirit`, 6★ WAVES) | ต่างจุดหนึ่ง: `windspirit` แซง Secret บางตัว | `lioness` ต้องรอโดนตี (`ramp on="hurt"`) จึงช้ากว่า S-Tier ส่วน `windspirit` แจก **`Haste +40% 8s`** ทั้งทีมเปิดเกม + สกิลแจก `Might +20%` ทำให้เร่งรอบสกิลเคลียร์ Wave เร็วมาก |
| **B** | `All-Creation Devil` (`firefoot`), `Conqueror of Flames` (`flamemask`), `Absolute Despair` (`despair`, 8★ WAVES), `The One` (`pride`) | ต่างจุดหนึ่ง: `despair` ตกมา B | `despair` ไม่มี `%ATK`, `%vsBoss`, หรือ `first=1` (เน้น `dodge 30% + dodgeCounter 1.2x + splash 50%`) จึงสู้ตัวคูณดาเมจเพียวใน Boss Fight ไม่ได้ |
| **C** | `Demon Lord of the Tempest` (`tempest`), `Twin Wolf Lord`, `Knight of the Severed Universe` (`ashknight`), `Beast of Darkness` (`swordsman`), `King of Curses` (`curse`), `Cosmic Fear Monster` (`herohunter`), `Overlord of Death` (`sorcerer`), `Devil Union` (`antimagic`) | Mythic/Legendary กลุ่ม Balanced & Sub-DPS | กลุ่ม Balanced มี ATK พื้นฐานต่ำกว่า DPS แท้ (`813.5` vs `976.2` ที่ Lv.100) หรือเน้น Utility/Survive มากกว่า Burst |
| **D** | `Shadow Monarch` (`shadow`, BOSS) และ Legendary อื่นๆ | ต่างจุดหนึ่ง: `shadow` อยู่ D | `shadow` เป็น Balanced (`atk=813.5`) และ Passive มีเพียง `arise={power=1.5}` ไม่มีตัวคูณ `%ATK/%Crit/%CritDmg/%vsBoss` |

### TANK
| Tier | ยูนิตใน Tier List | เทียบกับข้อมูลจากโค้ดจริง | เหตุผล |
| :--- | :--- | :--- | :--- |
| **S** | `Thousand Blades Knight` (`knight`), `Guardian Overseer` (`overseer`) | **ตรงกัน 100%** | มี `Taunt` + `35% DR` + `+20% HP` + `TeamShield 20%` + กัน `stun/freeze` |
| **A** | `Wrath Shield Hero` (`shieldhero`, BOSS) | ตรงกัน (Legendary Tank ที่ดีสุด) | มี `Taunt` + `35% DR` + `TeamShield 18%` แต่ Base Stat ต่ำกว่า Mythic Tank (`10,597` vs `12,202` HP) |
| **B** | `Six Paths Warlord` (`warlord`), `Libra Gold Saint` (`dragonsaint`) | ตรงกัน | Tank Legendary รองลงมา |

### SUPPORT
| Tier | ยูนิตใน Tier List | เทียบกับข้อมูลจากโค้ดจริง | เหตุผล |
| :--- | :--- | :--- | :--- |
| **S** | `Chief of the Kingdom of Science` (Legendary 5★) | **ขาดจากการดัมพ์รอบแรก** (รอบแรกกรอง `stars >= 6`) | เป็น Support Legendary ที่มีบัฟ/ฮีล/Utility โดดเด่นจนแซง Mythic Support (`hawk`) — ต้องดัมพ์ `Passives.ByKey` ของ Support Legendary เพิ่มเมื่อเชื่อมเกม |
| **A** | `Wing of Darkness` (`hawk`), `Requiem Gangstar` (`golden`), `Goddess of Light`, `Dragon's Curse` (`chise`), `Rejection Princess` (`rejector`) | `hawk` ตรงกัน, ตัวอื่นเป็น Legendary | `hawk` มี Aura `+10% ATK` + `Might +30%` + เปิดเกม `Weaken 25%` |

---

## 2. TEAM-UP TIER LIST — เทียบผลและเหตุผล

| Tier | Team-Up | ตัวละคร | บัฟจริงจาก Tier List | เหตุผลที่อยู่ระดับนี้ |
| :--- | :--- | :--- | :--- | :--- |
| **S** | `Promise of the Wizard King` | `antimagic` + `windspirit` | `+32% ATK, +20% CRIT, +30% SP DMG, WEAKENS FOES` | ได้ตัว A-Tier (`windspirit`) + เพิ่มทั้ง ATK/Crit/SP และลดดาเมจศัตรู |
| **S** | `The Inherited Mask` | `tempest` + `flamemask` | `+32% ATK, +30% CRIT DMG, +22% SP DMG, ARMOR BREAKS FOES` | ได้ **Armor Break** เจาะเกราะคูณดาเมจทั้งทีม + CritDmg 30% |
| **A** | `Brothers of the Flame` | `firefoot` + `ashknight` | `+30% ATK, +20% SPD, +22% SP DMG, SLOWS FOES` | บัฟ SPD +20% + Slow ศัตรู |
| **A** | `Band of the Hawk` | `hawk` + `swordsman` | `+30% ATK, +22% SP DMG, ARMOR BREAKS FOES` | ได้ Armor Break + `hawk` Support A-Tier |
| **A** | `Supreme Being and Overseer` | `sorcerer` + `overseer` | `+30% ATK, +30% SP DMG, +20% DEF` | ได้ Tank S-Tier (`overseer`) + ถึกขึ้น แต่ขาด Crit/Armor Break |

---

## 3. ITEM / GEAR TIER LIST — เทียบผลและเหตุผล

### DPS Gear
* **S-Tier:** `Hellfire Fang` (Elem Fire), `Red Moon Scythe` (**W2 Nest Ch.13 — หลุดตอนดัมพ์รอบแรกเพราะติด truncation**), `Fused Devil Scythe` (Raid Twin), `Judgment Flail` (Elem Dark), `Gun Devil's Maw` (Raid Gun), `Blazing Bat` (W2 Sky Ch.10), `Beast's End Scythe` (Elem Water), `Thousand-Hand Fan` (Elem Nature), `Three-Section Staff` (W2 Station Ch.11), `Lance of the First` (Elem Light)
* **A-Tier:** `Staff of Seven Jewels` (Raid Golem), `Slime Lord's Katana` (W2 Village Ch.12), `Skeleton Knight Gauntlet` (Raid Skull 6★), `Event Horizon` (Guild Boss), `Devilbreaker` (World Boss)
* **เหตุผลหลักที่แยก S กับ A (จาก `Equip.Defs.stats` จริง):**
  * ชิ้น **S-Tier** แทบทั้งหมดมี **`atk + crit + critDmg + spd`** ครบทั้ง 4 ค่าหลัก (ค่า `spd` เร่งรอบโจมตีและเกจ Energy พร้อมกัน)
  * ชิ้น **A-Tier** (`Staff of Seven Jewels`, `Slime Lord's Katana`, `Event Horizon`, `Devilbreaker`) **ไม่มีค่า `spd`** (ได้เป็น `en` หรือ `hp` แทน)

### Tank & Support Gear
* **Tank S-Tier:** `Undying Rose Bulwark` (7★ `rb_skull`), `Abyssal Carapace` (7★ World Boss) — **ตรงกัน 100%**
* **Tank A-Tier:** `Dragon Emperor Robe` (5★ Secret Boss `sb_gold`)
* **Support S-Tier:** `Crown of the Black Eclipse` (7★ `rb_void`), `Eclipse Scepter` (6★ `rb_void`)
* **Support A-Tier:** `Gun Devil Heart` (5★ `raid_gun`), `Crown of the Void` (6★ `rb_void`), `High Shaman Crown` (5★ Story Ch.2 Gate)

---

## 4. PET TIER LIST (8 Stars) — ข้อมูลที่ขาดในรอบแรก

| Tier | Pet Name | Role | หมายเหตุ |
| :--- | :--- | :--- | :--- |
| **S** | `Wish Dragon` | SUPPORT | Divine Pet — บัฟทีมสูงสุด |
| **S** | `Ten-Tails` | ATTACK | Secret/Beast Pet (`pet_bj_ten`) — ดาเมจสูงสุด |
| **A** | `Cursed Queen` | ATTACK | Pet สายโจมตีรองอันดับ 1 |
| **B** | `Five-Tail Horse` (Support), `Wheel Guardian`, `Two-Tail Cat`, `Eight-Tail Ox`, `Nine-Tail Chakra Fox`, `Monkey King` | ATTACK / SUPPORT | กลุ่ม Beast Egg & Mythic/Legendary Pet |

---

## 5. รายการข้อมูลที่ยังขาด (รอเชื่อม Roblox Client เพื่อดัมพ์เพิ่มเติม)
เนื่องจากขณะวิเคราะห์ไม่พบ Roblox Client เชื่อมต่อ (`list-clients` = 0) ข้อมูล 4 ส่วนด้านล่างยังไม่ได้ดึงตัวเลขดิบจาก `ReplicatedStorage.Shared`:
1. **`Shared.Pets.Defs`:** Stat, Passive Team Bonus และ Ability Multiplier ของ Pet ทุกตัว (`Wish Dragon`, `Ten-Tails`, `Cursed Queen`, etc.)
2. **Legendary Supports (`Shared.Defs` + `Shared.Passives`):** ตัวเลข Passive/สกิลของ `Chief of the Kingdom of Science`, `Requiem Gangstar`, `Goddess of Light`, `Rejection Princess`
3. **`Shared.Equip.Defs` (W2 Nest Ch.13):** รายละเอียดเต็มของ `Red Moon Scythe` และอีก 1 ชิ้นท้ายที่ถูก omit ในรอบแรก
4. **`Shared.Defs` Special Multipliers & `Shared.Speed`:** ตัวคูณ `special.steps`, `interval` และ `Speed` ของทุกยูนิตระดับ Legendary–Divine
