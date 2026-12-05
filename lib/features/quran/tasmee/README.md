# تسميع — Quran Lab (TajweedFormer V4)

الصفحة بتسمّع بمحرك Quran Lab، مش بـ speech_to_text. المحرك بيشتغل على الجهاز
وبيرجّع وحدات صوتية مع احتمالية لكل وحدة، والحكم هنا على تطابق الوحدات مع
اللي الآية متوقعة — مش مقارنة نص.

## تشغيله على الموبايل (٣ خطوات)

1. `git checkout tasmee-screen && git apply tasmee-quranlab.patch && flutter pub get`
2. اعمل `quranlab.json` في جذر المشروع فيه `{ "QURANLAB_KEY": "qlk_v1_..." }` (الملف ده مش بيتعمله commit).
3. `flutter run --dart-define-from-file=quranlab.json` وافتح أي صفحة واضغط «ابدأ التسميع كلمة بكلمة». أول مرة بيحمّل الموديل (~٥٦ ميجا)، وبعدها بيشتغل أوفلاين.

## المفتاح

المفتاح مش في الريبو. اعمله ملف `quranlab.json` في جذر المشروع:

```json
{ "QURANLAB_KEY": "qlk_v1_..." }
```

وابني أو شغّل بيه:

```sh
flutter run --dart-define-from-file=quranlab.json
flutter build apk --release --dart-define-from-file=quranlab.json
```

الملف ده في `.gitignore`. من غير المفتاح الصفحة بتفتح وبتتقري عادي، بس مش
بتسمع (رسالة: التسميع مش مفعّل في النسخة دي).

المفتاح نوعه **Development**، مربوط بـ `com.ghiras.app`، وبيشتغل على الأجهزة
المسجّلة في صفحته في sdk.quranlab.ai. مفتاح Production بيتطلب بصمات SHA-256
بتاعة توقيع Play.

## الملفات

- `tasmee_align.dart` — مطابقة الوحدات وحكم كل كلمة.
- `tasmee_judge.dart` — الحكم على كل جزء من الجلسة.
- `quran_lab_service.dart` — عميل المحرك، تحميل الموديل، رسائل الأخطاء.
- `tasmee_units_source.dart` — وحدات كل آية من `assets/tasmee/units/`.
- `assets/tasmee/units/<سورة>.json` — وحدات الآيات (38 توكن) لكل المصحف،
  مولّدة من نص الآيات اللي في التطبيق بمحرك quran-g2p.

## الرخصة

NPL-1.3: مجاني للأبد، وممنوع تتقاضى فلوس على التسميع أو على أي ميزة
المحرك شغّال عليها، وممنوع تعيد نشر الموديل أو تدرّب عليه موديل تاني.
