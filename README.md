# Foodline Mobile

แอปมือถือของ Foodline (Flutter + BLoC) สำหรับ Android และ iOS ใช้ backend และฐานข้อมูลเดียวกับเว็บ ([foodline-app](https://github.com/Anuchit-RR/foodline-app))
ลูกค้ายังสั่งผ่าน LINE เหมือนเดิม

| โฟลเดอร์ | คืออะไร |
|---|---|
| `apps/foodline` | แอปเดียว (App ID `app.foodline.store`) เลือกเข้าใช้เป็น **ร้านค้า** หรือ **ไรเดอร์** |
| `packages/foodline_core` | ของใช้ร่วม: ดีไซน์, API, login, push, เสียงเตือน, widget |

## ทำอะไรได้

**ร้านค้า** หน้าหลักสรุปวันนี้, ออเดอร์ (เสียงเตือน รับ/ปฏิเสธ/เปลี่ยนสถานะ โทรลูกค้า เรียกไรเดอร์), ปิดบิลโต๊ะ,
จัดการเมนู หมวดหมู่ กลุ่มตัวเลือก, โต๊ะ/QR, ออเดอร์หน้าร้าน, โปรโมชั่น/คูปอง/สมาชิก/Broadcast,
พนักงาน/เวลาทำงาน, สต๊อก, การเงิน, ผู้ใช้และสิทธิ์, ตั้งค่าร้าน (ข้อมูลร้าน บริการ เวลา จัดส่ง รอบส่ง การรับเงิน LINE รีวิว การลงเวลา), แจ้งเตือน

**ไรเดอร์** สมัคร/รออนุมัติ, ออนไลน์ตามโซน, เลื่อนเพื่อรับงาน, นำทาง/โทร, ติ๊กตรวจอาหาร, รายได้, ลบบัญชี

ส่วนที่ยังต้องทำบนเว็บ และสิ่งที่ยังไม่มี ดู [ROADMAP.md](ROADMAP.md)

## ก่อนใช้งานจริง (ทำครั้งเดียว)

1. **Deploy backend** ตาม `MOBILE_BACKEND.md` ใน foodline-app: สำรองฐานข้อมูล → `npx prisma db push` → ตั้ง env → deploy
2. **Firebase** (ฟรี): สร้างโปรเจกต์ เพิ่มแอป Android และ iOS ด้วย App ID `app.foodline.store` (Android 1 แอป และ iOS 1 แอป)
3. **APNs** (iOS): Apple Developer → Keys → สร้างคีย์ APNs (.p8) แล้วอัปโหลดใน Firebase → Project settings → Cloud Messaging
4. **Server**: สร้าง service account key ใน Firebase แล้วใส่ใน env `FIREBASE_SERVICE_ACCOUNT` บน Vercel (เป็นความลับ ห้าม commit)
5. **แอป**: ใน `apps/foodline` คัดลอก `config.example.json` เป็น `config.json` แล้วกรอกค่าจาก Firebase (ไม่ต้องใช้ `google-services.json`)

ถ้าไม่กรอกค่า Firebase แอปยังใช้งานได้ แต่จะไม่มีแจ้งเตือนตอนปิดแอป

6. ทดลองบนเครื่องจริงว่าแจ้งเตือนดังตอนปิดจอ **แล้วจึง** ปิด "ส่งแจ้งเตือนร้านเข้า LINE ด้วย" ในแอปร้าน

## Build

```bash
cd apps/foodline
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
flutter analyze && flutter test        # ใน apps/foodline และ packages/foodline_core
```

ทดสอบบน simulator กับ backend ในเครื่อง (ห้ามชี้ไปที่ production เพราะจะรับออเดอร์และส่งงานจริง):

```bash
# ไรเดอร์ใช้ --target=integration_test/rider_flow_test.dart
# หลังบ้านทุกหน้าใช้ --target=integration_test/admin_flow_test.dart (บัญชี super admin)
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/store_flow_test.dart \
  --dart-define=API_BASE_URL=http://127.0.0.1:3100 \
  --dart-define=TEST_EMAIL=... --dart-define=TEST_PASSWORD=...     # ไรเดอร์ใช้ TEST_PHONE แทน TEST_EMAIL
```

Android emulator ใช้ `http://10.0.2.2:3100` ฝั่งร้านต้องมีออเดอร์จัดส่งใหม่ 1 รายการ ฝั่งไรเดอร์ต้องมีไรเดอร์ออนไลน์และงานรออยู่ 1 งาน

## สมัครสมาชิกและเข้าสู่ระบบด้วย Google / Apple / Facebook / LINE

ปุ่มจะแสดงเมื่อหลังบ้านเปิดผู้ให้บริการนั้น (ดู `foodline-app/MOBILE_BACKEND.md`) และต้องตั้งค่าฝั่งแอปดังนี้

- Firebase → Authentication: เปิด Google, Apple, Facebook, Phone (SMS ต้องใช้แผน Blaze)
- Android: ใส่ SHA-1 และ SHA-256 ของคีย์ที่ใช้เซ็นแอปในตั้งค่าโปรเจกต์ Firebase
- iOS: เปิด capability "Sign in with Apple" ใน Xcode (บังคับเมื่อมีปุ่ม social อื่น)
- LINE: สร้าง LINE Login channel ใส่ package/bundle `app.foodline.store` แล้วเพิ่ม `LINE_LOGIN_CHANNEL_ID` ใน `config.json`
