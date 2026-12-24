# تشغيل المشروع في Codemagic

## 1. رفع المشروع

ارفع **محتويات** هذا المجلد إلى جذر مستودع GitHub، لا تضع المشروع داخل مجلد إضافي. يجب أن يظهر `pubspec.yaml` و`codemagic.yaml` مباشرة في الجذر.

## 2. ربط المستودع

من Codemagic أضف التطبيق واربط مستودع GitHub، ثم اختر تعريف البناء من `codemagic.yaml`.

## 3. الـ workflows

| Workflow | الناتج |
|---|---|
| `umrah-manager-android-release` | APK وAAB |
| `umrah-manager-web-release` | مجلد `build/web` |
| `umrah-manager-windows-release` | `UmrahManager-Windows-x64.zip` |

Windows يحتاج جهاز بناء Windows (`windows_x2`).

## 4. توقيع Android

الناتج الافتراضي موقع بمفتاح debug فقط للاختبار والتثبيت الداخلي. نشر Google Play يحتاج keystore إنتاجي وإعداد Code signing في Codemagic. لا تستخدم debug key للنشر.

## 5. حدود النسخة الحالية

وجود workflows للمنصات لا ينشئ تلقائياً خادماً مركزياً. المزامنة وSupabase/Auth وGmail OAuth وNusuk API غير مفعلة في الكود الحالي وتحتاج بناء وربط واختبار منفصل، كما تتطلب Gmail وNusuk حسابات وموافقات رسمية.
