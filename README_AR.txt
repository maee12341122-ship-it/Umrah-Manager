إصلاح شامل لإعدادات بناء Android لمشروع Umrah Manager

الملفات داخل الحزمة تستبدل الملفات المناظرة في جذر المشروع.
تم ضبط مجموعة أدوات البناء على:
- Flutter 3.50.4
- Android Gradle Plugin 9.3.1
- Gradle 9.5.0
- Kotlin Gradle Plugin 2.4.20
- Java 21 في Codemagic

ما تم إصلاحه:
1) حذف tasks.named('assembleRelease') الذي كان يوقف Gradle قبل بدء البناء.
2) حذف النسخ اليدوي لملف APK؛ Flutter 3.50.1+ يتعامل مع مسارات APK القياسية.
3) جعل android/gradlew يقرأ إصدار Gradle من gradle-wrapper.properties بدلاً من تثبيت 9.3.1 بداخله.
4) تحديث Codemagic إلى Flutter 3.50.4 وحذف الخطوة التي كانت تعيد كتابة gradlew بإصدار قديم.
5) تفعيل وضع التوافق legacy DSL/Kotlin الذي توصي به وثائق Flutter للمشاريع الحالية عند استخدام AGP 9.

تنبيه:
- هذه الحزمة لم يُنفذ عليها بناء Flutter كامل داخل بيئة Codemagic من هذه الجلسة، لذلك لا أصفها بأنها Build ناجح قبل ظهور سجل Codemagic.
- توقيع release في المشروع ما زال debug signing للاختبار. قبل النشر على Google Play يجب ضبط مفتاح توقيع إنتاجي آمن في Codemagic.
- لا تغيّر مفاتيح Supabase الموجودة في مجموعة UMRAH_MANAGER.
