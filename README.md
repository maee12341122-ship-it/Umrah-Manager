# Umrah Manager

نظام Flutter لإدارة ملفات المعتمرين والطلبات والتصاريح. يحتوي هذا المستودع على تطبيق محلي متعدد المنصات كأساس تشغيل، وليس منصة سحابية مكتملة.

## المنصات

- Android: مشروع Android موجود في `android/`.
- Windows: ينشئ Codemagic ملفات Windows الأصلية قبل البناء عبر `flutter create --platforms=windows .`.
- Web: ينشئ Codemagic ملفات الويب ويجهّز SQLite WebAssembly قبل البناء.

## الوظائف الموجودة في الكود

- واجهة عربية RTL ولوحة إحصاءات.
- إضافة وتعديل وعرض والبحث في ملفات المعتمرين مع ترقيم تلقائي.
- تشفير محلي لرقم الجواز والهاتف باستخدام AES-256-GCM، مع فهارس HMAC للبحث الدقيق.
- تصدير CSV وXLSX عبر `XFile` ومشاركة الملفات، دون الاعتماد على مسار ملف محلي خاص بنظام تشغيل واحد.
- أرشفة ملفات المعتمرين واستعادتها بدلاً من الحذف المباشر.
- إدارة محلية للطلبات والتصاريح، وتسجيل تغيّر الحالة في سجل إجراءات.
- بيانات المنشأة الأساسية وسجل تدقيق محلي.
- SQLite على Android، وSQLite FFI على Windows، وSQLite WebAssembly مع IndexedDB على الويب.
- ترقية قاعدة البيانات المحلية من الإصدار 1 إلى 2، وإزالة بيانات العرض التجريبية المعروفة من الواجهة عبر الأرشفة عند الترقية.

## حدود الاتصال والتشغيل — اقرأ قبل إدخال بيانات حقيقية

هذه الحزمة تعمل محلياً على الجهاز. **المزامنة المركزية بين الأجهزة غير مطبقة بعد**. كما أنها لا تتضمن حتى الآن:

- خادم Node.js أو قاعدة Supabase مركزية أو تسجيل دخول وصلاحيات متعددة الموظفين.
- مزامنة ثنائية الاتجاه أو طابور عمليات أو معالجة تعارضات الأجهزة.
- نسخاً احتياطياً مركزياً مشفراً أو آلية لاستعادة/تدوير مفاتيح التشفير.
- اتصال Gmail API أو OAuth لقراءة الرسائل.
- تكاملاً مع API منصة نسك.
- توقيع Android بمفتاح إصدار مملوك للمنشأة؛ إعداد Gradle الحالي يستخدم توقيع debug كإعداد بناء افتراضي.

جداول البيانات المحلية أو وجود حقل بريد لا يعني أن تلك الخدمات متصلة. لا تُدخل بيانات جوازات حقيقية في هذه النسخة قبل إضافة الخادم والمصادقة والصلاحيات والمزامنة والنسخ الاحتياطي واختبارها.

## متطلبات المطور

- Flutter stable المتوافق مع Dart SDK المعلن في `pubspec.yaml`.
- Android SDK وJava 21 لبناء Android في إعداد Codemagic المرفق.
- Windows runner لبناء نسخة Windows.
- HTTPS عند نشر الويب، لأن التخزين الآمن في المتصفح يتطلب سياقاً آمناً.

## تشغيل محلي

```bash
flutter --version
flutter pub get
flutter analyze
flutter test
flutter run
```

### Android

```bash
flutter build apk --release
flutter build appbundle --release
```

المخرجات القياسية:

- `build/app/outputs/flutter-apk/app-release.apk`
- `build/app/outputs/bundle/release/app-release.aab`

### Web

```bash
flutter create --platforms=web .
flutter pub get
dart run sqflite_common_ffi_web:setup
flutter build web --release
```

حزمة الويب تحتاج ملفات `sqlite3.wasm` و`sqflite_sw.js` التي يولدها أمر setup. هذه الملفات يجب أن تكون ضمن مخرجات النشر. مصدر: [دليل الحزمة](https://pub.dev/packages/sqflite_common_ffi_web).

### Windows

من جهاز أو runner يعمل بنظام Windows:

```powershell
flutter create --platforms=windows .
flutter pub get
flutter build windows --release
```

## البناء عبر Codemagic

ملف `codemagic.yaml` يحتوي ثلاثة workflows:

1. `umrah-manager-android-release`: يبني APK وAAB ويشغل التحليل والاختبارات.
2. `umrah-manager-web-release`: يولد منصة الويب، ويجهز SQLite WASM، ثم ينتج `build/web`.
3. `umrah-manager-windows-release`: يولد منصة Windows ثم ينتج ZIP يحتوي ملفات تشغيل Windows.

Codemagic عادةً يشغّل المشروع من مستودع Git متصل بالحساب. ارفع محتويات هذا المجلد إلى جذر المستودع، ثم اربط المستودع في Codemagic واختر الـ workflow المطلوب. لا ترفع مجلد المشروع داخل مجلد متداخل بحيث لا يجد Codemagic ملف `pubspec.yaml` و`codemagic.yaml` في جذر التطبيق.

### توقيع Android للنشر

بشكل افتراضي يستخدم ملف Gradle توقيع debug حتى ينتج APK قابلاً للتثبيت للاختبار الداخلي. هذا **ليس توقيع متجر Google Play**. قبل النشر العام، اربط keystore إصدار حقيقي عبر إعداد Code signing في Codemagic، ثم عدّل إعداد توقيع release في Gradle لقراءة ملف التوقيع من أسرار CI فقط. لا تضع keystore أو كلمات مروره في Git.

## قاعدة البيانات والتشفير

- اسم قاعدة البيانات المحلية: `umrah_manager_local.db`.
- يخزن الجواز والهاتف بصيغة مشفرة، ولا يخزّن النص الأصلي في الأعمدة المخصصة لهما.
- يستخدم كل تثبيت مفتاحه المحلي في التخزين الآمن للنظام. لذلك قاعدة البيانات المنسوخة إلى جهاز آخر لا يمكن فكها تلقائياً بالمفتاح الأصلي، وهذا سبب إضافي لعدم اعتبار نقل ملف SQLite بين الأجهزة آلية مزامنة أو نسخة احتياطية.
- على الويب، يجب الاستضافة عبر HTTPS أو localhost لتعمل واجهات التخزين الآمن. مصدر: [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage).
- CSV/XLSX قد يحتويان حقولاً حساسة بصيغتها المقروءة حسب الأعمدة المختارة. احفظ الملفات المصدرة فقط في مكان مصرح به.

## التحقق

لم يُنفّذ `flutter pub get` أو `flutter analyze` أو `flutter test` أو بناء APK/Windows/Web في بيئة إعداد هذه الحزمة لعدم توفر Flutter SDK. يحتوي Codemagic على هذه الفحوصات ليتم تنفيذها في بيئة البناء؛ لا يُدّعى نجاحها قبل رؤية سجل بناء ناجح.
