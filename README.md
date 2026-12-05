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

## ไฟล์เกมสำหรับผู้เล่น

- [Windows ZIP](dist/Where-is-Toilet-Windows.zip): แตกไฟล์แล้วเปิด `Where-is-Toilet.exe` โดยวางไฟล์ `.pck` ไว้ข้างกัน
- [macOS ZIP](dist/Where-is-Toilet-macOS.zip): แตกไฟล์แล้วเปิดแอปใน ZIP ตัว build นี้ยังต้องทดลองบนเครื่อง Mac จริง

หาก export ใหม่ ให้ติดตั้ง Godot 4.7.2 export templates ของ Windows x86_64 และ macOS แล้วใช้ **Project → Export** ค่าใน [export_presets.cfg](toilet-game/export_presets.cfg) รวม `data/*.txt` ซึ่งเกมอ่านตอนรัน ไฟล์ build ที่แตกไว้ใต้ `dist/windows/` และ `dist/macos/` ไม่เก็บใน Git

### เซ็นไฟล์ Windows สำหรับแจก

ไฟล์ Windows ZIP ข้างต้น **ยังไม่ได้เซ็นลายเซ็นดิจิทัล** จึงอาจถูก Windows Smart App Control บล็อก แม้เกมจะ export สำเร็จ การแจกให้เครื่องที่เปิดระบบนี้อยู่ต้องใช้ใบรับรอง **Code Signing จากผู้ให้บริการที่ Windows เชื่อถือ** ซึ่งมี private key ที่ใช้เซ็นได้ ใบรับรองที่สร้างและเซ็นเองไม่เพียงพอ ดู [ข้อกำหนดของ Microsoft](https://learn.microsoft.com/en-us/windows/apps/develop/smart-app-control/code-signing-for-smart-app-control) และ [ตัวเลือกการขอใบรับรอง](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options)

หลังได้ใบรับรอง ให้ติดตั้ง Windows SDK เพื่อใช้ SignTool, ทำ Windows export ใหม่ และติดตั้งใบรับรองไว้ใน `Cert:\CurrentUser\My` หรือ `Cert:\LocalMachine\My` จากนั้นรัน [สคริปต์เซ็นและตรวจลายเซ็น](tools/sign-windows-release.ps1) ใน PowerShell โดยระบุ thumbprint และ path ของ SignTool:

```powershell
.\tools\sign-windows-release.ps1 -CertificateThumbprint '<THUMBPRINT_40_HEX>' -SignToolPath 'C:\Program Files (x86)\Windows Kits\10\bin\<SDK_VERSION>\x64\signtool.exe'
```

สคริปต์จะเซ็นสำเนา `.exe` ตรวจว่าลายเซ็นใช้ได้ แล้วสร้าง `dist/Where-is-Toilet-Windows-Signed.zip` โดยใส่ `.pck` คู่กัน ห้ามเผยแพร่ไฟล์ใบรับรอง private key หรือรหัสผ่านใน repo ไฟล์ ZIP เดิมยังเป็น build ที่ **ไม่ได้เซ็น** จนกว่าจะทำขั้นตอนนี้และทดสอบกับเครื่องที่เปิด Smart App Control จริง

## Credits

- SATTAWAT BOONTEM — NO. 423
- RONNAKON THANETTHAMMAKHUN — NO. 442
- RADTAPOL AIAMAUEAYUT — NO. 444
