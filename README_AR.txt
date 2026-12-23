إصلاح Umrah Manager - الإصدار الثاني

سبب التعديل:
أظهر سجل Codemagic أن مجلد build تم تكوينه بطريقة خاطئة، وظهر في مسار APK نص property(org.gradle.api.file.Directory...) بدلاً من مسار مجلد فعلي. لذلك لم يكن ملف APK موجوداً في المسار المتوقع.

الملفات:
1) android/build.gradle: إصلاح مسار build باستخدام DirectoryProperty.set و dir.
2) android/app/build.gradle: نسخ APK بعد assembleRelease إلى المسار الذي يتوقعه Flutter، مع إظهار خطأ واضح إذا لم ينتج Gradle APK.
3) android/gradlew: إصلاح امتداد أرشيف Gradle المكرر.
4) codemagic.yaml: التحقق من الملفات وبناء APK وAAB.

طريقة الاستخدام:
- فك ضغط الحزمة.
- انسخ محتوياتها إلى جذر المشروع مع الاستبدال.
- ارفع الملفات الأربعة إلى فرع main.
- شغّل Codemagic من جديد.

لم يتم تغيير إعدادات Supabase أو المفاتيح، ولم يتم تضمين مفاتيح سرية.
لم يتم تشغيل بناء Android فعلي في هذه البيئة؛ تحقق من نتيجة Codemagic بعد الرفع.
توقيع release ما زال debug signing كما في النسخة الحالية، ويجب إعداد keystore إنتاجي قبل النشر على Google Play.
