# نظام التسميع الذكي - Intelligent Quran Recitation System

## 🎯 الميزات الرئيسية

### 1. **التسميع الصوتي الذكي**
- تسميع القرآن الكريم صفحة كاملة بالصوت
- كشف الأخطاء في الوقت الفعلي
- محاولات تصحيح ذكية (3 محاولات)
- لا يمسح التقدم السابق عند الخطأ

### 2. **كشف أخطاء النطق والتجويد**
نظام ذكي لكشف:
- **أخطاء المدود**: (مد طويل زيادة، مد قصير)
- **أخطاء مخارج الحروف**:
  - ض ↔ ظ
  - س ↔ ص  
  - ت ↔ ط
  - د ↔ ذ
  - ح ↔ هـ
  - ع ↔ أ

### 3. **المقارنة مع القراء**
استمع وقارن نطقك مع:
- محمود خليل الحصري
- محمد صديق المنشاوي
- عبد الباسط عبد الصمد
- مشاري راشد العفاسي
- عبد الرحمن السديس

**الميزات:**
- تشغيل الآية من القارئ المرجعي
- مقارنة صوتية (نسخة أساسية حالياً)
- درجة تقييم للنطق والتجويد
- feedback مفصّل للتحسين

---

## 📁 بنية الملفات

```
lib/features/quran/
├── data/
│   └── reciters_data.dart                    # بيانات القراء المتاحين
├── logic/
│   ├── tasmee_controller.dart                 # الكونترولر الرئيسي للتسميع
│   ├── tasmee_matcher.dart                    # محرك المطابقة والتشخيص
│   ├── reciter_audio_controller.dart          # مشغل الصوت للقراء
│   └── intelligent_comparison_controller.dart  # نظام المقارنة الذكي
└── presentation/
    └── widgets/
        └── reciter_selection_sheet.dart       # واجهة اختيار القارئ
```

---

## 🚀 الاستخدام

### 1. تهيئة الـ Controllers

```dart
// في main.dart أو صفحة التسميع
Get.put(ReciterAudioController());
Get.put(IntelligentComparisonController());

// للصفحة المحددة
final tasmeeController = TasmeeController(pageNumber);
await tasmeeController.load();
```

### 2. بدء التسميع

```dart
// بدء الاستماع
await tasmeeController.start();

// إيقاف مؤقت
tasmeeController.stop();

// إعادة تعيين
tasmeeController.reset();
```

### 3. تفعيل المقارنة مع القارئ

```dart
// فتح نافذة اختيار القارئ
ReciterSelectionBottomSheet.show();

// أو برمجياً:
final comparisonController = Get.find<IntelligentComparisonController>();
comparisonController.selectReciter(availableReciters[0]);
comparisonController.toggleComparison(true);
```

### 4. الاستماع للتغيرات

```dart
// مراقبة التقدم
Obx(() => Text('الكلمات المكتملة: ${tasmeeController.done.value}'));

// مراقبة الأخطاء
Obx(() {
  if (tasmeeController.errorPos.value != null) {
    return Text('خطأ في الكلمة: ${tasmeeController.heard.value}');
  }
  return Container();
});

// مراقبة درجة التقييم
Obx(() => CircularProgressIndicator(
  value: comparisonController.pronunciationScore.value / 100,
));
```

---

## 🔧 الإعدادات المتقدمة

### تخصيص عدد المحاولات

```dart
tasmeeController._maxRetries = 3; // العدد الافتراضي
```

### إضافة قارئ محلي جديد

في `reciters_data.dart`:

```dart
const ReciterData(
  id: 'custom_reciter',
  name: 'Custom Reciter',
  nameAr: 'قارئ مخصص',
  audioBaseUrl: '',
  isLocal: true, // ملفات محلية
),
```

ثم ضع الملفات الصوتية في:
```
assets/audio/reciters/custom_reciter/001001.mp3
                                     └─┬─┘└─┬─┘
                                      سورة  آية
```

---

## 🎨 واجهة المستخدم

### زر فتح اختيار القارئ

```dart
ElevatedButton.icon(
  onPressed: () => ReciterSelectionBottomSheet.show(),
  icon: const Icon(Icons.record_voice_over),
  label: const Text('اختر القارئ'),
),
```

### عرض الملاحظات التصحيحية

```dart
Obx(() {
  final hint = tasmeeController.errorHint.value;
  if (hint.isNotEmpty) {
    return Card(
      color: Colors.amber.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text('💡 $hint'),
      ),
    );
  }
  return Container();
});
```

---

## 🔮 التطوير المستقبلي

### المرحلة التالية: تحليل صوتي متقدم

لتحسين دقة المقارنة، يمكن دمج:

1. **Whisper AI** (من OpenAI):
   ```dart
   // تحويل الصوت إلى phonemes
   final phonemes = await whisperModel.transcribeWithPhonemes(audioFile);
   ```

2. **مقارنة الـ Phonemes**:
   ```dart
   final similarity = comparePhonemes(
     userPhonemes,
     referencePhonemes,
   );
   ```

3. **تحليل أحكام التجويد**:
   - كشف المدود (2، 4، 6 حركات)
   - كشف الغنن
   - كشف الإدغام والإخفاء
   - كشف القلقلة

---

## 📝 ملاحظات مهمة

1. **الأذونات المطلوبة**:
   - `RECORD_AUDIO` للتسميع الصوتي
   - `INTERNET` لتحميل الصوت من القراء (في حالة الاتصال)

2. **الأداء**:
   - الملفات الصوتية تُحمل من الإنترنت (cached automatically)
   - يمكن تحميلها محلياً لتحسين الأداء

3. **اللغة**:
   - النظام يتطلب Locale عربي (`ar_SA`)
   - تأكد من تفعيل اللغة العربية في إعدادات الجهاز

---

## 🤝 المساهمة

لتحسين النظام:
1. أضف قراء جدد في `reciters_data.dart`
2. حسّن خوارزمية كشف الأخطاء في `tasmee_matcher.dart`
3. أضف تحليلات تجويد متقدمة

---

## 📄 الترخيص

هذا المشروع مفتوح المصدر.

---

**صُنع بـ ❤️ للمسلمين في كل مكان**
