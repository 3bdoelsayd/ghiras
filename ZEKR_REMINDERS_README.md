# تذكير الذكر (الصلاة على النبي والتسبيح)

تذكير بيظهر كإشعار والصوت بيشتغل لوحده من غير ما حد يفتح حاجة، زي الأذان.
الذكر بيتنوّع بين: الصلاة على النبي، سبحان الله، الحمد لله، لا إله إلا الله،
الله أكبر. العدد الافتراضي ٥ مرات في اليوم، والفترة من ٨ الصبح لـ ١٠ بالليل،
والاتنين بيتغيّروا من الشاشة. القارئ (فارس عباد / مشاري راشد العفاسي) إعداد
بيتخزن مع باقي الإعدادات في Hive.

## الملفات

| الملف | وظيفته |
| --- | --- |
| `lib/features/reminders/models/zekr_reminder_settings.dart` | الأذكار والقُرّاء والإعدادات وتخزينها |
| `lib/features/reminders/logic/zekr_schedule.dart` | حساب مواعيد اليوم وتوزيع الأذكار عليها |
| `lib/features/reminders/logic/zekr_audio.dart` | أسماء ملفات الصوت وقنوات الإشعارات |
| `lib/features/reminders/logic/zekr_reminder_controller.dart` | الحفظ والجدولة وتحديث الويدجت |
| `lib/features/reminders/logic/zekr_widget_bridge.dart` | الوصلة مع ويدجت أندرويد |
| `lib/features/reminders/views/zekr_reminders_screen.dart` | الشاشة (من الإعدادات ← تذكير الذكر) |
| `android/app/src/main/kotlin/com/ghiras/app/ZekrWidgetProvider.kt` | ويدجت الشاشة الرئيسية |
| `lib/core/services/notification_service.dart` | جدولة الإشعارات وقنواتها (نفس خدمة الأذان) |

## الصوت

الصوت بيتشغّل من الإشعار نفسه، فملفه لازم يبقى في
`android/app/src/main/res/raw/` مش asset عادي، وبنفس طريقة `azan.mp3`:
الملفات مش متضمّنة في الريبو لأنها تسجيلات القارئ (مستثناة في `.gitignore`).

الأسماء المتوقعة، ملف لكل قارئ ولكل ذكر:

```
res/raw/zekr_fares_salawat.mp3
res/raw/zekr_fares_subhan_allah.mp3
res/raw/zekr_fares_alhamdulillah.mp3
res/raw/zekr_fares_la_ilaha_illa_allah.mp3
res/raw/zekr_fares_allahu_akbar.mp3
res/raw/zekr_mishary_salawat.mp3
res/raw/zekr_mishary_subhan_allah.mp3
res/raw/zekr_mishary_alhamdulillah.mp3
res/raw/zekr_mishary_la_ilaha_illa_allah.mp3
res/raw/zekr_mishary_allahu_akbar.mp3
```

بعد ما تحط الملفات:

1. سجّل أسماءها في `ZekrAudio.bundledRawSounds` في
   `lib/features/reminders/logic/zekr_audio.dart`. الاختبار
   `test/zekr_audio_assets_test.dart` بيتأكد إن اللي متسجّل هو بالظبط اللي
   على القرص، فمستحيل يحصل انحراف بينهم.
2. زوّدهم في `android/app/src/main/res/xml/keep.xml` جنب `@raw/azan`، لأن
   الإصدار بيتعمل بـ `isShrinkResources = true` والاسم بيتقرا من Dart في
   وقت التشغيل فالـ shrinker مش شايفه.
3. لو غيّرت ملف صوت لقناة اتعملت قبل كده، زوّد `ZekrAudio.channelVersion`
   لأن أندرويد بيثبّت صوت القناة أول مرة.

من غير الملفات دي التذكير بيطلع بنغمة الإشعار الافتراضية، وكل حاجة تانية
شغالة. على iOS الملف لازم يبقى في حزمة التطبيق بنفس الاسم + `.mp3`.

## الحقيقة التقنية

- الإشعارات بتتجدول بـ `zonedSchedule` مع
  `AndroidScheduleMode.exactAllowWhileIdle` و`DateTimeComponents.time`
  (تكرار يومي)، بنفس طريقة الأذان في التطبيق.
- صلاحيات أندرويد ١٣+ (`POST_NOTIFICATIONS`) والمنبهات الدقيقة
  (`SCHEDULE_EXACT_ALARM`) واستثناء البطارية بتتطلب من
  `NotificationService.requestFullPermissions` أول ما التذكير يتفعّل.
- الإشعارات بتفضل مجدولة بعد إعادة تشغيل الجهاز عن طريق
  `ScheduledNotificationBootReceiver` الموجود في المانيفست.
- الويدجت بتحدّث نفسها كل ٣٠ دقيقة (`updatePeriodMillis`) وبتاخد الذكر
  الحالي من نفس حساب `zekr_schedule.dart`، وكمان بتتحدّث فورًا لما الإعدادات
  تتغيّر من التطبيق.
- الويدجت أندرويد بس. الآيفون محتاج إضافة WidgetKit منفصلة.
