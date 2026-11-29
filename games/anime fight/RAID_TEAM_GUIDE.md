# 🏯 ANIME FIGHT — คู่มือวิเคราะห์เมต้า & จัดทีมลง Raid ดันเวฟไกลที่สุด (Real-Time Dump)

> **อัปเดตล่าสุดจากเกมสด:** ดึงตรงจาก `ReplicatedStorage.Modules.Gameplay` (`RaidConfig`, `DungeonConfig`, `UnitAbilities`, `ItemConfig`, `Roles`) และคลังจริงของ `marker1c4` (`762` ยูนิต / `892` ไอเทม / `Lv.250` Max)  
> **ไฟล์ข้อมูลดิบ:** [raid_dump.json](file:///c:/Users/markr/.gemini/antigravity/scratch/kuykuyza123/games/anime%20fight/raid_dump.json)

---

## 📌 1. กลไกและจุดเปลี่ยนสำคัญของโหมด Raid (`RaidConfig`)

| หัวข้อ | ค่าในโค้ดเกมจริง | ผลกระทบต่อการจัดทีม |
| :--- | :--- | :--- |
| **แท่นป้องกัน (`PodiumHealth`)** | `40` HP (มอนเกิด 4 ทิศ: Portal เปิดที่ Wave `1, 4, 8, 12`) | **แพ้ได้ 2 แบบ:** ทีมตายหมด หรือ **แท่นแตก** (เจอบ่อยสุดถ้าใช้ตัวตีใกล้เยอะเกินไปจนกัน 4 ทิศไม่ทัน) |
| **จำนวนศัตรูต่อเวฟ** | เริ่ม `6` + `0.5/เวฟ` (สูงสุด `24` ตัว, เกิดพร้อมกันสูงสุด `12` ตัว) | ยูนิตสาย **`HitAll` (โดนทุกตัวทั้งแมพ)** อย่าง `Gilgamesh` และ `Frost Captain` ทำดาเมจรวมสูงกว่าตัวตีใกล้ 2–3 เท่า |
| **ตัวคูณปาร์ตี้ (`PartySize = 4`)** | `PartyCount`: `0.5 + 0.5×N` \| `PartyHP / Dmg`: `0.8 + 0.2×N` | ลง 4 คน มอนจะเลือดและดาเมจ **1.6x** (ถ้าเพื่อนไม่ช่วยทำดาเมจ ภาระตกที่คุณคนเดียว) |
| **ระดับความยาก (`IMPOSSIBLE`)** | `Power = 1.6x` \| `Tokens = 8x` (Elite ทุก 5 เวฟ +16, Boss ทุก 10 เวฟ +40) | คุ้มค่าที่สุดทั้งการไต่แรงค์ (`Raid_BestImpossibleWave_v1`) และฟาร์มโทเคน |
| **กำแพง Wave 65 (`LateEnemies`)** | เริ่ม `Wave 65` โอกาส `15% (+1%/เวฟ)`, `Boost = 1.15x` + ใส่ `LateGear` ครบ | ศัตรูตัวอันตราย: **`Asta`** (ตี Caster 2x + ดูดมานา 50%), **`Tsunade`** (ฮีล+โล่), **`Chainsaw Devil`** (ดูดเลือด+ชุบ), **`Shadow Monarch`** (เสกเงา) |
| **กำแพง Wave 70 (`BossFrom`)** | บอสเปลี่ยนเป็น `Shadow Monarch`, `Chainsaw Devil`, `Resurreccion`, `God of Prophecy` | บอสเลือดหนา + ฮีลแรง ต้องมี **ตัดฮีล (`Wounded` 40% หรือ `Despair` 50%)** และ **ฮีล+โล่ (`Tsunade`)** |
| **กำแพง Wave 100 (`HardFrom`)** | สเกลเพิ่มอีก `+6%/เวฟ` (`HardPerWave = 0.06`) | ต้องใช้ทีมปาร์ตี้ 4 คนครบชุด `Lv.250 SSS` + `Aura Stack` สูงสุด |

---

## ⚙️ 2. กฎการซ้อนทับของไอเทมสำหรับ Raid (Zero-Waste Meta Stack)

ยึดตามโค้ด `DungeonConfig.UnitStats` และ `ItemConfig.Effect`:
- **หมวก (`Hat`) — `StarPlatinumCap` x5 ใบ (ซ้อนได้ 5 ชิ้น):**
  - รวมบัฟทั้งทีม **`+60% Attack Speed` + `+60% Damage`** และทุกตัวได้ `+20% Crit Chance` ส่วนตัว
  - *คลังคุณมีครบ 5 ใบ Power 2785 แล้ว:* `i11554` (+28% Mana), `i11565` (+14% HP), `i12728` (+13% Dmg), `i11555` (+13% Dmg), `i5841` (+12% HP)
- **อาวุธ (`Weapon`) — `ScissorBlade` x4 + `RoseprismBow` x1:**
  - `ScissorBlade` (+30% Crit, +60% CritDmg, Sunder +15% Dmg Taken): เมื่อรวมกับ `StarPlatinumCap` (+20% Crit) + Base (8%) = **`58% Crit Chance` × `2.2x Crit Damage` + `Sunder +15%`** → **คูณแรงขึ้นทั้งสกิล `HitAll` (`Enuma Elish`, `Hyoten Hyakkaso`) และตีปกติ** (แรงกว่า `TwinShadowFangs` บนสาย Caster ที่เน้นสกิลทั้งแมพ)
  - `RoseprismBow` (ใส่ให้ `Tsunade`): แจก **`+8% Damage ทั้งทีม`** (รวมเป็น **`+68% Team Damage`**) + ฮีลตัวเจ็บสุดทุก 4 ฮิต + ล้างดีบัฟ Burn/Poison/Chill/Wound/Sunder
- **เสื้อ (`Clothing`) — `GodspeedTop` x4 + `MoonpetalBattleDress` x1:**
  - `GodspeedTop` x4 บนตัวทำดาเมจ: **+30% Dodge, -12% Dmg Taken, เร่ง `+100% Attack Speed`** (ทำงานเต็มที่ใน Raid ที่สู้ต่อเนื่อง)
  - `MoonpetalBattleDress` x1 บน `Tsunade`: **`Soul Gem` กันตายให้เพื่อนทุกคนในทีมคนละ 1 ครั้ง/เวฟ** (ใส่ 1 ชิ้นพอเพราะเกมล็อก `once a floor` ต่อตัว)

---

## 🏆 3. เซ็ตทีมดันเวฟไกลที่สุด (จากคลังจริงของคุณ `Lv.250 5★ Diamond SSS`)

### สูตร A: Solo IMPOSSIBLE Push (ดันเวฟไกลสุดคนเดียว — เป้าหมาย Wave 70–75+)
> **แกนหลัก:** คุม 4 ทิศไม่ให้แท่นแตก (`Gilgamesh` + `Frost Captain x2`) + ตัวชนแนวหน้ากัน `Asta` และตัดฮีลบอส (`Chainsaw Devil`) + ฮีล/โล่/กันตายทั้งทีม (`Tsunade`)

| ช่อง | ยูนิต (ID) | Weapon (2785) | Hat (2785) | Clothing (2785) | หน้าที่หลัก |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **1** | **Gilgamesh** (`u13849`, Lv.250 SSS) | `ScissorBlade` (`i12640` +17% ASPD) | `StarPlatinumCap` (`i12728` +13% Dmg) | `GodspeedTop` (`i12785` +21% HP) | **ตัวแบกอันดับ 1:** `HitAll` 4 ทิศ + ประหาร `<10% HP` + `Enkidu` ลดดาเมจบอส 30% + `Gate of Babylon` 3 ดอกทุกฮิต |
| **2** | **Frost Captain #1** (`u216`, Lv.250 SSS) | `ScissorBlade` (`i13007` +16% ASPD) | `StarPlatinumCap` (`i11555` +13% Dmg) | `GodspeedTop` (`i4173` +21% HP) | **เคลียร์ทั้งแมพ + CC:** `HitAll` 2.8x + `Chill` ลดความเร็วศัตรู 25% กันแท่นแตก |
| **3** | **Frost Captain #2** (`u231`, Lv.250 SSS) | `ScissorBlade` (`i5831` +15% Dmg) | `StarPlatinumCap` (`i11554` +28% Mana) | `GodspeedTop` (`i5574` +20% HP) | **เคลียร์ทั้งแมพคู่กัน:** ยิง `HitAll` สลับแช่แข็ง 4 ทิศต่อเนื่อง |
| **4** | **Chainsaw Devil** (`u8766`, Lv.250 SSS) | `ScissorBlade` (`i13005` +13% ASPD) | `StarPlatinumCap` (`i5841` +12% HP) | `GodspeedTop` (`i11092` +11% Armor) | **แทงก์อมตะ + ตัดฮีล 40%:** `Rev Up` สะสม **+100% Dmg/HP** ตลอดรอบ Raid + ดูดเลือด 20% + ชุบชีวิต + กัน `Asta` Wave 65+ |
| **5** | **Tsunade** (`u11634`, Lv.250 SSS) | `RoseprismBow` (`i13014` +17% ASPD) | `StarPlatinumCap` (`i11565` +14% HP) | `MoonpetalBattleDress` (`i12937` +22% HP) | **ซัพพอร์ตอมตะ:** ฮีล+โล่ทั้งทีมทุก 3 ฮิต + สตันหมู่ + **Soul Gem กันตายทุกคน** + **+8% Dmg ทั้งทีม** |

---

### สูตร B: Party 4-Player IMPOSSIBLE Push (ลงตี้ 4 คนดัน Wave 75–82+ ระดับ Top โลก)
ในปาร์ตี้ 4 คน เลือดมอนและบอสคูณ `1.6x` และยูนิตมีรวม 20 ตัวในสนาม:
- **ใช้โครงสร้างเดียวกับสูตร A ได้เลย** เพราะ `Tsunade` (`Katsuyu`) **ฮีลและแจกโล่ให้ยูนิตของเพื่อนอีก 3 คนในปาร์ตี้ทั้งหมดด้วย!** (`every player's units too`)
- **จุดปรับเฉพาะกรณีตี้ 4 คนมีตัวชน/ตัดฮีลพอแล้ว:**
  - สลับ **`Chainsaw Devil` (`u8766`) → `Sin of Pride` (`u13870`, Lv.250 SSS)** เพื่อเอา `The One` (+70% Dmg, +25% ASPD, Burn 12 studs สะสมไม่จำกัด) ช่วยละลายบอส Wave 70–80+ ที่เลือดหนา 1.6x
  - หรือเมื่อปั้น **`Gilgamesh` #2 (`u14765`)** ขึ้น Lv.250 + รีโรล SSS เสร็จ ให้ใส่แทน `Frost Captain #2` (จะช่วยประหารมอน `<10% HP` ในตี้ 4 คนได้มหาศาล!)

---

## 📈 4. แผนอัปเกรดจากคลังของคุณเพื่อขยับเพดาน Wave 75–82+

| ลำดับ | สิ่งที่ควรทำต่อ (จากของ/ตัวที่มีอยู่แล้วในคลัง) | ผลลัพธ์ที่ได้ |
| :---: | :--- | :--- |
| **1** | **ปั้น `Gilgamesh` #2 (`u14765` Lv.219) และ #3 (`u14888` Lv.161) → Lv.250 + รีโรล Speed/Dmg เป็น `SSS`** | `Gilgamesh` มี Base Dmg สูงสุดในเกม (`351K` ที่ Lv.250) + ยิง `HitAll` + ประหาร `<10% HP` ใช้แทน `Frost Captain #2` ได้เหนือกว่าชัดเจน |
| **2** | **ตามหายูนิต Godly เมต้าที่ยังไม่มีในคลัง:** **`DIO`** (FreezeAll 2.5s + Sunder 25% + ระยะ 34 studs) และ **`Shadow Monarch`** (`HitAll` + เสกเงา 5 ตัว + +100% Dmg/HP + Armor Pierce 50%) | เป็น 2 ตัวหลักที่ทีม Top 1 โลก (Wave 82) ใช้หยุดเวฟและละลายบอส Wave 75+ |
| **3** | **ปรับแต่งเฉพาะทางหากเจอบอส Wave 70+ ฮีลไม่ลด:** เปลี่ยนหมวก 1 ใบของ `Tsunade` เป็น `GrinningSkullMask` (`i3766` +29% Mana) | ได้ตัดฮีล **50%** (แรงกว่า `Chainsaw Devil` 40%) + ลดดาเมจบอสอีก 12% |
