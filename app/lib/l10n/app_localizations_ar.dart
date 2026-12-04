// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class L10nAr extends L10n {
  L10nAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'مسلمٌ';

  @override
  String get tabToday => 'اليوم';

  @override
  String get tabQuran => 'القرآن';

  @override
  String get tabQibla => 'القبلة';

  @override
  String get tabSettings => 'الإعدادات';

  @override
  String get obWelcomeTitle => 'القرآن ومواقيت الصلاة والقبلة، كلها على جهازك.';

  @override
  String get obWelcomeBody =>
      'لا حاجة إلى حساب. مجاني ومفتوح المصدر ويحترم خصوصيتك. صوت التلاوة وحده يستخدم الإنترنت.';

  @override
  String get obStart => 'ابدأ';

  @override
  String get obContinue => 'متابعة';

  @override
  String get obBack => 'رجوع';

  @override
  String get obSkip => 'تخطَّ';

  @override
  String get obLanguageTitle => 'اختر لغتك';

  @override
  String get obPlaceTitle => 'أين أنت؟';

  @override
  String get obPlaceBody =>
      'تعتمد مواقيت الصلاة والقبلة على مدينتك. تبقى المعلومة على هذا الجهاز.';

  @override
  String get obPlaceSearch => 'ابحث عن مدينة';

  @override
  String get obSignInTitle => 'هل لديك حساب فيف؟';

  @override
  String get obSignInBody =>
      'سجّل الدخول ليتعرّف عليك تطبيقات فيف. يعمل «مسلمٌ» بالطريقة نفسها من دونه.';

  @override
  String get signInWithFeeef => 'الدخول بحساب فيف';

  @override
  String get continueWithout => 'المتابعة بلا حساب';

  @override
  String get signInFailed =>
      'لم يكتمل تسجيل الدخول. يمكنك المحاولة مجددًا من الإعدادات.';

  @override
  String welcomeUser(String name) {
    return 'أهلًا، $name';
  }

  @override
  String get obReadyTitle => 'كل شيء جاهز';

  @override
  String get obReadyBody =>
      'القرآن والترجمات ومواقيت الصلاة على هذا الجهاز وتعمل بلا إنترنت. التلاوة تُبثّ، أو تعمل دون اتصال بعد تنزيلها.';

  @override
  String get obOpenApp => 'افتح «مسلمٌ»';

  @override
  String stepOf(int step, int total) {
    return 'الخطوة $step من $total';
  }

  @override
  String get quranTitle => 'القرآن';

  @override
  String get segSurahs => 'السور';

  @override
  String get segJuz => 'الأجزاء';

  @override
  String get continueReading => 'متابعة القراءة';

  @override
  String get startReading => 'ابدأ القراءة';

  @override
  String get meccan => 'مكية';

  @override
  String get medinan => 'مدنية';

  @override
  String ayahCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count آية',
      many: '$count آية',
      few: '$count آيات',
      two: 'آيتان',
      one: 'آية واحدة',
    );
    return '$_temp0';
  }

  @override
  String juzTitle(int n) {
    return 'الجزء $n';
  }

  @override
  String pageTitle(int n) {
    return 'صفحة $n';
  }

  @override
  String get readerSurahMode => 'السورة';

  @override
  String get readerPageMode => 'الصفحة';

  @override
  String get textSize => 'حجم الخط';

  @override
  String get copyAyah => 'نسخ الآية';

  @override
  String get copyWithReference => 'نسخ مع المرجع';

  @override
  String get bookmarkAdd => 'إضافة علامة';

  @override
  String get bookmarkRemove => 'إزالة العلامة';

  @override
  String get copied => 'تم النسخ';

  @override
  String ayahPosition(int juz, int page) {
    return 'الجزء $juz · صفحة $page';
  }

  @override
  String get sajdahRecommended => 'سجدة (مستحبة)';

  @override
  String get sajdahObligatory => 'سجدة (واجبة)';

  @override
  String ayahRef(String surah, String number) {
    return '$surah $number';
  }

  @override
  String get bookmarks => 'العلامات';

  @override
  String get noBookmarks => 'لا علامات بعد. المس آية لإضافة علامة.';

  @override
  String openSurah(String name) {
    return 'افتح $name';
  }

  @override
  String get searchTitle => 'البحث';

  @override
  String get searchHint => 'ابحث في القرآن';

  @override
  String get searchEmpty =>
      'اكتب كلمة. تُتجاهل التشكيلات وتُوحَّد صور الحروف المتشابهة تلقائيًا.';

  @override
  String searchNone(String query) {
    return 'لا آية تطابق «$query»';
  }

  @override
  String searchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count نتيجة',
      many: '$count نتيجة',
      few: '$count نتائج',
      two: 'نتيجتان',
      one: 'نتيجة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get searchArabicOnly => 'يجري البحث في النص العربي.';

  @override
  String get clear => 'مسح';

  @override
  String get close => 'إغلاق';

  @override
  String get prayerFajr => 'الفجر';

  @override
  String get prayerSunrise => 'الشروق';

  @override
  String get prayerDhuhr => 'الظهر';

  @override
  String get prayerAsr => 'العصر';

  @override
  String get prayerMaghrib => 'المغرب';

  @override
  String get prayerIsha => 'العشاء';

  @override
  String get nextPrayer => 'الصلاة القادمة';

  @override
  String inDuration(String duration) {
    return 'بعد $duration';
  }

  @override
  String durHM(int h, int m) {
    return '$h س $m د';
  }

  @override
  String durM(int m) {
    return '$m د';
  }

  @override
  String tomorrowAt(String time) {
    return 'غدًا $time';
  }

  @override
  String get today => 'اليوم';

  @override
  String get nowPrayer => 'الآن';

  @override
  String get nightMiddle => 'منتصف الليل';

  @override
  String get nightLastThird => 'الثلث الأخير من الليل';

  @override
  String get nightTitle => 'الليل';

  @override
  String get methodTitle => 'طريقة الحساب';

  @override
  String get methodAlgeria => 'وزارة الشؤون الدينية والأوقاف (الجزائر)';

  @override
  String get methodMuslimWorldLeague => 'رابطة العالم الإسلامي';

  @override
  String get methodEgyptian => 'الهيئة المصرية العامة للمساحة';

  @override
  String get methodKarachi => 'جامعة العلوم الإسلامية بكراتشي';

  @override
  String get methodUmmAlQura => 'جامعة أم القرى بمكة المكرمة';

  @override
  String get methodDubai => 'منطقة الخليج (دبي)';

  @override
  String get methodKuwait => 'الكويت';

  @override
  String get methodQatar => 'قطر';

  @override
  String get methodSingapore => 'سنغافورة';

  @override
  String get methodTehran => 'جامعة طهران';

  @override
  String get methodTurkey => 'رئاسة الشؤون الدينية التركية';

  @override
  String get methodMoonsighting => 'لجنة رصد الأهلة';

  @override
  String get methodNorthAmerica => 'الجمعية الإسلامية لأمريكا الشمالية';

  @override
  String methodAngles(String fajr, String isha) {
    return 'الفجر $fajr · العشاء $isha';
  }

  @override
  String ishaAfterMaghrib(int m) {
    return '$m د بعد المغرب';
  }

  @override
  String get asrTitle => 'العصر';

  @override
  String get asrStandard => 'الجمهور (الشافعي والمالكي والحنبلي)';

  @override
  String get asrHanafi => 'الحنفي';

  @override
  String get changePlace => 'تغيير المكان';

  @override
  String get placeTitle => 'المكان';

  @override
  String get timeFormat24 => 'نظام 24 ساعة';

  @override
  String get am => 'ص';

  @override
  String get pm => 'م';

  @override
  String get polarTitle => 'لا تغيب الشمس هنا';

  @override
  String get polarBody =>
      'في هذا الموضع وهذا التاريخ لا تتحقق زوايا الصلاة. اختر مكانًا أو طريقة أخرى.';

  @override
  String get qiblaTitle => 'القبلة';

  @override
  String qiblaBearing(String deg) {
    return '$deg عن الشمال';
  }

  @override
  String qiblaDistance(String km) {
    return '$km كم إلى الكعبة';
  }

  @override
  String qiblaNoSensor(String direction) {
    return 'لا توجد بوصلة في هذا الجهاز. استقبل جهة $direction.';
  }

  @override
  String get qiblaFromTrueNorth => 'مقيسة من الشمال الحقيقي';

  @override
  String qiblaMagnetic(String deg, String decl) {
    return 'البوصلة المغناطيسية: $deg (الانحراف $decl)';
  }

  @override
  String get dirN => 'الشمال';

  @override
  String get dirNE => 'الشمال الشرقي';

  @override
  String get dirE => 'الشرق';

  @override
  String get dirSE => 'الجنوب الشرقي';

  @override
  String get dirS => 'الجنوب';

  @override
  String get dirSW => 'الجنوب الغربي';

  @override
  String get dirW => 'الغرب';

  @override
  String get dirNW => 'الشمال الغربي';

  @override
  String get compassN => 'ش';

  @override
  String get compassE => 'ق';

  @override
  String get compassS => 'ج';

  @override
  String get compassW => 'غ';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get sectionAccount => 'الحساب';

  @override
  String get sectionLook => 'اللغة والمظهر';

  @override
  String get sectionPrayer => 'مواقيت الصلاة';

  @override
  String get sectionReading => 'القراءة';

  @override
  String get sectionAbout => 'حول';

  @override
  String get language => 'اللغة';

  @override
  String get languageSystem => 'لغة الجهاز';

  @override
  String get langAr => 'العربية';

  @override
  String get langFr => 'Français';

  @override
  String get langEn => 'English';

  @override
  String get appearance => 'المظهر';

  @override
  String get themeSystem => 'النظام';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get arabicIndicDigits => 'الأرقام العربية (٠١٢)';

  @override
  String get notSignedIn => 'لم تسجّل الدخول';

  @override
  String signedInAs(String name) {
    return 'مسجَّل باسم $name';
  }

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get accountHint => 'اختياري. لا شيء في «مسلمٌ» يتطلب حسابًا.';

  @override
  String get aboutTitle => 'حول «مسلمٌ»';

  @override
  String get aboutTagline =>
      'رفيق مفتوح المصدر للقرآن والصلاة، يعمل دون إنترنت.';

  @override
  String version(String v) {
    return 'الإصدار $v';
  }

  @override
  String get aboutPrivacyTitle => 'خصوصية بالتصميم';

  @override
  String get aboutPrivacyBody =>
      'يبقى مكانك وعلاماتك وموضع قراءتك على هذا الجهاز. لا إحصاءات ولا إعلانات في «مسلمٌ».';

  @override
  String get creditsTitle => 'البيانات والشكر';

  @override
  String get creditsBody =>
      'يقوم «مسلمٌ» على جهود آخرين. تطلب كل جهة أدناه الإشارة المذكورة.';

  @override
  String get creditQuran => 'نص القرآن';

  @override
  String get creditPlaces => 'أسماء المدن وإحداثياتها';

  @override
  String get creditPlacesLine =>
      'GeoNames (geonames.org)، رخصة المشاع الإبداعي النسبة 4.0؛ وبعض الأسماء العربية من ويكي بيانات (CC0)';

  @override
  String get creditFonts => 'الخطوط';

  @override
  String get creditFontsLine =>
      'خط أميري قرآن وIBM Plex Sans Arabic، رخصة SIL للخطوط المفتوحة 1.1';

  @override
  String get creditMethod => 'طريقة المواقيت';

  @override
  String get creditMethodLine =>
      'تتبع المعلمات وزارة الشؤون الدينية والأوقاف الجزائرية. تُحسب الأوقات على جهازك ولا تُنقل من الجداول المنشورة.';

  @override
  String get creditPhotos => 'صور الخلفية';

  @override
  String get creditPhotosLine =>
      'رخصة Unsplash (حرة الاستخدام): Alim وElina Sitnikova وAsfand Yar وEsmonde Yong وNouman Younas، unsplash.com';

  @override
  String packLabel(String id, String version) {
    return 'حزمة المحتوى $id $version';
  }

  @override
  String licenseLabel(String license) {
    return 'الرخصة: $license';
  }

  @override
  String get openSource => 'مفتوح المصدر';

  @override
  String get verifiedPack => 'موقَّع ومتحقَّق منه على هذا الجهاز';

  @override
  String get mistakeNote => 'وجدت خطأً في النص؟ أبلغنا ليراجعه أهل العلم.';

  @override
  String searchCountMore(int count) {
    return 'أكثر من $count نتيجة';
  }

  @override
  String get qiblaAligned => 'أنت مستقبل القبلة';

  @override
  String get qiblaTurnHint => 'أدِر الجهاز حتى تصير الكعبة إلى الأعلى.';

  @override
  String get prayerSettingsTitle => 'إعدادات الصلاة';

  @override
  String get asrStandardShort => 'الجمهور';

  @override
  String get timeFormatTitle => 'الساعة';

  @override
  String get readerStyle => 'طريقة العرض';

  @override
  String get codeLicenseLine => 'الشيفرة: MIT أو Apache 2.0 بحسب اختيارك';

  @override
  String get licenseVerbatim => 'نسخ حرفية فقط';

  @override
  String get remindersTitle => 'التذكيرات';

  @override
  String get remindersSwitch => 'تذكيرات الصلاة';

  @override
  String get remindersHint =>
      'إشعار لكل صلاة تختارها. يجدولها «مسلمٌ» على هذا الجهاز ولا يرسل شيئًا إلى أي مكان.';

  @override
  String get remindersDenied =>
      'الإشعارات متوقفة لتطبيق «مسلمٌ». فعّلها من إعدادات الجهاز.';

  @override
  String get remindersWhich => 'ذكّرني بـ';

  @override
  String get remindersWhen => 'التوقيت';

  @override
  String get reminderAtTime => 'عند دخول الوقت';

  @override
  String reminderMinutesBefore(int minutes) {
    return 'قبل $minutes دقيقة';
  }

  @override
  String reminderBodyAt(String prayer, String place) {
    return 'حان وقت $prayer في $place.';
  }

  @override
  String reminderBodyBefore(String prayer, int minutes, String place) {
    return '$prayer بعد $minutes دقيقة · $place';
  }

  @override
  String get remindersOff => 'متوقفة';

  @override
  String remindersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صلاة',
      many: '$count صلاة',
      few: '$count صلوات',
      two: 'صلاتان',
      one: 'صلاة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get hijriTitle => 'التاريخ الهجري';

  @override
  String get hijriYearSuffix => 'هـ';

  @override
  String get hijriAdjustFooter =>
      'يُحسب بالقاعدة، فقد يختلف يومًا عن إعلان بلدك. أزِحه هنا ليوافق الإعلان.';

  @override
  String get hijriDayShift => 'الإزاحة بالأيام';

  @override
  String get remindersExactTitle => 'الوقت الدقيق متوقف';

  @override
  String get remindersExactBody =>
      'قد يؤخّر أندرويد التذكيرات حتى ساعة. اسمح لـ«مسلمٌ» باستخدام «المنبّهات والتذكيرات» لتصل في الدقيقة المحددة.';

  @override
  String get remindersExactButton => 'فتح الإعدادات';

  @override
  String get sectionMac => 'ماك';

  @override
  String get menuBarShow => 'إظهار في شريط القوائم';

  @override
  String get menuBarCountdown => 'الصلاة القادمة بجوار الأيقونة';

  @override
  String get menuBarHideDock => 'إخفاء أيقونة Dock';

  @override
  String get menuBarHideDockHint =>
      'يبقى «مسلمٌ» في شريط القوائم، وتفتحه من هناك.';

  @override
  String get menuBarLogin => 'فتح عند تسجيل الدخول';

  @override
  String get menuBarLoginApproval =>
      'اسمح لـ«مسلمٌ» في إعدادات النظام، ضمن عناصر تسجيل الدخول، لإتمام التفعيل.';

  @override
  String get menuBarLoginOpenSettings => 'فتح عناصر تسجيل الدخول';

  @override
  String get menuBarQuit => 'إنهاء';

  @override
  String get menuBarNoPlace =>
      'اختر مدينتك في التطبيق لتظهر مواقيت الصلاة هنا.';

  @override
  String get tafsirTitle => 'التفسير';

  @override
  String get translationTitle => 'الترجمة';

  @override
  String get translationNone => 'بدون';

  @override
  String get footnotesTitle => 'هوامش';

  @override
  String tafsirCovers(int from, int to) {
    return 'يشمل الآيات $from إلى $to';
  }

  @override
  String editionSource(String name) {
    return 'المصدر: $name';
  }

  @override
  String get playAyah => 'استمع من هنا';

  @override
  String get audioListen => 'استماع';

  @override
  String get audioPause => 'إيقاف مؤقت';

  @override
  String get audioNext => 'الآية التالية';

  @override
  String get audioPrevious => 'الآية السابقة';

  @override
  String get audioRepeatOff => 'التكرار: بلا';

  @override
  String get audioRepeatAyah => 'التكرار: الآية';

  @override
  String get audioRepeatSurah => 'التكرار: السورة';

  @override
  String get audioSpeed => 'السرعة';

  @override
  String get audioReciter => 'القارئ';

  @override
  String get audioStop => 'إغلاق المشغّل';

  @override
  String get audioOffline =>
      'تعذّر الوصول إلى التلاوة. تحقّق من الاتصال أو نزّل السورة.';

  @override
  String get audioCredit => 'التلاوة من EveryAyah.com';

  @override
  String get audioStorage => 'التلاوات على هذا الجهاز';

  @override
  String get audioDownload => 'تنزيل السورة';

  @override
  String get audioRemove => 'حذف التنزيل';

  @override
  String get audioDownloaded => 'على هذا الجهاز';

  @override
  String get audioNone => 'لا توجد تلاوات منزّلة بعد.';

  @override
  String audioUsed(String size) {
    return 'تشغل $size';
  }

  @override
  String get warshNote => 'تلاوة ورش. النص المعروض برواية حفص.';
}
