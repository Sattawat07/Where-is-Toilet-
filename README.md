# Where is Toilet

เกมที่ให้ผู้เล่น **เขียนคำสั่งพาตัวละครไปห้องน้ำ** ก่อนเวลาและ stamina หมด สร้างด้วย Godot 4.7.2 และ GDScript ใช้แมพ 3D มุมเฉียงหนึ่งด่าน พร้อม Tutorial สามบท เล่นได้ผ่านเว็บ หรือเปิดโปรเจกต์ใน Godot เพื่อเล่นบนเครื่อง

## เล่นผ่านช่องทางไหนได้บ้าง

| ช่องทาง | วิธีเปิด | หมายเหตุ |
| --- | --- | --- |
| เว็บ | [เล่นบน GitHub Pages](https://sattawat07.github.io/Where-is-Toilet-/) | คอมพิวเตอร์แนะนำ **Microsoft Edge**; iPad ใช้แนวนอนและควรทดลองบนเครื่องจริง เพราะความลื่นกับคีย์บอร์ดอาจต่างกันตามรุ่นและเบราว์เซอร์; ต้องมีอินเทอร์เน็ต |
| Godot บน Windows หรือ macOS | ดาวน์โหลด [โปรเจกต์ Godot](https://sattawat07.github.io/Where-is-Toilet-/Where-is-Toilet-Godot-Project.zip) หรือ clone repo แล้วเปิด `toilet-game/project.godot` | ใช้ Godot 4.7.2; เล่นออฟไลน์ได้หลังเตรียมไฟล์ครบ |

เว็บใช้ Compatibility renderer ตามข้อจำกัดของ Godot Web ส่วนการเล่นใน Godot บนเดสก์ท็อปใช้ Forward+ สี แสง และความลื่นอาจต่างกันตามเบราว์เซอร์กับเครื่องที่ใช้

## วิธีเล่น

1. เปิดเกม เลือก **Tutorial** เพื่อฝึกคำสั่ง หรือเลือก **Level 1 → Easy / Medium / Hard** เพื่อเล่นด่านหลัก
2. มองเส้นทางบนแมพ แล้วพิมพ์คำสั่งในแผงด้านขวา เช่น `moveRight(3);` กด **Run** เพื่อดูตัวละครเดิน หรือ **Step** เพื่อดูทีละก้าว
3. ใช้ `repeat(...)` วนคำสั่ง และ `if (blocked("up")) { ... } else { ... }` เพื่อตรวจทางก่อนเดิน แก้โค้ดแล้วลองใหม่ได้
4. เดินถึงโถสุขภัณฑ์โดยให้เวลาและ stamina เหลือมากกว่า 0 หากเดินชนสิ่งกีดขวางจะเสีย stamina และหยุดรัน น้ำเดินผ่านได้แต่ใช้เวลาเพิ่ม

เวลาในเกมลดตามการเดิน ไม่ลดระหว่างพิมพ์โค้ด ปุ่ม **Step Back** คืนก้าวล่าสุด, **Reset** ลองใหม่ด้วยค่าทรัพยากรเดิม และ **New Round** สุ่มค่าเริ่มต้นใหม่ แผงเกมมีปุ่มเฉลยโค้ดซึ่งจำกัดผลชนะไว้ที่ 1 ดาว

## หน้าจอและการควบคุม

- หน้า **Home** มีเลือกด่านและความยาก, Tutorial, Options และ Credits ระดับ 2–3 ยังเล่นไม่ได้
- หน้า **Game** แสดงเวลา stamina ช่องเขียนโค้ด ผลการรัน และปุ่มควบคุม ลูกศรเหนือหัวบอกจุดเริ่มของตัวละครและจะหายไปเมื่อเดินสำเร็จ แผงด้านขวาพับเพื่อดูแมพได้ เมื่อชนะมีคัทซีนและหน้าสรุปดาว เมื่อแพ้มีหน้าสรุปสาเหตุ
- ชี้เมาส์บนแมพเพื่อดูข้อมูลช่อง คลิกเพื่อเลือก หรือลากครอบหลายช่องเพื่อดูจำนวนช่องแต่ละประเภท คลิกช่องที่เลือกซ้ำเพื่อล้างการเลือก
- ลากคลิกขวาหรือปุ่มกลางเพื่อหมุนกล้อง, `Shift` + ลากเพื่อเลื่อนแมพ, ลูกกลิ้งเพื่อซูม, `Q`/`E` เพื่อหมุน และ `Home` หรือคลิกเข็มทิศเพื่อคืนมุมกล้อง
- บน iPad แนวนอน ลากนิ้วเดียวบนแมพเพื่อหมุนมุมมอง ใช้สองนิ้วลากเพื่อเลื่อนแมพและถ่างหรือหุบนิ้วเพื่อซูม แตะช่องบนแมพเพื่อเลือก แตะช่องเดิมซ้ำเพื่อล้าง หรือแตะค้างแล้วลากเพื่อเลือกหลายช่อง ปุ่มหมุนข้างเข็มทิศยังใช้หมุนทีละ 45 องศาได้ แตะลูกศรข้างแผงโค้ดเพื่อพับหรือเปิดแผง แล้วแตะช่องเขียนโค้ดเพื่อเรียกคีย์บอร์ดบนจอ เมื่อเว็บโหลดเสร็จ ให้แตะ **Tap to play with sound** เพื่อเปิดเสียง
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

## เปิดเล่นใน Godot

1. ติดตั้งหรือดาวน์โหลด **Godot 4.7.2** รุ่นมาตรฐาน (โปรเจกต์ใช้ GDScript)
2. ดาวน์โหลด [ไฟล์โปรเจกต์ Godot](https://sattawat07.github.io/Where-is-Toilet-/Where-is-Toilet-Godot-Project.zip) แล้วแตก ZIP หรือ clone repo นี้
3. เปิด Godot Project Manager กด **Import** แล้วเลือก `toilet-game/project.godot`
4. รอ import โมเดล ภาพ และเสียงครั้งแรกให้เสร็จ แล้วกด **F5** เพื่อเริ่มจากหน้า Home

ไม่ต้องติดตั้ง export template หรือ build ใหม่เพื่อกด F5 โปรเจกต์ใช้ไฟล์ต้นฉบับทั้งหมดจาก repo; Godot สร้างโฟลเดอร์ `.godot` และไฟล์ `.import` ใหม่ได้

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
godot --headless --path toilet-game --script res://tests/ipad_touch_regression.gd
```

## การส่งออกเกม

**เล่นทันทีบนเว็บ:** [Where is Toilet](https://sattawat07.github.io/Where-is-Toilet-/) เปิดด้วยเบราว์เซอร์ที่รองรับ WebGL 2 โดยไม่ต้องติดตั้ง Godot

[Export presets](toilet-game/export_presets.cfg) มี Windows, macOS และ Web ถ้าจะ export เว็บใหม่ ให้ติดตั้ง **Web Single-Threaded templates** ของ Godot 4.7.2 แล้วเลือก preset **Web** ไฟล์ที่ได้อยู่ใน `dist/web/` และเผยแพร่ผ่าน branch `gh-pages` เว็บใช้ Compatibility renderer ส่วนเกมบนเดสก์ท็อปยังใช้ Forward+

ไฟล์เว็บต้องเปิดผ่านเว็บเซิร์ฟเวอร์หรือ GitHub Pages หากดับเบิลคลิก `index.html` จากโฟลเดอร์ เกมจะโหลดไม่ได้ ดู [คู่มือ Web export ของ Godot](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)

## Credits

- SATTAWAT BOONTEM — NO. 423
- RONNAKON THANETTHAMMAKHUN — NO. 442
- RADTAPOL AIAMAUEAYUT — NO. 444
