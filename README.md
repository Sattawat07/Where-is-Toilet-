# Where is Toilet

เกมออฟไลน์ที่ให้ผู้เล่น **เขียนคำสั่งพาตัวละครไปห้องน้ำ** ก่อนเวลาและ stamina หมด สร้างด้วย Godot 4.7 และ GDScript ใช้แมพ 3D มุมเฉียงหนึ่งด่าน พร้อม Tutorial สามบท

## วิธีเล่น

1. เปิดเกม เลือก **Tutorial** เพื่อฝึกคำสั่ง หรือเลือก **Level 1 → Easy / Medium / Hard** เพื่อเล่นด่านหลัก
2. มองเส้นทางบนแมพ แล้วพิมพ์คำสั่งในแผงด้านขวา เช่น `moveRight(3);` กด **Run** เพื่อดูตัวละครเดิน หรือ **Step** เพื่อดูทีละก้าว
3. ใช้ `repeat(...)` วนคำสั่ง และ `if (blocked("up")) { ... } else { ... }` เพื่อตรวจทางก่อนเดิน แก้โค้ดแล้วลองใหม่ได้
4. เดินถึงโถสุขภัณฑ์โดยให้เวลาและ stamina เหลือมากกว่า 0 หากเดินชนสิ่งกีดขวางจะเสีย stamina และหยุดรัน น้ำเดินผ่านได้แต่ใช้เวลาเพิ่ม

เวลาในเกมลดตามการเดิน ไม่ลดระหว่างพิมพ์โค้ด ปุ่ม **Step Back** คืนก้าวล่าสุด, **Reset** ลองใหม่ด้วยค่าทรัพยากรเดิม และ **New Round** สุ่มค่าเริ่มต้นใหม่ แผงเกมมีปุ่มเฉลยโค้ดซึ่งจำกัดผลชนะไว้ที่ 1 ดาว

## หน้าจอและการควบคุม

- หน้า **Home** มีเลือกด่านและความยาก, Tutorial, Options และ Credits ระดับ 2–3 ยังเล่นไม่ได้
- หน้า **Game** แสดงเวลา stamina ช่องเขียนโค้ด ผลการรัน และปุ่มควบคุม แผงด้านขวาพับเพื่อดูแมพได้ เมื่อชนะมีคัทซีนและหน้าสรุปดาว เมื่อแพ้มีหน้าสรุปสาเหตุ
- ชี้เมาส์บนแมพเพื่อดูข้อมูลช่อง คลิกเพื่อเลือก หรือลากครอบหลายช่องเพื่อดูจำนวนช่องแต่ละประเภท
- ลากคลิกขวาหรือปุ่มกลางเพื่อหมุนกล้อง, `Shift` + ลากเพื่อเลื่อนแมพ, ลูกกลิ้งเพื่อซูม, `Q`/`E` เพื่อหมุน และ `Home` หรือคลิกเข็มทิศเพื่อคืนมุมกล้อง
- หน้า **Options** ปรับเสียงเพลง เอฟเฟกต์ เสียงรวม และขนาดตัวอักษรโค้ดได้ เกมบันทึกการตั้งค่าไว้ในเครื่อง

ตัวอย่างโค้ด:

```text
repeat(3) {
    if (blocked("up")) {
        moveRight();
    } else {
        moveUp();
    }
}
```

## ส่งโปรเจกต์ให้คนอื่นเล่น

ดาวน์โหลด [ไฟล์โปรเจกต์ Godot](https://sattawat07.github.io/Where-is-Toilet-/Where-is-Toilet-Godot-Project.zip) แล้วแตก ZIP เปิด `toilet-game/project.godot` ด้วย **Godot 4.7.2** รอให้ Godot import โมเดลและเสียงครั้งแรก จากนั้นกด **F5** เพื่อเริ่มเกม ผู้รับไม่ต้องติดตั้ง export template หรือ build เกมใหม่

โปรเจกต์ใช้ไฟล์ต้นฉบับทั้งหมดจาก repo โดยไม่ต้องส่งโฟลเดอร์ `.godot` หรือไฟล์ `.import` ที่ Godot สร้างใหม่ได้

## เปิดโปรเจกต์

เปิด [project.godot](toilet-game/project.godot) ด้วย **Godot 4.7.2** แล้วกด **F5** เพื่อเริ่มจากหน้า Home (`lobby.tscn`) ด่านหลักอยู่ใน [map.tscn](toilet-game/map.tscn) และข้อมูลช่องอยู่ใน [level01.txt](toilet-game/data/level01.txt) จุดเริ่มคือ `B9,1` จุดหมายคือ `B1,12`

โครงสร้างหลัก: `toilet-game/scripts/commands/` แปลและรันคำสั่ง, `scripts/core/` เก็บสถานะและประวัติก้าว, `scripts/tiles/` คิดผลของช่อง, `scripts/game_director.gd` เชื่อมระบบเกมกับ UI รายละเอียดกติกา ช่วงค่าความยาก และโครงสร้างโปรแกรมอยู่ใน [GAME_DESIGN.md](GAME_DESIGN.md)

## ทดสอบ

จากโฟลเดอร์รากของ repo รันด้วย Godot 4.7.2 (หากเครื่องใช้ชื่อคำสั่งอื่น ให้แทน `godot` ด้วย path ของ Godot):

```sh
godot --headless --path toilet-game --script res://tests/core_regression.gd
godot --headless --path toilet-game --script res://tests/game_flow_regression.gd
godot --headless --path toilet-game --script res://tests/runner_ui_regression.gd
godot --headless --path toilet-game --script res://tests/balance_regression.gd
godot --headless --path toilet-game --script res://tests/tutorial_regression.gd
godot --headless --path toilet-game --script res://tests/release_flow_regression.gd
godot --headless --path toilet-game --script res://tests/loading_transition_regression.gd
godot --headless --path toilet-game --script res://tests/hover_tip_regression.gd
```

## การส่งออกเกม

**เล่นทันทีบนเว็บ:** [Where is Toilet](https://sattawat07.github.io/Where-is-Toilet-/) เปิดด้วยเบราว์เซอร์ที่รองรับ WebGL 2 โดยไม่ต้องติดตั้ง Godot

[Export presets](toilet-game/export_presets.cfg) มี Windows, macOS และ Web ถ้าจะ export เว็บใหม่ ให้ติดตั้ง **Web Single-Threaded templates** ของ Godot 4.7.2 แล้วเลือก preset **Web** ไฟล์ที่ได้อยู่ใน `dist/web/` และเผยแพร่ผ่าน branch `gh-pages` เว็บใช้ Compatibility renderer ส่วนเกมบนเดสก์ท็อปยังใช้ Forward+

ไฟล์เว็บต้องเปิดผ่านเว็บเซิร์ฟเวอร์หรือ GitHub Pages หากดับเบิลคลิก `index.html` จากโฟลเดอร์ เกมจะโหลดไม่ได้ ดู [คู่มือ Web export ของ Godot](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)

## Credits

- SATTAWAT BOONTEM — NO. 423
- RONNAKON THANETTHAMMAKHUN — NO. 442
- RADTAPOL AIAMAUEAYUT — NO. 444
