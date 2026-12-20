# صرفيات الحجي · Al Hajji Expenses

Offline-first Android expense and daily-balance manager for **مطعم الحجي** (Iraq).
Package: `com.alhajji.expenses` · Currency: Iraqi Dinar (IQD) · UI language: Arabic (RTL).

> Honest status: this build is a working Android APK with the core workflows below, verified by 58 automated tests and a successful release build. Items marked **Not included** are documented gaps, not hidden features. See [Known limitations](#known-limitations--الحدود-المعروفة).

---

## English

### What works in this build

- **PIN login** (4–6 digits, PBKDF2-HMAC-SHA256 with per-user salt; PINs never stored in plain text). First run creates the administrator.
- **Roles**: administrator (edit/cancel expenses, lock/unlock days, categories, users, backup/restore, settings) and employee (register expenses, view, print, share).
- **Automatic session lock** after 5 minutes in the background.
- **Expense registration** from six default categories (يوميات العمال، صمون حجري، صمون كهربائي، غاز، لحم، دجاج), plus **إضافة صرف جديد** for custom expenses.
  - Date and time come from the device clock, converted to Baghdad time (UTC+3).
  - Duplicate submissions are blocked by an idempotent request ID and a unique index.
  - Every write is recorded in the audit log in the same database transaction.
- **Dashboard**: today's expenses, count, sales, estimated remaining balance, quick category buttons, recent transactions, and shortcuts (daily report, print day, WhatsApp summary).
- **History**: search by name/notes/transaction ID, filter by category, period and amount, view details, see the full change log. Edit and cancel are admin-only; cancellation is soft and requires a reason.
- **Reports**: today, yesterday, last 7 days, this month, custom range. Shows totals, count, average, highest, lowest, category breakdown, and a daily bar chart. Export to **A4 PDF** (print or share), **CSV** (UTF-8 with BOM for Excel), or a WhatsApp summary.
- **Daily sales and balance**: enter sales per day, see *estimated* remaining balance (sales − expenses), expense-to-sales %, comparison with the previous day, and lock/unlock the day. Locked days can only be changed by an administrator, and that is audited.
- **Receipts**: 58 mm or 80 mm receipt PDF sent to the Android print dialog.
- **WhatsApp**: opens WhatsApp with the Arabic message addressed to the configured number (`wa.me`). Falls back to the Android share sheet when WhatsApp is missing or no number is set. Never blocks registration.
- **Backup & restore**: consistent snapshot (`VACUUM INTO`), integrity-validated, shared as a file. Restore validates the file, keeps a safety copy of the current database, and then requires an app restart.
- **Settings**: restaurant name, WhatsApp number, receipt paper width, categories (add, rename, change icon, enable/disable, never delete), users (add, reset PIN, enable/disable; the last admin cannot be disabled), change own PIN.

### Known limitations

| Requested | Status in this build |
|---|---|
| Bluetooth thermal printer discovery and raw ESC/POS printing | **Not included.** Printing goes through the Android Printing Framework. A Bluetooth or USB printer works if Android exposes it as a print service. Arabic raw ESC/POS needs raster rendering and a hardware test loop, which I could not run here. |
| Automatic WhatsApp Business Cloud API delivery | **Not included.** The app opens WhatsApp manually. The official API needs a backend that holds the token. Tokens must never be placed in the APK. |
| Cloud sync | **Not included** (the spec makes it optional). The app works fully offline. |
| Restaurant logo upload, notification preferences | **Not included.** |
| Multi-currency | IQD only. |
| Device/UI testing | Tests run on the Dart VM and the Flutter test engine. The APK was **not** installed or exercised on a physical Android device or emulator in this environment. |
| Production signing | Not configured in this environment (see [Signing](docs/OPERATIONS.md#release-signing)). The delivered APK is a **TEST build signed with the Android debug key**. |
| Pushing to GitHub | **Blocked** in this environment: the provided GitHub token is invalid and no repository was specified. See the commit notes. |

### Build and run

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release     # build/app/outputs/flutter-apk/app-release.apk
```

Requirements: Flutter 3.50 (stable), Dart 3.14, Java 17+, Android SDK with platform 36 and build-tools 36.

### Project structure

```
lib/
  app/           app shell, theme, Riverpod providers, app settings
  core/          money (IQD), Baghdad time, PIN hashing, transaction IDs, errors
  domain/        entities, repository contracts, summaries, WhatsApp text builders
  application/   FinanceService: business rules (admin-only edits, locked days)
  data/          SQLite schema & migrations, repositories, backup service
  features/      auth, home shell, dashboard, expenses, history, reports, sales,
                 settings (categories, users, backup), printing (PDF), receipts
  shared/        reusable widgets, PIN pad, share helpers, category icons
test/            unit, domain, data (real SQLite engine), widget tests
assets/fonts/    Tajawal (SIL OFL 1.1) for Arabic UI and PDFs
docs/            DATABASE.md, OPERATIONS.md
.github/workflows/android-build.yml   CI: analyze, test, build APK, optional release
```

### Test results (latest run)

- `flutter test`: **58 passed, 0 failed.** Covers IQD formatting/parsing, Baghdad business dates and ranges, PIN hashing, transaction IDs, expense summaries and cancelled-row exclusion, WhatsApp message text and number normalisation, database schema/seed/integrity/foreign keys/CHECK constraints, offline registration, idempotent submission, audited edits, soft cancellation, locked-day enforcement, employee permissions, user/PIN rules, category rules, persistence across a close/reopen cycle, backup validation, PIN pad behaviour, and the first-run setup screen.
- `flutter analyze --no-fatal-infos`: no errors or warnings. Remaining infos are deprecation and style notices from the current SDK.
- `flutter build apk --release`: **succeeded**, 61.5 MB APK (arm64-v8a, armeabi-v7a, x86_64).

### Documentation

- [Database design](docs/DATABASE.md)
- [Installation, WhatsApp, printers, backup and restore, signing, CI](docs/OPERATIONS.md)

---

## العربية

### ما الذي يعمل في هذا الإصدار

- **تسجيل دخول برمز PIN** من 4 إلى 6 أرقام، مع تشفير PBKDF2-HMAC-SHA256 وملح لكل مستخدم. لا تُخزَّن الرموز كنص واضح. عند أول تشغيل يُنشأ حساب المدير.
- **الصلاحيات**: المدير يعدّل ويلغي الصرفيات، ويقفل ويفتح الأيام، ويدير الفئات والمستخدمين والنسخ الاحتياطية والإعدادات. الموظف يسجّل الصرفيات ويعرضها ويطبعها ويشاركها.
- **قفل الجلسة تلقائياً** بعد 5 دقائق في الخلفية.
- **تسجيل الصرفيات** من الفئات الست الأساسية (يوميات العمال، صمون حجري، صمون كهربائي، غاز، لحم، دجاج)، و**إضافة صرف جديد** للصرفيات المخصصة.
  - التاريخ والوقت يُؤخذان من ساعة الجهاز بتوقيت بغداد (UTC+3).
  - منع التكرار عند الضغط المزدوج برقم طلب فريد وفهرس فريد.
  - كل عملية تُسجَّل في سجل التغييرات ضمن نفس معاملة قاعدة البيانات.
- **الرئيسية**: صرفيات اليوم، عدد العمليات، المبيعات، الرصيد المتبقي التقديري، أزرار سريعة للفئات، آخر العمليات، واختصارات (التقرير اليومي، طباعة اليوم، ملخص واتساب).
- **السجل**: بحث بالاسم والملاحظات ورقم العملية، وتصفية بالفئة والفترة والمبلغ، وعرض التفاصيل وسجل التغييرات كاملاً. التعديل والإلغاء للمدير فقط، والإلغاء لا يحذف السجل ويتطلب سبباً.
- **التقارير**: اليوم، أمس، آخر 7 أيام، هذا الشهر، وفترة مخصصة. تعرض الإجمالي والعدد والمتوسط والأعلى والأدنى وتوزيع الفئات ورسماً بيانياً يومياً. تصدير إلى **PDF للطباعة A4** أو مشاركته، و**CSV** يُفتح بالعربية في Excel، وملخص عبر واتساب.
- **المبيعات والرصيد**: إدخال مبيعات كل يوم، وعرض **الرصيد التقديري** (المبيعات − الصرفيات)، ونسبة الصرف من المبيعات، ومقارنة باليوم السابق، وقفل اليوم أو فتحه. اليوم المقفل لا يُعدّل إلا من المدير، ويُسجَّل ذلك.
- **الإيصالات**: إيصال PDF بعرض 58 مم أو 80 مم يُرسل إلى نافذة الطباعة في أندرويد.
- **واتساب**: يفتح واتساب برسالة عربية موجهة إلى الرقم المحدد (`wa.me`). إذا لم يكن واتساب مثبتاً أو لم يُحدَّد رقم، تُفتح قائمة المشاركة. لا يوقف هذا تسجيل الصرفية أبداً.
- **النسخ الاحتياطي والاستعادة**: نسخة متسقة (`VACUUM INTO`) يُتحقَّق من سلامتها وتُشارَك كملف. الاستعادة تتحقق من الملف وتحفظ نسخة من البيانات الحالية ثم تطلب إعادة تشغيل التطبيق.
- **الإعدادات**: اسم المطعم، رقم واتساب، عرض ورق الإيصال، الفئات (إضافة وتعديل وتغيير الأيقونة وتعطيل وتفعيل، دون حذف)، المستخدمون (إضافة وتغيير الرمز وتعطيل وتفعيل، مع منع تعطيل آخر مدير)، وتغيير رمزك الخاص.

### الحدود المعروفة

- **طابعات البلوتوث الحرارية** (البحث عنها وطباعة ESC/POS الخام): **غير مضمّنة**. الطباعة تتم عبر نظام الطباعة في أندرويد، وتعمل أي طابعة يعرضها النظام كخدمة طباعة. طباعة ESC/POS العربية تحتاج تحويل النص إلى صورة واختباراً على الجهاز، ولم أستطع تشغيل ذلك هنا.
- **إرسال واتساب الآلي عبر Business Cloud API**: **غير مضمّن**. التطبيق يفتح واتساب يدوياً. الواجهة الرسمية تحتاج خادماً يحمل الرمز المميز، ولا يجوز وضع الرموز داخل التطبيق.
- **المزامنة السحابية**: غير مضمّنة (اختيارية في المواصفات). التطبيق يعمل بالكامل دون إنترنت.
- **شعار المطعم**، **إعدادات الإشعارات**: غير مضمّنة.
- **التوقيع الإنتاجي**: غير مهيأ في هذه البيئة. ملف APK المسلَّم **نسخة اختبار موقّعة بمفتاح التطوير** وليس إصداراً إنتاجياً.
- **الاختبار على جهاز فعلي**: لم يُثبَّت التطبيق على جهاز أو محاكي في هذه البيئة. الاختبارات الآلية تعمل على محرك Flutter وقاعدة SQLite حقيقية.

### البناء والتشغيل

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release
```

### الوثائق

- [تصميم قاعدة البيانات](docs/DATABASE.md)
- [التثبيت، واتساب، الطابعات، النسخ الاحتياطي والاستعادة، التوقيع، وCI](docs/OPERATIONS.md)
