# Where is Toilet

เกม offline หนึ่งด่านที่ผู้เล่นเขียนคำสั่งให้ตัวละครเดินไปห้องน้ำ โปรเจกต์ Godot อยู่ในโฟลเดอร์ [toilet-game](toilet-game/) ใช้โมเดล 3D กล้องหมุนดูแมพได้ และมีระบบเดิน เวลา stamina กับผลแพ้ชนะแล้ว

## Credits

- SATTAWAT BOONTEM — NO. 423
- RONNAKON THANETTHAMMAKHUN — NO. 442
- RADTAPOL AIAMAUEAYUT — NO. 444

เปิดโปรเจกต์ใน Godot โดยเลือก [project.godot](toilet-game/project.godot) แล้วเปิดฉาก [map.tscn](toilet-game/map.tscn) ชื่อไฟล์และตำแหน่งนี้อ้างจากงานเพื่อนที่รวมเข้า `main` แล้ว

## Project Documents

- [แนวคิดเกม](GAME_DESIGN.md)
- [ฟีเจอร์ กติกา และภาษาคำสั่ง](feature.md)
- [สิ่งที่ต้องเตรียมและส่งต่องานแมพใน Godot](ASSET_PREPARATION.md)

ข้อมูลช่องสำหรับกติกาอยู่ที่ [level01.txt](toilet-game/data/level01.txt): เริ่มที่ `B9,1` ชนะเมื่อเดินเข้าช่องโถ `B1,12` น้ำเดินผ่านได้แต่เสียเวลาเพิ่ม และช่องที่มีวัตถุชิ้นใหญ่ขวางทางเดินไม่ได้

## Code and Tests

`CommandRunner` รับข้อความคำสั่งและส่งผลผ่าน signal ส่วน `GameDirector` เชื่อมผลเข้ากับ `GamePanel` จึงทดสอบตัวรันโดยไม่ต้องเปิด UI ได้

รันการตรวจหลักและการเชื่อมปุ่มกับฉากแมพด้วย Godot 4.7:

```sh
godot --headless --path toilet-game --script res://tests/core_regression.gd
godot --headless --path toilet-game --script res://tests/runner_ui_regression.gd
godot --headless --path toilet-game --script res://tests/game_flow_regression.gd
godot --headless --path toilet-game --script res://tests/balance_regression.gd
godot --headless --path toilet-game --script res://tests/tutorial_regression.gd
godot --headless --path toilet-game --script res://tests/release_flow_regression.gd
godot --headless --path toilet-game --script res://tests/loading_transition_regression.gd
godot --headless --path toilet-game --script res://tests/hover_tip_regression.gd
```

## Export

Install the Godot 4.7.2 Windows x86_64 and macOS export templates, then use **Project → Export**. The presets in `toilet-game/export_presets.cfg` include `data/*.txt`, which the game reads at runtime. Export Windows as an `.exe` with its matching `.pck`, or macOS as a `.zip`. Put both Windows files in one ZIP when sharing. Build files go in `dist/` and are excluded from Git. The macOS build must be tested on a Mac.
