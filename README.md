# Foodline Mobile

แอปมือถือของ Foodline (Flutter + BLoC) สำหรับ Android และ iOS ใช้ backend และฐานข้อมูลเดียวกับเว็บ ([foodline-app](https://github.com/Anuchit-RR/foodline-app))
ลูกค้ายังสั่งผ่าน LINE เหมือนเดิม

| โฟลเดอร์ | แอป | App ID |
|---|---|---|
| `apps/store` | Foodline ร้านค้า | `app.foodline.store` |
| `apps/rider` | Foodline ไรเดอร์ | `app.foodline.rider` |
| `packages/foodline_core` | ของใช้ร่วม: API, login, push, เสียงเตือน, widget | |

## ทำอะไรได้

**ร้านค้า** ออเดอร์ใหม่มีเสียงวนจนกดรับหรือปิดเสียง, รับ/ปฏิเสธ/เปลี่ยนสถานะ, โทรหาลูกค้า, ดูสลิป, ติดตามและเรียกไรเดอร์ใหม่,
ปิดบิลโต๊ะ (เงินสด / โอนพร้อมแนบสลิป / เคลียร์โต๊ะ), เปิด-ปิดเมนูที่หมด, เปิด-ปิดร้านและจัดส่ง, ยอดวันนี้, ซ่อนแท็บตามสิทธิ์เดียวกับเว็บ

**ไรเดอร์** สมัคร/รออนุมัติ, ออนไลน์ตามโซน, เห็นค่าส่ง ระยะทาง จำนวนชิ้นก่อนรับ, เลื่อนเพื่อรับงาน, นำทาง/โทร,
ติ๊กตรวจอาหารก่อนรับของ, รายได้วันนี้และ 7 วัน, ลบบัญชี

ยังไม่มี: ติดตามตำแหน่งไรเดอร์แบบสด (GPS), แชตในแอป, การแก้เมนู/การเงิน/โปรโมชั่น (ทำบนเว็บ)

## ก่อนใช้งานจริง (ทำครั้งเดียว)

1. **Deploy backend** ตาม `MOBILE_BACKEND.md` ใน foodline-app: สำรองฐานข้อมูล → `npx prisma db push` → ตั้ง env → deploy
2. **Firebase** (ฟรี): สร้างโปรเจกต์ เพิ่มแอป Android และ iOS ด้วย App ID ในตารางด้านบน (รวม 4 แอป)
3. **APNs** (iOS): Apple Developer → Keys → สร้างคีย์ APNs (.p8) แล้วอัปโหลดใน Firebase → Project settings → Cloud Messaging
4. **Server**: สร้าง service account key ใน Firebase แล้วใส่ใน env `FIREBASE_SERVICE_ACCOUNT` บน Vercel (เป็นความลับ ห้าม commit)
5. **แอป**: ในแต่ละโฟลเดอร์แอป คัดลอก `config.example.json` เป็น `config.json` แล้วกรอกค่าจาก Firebase (ไม่ต้องใช้ `google-services.json`)

ถ้าไม่กรอกค่า Firebase แอปยังใช้งานได้ แต่จะไม่มีแจ้งเตือนตอนปิดแอป

6. ทดลองบนเครื่องจริงว่าแจ้งเตือนดังตอนปิดจอ **แล้วจึง** ปิด "ส่งแจ้งเตือนร้านเข้า LINE ด้วย" ในแอปร้าน

## Build

```bash
cd apps/store            # หรือ apps/rider
flutter run   --dart-define-from-file=config.json
flutter build appbundle --dart-define-from-file=config.json   # Google Play
flutter build ipa       --dart-define-from-file=config.json   # TestFlight / App Store
```

- **เซ็น Android:** สร้าง keystore แล้วเขียน `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`)
  เก็บสำรองไว้ให้ดี ถ้าไม่มีไฟล์นี้ release จะเซ็นด้วย debug key ซึ่งส่งขึ้น store ไม่ได้
- **เซ็น iOS:** เปิด `ios/Runner.xcworkspace` เลือก Team ใน Signing & Capabilities
- `API_BASE_URL` ใน config ควรเป็นโดเมนจริงของร้าน เปลี่ยนภายหลังต้องออกแอปรุ่นใหม่

## ข้อจำกัดของเวอร์ชันเครื่องมือ

`firebase_core` / `firebase_messaging` ตรึงไว้ที่ 4.x / 16.x เพราะรุ่นใหม่กว่าต้องใช้ Xcode 26.2 ขึ้นไป อัปได้เมื่ออัปเดต Xcode

## ทดสอบ

```bash
flutter analyze && flutter test        # ในแต่ละแอปและ packages/foodline_core
```

ทดสอบบน simulator กับ backend ในเครื่อง (ห้ามชี้ไปที่ production เพราะจะรับออเดอร์และส่งงานจริง):

```bash
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/flow_test.dart \
  --dart-define=API_BASE_URL=http://127.0.0.1:3100 \
  --dart-define=TEST_EMAIL=... --dart-define=TEST_PASSWORD=...     # ไรเดอร์ใช้ TEST_PHONE แทน TEST_EMAIL
```

Android emulator ใช้ `http://10.0.2.2:3100` ฝั่งร้านต้องมีออเดอร์จัดส่งใหม่ 1 รายการ ฝั่งไรเดอร์ต้องมีไรเดอร์ออนไลน์และงานรออยู่ 1 งาน
