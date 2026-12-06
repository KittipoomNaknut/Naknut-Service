# Security

- `main` ถูกป้องกัน: ต้องเปิด Pull Request ห้าม force-push ห้ามลบ
- สคริปต์ใน `scripts/` ห้ามมี password, token, API key — repo นี้เป็น public
- ใช้ HTTPS (TLS 1.2) ดึงสคริปต์จาก `raw.githubusercontent.com` เท่านั้น
- ใช้กับเครื่องในห้องเรียน/เครื่องที่เจ้าของยินยอมเท่านั้น
- เจอช่องโหว่: แจ้งเจ้าของ repo ทางส่วนตัว อย่าเปิด issue สาธารณะ
