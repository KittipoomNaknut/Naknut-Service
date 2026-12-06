# Naknut Service

ESP32-S3 "Nice USB" — เสียบ กดปุ่ม แล้วเครื่องนักเรียนจะติดตั้ง/ตั้งค่าเครื่องมือให้เอง

## ทำงานยังไง

```
[ESP32-S3]  --Win+R "powershell" แล้วพิมพ์ 1 บรรทัด-->  [PowerShell]  --irm-->  scripts/*.ps1 บน GitHub
```

S3 พิมพ์แค่คำสั่งสั้น ๆ ส่วนงานจริงอยู่ใน `scripts/` แก้สคริปต์แล้ว push ได้เลย ไม่ต้องแฟลชบอร์ดใหม่

## โครงสร้าง

| Path | หน้าที่ |
|------|--------|
| `firmware/Launcher/` | Sketch หลัก: กด BOOT → เปิด Run → ดึงสคริปต์มารัน |
| `scripts/intro.ps1` | Boot menu → boot log → โลโก้ → เช็คเครื่อง → เลือกโปรแกรม (ติ๊ก) → ตั้งชื่อ/อีเมล Git → ติดตั้งผ่าน winget → ถามก่อน login GitHub → สรุปผล |
| `tools/check-intro.py` | เช็คสคริปต์ก่อน push: `python3 tools/check-intro.py` |

## ใช้งาน

1. Arduino IDE → board **ESP32S3 Dev Module**, USB Mode: **USB-OTG (TinyUSB)**
2. แฟลช `firmware/Launcher/Launcher.ino`
3. เสียบเครื่อง Windows (คีย์บอร์ดต้องเป็น **ภาษาอังกฤษ**) → LED ขาว → กดปุ่ม BOOT

| LED | สถานะ |
|-----|-------|
| น้ำเงิน | กำลังเริ่ม |
| ขาว | พร้อม รอกดปุ่ม |
| ส้ม / ม่วง | กำลังพิมพ์คำสั่ง |
| เขียว | ส่งต่อให้เครื่องเป้าหมายแล้ว |

## Branch

- `main` — ตัวที่ S3 ดึงไปรันจริง ห้าม push ตรง ต้องผ่าน Pull Request
- `feat/*`, `fix/*` — งานใหม่ แตกจาก `main` แล้วเปิด PR กลับ

## ความปลอดภัย

ใครที่ push เข้า `main` ได้ = รันโค้ดบนทุกเครื่องที่เสียบ S3 ได้ อ่าน [SECURITY.md](SECURITY.md)
ใช้กับเครื่องที่เจ้าของอนุญาตเท่านั้น

## ทดสอบทันที (ไม่ต้องรอ cache)

S3 ดึง `main` ผ่าน raw.githubusercontent ซึ่ง cache ~5 นาที เวลาทดสอบให้รันบรรทัดนี้ใน PowerShell บนเครื่อง Windows แทน:
มันถาม GitHub ว่า commit ล่าสุดของ `main` คืออะไร (cache แค่ 60 วินาที) แล้วโหลดสคริปต์ของ commit นั้นตรง ๆ

```powershell
$s=(irm https://api.github.com/repos/KittipoomNaknut/Naknut-Service/commits/main).sha;irm "https://raw.githubusercontent.com/KittipoomNaknut/Naknut-Service/$s/scripts/intro.ps1"|iex
```

ใช้ทดสอบเท่านั้น: GitHub API ให้ 60 ครั้ง/ชั่วโมง/IP ถ้าทั้งห้องใช้ IP เดียวกันจะเต็มเร็ว
