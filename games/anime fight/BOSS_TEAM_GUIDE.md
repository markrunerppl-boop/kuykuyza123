# 🏆 ANIME FIGHT — คู่มือจัดทีมลงบอส & ฐานข้อมูลครบทุกตัวละคร/ไอเทม (Real-Time Dump)

> **อัปเดตล่าสุดจากเกมสด:** ดึงตรงจาก `ReplicatedStorage.Modules.Gameplay` (`BossConfig`, `UnitAbilities`, `ItemConfig`, `DungeonConfig`)  
> **จำนวนข้อมูลในไฟล์:** บอสทั้งหมด `6` ตัว (`Easy / Hard / Impossible`) | ยูนิตทั้งหมด `66` ตัว | ไอเทมที่มีเอฟเฟกต์ทั้งหมด `100` ชิ้น

---

## 📌 1. กฎการซ้อนทับของไอเทมและดีบัฟ (Stacking Rules)

ยึดตามหลักของเกม: **"อันไหนเกมไม่ได้เขียนว่า `stacks` แปลว่าไม่ทับกัน"**

| ประเภท | ทับกันได้ไหม? | รายละเอียด & วิธีจัดของให้คุ้มสุด |
| :--- | :---: | :--- |
| **Personal Stats** (`Crit`, `CritDmg`, `AtkSpd`, `Dodge`, `Lifesteal`, `BossDmg`, `Cleave`) | ✅ **ใช้ได้ทุกคน** | เป็นค่าติดตัวผู้ถือแต่ละคน ใส่ซ้ำหลายตัวได้ตามปกติ (เช่น `ScissorBlade` +30% Crit/+60% CritDmg, `GodspeedTop` +100% AtkSpd Ramp, `AntiMagicDemonSword` +80% Boss Dmg) |
| **DoT Stacks** (`Burn`, `Poison`) | ✅ **ทับกันได้ (`stacks`)** | เกมระบุชัดว่า `stacks, until death` (เช่น `Sin of Pride`, `Flame Hero`, `InfernoKatana`, `TwinShadowFangs`, `MustangIgnitionGloves`) |
| **Team Aura** (`All allies gain ...`) | ❌ **ไม่ทับ (ใส่ 1 ใบพอ)** | เช่น `StarPlatinumCap` (+12% AtkSpd, +12% Dmg), `RoseprismBow` (+8% Dmg), `PowerScouter` (+12% Dmg), `PonzusBeehiveHat` (+15% ManaGain, +8% Dmg) — **ใส่แค่ 1 ใบในทีมก็พอ** ที่เหลือให้ใส่หมวก/อาวุธทำดาเมจส่วนตัว |
| **Healing Cut** (`Wound`, `Despair`, `Poison`) | ❌ **ไม่ทับ (นับค่าสูงสุด)** | เกมระบุชัด: `the strongest healing cut on a unit counts, they don't add up` (`GrinningSkullMask` 50% > `NightHawkGreatsword` 50% > `Chainsaw Devil` / `TwinShadowFangs` 40%) |
| **Sunder** (`+15%` / `+12%` Dmg Taken) | ❌ **ดีบัฟไม่ทับ** | ดีบัฟ Sunder บนเป้าหมายนับแค่ค่าสูงสุด (`ScissorBlade` 15%) แต่ **Stats ส่วนตัว (+30% Crit, +60% CritDmg)** ของ `ScissorBlade` ยังทำงานให้ผู้ถือทุกคน |

---

## 👹 2. ข้อมูลบอสทั้ง 6 ตัว & ระดับความยาก (`BossConfig`)

### ระดับความยาก (Difficulties)
| ระดับ | แนะนำ Power | Boss HP Mult | Boss Dmg Mult | Support HP / Dmg | รางวัล Coins | รางวัล Materials |
| :--- | :--- | :---: | :---: | :---: | :--- | :--- |
| **EASY** | `1M+ Power` | `3500x` | `3.0x` | `5.0x` / `1.0x` | `¥1.0M – 1.5M` | GemShard x10, Vital x2, Finger x3 |
| **HARD** | `3M+ Power` | `4200x` | `6.25x` | `4.5x` / `0.7x` | `¥2.0M – 2.5M` | GemShard x25, Vital x5, Finger x8 |
| **IMPOSSIBLE** | `6M+ Power` | `3467x` *(Unit +15% Spd/Dmg)* | `5.367x` | `4.5x` / `0.7x` | `¥8.0M – 10.0M` | GemShard x50, Vital x10, Finger x15 |

### รายละเอียดบอสทั้ง 6 ตัว
| บอส | Phase 1 → Phase 2 | HP / DMG Mult | Gimmick หลัก | วิธีแก้ทาง (Counter) | ลูกน้อง (Waves & Elites) | Gear ดรอป |
| :--- | :--- | :---: | :--- | :--- | :--- | :--- |
| **DIO** *(The World Over Heaven)* | `The Warld` → `DIO` | `1.25x` / `1.6x` | **ZA WARUDO:** หยุดเวลา `2.5s` (เริ่ม 12s, ทุก 22s/18s) ตัวไม่กัน Stun โดน Freeze + Phase 2 ปามีดใส่ตัวติด Freeze + **Lifesteal 10%** | ตัดฮีล (`Wound`/`Despair`), กันตัวหลังตาย (`Tsunade`+`RoseprismBow` / `BerserkerHelmet`), เบิร์สระหว่างไม่หยุดเวลา | `King Crimsen`, `Muzon`, `Sukana`, `Vigeta` | `DiosThrowingKnives`, `DiosHeartHeadband`, `DiosGoldJacket` |
| **Sung Jinwoo** *(The Shadow Monarch)* | `Sung Jinwo (Monarch)` → `Shadow Monarch` | `1.0x` / `1.2x` | **ARISE:** ขโมยยูนิตฝั่งเราที่ตายไปสู้แทน (HP/DMG 50% พร้อมสกิล+ของครบ) ตอนขึ้น Phase 2 ชุบตัวที่ตายทั้งหมดพร้อมกัน | **ห้ามให้ยูนิตตายเด็ดขาด!** พกฮีล/โล่/กันตาย (`Tsunade`, `MoonpetalBattleDress`) + AoE เคลียร์เงาไวๆ | `Ant`, `Cha-In (Sword Saint)`, `Ant Awakened` | `TwinShadowFangs`, `EclipseCommandersCrown`, `WraithKnightArmor` |
| **Dark Wing** *(The Fourth Espada)* | `Dark Wing (Segunda)` → `Resurreccion` | `1.0x` / `0.837x` | **ESPADA GUARD:** ลดดาเมจที่โดน **60%** ตราบใดที่ลูกน้องยังมีชีวิตอยู่ + Phase 2: `LANZA STORM` (4x AoE 12 studs ทุก 18s) | เน้น **HitAll / AoE** (`Gilgamesh`, `Frost Captain`, `Chainsaw Devil`) ล้างลูกน้องให้เร็วที่สุดเพื่อเปิดเกราะบอส | `Blossom`, `Frost Captain (Bankai)`, `Hollow Lord (Vasto)` | `AzureSpiritBow`, `HornedVoidCrown`, `StarfallArcherUniform` |
| **Adult Gon** *(The Hunter's Rage)* | `Bon` → `Adult Gon` | `1.15x` / `1.3x` | **JAJANKEN:** ทุก 14s/11s ทุบตัวเลือดเยอะสุด (5x/6x) ถ้าตายดาเมจล้นไปตัวถัดไป (2 hops) + Phase 2: เลือด < 30% ตีแรงขึ้น **+40%** | ใส่โล่/ลดดาเมจ/กันตาย (`MoonpetalBattleDress`, `StarfallArcherUniform`, `AmestrisOfficerUniform`) ไม่ให้ Rock ไหลข้ามตัว + เบิร์สช่วง < 30% | `Jin Mor`, `Gocu (Super)`, `Gocu (Instinct)`, `Salamander (Dragon Force)` | `GonsFishingRod`, `LeoriosRoundGlasses`, `GonsGreenJacket` |
| **Saber Alter** *(The Black King of Knights)* | `Knight King (Excalibur)` → `Salter` | `1.0x` / `1.0x` | **EXCALIBUR MORGAN:** ยิงคลื่นเป็นเส้นตรงผ่านกลุ่มหนาสุด (3.5x/4x ทุก 18s/15s) + **NoRevive** + Phase 2: หลังยิงลดดาเมจที่โดน **40% นาน 4s** | **ห้ามพึ่ง Revive** (โดนปิดชุบ!) เน้น Lifesteal + ฮีลสด (`Tsunade`) + เบิร์สช่วง 4s หมด หรือใส่ `Kabutowari` ทะลุลดดาเมจ 25% | `Zolo`, `Cha-In (Sword Saint)`, `Knight King`, `Gilgamesh` | `Excalibur`, `MordredsSecretOfPedigree`, `SabersArmoredDress` |
| **Chainsaw Man** *(The Chainsaw Devil)* | `Denjo` → `Chainsaw Devil` | `1.25x` / `1.6675x` | **BLOOD FEAST:** ฮีลตัวเอง **60% ของดาเมจทั้งฝั่งมัน** + ฮีล **6% Max HP ต่อการฆ่า 1 ตัว** + ตีติด **Wound (-33% ฮีล)** | **ต้องมีตัดฮีล 50%** (`GrinningSkullMask` / `NightHawkGreatsword`) + **ห้ามให้ลูกทีมตาย** (ไม่งั้นบอสฮีล 6% HP) + รีบเคลียร์ก่อน Enrage | `Garo`, `Muzon`, `Cel (Perfect)` | `AngelDevilSword`, `BloodFiendHorns`, `BombFiendApron` |

---

## 🎯 3. เซ็ตจัดทีมแนะนำแยกตามบอส & ระดับ (Meta + กฎไม่ทับกัน)

> **สูตรโครงสร้างทีมหลัก (Core 5 Slots):**  
> - **ตัวทำดาเมจหลัก (2–3 ช่อง):** `Sin of Pride` / `Chainsaw Devil` (x2) / `Adult Gon` / `Resurreccion`  
> - **ตัวล้าง Wave (1 ช่อง):** `Gilgamesh` (เคลียร์ลูกน้อง 50+ ตัว + `Enkidu` ลดดาเมจบอส 30%)  
> - **ตัวประคองทีม (1 ช่องสำหรับ Hard/Impossible):** `Tsunade` (ฮีลทั้งทีม + Katsuyu 3% HP/s) — *สำหรับ Easy สามารถถอด Tsunade ออกใส่ DPS เต็ม 5 ตัวได้เลย*

### สูตรการจัดของแบบ "ไม่เสียช่องซ้ำซ้อน" (Optimal Non-Stacking Loadout)
- **หมวก (`Hat`) — ห้ามใส่ `StarPlatinumCap` เกิน 1 ใบ:**
  - **1 ใบให้ Support (`Tsunade`):** `StarPlatinumCap` (ให้ Aura +12% AtkSpd & +12% Dmg ทั้งทีม)
  - **4 ใบให้ DPS หน้า:** เลือกตามบอสระหว่าง `HornedVoidCrown` (+15% Crit, +40% CritDmg, +35% Spd หลังสกิล), `EclipseCommandersCrown` (+20% Crit <50% HP + ชุบเงาลูกน้อง), `BerserkerHelmet` (ดูดเลือด 10% + อมตะ 2s/Frenzy), `GrinningSkullMask` (**ต้องมี 1 ใบ** สำหรับ DIO / Chainsaw Man เพื่อตัดฮีล 50% + ลดดาเมจบอส 12%)
- **อาวุธ (`Weapon`):**
  - **1–2 เล่ม:** `ScissorBlade` (เลี้ยง Sunder +15% Dmg Taken + ได้ +30% Crit/+60% CritDmg)
  - **ตัวตีบอสเดี่ยวหลัก (Sin of Pride / Chainsaw Devil):** `AntiMagicDemonSword` (+80% Boss/Elite Dmg!) หรือ `ScissorBlade` (ถ้าเน้น Crit สูงสุด) หรือ `Kabutowari` (สำหรับ Saber Alter / บอสที่มี Damage Reduction)
  - **Support (`Tsunade`):** `RoseprismBow` (ฮีลตัวเลือดน้อยสุด + ล้างดีบัฟ + Aura +8% Dmg ทั้งทีม)
- **เสื้อ (`Clothing`):**
  - **สายสปีดรัน (DPS หลักที่ยืนไหว):** `GodspeedTop` (+30% Dodge, -12% Dmg Taken, +3% AtkSpd/s สูงสุด +100%)
  - **ตัวหลัง/กันตาย (สำหรับ Hard/Impossible):** `MoonpetalBattleDress` (1 ใบกันตายทั้งทีมเหลือ 1 HP อมตะ 1.5s) หรือ `StarfallArcherUniform` (บล็อก 3 ฮิต + เริ่ม 30% Mana)

### ตารางสรุปทีมสำหรับบอสทั้ง 6 ตัว (ระดับ Impossible / Hard)
| บอส | ทีม 5 ตัวแนะนำ | คีย์ไอเทมที่ต้องมี (1 ชิ้นต่อทีม) | หมายเหตุปรับสำหรับระดับ Easy |
| :--- | :--- | :--- | :--- |
| **DIO** *(พิสูจน์แล้ว 1:09)* | `Sin of Pride`, `Chainsaw Devil` x2, `Gilgamesh`, `Tsunade` | `GrinningSkullMask` (1), `StarPlatinumCap` (1), `RoseprismBow` (1), `ScissorBlade` (1–4) + `AntiMagicDemonSword` (ตัวหลัก), `GodspeedTop` (4–5) | ถอด `Tsunade` ใส่ `Frost Captain` / `Resurreccion` + `GodspeedTop` x5 |
| **Sung Jinwoo** | `Sin of Pride`, `Chainsaw Devil` x2, `Gilgamesh`, `Tsunade` | `MoonpetalBattleDress` (1–2 กันตายห้ามโดน Arise), `StarPlatinumCap` (1), `RoseprismBow` (1) | ใส่ AoE หนัก (`Gilgamesh` + `Frost Captain`) เคลียร์เงาไวๆ |
| **Dark Wing** | `Sin of Pride`, `Chainsaw Devil`, `Gilgamesh`, `Frost Captain (Bankai)`, `Tsunade` | เน้น HitAll/AoE ล้างลูกน้องเปิดเกราะ 60% + `MoonpetalBattleDress` กัน Lanza Storm | ถอด `Tsunade` ใส่ `Chainsaw Devil` ตัวที่ 2 |
| **Adult Gon** | `Sin of Pride`, `Chainsaw Devil` x2, `Gilgamesh`, `Tsunade` | `MoonpetalBattleDress` + `BerserkerHelmet` ให้ตัวเลือดสูงสุดกัน Rock ไหลข้ามตัว | ถอด `Tsunade` เน้นเบิร์สช่วง < 30% HP |
| **Saber Alter** | `Sin of Pride`, `Chainsaw Devil` x2, `Gilgamesh`, `Tsunade` | `Kabutowari` (ทะลุเกราะ Mana Burst 40%) + `BerserkerHelmet` (ดูดเลือดแทน Revive ที่โดนปิด) | ถอด `Tsunade` ใส่ `Resurreccion` |
| **Chainsaw Man** | `Sin of Pride`, `Chainsaw Devil` x2, `Gilgamesh`, `Tsunade` | **บังคับ `GrinningSkullMask` (ตัดฮีล 50%)** + `MoonpetalBattleDress` (ห้ามใครตายไม่งั้นบอสฮีล 6% HP) | คง `GrinningSkullMask` ไว้เสมอแล้วอัด DPS 5 ตัว |

---

## 🔄 4. วิธีอัปเดตฐานข้อมูลนี้แบบเรียลไทม์

เมื่อเกมมีแพตช์เพิ่มบอสใหม่, ยูนิตใหม่ หรือไอเทมใหม่ สามารถพิมพ์บอก AI ในแชทนี้ว่า:
> `"อัปเดต BOSS_TEAM_GUIDE.md จากเกมตอนนี้ให้หน่อย"`

AI จะดึงข้อมูลสดจาก `BossConfig`, `UnitAbilities`, `ItemConfig`, และ `DungeonConfig` ผ่าน `roblox-mcp` แบบ Read-Only มาทับตารางด้านล่างให้ทันทีโดยไม่กระทบเซสชันเกม

---

## 🧬 5. ฐานข้อมูลยูนิตทั้งหมดในเกม (66 ตัว — Power คำนวณที่ Lv.250, 5★, Diamond, SSS)

| ชื่อยูนิต | Archetype | Role | Max Power (SSS) | ความสามารถ (Skill / Combo / Passive) |
| :--- | :--- | :--- | :---: | :--- |
| **Adult Gon** | Bruiser | Brawler | 3426696 | Skill: Jajanken: Rock (Limitless): every 4th attack he crushes the highest-HP enemy for 6.5x Damage - if it dies, the rest of the blow rolls on into the next highest-HP enemy (up to 3 more).<br>P1: Contract and Vow: +35% Damage below 50% HP, and he heals for 10% of the damage he deals. |
| **Ant** | Tank | - | 610675 | Skill: Royal Guard: takes 40% of the damage dealt to the lowest-HP ally.<br>Combo: Royal Tail: every 3rd attack is a tail strike for 2x Damage that stuns for 1s. |
| **Ant Awakened** | Tank | - | 3370447 | Skill: Awakened Guard: takes 25% of the damage dealt to every ally; +1% Damage per hit taken.<br>Combo: Royal Tail Storm: every 3rd attack hits everyone near the target for 2x Damage. |
| **Asta** | Bruiser | Brawler | 3509539 | Skill: Black Meteorite: every 4th attack he leaps and smashes his anti-magic sword down - 3x Damage to every enemy within 9 studs of his target, draining 50% of their max Mana.<br>P1: Anti-Magic: deals 2x Damage to Casters and takes 25% less damage from magic (Caster) attacks. |
| **Baruca** | Duelist | Skirmisher | 57397 | Skill: Ice Elf Chief: frost-dagger slashes Chill the target (25% slower until it dies). 10% chance to dodge.<br>Combo: Frost Fang: every 3rd attack Freezes the target solid for 1.5s and deals 2x Damage. |
| **Bird Guy** | Assassin | - | 405594 | Skill: Phoenix Talon: every 4th attack he bursts into blue flames - ALL his attacks crit for 3s. Attacks have a 50% chance to Burn (stacks, until death).<br>P1: Rebirth: revives once at 30% HP. |
| **Blossom** | Assassin | Assassin | 2559666 | Skill: Bankai, Katen Kyokotsu: Karamatsu Shinju: every 5th attack the tragedy's four acts cut ALL enemies for 2.4x Damage.<br>P1: Kageoni: 20% chance to strike from the shadows for a 2x crit.<br>P2: Takeoni: heals for 8% of the damage he deals. |
| **Bon** | Bruiser | Brawler | 2706525 | Skill: Jajanken: Rock!: every 4th attack he pours all his Nen into one fist - 6x Damage to the highest-HP enemy.<br>P1: Limitless Vow: +30% Damage while below 50% HP. |
| **Cel (Perfect)** | Tank | - | 596779 | Skill: Cell Juniors: every 5th attack spawns 2 Cell Juniors (30% of his stats) that fight for 8s.<br>P1: Perfect Cells: revives once at 50% HP and gains +10% Damage. |
| **Celeste** | Caster | - | 891621 | Skill: Starfall: every attack rains cosmic starlight over ALL enemies. |
| **Cha-In (Off Duty)** | Duelist | - | 59003 | Skill: Light Step: 15% chance to dodge attacks.<br>Combo: Sword Dance: every 3rd attack is a spinning cut for 1.8x Damage that heals her for 20% of it. |
| **Cha-In (Sword Saint)** | Duelist | - | 172763 | Skill: Light Step: 15% chance to dodge attacks.<br>Combo: Sword Dance: every 3rd attack is a spinning cut for 2.4x Damage that heals her for 30% of it. |
| **DIO** | Caster | Stand | 3172518 | Skill: ZA WARUDO: every 6th attack he stops time for 2.5s - DIO throws a knife into every frozen enemy (1.2x Damage each) and they're left Sundered (take 25% more damage until they die).<br>P1: The World: DIO hangs back farther than anyone and sends his Stand out - every attack is a MUDA barrage of 4 hits (128% Damage in total) from up to 34 studs away. |
| **Dark Wing (Segunda)** | Caster | Mage | 2320551 | Skill: Lanza del Relampago: every 5th attack he hurls a spear of green lightning that explodes for 3x Damage on every enemy within 12 studs of his target.<br>P1: High-Speed Regeneration: heals 2% of max HP every second. |
| **Denjo** | Bruiser | - | 439434 | Skill: Chain Spin: every 4th attack he whirls his chains around him, hitting ALL enemies within 10 studs for 1.6x Damage.<br>Combo: Chainsaw Rampage: every 3rd attack shreds the target 4 times for 2x Damage in total, leaving it Wounded (heals 40% less until it dies).<br>P1: Rev Up: heals himself for 10% of damage dealt. |
| **Flame Hero (Hellflame)** | Bruiser | Brawler | 3491417 | Skill: Prominence Burn: every 5th attack he erupts in a pillar of flame - 4.2x Damage to every enemy within 12 studs of his target.<br>P1: Hellflame: his blows Burn (5% Damage per second, stacks, until it dies). |
| **Frost Captain (Bankai)** | Caster | Mage | 3061009 | Skill: Hyoten Hyakkaso: every 5th attack snowflakes fall across the whole battlefield - ALL enemies take 2.8x Damage.<br>P1: Daiguren Hyorinmaru: his ice-dragon strikes Chill the target (25% slower). |
| **Garo** | Tank | - | 234325 | Skill: Monster Adaptation: +5% max HP and Damage each time he is hit (max 10 stacks).<br>Combo: Whirlwind Iron Cutting Fist: every 3rd attack hits everyone near the target for 1.6x Damage. |
| **Gear 4** | Tank | - | 3090733 | Skill: Rubber Rebound: reflects 20% of damage taken back at the attacker.<br>Combo: King Kong Gun: every 3rd attack is a giant fist for 2.5x Damage around the target, knocking them back. |
| **Gilgamesh** | Caster | Mage | 3196053 | Skill: Enuma Elish: every 5th attack Ea splits the world - ALL enemies take 2.6x Damage, anything left under 10% HP is erased (not bosses), and Enkidu chains the hardest-hitting enemy (it deals 30% less damage for 3s).<br>P1: Gate of Babylon: every attack also fires 3 treasures from the Gate at random enemies for 30% Damage each. |
| **Gocu** | Bruiser | - | 33705 | Skill: Kamehameha: every 5th attack fires a ki wave that hits all enemies in a line for 2x Damage. |
| **Gocu (Instinct)** | Duelist | - | 2242885 | Skill: Autonomous Blitz: every 5th attack he vanishes and strikes the 3 strongest enemies in an instant for 2.2x Damage each.<br>P1: Autonomous Dodge: 35% chance to dodge; counterattacks after every dodge. |
| **Gocu (Super)** | Bruiser | - | 110707 | Skill: Spirit Bomb: every 5th attack hurls a giant Spirit Bomb that explodes for 3x Damage on every enemy within 10 studs of his target.<br>P1: Golden Aura: +10% Damage for each floor cleared this run (stacks up to 5). |
| **God of Prophecy** | Bruiser | Brawler | 3346677 | Skill: Divine Slam: every 3rd attack he slams the ground, knocking up every enemy within 9 studs for 2.6x Damage - they stay down for 1.5s.<br>Combo: Prophecy Barrage: every 3rd attack is a 3-hit combo for 2.4x Damage in total.<br>P1: God of Prophecy: heals for 12% of the damage he deals, and starts every fight behind a shield worth 40% of his max HP. |
| **GreyBeard** | Tank | - | 496860 | Skill: Black Hole: every 4th attack drags ALL enemies into a vortex of darkness in front of him for 1.4x Damage and stuns them for 1s.<br>P1: Yami Yami: his darkness swallows 20% of the damage from basic attacks. |
| **Gujo** | Caster | - | 1733117 | Skill: Hollow Purple: every 6th attack erases everything in a line for 3.2x Damage.<br>Combo: Reversal: Red: every 3rd attack blasts the target back for 1.8x Damage.<br>P1: Infinity: ignores the first hit each floor. |
| **Inosake** | Bruiser | - | 20564 | Skill: Beast Charge: taunts all enemies for 3s when dropping below 50% HP.<br>Combo: Beast Breathing, Second Fang: every 3rd attack is an X-slash for 1.6x Damage that hits 2 enemies. |
| **Itachu** | Caster | - | 236583 | Skill: Amaterasu: every 6th attack sets ALL enemies alight with black flames that never go out (6% Damage per second, stacks).<br>Combo: Tsukuyomi: every 3rd attack traps the target in a genjutsu, stunning it for 2s. |
| **Itadoro** | Bruiser | - | 21057 | Skill: Divergent Fist: cursed energy hits a beat after his fist.<br>Combo: Black Flash: every 3rd attack is a black-lightning strike for 2.5x Damage. |
| **Jin Mor** | Bruiser | Brawler | 283349 | Skill: Ruyi Jingu Bang: every 5th attack slams the giant staff for 2.5x Damage around the target and stuns them for 1s.<br>Combo: Monkey King Staff: every 3rd attack extends the staff through the line behind the target for 2x Damage. |
| **Joy Boy** | Caster | Mage | 2353500 | Skill: Gum-Gum Bajrang Gun: every 5th attack a fist the size of an island crashes down for 3.2x Damage on every enemy within 12 studs of his target.<br>P1: Drums of Liberation: allies gain +10% Speed; his rubber body takes 20% less damage from basic attacks. |
| **Katakuro** | Tank | - | 418082 | Skill: Future Sight: 20% chance to dodge any attack.<br>Combo: Mochi Pound: every 3rd attack is a giant mochi fist for 1.8x Damage that stuns for 1s. |
| **King Crimsen** | Support | Stand | 1438459 | Skill: King Crimson: every 12th attack erases time - enemies miss for 2s and the team's next attack crits.<br>P1: Epitaph: 20% chance to dodge attacks. |
| **Knight King (Excalibur)** | Tank | Guardian | 3280779 | Skill: Excalibur: every 5th attack she unleashes the Sword of Promised Victory - a beam of light through every enemy in a line for 2.6x Damage.<br>P1: Avalon: heals 1.5% of max HP every second, and the first time she falls she rises again with 50% HP.<br>P2: Instinct: parries 20% of attacks and instantly counterattacks for 2x Damage. |
| **Lamillion** | Tank | Guardian | 3556138 | Skill: Permeation: 30% of attacks pass straight through him, and he counterattacks after every one.<br>Combo: Phantom Menace: every 3rd attack he resurfaces behind the target for 2.2x Damage to everyone near it. |
| **Lelouche** | Support | - | 251219 | Skill: Geass Command: every 6th attack makes the strongest enemy skip 2 attacks.<br>P1: Absolute Command: allies gain +15% Speed. |
| **Lucy** | Tank | - | 13402 | Skill: Rubber Body: takes 25% less damage from basic attacks.<br>Combo: Gum-Gum Bazooka: every 3rd attack is a double palm strike for 1.8x Damage that knocks the target back. |
| **Maky** | Duelist | - | 55286 | Skill: Cursed Naginata: attacks pierce and hit 2 enemies.<br>Combo: Heavenly Sweep: every 3rd attack spins the naginata for 1.5x Damage to everyone near the target. |
| **Muzon** | Tank | - | 447112 | Skill: Endless Regeneration: heals 3% of max HP every second. Flesh whips hit 2 enemies.<br>Combo: Blood Whip: every 3rd attack lashes everyone near the target for 1.5x Damage, healing 30% of it. |
| **Noruto** | Bruiser | Brawler | 9355 | Skill: Shadow Clone Jutsu: every 4th attack summons 2 shadow clones (35% of his stats) that fight for 8s. |
| **Noruto (Sage)** | Caster | Brawler | 75268 | Skill: Rasenshuriken: every 4th attack hurls a wind shuriken that explodes for 2x Damage around the target and Chills them (30% slower until they die).<br>P1: Sage Mode: all allies gain +10% Damage. |
| **Noruto (Six Paths)** | Support | - | 534580 | Skill: Yin-Yang Healing: every 3rd attack heals ALL allies for 120% Damage. |
| **Peine** | Support | - | 171971 | Skill: Almighty Push: every 5th attack blasts ALL enemies away for 1x Damage - they're sent flying, breaking their formation, and stay down for 2s. |
| **Rengaku** | Duelist | - | 542510 | Skill: Flame Breathing, Ninth Form: Rengoku: every 5th attack he charges through the line as a flame dragon - 3x Damage to his target, 1.5x to everyone he passes. Attacks have a 35% chance to Burn (stacks, until death).<br>P1: Set Your Heart Ablaze: +25% Damage while below 50% HP. |
| **Resurreccion** | Caster | Mage | 3025753 | Skill: Lanza del Relampago: every 5th attack he hurls a giant spear of green lightning that explodes for 3.8x Damage on every enemy within 15 studs of his target.<br>P1: Segunda Etapa: fights at range, but when an enemy closes in on him he draws his lance and duels it (+50% Attack Speed, +25% Damage, +15% Dodge).<br>P2: High-Speed Regeneration: heals 3% of max HP every second. |
| **Roshii** | Support | Buffer | 14389 | Skill: Turtle Hermit Training: a century of training - all allies gain +10% Damage.<br>Combo: Turtle Staff Slam: every 3rd attack cracks the ground for 1.8x Damage and stuns the target for 0.75s. |
| **Saitamo** | Bruiser | - | 107601 | Skill: Serious Punch: every 3rd attack deals 5x Damage to the highest-HP enemy. |
| **Sakuro** | Support | - | 32432 | Skill: Mystical Palm Technique: every 3rd attack heals EVERY ally within range of her for 160% Damage.<br>Combo: Cherry Blossom Impact: every 3rd attack shatters the ground for 1.8x Damage to everyone near the target, stunning for 0.5s. |
| **Salamander (Dragon Force)** | Bruiser | Brawler | 3706762 | Skill: Crimson Lotus: Exploding Flame Blade: every 4th attack he crashes down on his target in a spiral of flame - 2.4x Damage to every enemy within 10 studs, and every Burn on them explodes at once (3 seconds of it, instantly).<br>P1: Fire Dragon's Iron Fist: his flaming fists Burn (6% Damage per second, stacks, until it dies).<br>P2: Dragon Force: +4% Damage for every Burning enemy on the field (max +24%). |
| **Sasoke** | Assassin | - | 59069 | Skill: Chidori: every 4th attack he dashes through his target with a lightning blade for 3x Damage and stuns it for 0.5s.<br>P1: Sharingan: 20% chance to crit for 2x Damage. |
| **Shadow Monarch** | Assassin | Monarch | 2988003 | Skill: Ruler's Authority: every 5th attack slams ALL enemies for 2.8x Damage.<br>P1: Arise: defeated enemies rise as shadows (60% of their stats) that fight for him (max 5).<br>P2: Monarch's Ascent: every kill by him or his shadows gives +4% Damage, +4% max HP and +2% Armor Pierce (max 25), until he dies. Shadow Sovereign: +25% damage to bosses and elites. His shadows use their own abilities. |
| **Smash Hero (Full Cowl)** | Duelist | Skirmisher | 2674517 | Skill: Delaware Smash: Air Force: every 4th attack he flicks a blast of compressed air through every enemy in a line for 3x Damage.<br>P1: Full Cowl: One For All flows through his whole body - 20% chance to dodge attacks. |
| **Sukana** | Caster | - | 169731 | Skill: Malevolent Shrine: every 5th attack opens his domain and dismantles ALL enemies for 3x Damage. |
| **Sung Jinwo (Monarch)** | Assassin | Monarch | 1914807 | Skill: Ruler's Authority: every 5th attack slams ALL enemies for 2x Damage.<br>P1: Arise: defeated enemies rise as shadows (40% of their stats) that fight for him (max 3). |
| **Tanjeru** | Duelist | - | 17151 | Skill: Water Breathing: flowing water-blade slashes.<br>Combo: Hinokami Kagura, Dance: every 3rd attack is a sun-flame slash for 2x Damage that Burns (8% Damage per second, stacks, until it dies). |
| **The Warld** | Caster | Stand | 2115796 | Skill: ZA WARUDO: every 6th attack stops time - enemies freeze for 2s (then resist it for 7s) and take +15% damage for the rest of the fight.<br>Combo: Knife Throw: every 3rd attack throws knives at 4 enemies for 2x Damage. |
| **Toju** | Assassin | - | 186514 | Skill: Heavenly Restriction: +50% Damage against Support enemies.<br>Combo: Playful Cloud: every 3rd attack is a crushing staff blow for 2.5x Damage that knocks the target back. |
| **Tsunade** | Support | - | 2518245 | Skill: Katsuyu: every 3rd attack her Mystical Palm heals EVERY ally for 180% Damage, then Katsuyu's slugs cling to them (every player's units too), healing 3% of their max HP every second for 6s.<br>Combo: Heavenly Foot of Pain: every 3rd attack her heel cracks the ground for 2.6x Damage to everyone near the target, stunning for 0.5s.<br>P1: Creation Rebirth: the first time she falls she rises again with 50% HP. |
| **Vigeta** | Caster | Mage | 3438934 | Skill: Big Bang Attack: every 5th attack he hurls a massive ball of ki where the enemies are packed tightest - it detonates for 3.6x Damage on every enemy within 18 studs.<br>P1: Ultra Ego: every hit he takes makes him hit 3% harder (max +45%) - the more he's beaten, the more he destroys. |
| **Vigilante** | Duelist | Skirmisher | 3071317 | Skill: One For All: every 4th attack he uses the next quirk in turn - Air Force (3.6x through a line), Blackwhip (pulls every enemy in for 1.8x, 0.6s stun), Gearshift (dashes through the line for 3.4x, 1.6x to everyone passed) and Smokescreen (enemies miss for 1.5s).<br>P1: Danger Sense: 25% chance to dodge attacks, and he counterattacks after every dodge. |
| **Zenitsa** | Duelist | - | 12614 | Skill: Thunder Breathing, First Form: Thunderclap and Flash: every 4th attack he vanishes in a lightning dash through the enemy line - 3x Damage to his target (paralysing it for 0.4s), 1x to everyone he passes. |
| **Zolo** | Duelist | - | 93693 | Skill: Oni Giri: every 5th attack he cuts through the enemy line with three swords - 2.5x Damage to his target, 1.5x to everyone he passes.<br>P1: Three-Sword Style: each attack hits 3 times for 40% Damage. |
| **Chainsaw Devil** | Bruiser | - | 3368329 | Skill: Chain Spin: every 4th attack he whirls his chains around him, hitting ALL enemies within 13 studs for 2.4x Damage.<br>Combo: Chainsaw Rampage: every 3rd attack shreds the target 4 times for 2.8x Damage in total, leaving it Wounded (heals 40% less until it dies).<br>P1: Rev Up: heals himself for 20% of damage dealt. Every enemy that dies near him gives +5% Damage and +5% Health for the run (max 20).<br>P2: Pochita's Heart: the first time he falls he revs back up with 40% HP. |
| **Hollow Lord (Vasto)** | Assassin | Assassin | 3084873 | Skill: Getsuga Sonido: every 4th attack he Sonido-dashes through the enemy line into their back row - 3.4x Damage to the farthest enemy and 2x to everyone he cuts through on the way.<br>P1: Sonido: 25% chance to strike for a 2.2x crit; his Hollow body heals him for 12% of the damage he deals.<br>P2: Hollow Flash: after killing an enemy he dashes to the weakest enemy and focuses it until it dies; enemies can't target him for 2s after the dash. |
| **Salter** | Tank | Guardian | 4230180 | Skill: Vortigern: every 5th attack she drives Excalibur Morgan into the ground - a storm of black mana bursts around her for 3x Damage to every enemy within 12 studs, then she taunts them all for 3s.<br>P1: Mana Burst: every attack also sends a slash of black mana through the enemy line (40% Damage to everything it passes); takes 20% less damage from basic attacks and heals for 12% of the damage she deals.<br>P2: Tyrant's Will: the first time she falls she rises again with 50% HP. |
| **Sin of Pride** | Bruiser | Brawler | 3469059 | Skill: The One: when his mana fills the sun reaches its peak - a Cruel Sun crashes down where the enemies are packed tightest (3x Damage within 14 studs), and while his mana drains back to 0 (about 5s) he burns like the sun: +70% Damage, +25% Attack Speed, his blows Burn and everything within 12 studs is scorched every second. Mana gained while he burns keeps the sun up longer (up to 15s).<br>P1: Pride: takes 30% less damage, but deals 15% less damage while the sun is down. |

---

## ⚔️ 6. ฐานข้อมูลไอเทมที่มีเอฟเฟกต์ทั้งหมดในเกม (100 ชิ้น — แยกตาม Slot / Rarity / กฎการซ้อนทับ)

> **คำอธิบายแท็ก Stack:** Personal = ค่าติดตัวผู้ถือ (ใส่ซ้ำได้) | STACKS = เอฟเฟกต์ซ้อนทับได้ (เช่น Burn/Poison) | AURA_1_ONLY = บัฟทั้งทีมไม่ทับ (ใส่ 1 ใบพอ) | DEBUFF_NO_STACK = ดีบัฟบนบอสไม่ทับ แต่ Stats ส่วนตัวใช้ได้ทุกคน | NO_STACK(MAX) = นับค่าสูงสุดเพียงอันเดียว

| ชื่อไอเทม (ID) | Slot | Rarity | แหล่งดรอป | สถานะ Stack | เอฟเฟกต์ทั้งหมด |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Frieren White Coat** (`FrierenWhiteCoat`) | Clothing | Bloodmoon | AstralWorld | Personal | Mana Veil: 15% of damage taken is paid from mana instead of HP. Starts each floor with 30% mana. |
| **Gabimaru Shinobi Outfit** (`GabimaruShinobiOutfit`) | Clothing | Bloodmoon | AstralWorld | Personal | Hellfire Body: +8% Dodge. Dodging an attack Burns the attacker (8% Damage per second) and gives +25% Damage for 3s. |
| **Godspeed Top** (`GodspeedTop`) | Clothing | Bloodmoon | RaidShop | Personal | Godspeed: +30% Dodge, takes 12% less damage, +3% Attack Speed every second in a fight (max +100%). |
| **Okabe Lab Coat** (`OkabeLabCoat`) | Clothing | Bloodmoon | PvpShop | Personal | Reading Steiner: Once a floor, when an ally dies, this unit's mana fills instantly. |
| **Scout Regiment Jacket** (`ScoutRegimentJacket`) | Clothing | Celestial | Raid | Personal | Wings of Freedom: +20% Dodge. Takes 12% less damage. |
| **Alchemist's Red Coat** (`AlchemistRedCoat`) | Clothing | Divine | BloodMoonCitadel | Personal | Equivalent Exchange: Takes 15% less damage and regenerates 1.5% max HP every second. |
| **Emperor Cape** (`EmperorCape`) | Clothing | Divine | ? | Personal | Emperor's Will: Taunts at the start of each floor (3s), can't be Stunned or Frozen, takes 20% less damage, reflects 25%. |
| **Fiend Shirt** (`FiendShirt`) | Clothing | Epic | ? | Personal | Fiend Hide: Takes 6% less damage. |
| **Fire & Ice Jacket** (`FireIceJacket`) | Clothing | Epic | ? | Personal | Fire & Ice: Attackers have a 25% chance to Burn or Freeze (0.5s). |
| **Amestris Officer Uniform** (`AmestrisOfficerUniform`) | Clothing | Godly | ? | Personal | State Alchemist: Takes 12% less damage. Every time this unit uses its ability, it transmutes a shield worth 20% of max HP. / Will of Fire: Regenerates 2% max HP every second. |
| **Bomb Fiend Apron** (`BombFiendApron`) | Clothing | Godly | Chainsaw Man | Personal | Pin Pull: Every 5th attack throws a bomb: 1.5x Damage to all enemies within 8 studs. Dropping below 30% HP detonates: 2.5x around it and heals 15% max HP (once a floor, 30s cooldown). Explosions ignore Reflect. / Akatsuki Cloak: Reflects 15% of damage taken back at the attacker. |
| **DIO's Gold Jacket** (`DiosGoldJacket`) | Clothing | Godly | DIO | Personal | The World: Dropping below 30% HP stops time for 1.5s: every enemy freezes (Stun-immune enemies don't). Once a floor, 30s cooldown. / Akatsuki Cloak: Reflects 15% of damage taken back at the attacker. |
| **Ember Rescue Coat** (`EmberRescueCoat`) | Clothing | Godly | BossShop | Personal | Fire Eater: Can't be Burned. Heals 1% max HP a second for each Burning enemy within 10 studs (max 3%). Every 25 hits taken it releases a fire wave that Burns enemies within 10 studs (8% Damage per second). / Equivalent Exchange: Takes 15% less damage and regenerates 1.5% max HP every second. |
| **Gon's Green Jacket** (`GonsGreenJacket`) | Clothing | Godly | Gon | AURA_1_ONLY | Never Give Up: All allies have +12% max HP. Every time an ally falls, the rest of the team deals +15% damage for the floor (max +30%). / Symbol of Peace: Can't be Stunned or Frozen. Takes 12% less damage. |
| **Meliodas's Boar Hat Uniform** (`MeliodasBoarHatUniform`) | Clothing | Godly | World 8 Impossible boss | Personal | Full Counter: Every 8s the next enemy ability that hits this unit is countered: up to 40% of its max HP is blocked and sent back at 2x. / Wings of Freedom: +20% Dodge. Takes 12% less damage. |
| **Moonpetal Battle Dress** (`MoonpetalBattleDress`) | Clothing | Godly | BattlePass | Personal | Soul Gem: When an ally (or itself) would die, they stay at 1 HP and are invincible for 1.5s (once a floor, 30s cooldown; each unit can be saved once a floor). / Will of Fire: Regenerates 2% max HP every second. |
| **Psyger-0's White Armor** (`Psyger0WhiteArmor`) | Clothing | Godly | ? | Personal | Psyger Barrier: While above 40% HP, allies within 12 studs (itself included) take 12% less damage. / Equivalent Exchange: Takes 15% less damage and regenerates 1.5% max HP every second. |
| **Saber's Armored Dress** (`SabersArmoredDress`) | Clothing | Godly | Saber Alter | Personal | Avalon: Revives once per run at 50% HP (a unit with its own revive gets +20% HP on that revive instead of a second life). Takes 15% less damage while above 50% HP. / Will of Fire: Regenerates 2% max HP every second. |
| **Starfall Archer Uniform** (`StarfallArcherUniform`) | Clothing | Godly | Dark Wing | Personal | Blut Vene: 3 charges a floor: each blocks one hit (up to 15% of max HP). Its ability restores a charge (at most every 6s). Burn and Poison deal 50% less to it, and it can't be Chilled. / Mana Veil: 15% of damage taken is paid from mana instead of HP. Starts each floor with 30% mana. |
| **Wraith Knight Armor** (`WraithKnightArmor`) | Clothing | Godly | Sung Jinwoo | Personal | Knight's Parry: Every 10s the next hit taken is parried (no damage) and countered for 100% Damage. Can't be critically hit. / Wings of Freedom: +20% Dodge. Takes 12% less damage. |
| **Captain's Haori** (`CaptainHaori`) | Clothing | Heroic | ? | Personal | Captain's Command: Taunts all enemies for 2.5s at the start of each floor. Takes 10% less damage. |
| **Hero Cape** (`HeroCape`) | Clothing | Heroic | ? | Personal | Hero's Return: Revives once per run at 40% HP. |
| **Symbol of Peace Suit** (`SymbolOfPeaceSuit`) | Clothing | Heroic | ? | Personal | Symbol of Peace: Can't be Stunned or Frozen. Takes 12% less damage. |
| **Devil Hunter Coat** (`DevilHunterCoat`) | Clothing | Legendary | ? | Personal | Devil Hunter: Takes 8% less damage. Below 40% HP, gains a 25% max HP shield (once a floor). |
| **Sorcery School Jacket** (`SorcerySchoolJacket`) | Clothing | Legendary | ? | Personal | Cursed Barrier: Starts every floor with a 20% max HP shield. |
| **Red Cloud Cloak** (`RedCloudCloak`) | Clothing | Mythic | ? | Personal | Akatsuki Cloak: Reflects 15% of damage taken back at the attacker. |
| **Village Leader Cloak** (`VillageLeaderCloak`) | Clothing | Mythic | ? | Personal | Will of Fire: Regenerates 2% max HP every second. |
| **Prince Battle Armor** (`PrinceBattleArmor`) | Clothing | Radiant | ? | Personal | Saiyan Pride: Takes 15% less damage and reflects 20% of it. |
| **Incinerator Arms** (`IncineratorArms`) | Clothing | Secret | ? | Personal | Incinerate Cannon: Takes 15% less damage. Every 3rd attack blasts fire through 5 enemies for 80% damage, Burning them (10% Damage per second). |
| **Spirit Reaper Robe** (`SpiritReaperRobe`) | Clothing | Secret | ? | Personal | Reaper's Veil: Revives once per run at 60% HP. +20% Dodge. |
| **Thunder Haori** (`ThunderHaori`) | Clothing | Secret | Raid | Personal | Thunderclap: +20% Dodge, takes 12% less damage. Attackers have a 25% chance to be paralysed (0.5s). |
| **Gundam V-Fin Helmet** (`GundamVFinHelmet`) | Hat | Bloodmoon | PvpShop | Personal | Newtype Flash: 20% chance to dodge enemy abilities (normally they can't be dodged). |
| **Mayuri Bucket Hat** (`MayuriBucketHat`) | Hat | Bloodmoon | AstralWorld | DEBUFF_NO_STACK | Ashisogi Jizo: Poison on this unit's targets deals +50%, and its Poison also Wounds (40% less healing). |
| **Rudo Goggles** (`RudoGoggles`) | Hat | Bloodmoon | AstralWorld | Personal | Scavenger Sight: +20% Crit Chance against enemies below 50% HP. |
| **Star Platinum Cap** (`StarPlatinumCap`) | Hat | Bloodmoon | RaidShop | AURA_1_ONLY | Star Platinum: +20% Crit Chance. All allies gain +12% Attack Speed and +12% damage. |
| **Fire Fist Hat** (`FireFistHat`) | Hat | Celestial | Raid | AURA_1_ONLY | Fire Fist: Every hit Burns for 8% Damage per second (stacks, until death). All allies deal +8% damage. |
| **Crimson Witch Hat** (`CrimsonWitchHat`) | Hat | Divine | BloodMoonCitadel | Personal | Explosion!: Attacks blast 35% damage onto every enemy near the target. +15% Mana Gain. |
| **Straw Hat** (`StrawHat`) | Hat | Divine | ? | AURA_1_ONLY | King of the Pirates: All allies gain +10% Attack Speed and +10% damage. |
| **Boar Mask** (`BoarMask`) | Hat | Epic | ? | Personal | Beast Instinct: +20% damage while below 50% HP. |
| **Eraser Goggles** (`EraserGoggles`) | Hat | Epic | ? | DEBUFF_NO_STACK | Erasure: Hits drain 8 mana from the target and Wound it (30% less healing). |
| **Berserker Helmet** (`BerserkerHelmet`) | Hat | Godly | ? | Personal | Berserker Armor: Dropping to 25% HP makes this unit invincible for 2s (it takes no damage) and sends it on a 5s frenzy: +60% Attack Speed, +30% Damage, heals 15% of damage dealt. Then a 15s cooldown (clearing a floor or wave doesn't reset it). / Bloodthirst: Heals for 10% of damage dealt. |
| **Blood Fiend Horns** (`BloodFiendHorns`) | Hat | Godly | Chainsaw Man | Personal | Blood Hammer: Every 4th attack spends 5% of current HP on a blood hammer: 2.5x Damage to the target (shields take double) and 1.2x to enemies within 6 studs, then heals back 1.5x the HP spent. / Beast Instinct: +20% damage while below 50% HP. |
| **Cinder Rescue Helmet** (`CinderRescueHelmet`) | Hat | Godly | BossShop | Personal | Rescue: When an ally drops below 30% HP: taunts all enemies for 2s, shields that ally for 15% of their max HP and removes their Burn, Poison, Stun and Freeze (12s cooldown). Can't be Burned. / Symbol of Peace: Can't be Stunned or Frozen. Takes 12% less damage. |
| **DIO's Heart Headband** (`DiosHeartHeadband`) | Hat | Godly | DIO | Personal | Vampire: Heals for 15% of damage dealt, and every kill heals 6% of max HP. / Scavenger Sight: +20% Crit Chance against enemies below 50% HP. |
| **Eclipse Commander's Crown** (`EclipseCommandersCrown`) | Hat | Godly | Sung Jinwoo | Personal | Arise: Enemies it kills rise as its shadows for 8s with 30% of their stats (max 2; not bosses or elites). Enemies it kills can't revive. / Scavenger Sight: +20% Crit Chance against enemies below 50% HP. |
| **Gowther's Broken-Horn Helm** (`GowthersBrokenHornHelm`) | Hat | Godly | World 8 Impossible boss | DEBUFF_NO_STACK | Invasion: Every 6th attack scrambles its target's mind: for 2s it attacks its own allies (not bosses; once every 8s per enemy; Stun / Freeze immunity resists it). / Erasure: Hits drain 8 mana from the target and Wound it (30% less healing). |
| **Grinning Skull Mask** (`GrinningSkullMask`) | Hat | Godly | BattlePass | NO_STACK(MAX) | Despair: Hits make the target deal 12% less damage and heal or lifesteal 50% less for 4s (the strongest healing cut on a unit counts, they don't add up). / Erasure: Hits drain 8 mana from the target and Wound it (30% less healing). |
| **Horned Void Crown** (`HornedVoidCrown`) | Hat | Godly | Dark Wing | Personal | Segunda Etapa: After its ability: +35% Attack Speed and regenerates 2% max HP a second for 4s. Hierro: no single hit takes more than 35% of its max HP, and execute effects don't work on it. / Sniper King: +15% Crit Chance and +40% Crit Damage. |
| **Leorio's Round Glasses** (`LeoriosRoundGlasses`) | Hat | Godly | Gon | STACKS | Doctor's Care: Heals on this unit's team (from healers and items, not lifesteal) are 25% stronger. Stacks with other copies (up to +75%). / Room: Gains 30 mana after every ability. |
| **Mordred's Secret of Pedigree** (`MordredsSecretOfPedigree`) | Hat | Godly | Saber Alter | Personal | Secret of Pedigree: Can't be taunted, and deals +25% damage to Tanks and to taunting enemies. / Beast Instinct: +20% damage while below 50% HP. |
| **Ponzu's Beehive Hat** (`PonzusBeehiveHat`) | Hat | Godly | ? | AURA_1_ONLY | Hive Mind: All allies gain +15% Mana Gain. / Hokage's Blessing: All allies deal +8% damage. |
| **Village Leader Hat** (`VillageLeaderHat`) | Hat | Heroic | ? | AURA_1_ONLY | Hokage's Blessing: All allies deal +8% damage. |
| **Chainsaw Headgear** (`ChainsawHeadgear`) | Hat | Legendary | ? | Personal | Rev Engine: +2% Attack Speed every second in a fight (max +40%, resets each floor). |
| **Sniper King Mask** (`SniperKingMask`) | Hat | Legendary | ? | Personal | Sniper King: +15% Crit Chance and +40% Crit Damage. |
| **Rookie Hero Mask** (`RookieHeroMask`) | Hat | Mythic | ? | Personal | Plus Ultra: +2% damage with every attack this floor (max +30%). |
| **Surgeon Hat** (`SurgeonHat`) | Hat | Mythic | ? | Personal | Room: Gains 30 mana after every ability. |
| **Hollow Mask** (`HollowMask`) | Hat | Radiant | ? | Personal | Hollowfication: Heals for 12% of damage dealt. +20% damage below 50% HP. |
| **Limitless Blindfold** (`LimitlessBlindfold`) | Hat | Secret | ? | Personal | Six Eyes: +20% Dodge, +25% Mana Gain, and 15% chance on hit to Freeze for 1s. |
| **Power Scouter** (`PowerScouter`) | Hat | Secret | Raid | AURA_1_ONLY | Power Level: All allies deal +12% damage. +30% Mana Gain. |
| **Anti-Magic Demon Sword** (`AntiMagicDemonSword`) | Weapon | Bloodmoon | RaidShop | Personal | Anti-Magic: Attacks can't be dodged. +80% damage to bosses and elites, +30% to bigger enemies. Every 3rd attack cleaves 4 more enemies for full damage. |
| **Enjin Umbrella** (`EnjinUmbrella`) | Weapon | Bloodmoon | AstralWorld | Personal | Umbrella Guard: The first enemy ability that hits this unit each floor is blocked, and 50% of it is reflected. |
| **Frieren Ruby Staff** (`FrierenRubyStaff`) | Weapon | Bloodmoon | AstralWorld | Personal | Zoltraak: Abilities also hit the nearest other enemy for 60% of their damage. |
| **Sagiri Executioner Katana** (`SagiriExecutionerKatana`) | Weapon | Bloodmoon | PvpShop | Personal | Asaemon Cut: +80% damage to enemies below 25% HP. A kill makes the next attack instant. |
| **Giant Slayer Blade** (`GiantSlayerBlade`) | Weapon | Celestial | ? | Personal | Giant Slayer: +60% damage to bosses and elites, +25% to enemies with more max HP. Executes below 10% HP. |
| **Judgment Chains** (`JudgmentChains`) | Weapon | Celestial | Raid | Personal | Chain Jail: 15% chance on hit to bind the target (Stun 0.8s). +40% damage to bosses and elites, +20% to enemies with more max HP. |
| **Inferno Katana** (`InfernoKatana`) | Weapon | Divine | ? | STACKS | Inferno: Every hit Burns for 10% Damage per second (stacks, until death). |
| **Shadow Longsword** (`ShadowLongsword`) | Weapon | Divine | ? | Personal | Rageblade: +3% Attack Speed every second in a fight (max +120%, resets each floor). |
| **Silent Waltz Scythe** (`SilentWaltzScythe`) | Weapon | Divine | BloodMoonCitadel | Personal | Silent Waltz: Every 3rd attack reaps 4 more enemies for 70% damage. Heals for 10% of damage dealt. |
| **Blast Gauntlet** (`BlastGauntlet`) | Weapon | Epic | ? | Personal | Blast Knuckle: 12% chance on hit to Stun for 0.6s. |
| **Blood Hammer** (`BloodHammer`) | Weapon | Epic | ? | Personal | Bloodthirst: Heals for 10% of damage dealt. |
| **Ratio Cleaver** (`RatioCleaver`) | Weapon | Epic | ? | Personal | Weak Point: +10% Crit Chance and +25% Crit Damage. |
| **Angel Devil Sword** (`AngelDevilSword`) | Weapon | Godly | Chainsaw Man | Personal | Lifespan Harvest: Heals for 12% of damage dealt. Every hit steals 0.5% of the target's max HP into its own max HP for the floor (max +15%; bosses and elites count double). / Moon Fang: Every 3rd attack cleaves 3 more enemies for 60% damage. |
| **Azure Spirit Bow** (`AzureSpiritBow`) | Weapon | Godly | Dark Wing | Personal | Licht Regen: Abilities also fire 4 spirit arrows at random enemies for 35% each. Enemies dodge its attacks, abilities and arrows 50% less often. An enemy dying within 12 studs gives 5 mana. / Weak Point: +10% Crit Chance and +25% Crit Damage. |
| **DIO's Throwing Knives** (`DiosThrowingKnives`) | Weapon | Godly | DIO | Personal | Time-Stop Knives: Every 5th attack throws knives at the 3 hardest-hitting enemies for 70% damage each. / Sniper King: +15% Crit Chance and +40% Crit Damage. |
| **Excalibur** (`Excalibur`) | Weapon | Godly | Saber Alter | Personal | Sword of Promised Victory: Every 5th attack releases a wave of light through every enemy in a line (2x damage) and heals this unit for 5% of max HP. / Bloodthirst: Heals for 10% of damage dealt. |
| **Gon's Fishing Rod** (`GonsFishingRod`) | Weapon | Godly | Gon | Personal | Reel In: Whenever it picks a new target, it reels that target in to itself (not bosses) and its first hit on it deals +50% damage. This unit moves 20% slower. / Captain's Command: Taunts all enemies for 2.5s at the start of each floor. Takes 10% less damage. |
| **Hisoka's Playing Cards** (`HisokasPlayingCards`) | Weapon | Godly | ? | Personal | Deck of Fate: Each basic attack draws a card for its target: 2x, 1.5x or 1.25x damage, or a miss (equal odds). / Weak Point: +10% Crit Chance and +25% Crit Damage. |
| **Kabutowari** (`Kabutowari`) | Weapon | Godly | ? | Personal | Helm Splitter: Attacks and abilities ignore shields completely: damage goes straight to HP, and hits on a shielded target deal +40% damage. / Hammer Crash: Ignores 25% of the target's damage reduction. Deals 25% more damage to bosses and elites. |
| **Lostvayne** (`Lostvayne`) | Weapon | Godly | World 8 Impossible boss | Personal | Lostvayne: Every 4th attack splits off a clone with 35% of its stats for 6s (max 2). / Plus Ultra: +2% damage with every attack this floor (max +30%). |
| **Mustang Ignition Gloves** (`MustangIgnitionGloves`) | Weapon | Godly | PvpShop | STACKS | Flame Alchemy: Every 3rd attack snaps a flame burst: 2.5x Damage and Burns everyone within 8 studs (10% Damage per second). Enemies already burning take +40% from the burst. / Ignition: Every hit Burns for 6% Damage per second (stacks, until death). |
| **Roseprism Bow** (`RoseprismBow`) | Weapon | Godly | BattlePass | AURA_1_ONLY | Arrow of Hope: Every 4th attack heals the most hurt ally for 150% of its Damage (max 12% of their max HP) and clears their Burn, Poison, Chill, Wound and Sunder. / Hokage's Blessing: All allies deal +8% damage. |
| **Rudo Cleaner Gloves** (`RudoCleanerGloves`) | Weapon | Godly | Weekly | STACKS | Trash to Treasure: Every enemy that dies near this unit gives +4% Damage and +4% Health for the run (max 15 stacks). / Moon Fang: Every 3rd attack cleaves 3 more enemies for 60% damage. |
| **Twin Shadow Fangs** (`TwinShadowFangs`) | Weapon | Godly | Sung Jinwoo | STACKS | Paralytic Venom: Every attack strikes twice (the second hit 40%). Every 5th attack paralyzes for 0.8s and drains 20 mana (4s cooldown per target, half as long on bosses and elites). / Venom Lash: 25% chance on hit to Poison (stacks, until death). Poisoned enemies heal 40% less. |
| **Verdant Bulwark** (`VerdantBulwark`) | Weapon | Godly | BossShop | Personal | Guardian Ward: While above 30% HP, takes 25% of the damage dealt to allies within 10 studs. Regrows a shield worth 6% max HP every 8s. / Captain's Command: Taunts all enemies for 2.5s at the start of each floor. Takes 10% less damage. |
| **Zaku Heat Hawk** (`ZakuHeatHawk`) | Weapon | Godly | Weekly | STACKS | Heat Axe: Hits stack Heat on the target (max 10). At 10 it melts: a 4x Damage blow, and its armor is gone for the fight. Burning targets gain 2 Heat per hit. / Inferno: Every hit Burns for 10% Damage per second (stacks, until death). |
| **Flame Pillar Sword** (`FlamePillarSword`) | Weapon | Heroic | ? | STACKS | Flame Pillar: 30% chance on hit to Burn for 8% Damage per second (stacks, until death). |
| **Rogue Hunter Katana** (`RogueHunterKatana`) | Weapon | Heroic | ? | Personal | Hunter's Mark: +30% damage to bosses and elites, +15% to enemies with more max HP. |
| **Shark Skin Blade** (`SharkSkinBlade`) | Weapon | Heroic | ? | Personal | Feeding Frenzy: Heals for 18% of damage dealt. |
| **Snake Whip Blade** (`SnakeWhipBlade`) | Weapon | Legendary | ? | STACKS | Venom Lash: 25% chance on hit to Poison (stacks, until death). Poisoned enemies heal 40% less. |
| **Sound Cleavers** (`SoundCleavers`) | Weapon | Legendary | ? | Personal | Shockwave: Attacks splash 30% damage to enemies near the target. |
| **Titan Twin Blades** (`TitanTwinBlades`) | Weapon | Legendary | ? | Personal | Titan's Fury: +2% Attack Speed every second in a fight (max +40%, resets each floor). |
| **Executioner Blade** (`ExecutionerBlade`) | Weapon | Mythic | ? | DEBUFF_NO_STACK | Execution: +50% damage to enemies below 30% HP. Hits Wound (40% less healing). |
| **Frost Blade** (`FrostBlade`) | Weapon | Mythic | ? | Personal | Frostbite: 20% chance on hit to Freeze for 1s, then Chill (15% slower) until death. |
| **Inverted Spear** (`InvertedSpear`) | Weapon | Mythic | ? | DEBUFF_NO_STACK | Inverted Spear: Hits Sunder the target: it takes 12% more damage until it dies. |
| **Cyborg Arm Cannon** (`CyborgArmCannon`) | Weapon | Radiant | ? | Personal | Overcharge: Every 3rd attack chains lightning to 4 enemies for 70% damage, Stunning for 0.4s. |
| **Moon Fang Cleaver** (`MoonFangCleaver`) | Weapon | Radiant | ? | Personal | Moon Fang: Every 3rd attack cleaves 3 more enemies for 60% damage. |
| **White Oath Katana** (`WhiteOathKatana`) | Weapon | Radiant | ? | Personal | White Oath: +20% Crit Chance. Crits heal 5% max HP. |
| **Night Hawk Greatsword** (`NightHawkGreatsword`) | Weapon | Secret | ? | DEBUFF_NO_STACK | Night Hawk: Heals for 25% of damage dealt, +3% Attack Speed every second (max +90%). Hits Wound (50% less healing). |
| **Scissor Blade** (`ScissorBlade`) | Weapon | Secret | Raid | DEBUFF_NO_STACK | Life Fiber Sever: +30% Crit Chance, +60% Crit Damage. Hits Sunder the target (15% more damage taken). |
| **Three-Section Staff** (`ThreeSectionStaff`) | Weapon | Secret | ? | Personal | Heavenly Restriction: Attacks can't be dodged. +25% Crit Chance, +50% Crit Damage, +75% damage to enemies below 25% HP. |
