// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'مسلمٌ';

  @override
  String get tabToday => 'Today';

  @override
  String get tabQuran => 'Quran';

  @override
  String get tabQibla => 'Qibla';

  @override
  String get tabSettings => 'Settings';

  @override
  String get obWelcomeTitle =>
      'Quran, prayer times and qibla. All on your device.';

  @override
  String get obWelcomeBody =>
      'No account needed. Free, open source, and private. Only recitation audio uses the internet.';

  @override
  String get obStart => 'Get started';

  @override
  String get obContinue => 'Continue';

  @override
  String get obBack => 'Back';

  @override
  String get obSkip => 'Skip';

  @override
  String get obLanguageTitle => 'Choose your language';

  @override
  String get obPlaceTitle => 'Where are you?';

  @override
  String get obPlaceBody =>
      'Prayer times and the qibla depend on your city. It stays on this device.';

  @override
  String get obPlaceSearch => 'Search a city';

  @override
  String get obSignInTitle => 'Have a Feeef account?';

  @override
  String get obSignInBody =>
      'Sign in to be recognised across Feeef apps. مسلمٌ works exactly the same without it.';

  @override
  String get signInWithFeeef => 'Sign in with Feeef';

  @override
  String get continueWithout => 'Continue without an account';

  @override
  String get signInFailed =>
      'Sign-in did not finish. You can try again from Settings.';

  @override
  String welcomeUser(String name) {
    return 'Welcome, $name';
  }

  @override
  String get obReadyTitle => 'You are ready';

  @override
  String get obReadyBody =>
      'The Quran, translations and prayer times are on this device and work offline. Recitation streams, or plays offline once downloaded.';

  @override
  String get obOpenApp => 'Open مسلمٌ';

  @override
  String stepOf(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get quranTitle => 'Quran';

  @override
  String get segSurahs => 'Surahs';

  @override
  String get segJuz => 'Juz';

  @override
  String get continueReading => 'Continue reading';

  @override
  String get startReading => 'Start reading';

  @override
  String get meccan => 'Meccan';

  @override
  String get medinan => 'Medinan';

  @override
  String ayahCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ayat',
      one: '1 ayah',
    );
    return '$_temp0';
  }

  @override
  String juzTitle(int n) {
    return 'Juz $n';
  }

  @override
  String pageTitle(int n) {
    return 'Page $n';
  }

  @override
  String get readerSurahMode => 'Surah';

  @override
  String get readerPageMode => 'Page';

  @override
  String get textSize => 'Text size';

  @override
  String get copyAyah => 'Copy ayah';

  @override
  String get copyWithReference => 'Copy with reference';

  @override
  String get bookmarkAdd => 'Add bookmark';

  @override
  String get bookmarkRemove => 'Remove bookmark';

  @override
  String get copied => 'Copied';

  @override
  String ayahPosition(int juz, int page) {
    return 'Juz $juz · Page $page';
  }

  @override
  String get sajdahRecommended => 'Prostration (recommended)';

  @override
  String get sajdahObligatory => 'Prostration (obligatory)';

  @override
  String ayahRef(String surah, String number) {
    return '$surah $number';
  }

  @override
  String get bookmarks => 'Bookmarks';

  @override
  String get noBookmarks => 'No bookmarks yet. Tap an ayah to add one.';

  @override
  String openSurah(String name) {
    return 'Open $name';
  }

  @override
  String get searchTitle => 'Search';

  @override
  String get searchHint => 'Search the Quran';

  @override
  String get searchEmpty =>
      'Type a word. Diacritics and spelling variants are matched for you.';

  @override
  String searchNone(String query) {
    return 'No ayah matches “$query”';
  }

  @override
  String searchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String get searchArabicOnly => 'Search runs on the Arabic text.';

  @override
  String get clear => 'Clear';

  @override
  String get close => 'Close';

  @override
  String get prayerFajr => 'Fajr';

  @override
  String get prayerSunrise => 'Sunrise';

  @override
  String get prayerDhuhr => 'Dhuhr';

  @override
  String get prayerAsr => 'Asr';

  @override
  String get prayerMaghrib => 'Maghrib';

  @override
  String get prayerIsha => 'Isha';

  @override
  String get nextPrayer => 'Next prayer';

  @override
  String inDuration(String duration) {
    return 'in $duration';
  }

  @override
  String durHM(int h, int m) {
    return '$h h $m min';
  }

  @override
  String durM(int m) {
    return '$m min';
  }

  @override
  String tomorrowAt(String time) {
    return 'Tomorrow $time';
  }

  @override
  String get today => 'Today';

  @override
  String get nowPrayer => 'Now';

  @override
  String get nightMiddle => 'Middle of the night';

  @override
  String get nightLastThird => 'Last third of the night';

  @override
  String get nightTitle => 'The night';

  @override
  String get methodTitle => 'Calculation method';

  @override
  String get methodAlgeria => 'Algerian Ministry of Religious Affairs';

  @override
  String get methodMuslimWorldLeague => 'Muslim World League';

  @override
  String get methodEgyptian => 'Egyptian General Authority of Survey';

  @override
  String get methodKarachi => 'University of Islamic Sciences, Karachi';

  @override
  String get methodUmmAlQura => 'Umm al-Qura University, Makkah';

  @override
  String get methodDubai => 'Gulf Region (Dubai)';

  @override
  String get methodKuwait => 'Kuwait';

  @override
  String get methodQatar => 'Qatar';

  @override
  String get methodSingapore => 'Singapore';

  @override
  String get methodTehran => 'University of Tehran';

  @override
  String get methodTurkey => 'Diyanet, Turkey';

  @override
  String get methodMoonsighting => 'Moonsighting Committee';

  @override
  String get methodNorthAmerica => 'ISNA, North America';

  @override
  String methodAngles(String fajr, String isha) {
    return 'Fajr $fajr · Isha $isha';
  }

  @override
  String ishaAfterMaghrib(int m) {
    return '$m min after Maghrib';
  }

  @override
  String get asrTitle => 'Asr';

  @override
  String get asrStandard => 'Standard (Shafi’i, Maliki, Hanbali)';

  @override
  String get asrHanafi => 'Hanafi';

  @override
  String get changePlace => 'Change place';

  @override
  String get placeTitle => 'Place';

  @override
  String get timeFormat24 => '24-hour time';

  @override
  String get am => 'AM';

  @override
  String get pm => 'PM';

  @override
  String get polarTitle => 'The sun does not set here';

  @override
  String get polarBody =>
      'At this latitude and date the prayer angles are not reached. Pick another place or method.';

  @override
  String get qiblaTitle => 'Qibla';

  @override
  String qiblaBearing(String deg) {
    return '$deg from north';
  }

  @override
  String qiblaDistance(String km) {
    return '$km km to the Kaaba';
  }

  @override
  String qiblaNoSensor(String direction) {
    return 'No compass sensor here. Face $direction to pray.';
  }

  @override
  String get qiblaFromTrueNorth => 'Measured from true north';

  @override
  String qiblaMagnetic(String deg, String decl) {
    return 'Magnetic compass: $deg (declination $decl)';
  }

  @override
  String get dirN => 'north';

  @override
  String get dirNE => 'north-east';

  @override
  String get dirE => 'east';

  @override
  String get dirSE => 'south-east';

  @override
  String get dirS => 'south';

  @override
  String get dirSW => 'south-west';

  @override
  String get dirW => 'west';

  @override
  String get dirNW => 'north-west';

  @override
  String get compassN => 'N';

  @override
  String get compassE => 'E';

  @override
  String get compassS => 'S';

  @override
  String get compassW => 'W';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get sectionAccount => 'Account';

  @override
  String get sectionLook => 'Language and look';

  @override
  String get sectionPrayer => 'Prayer times';

  @override
  String get sectionReading => 'Reading';

  @override
  String get sectionAbout => 'About';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'Device language';

  @override
  String get langAr => 'العربية';

  @override
  String get langFr => 'Français';

  @override
  String get langEn => 'English';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get arabicIndicDigits => 'Arabic-Indic digits (٠١٢)';

  @override
  String get notSignedIn => 'Not signed in';

  @override
  String signedInAs(String name) {
    return 'Signed in as $name';
  }

  @override
  String get signOut => 'Sign out';

  @override
  String get accountHint => 'Optional. Nothing in مسلمٌ needs an account.';

  @override
  String get aboutTitle => 'About مسلمٌ';

  @override
  String get aboutTagline =>
      'An open-source, offline-first Quran and prayer companion.';

  @override
  String version(String v) {
    return 'Version $v';
  }

  @override
  String get aboutPrivacyTitle => 'Private by design';

  @override
  String get aboutPrivacyBody =>
      'Your place, bookmarks and reading position stay on this device. مسلمٌ has no analytics and no ads.';

  @override
  String get creditsTitle => 'Data and credits';

  @override
  String get creditsBody =>
      'مسلمٌ is built on the work of others. Each source below asks for the credit shown.';

  @override
  String get creditQuran => 'Quran text';

  @override
  String get creditPlaces => 'City names and coordinates';

  @override
  String get creditPlacesLine =>
      'GeoNames (geonames.org), Creative Commons Attribution 4.0; some Arabic names from Wikidata (CC0)';

  @override
  String get creditFonts => 'Fonts';

  @override
  String get creditFontsLine =>
      'Amiri Quran and IBM Plex Sans Arabic, SIL Open Font License 1.1';

  @override
  String get creditMethod => 'Prayer-time method';

  @override
  String get creditMethodLine =>
      'Parameters follow the Algerian Ministry of Religious Affairs and Wakfs. Times are computed on your device, not copied from published tables.';

  @override
  String get creditPhotos => 'Background photos';

  @override
  String get creditPhotosLine =>
      'Unsplash License (free to use): Alim, Elina Sitnikova, Asfand Yar, Esmonde Yong and Nouman Younas, unsplash.com';

  @override
  String packLabel(String id, String version) {
    return 'Content pack $id $version';
  }

  @override
  String licenseLabel(String license) {
    return 'License: $license';
  }

  @override
  String get openSource => 'Open source';

  @override
  String get verifiedPack => 'Signed and verified on this device';

  @override
  String get mistakeNote =>
      'Found a mistake in the text? Please tell us so it can be reviewed by scholars.';

  @override
  String searchCountMore(int count) {
    return 'More than $count results';
  }

  @override
  String get qiblaAligned => 'You face the qibla';

  @override
  String get qiblaTurnHint => 'Turn until the Kaaba points up.';

  @override
  String get prayerSettingsTitle => 'Prayer settings';

  @override
  String get asrStandardShort => 'Standard';

  @override
  String get timeFormatTitle => 'Clock';

  @override
  String get readerStyle => 'Reading style';

  @override
  String get codeLicenseLine => 'Code: MIT or Apache 2.0, your choice';

  @override
  String get licenseVerbatim => 'verbatim copies only';

  @override
  String get remindersTitle => 'Reminders';

  @override
  String get remindersSwitch => 'Prayer reminders';

  @override
  String get remindersHint =>
      'A notification for each prayer you choose. مسلمٌ schedules them on this device and sends nothing anywhere.';

  @override
  String get remindersDenied =>
      'Notifications are off for مسلمٌ. Turn them on in your device settings.';

  @override
  String get remindersWhich => 'Remind me of';

  @override
  String get remindersWhen => 'When';

  @override
  String get reminderAtTime => 'At prayer time';

  @override
  String reminderMinutesBefore(int minutes) {
    return '$minutes min before';
  }

  @override
  String reminderBodyAt(String prayer, String place) {
    return 'It is time for $prayer in $place.';
  }

  @override
  String reminderBodyBefore(String prayer, int minutes, String place) {
    return '$prayer starts in $minutes min · $place';
  }

  @override
  String get remindersOff => 'Off';

  @override
  String remindersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count prayers',
      one: '1 prayer',
    );
    return '$_temp0';
  }

  @override
  String get hijriTitle => 'Hijri date';

  @override
  String get hijriYearSuffix => 'AH';

  @override
  String get hijriAdjustFooter =>
      'Worked out by rule, so it can differ by a day from your country’s announcement. Shift it here to match.';

  @override
  String get hijriDayShift => 'Shift by days';

  @override
  String get remindersExactTitle => 'Exact timing is off';

  @override
  String get remindersExactBody =>
      'Android may hold reminders for up to an hour. Allow “Alarms & reminders” for مسلمٌ so they arrive on the minute.';

  @override
  String get remindersExactButton => 'Open settings';

  @override
  String get sectionMac => 'Mac';

  @override
  String get menuBarShow => 'Show in the menu bar';

  @override
  String get menuBarCountdown => 'Next prayer beside the icon';

  @override
  String get menuBarHideDock => 'Hide the Dock icon';

  @override
  String get menuBarHideDockHint =>
      'مسلمٌ then lives in the menu bar. Open it from there.';

  @override
  String get menuBarLogin => 'Open at login';

  @override
  String get menuBarLoginApproval =>
      'Allow مسلمٌ in System Settings, under Login Items, to finish.';

  @override
  String get menuBarLoginOpenSettings => 'Open Login Items';

  @override
  String get menuBarQuit => 'Quit';

  @override
  String get menuBarNoPlace =>
      'Choose your city in the app to see prayer times here.';

  @override
  String get tafsirTitle => 'Tafsir';

  @override
  String get translationTitle => 'Translation';

  @override
  String get translationNone => 'None';

  @override
  String get footnotesTitle => 'Notes';

  @override
  String tafsirCovers(int from, int to) {
    return 'Covers ayat $from to $to';
  }

  @override
  String editionSource(String name) {
    return 'Source: $name';
  }

  @override
  String get playAyah => 'Play from here';

  @override
  String get audioListen => 'Listen';

  @override
  String get audioPause => 'Pause';

  @override
  String get audioNext => 'Next ayah';

  @override
  String get audioPrevious => 'Previous ayah';

  @override
  String get audioRepeatOff => 'Repeat: off';

  @override
  String get audioRepeatAyah => 'Repeat: ayah';

  @override
  String get audioRepeatSurah => 'Repeat: surah';

  @override
  String get audioSpeed => 'Speed';

  @override
  String get audioReciter => 'Reciter';

  @override
  String get audioStop => 'Close player';

  @override
  String get audioOffline =>
      'Can’t reach the recitation. Check your connection, or download the surah.';

  @override
  String get audioCredit => 'Recitation from EveryAyah.com';

  @override
  String get audioStorage => 'Recitations on this device';

  @override
  String get audioDownload => 'Download surah';

  @override
  String get audioRemove => 'Remove download';

  @override
  String get audioDownloaded => 'On this device';

  @override
  String get audioNone => 'No downloaded recitations yet.';

  @override
  String audioUsed(String size) {
    return 'Uses $size';
  }

  @override
  String get warshNote => 'Warsh recitation. The text on screen is Hafs.';

  @override
  String get tabLibrary => 'Library';

  @override
  String get libraryTitle => 'Library';

  @override
  String get hadithTitle => 'Hadith';

  @override
  String get hadithUngraded => 'Ungraded';

  @override
  String get hadithUngradedNote =>
      'No grade is shown: Muslimn has no licensed source of hadith grades. Ask a scholar before relying on a hadith.';

  @override
  String get hadithSearchHint => 'Search this collection';

  @override
  String get hadithShowMore => 'Show more';

  @override
  String get hadithPrevious => 'Previous';

  @override
  String get hadithNext => 'Next';

  @override
  String hadithCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hadith',
      one: '1 hadith',
    );
    return '$_temp0';
  }

  @override
  String hadithNone(String query) {
    return 'No hadith matches “$query”';
  }

  @override
  String hadithNumber(String number) {
    return 'Hadith $number';
  }

  @override
  String get adhkarTitle => 'Adhkar and duas';

  @override
  String get adhkarDone => 'Done';

  @override
  String get adhkarReset => 'Start over';

  @override
  String get adhkarTapHint => 'Tap to count';

  @override
  String get adhkarSourceQuran => 'Quran';

  @override
  String get askTitle => 'Ask the sources';

  @override
  String get askHint => 'Ask in Arabic, French or English';

  @override
  String get askEmpty =>
      'Search the Quran, the translations, the tafsir and the hadith at once. Muslimn shows what the sources say, word for word.';

  @override
  String get askNone => 'Nothing in the sources matches.';

  @override
  String get askRulingNotice =>
      'This question asks for a ruling. Muslimn gives no rulings: here is what the sources say, and a qualified scholar should answer.';

  @override
  String get askLatinNote => 'Hadith are searched in Arabic only.';

  @override
  String get askAiButton => 'Summarise with AI';

  @override
  String get askAiWorking => 'Reading the passages…';

  @override
  String get askAiLabel =>
      'AI summary of the passages above. It only rephrases them; check each reference.';

  @override
  String get askAiFailed => 'The AI summary is not available right now.';

  @override
  String get askAiUnverified =>
      'The AI summary could not be checked against the passages, so it is hidden. The passages above are the answer.';

  @override
  String get askAiLimit => 'The AI summary limit for today is reached.';

  @override
  String get askQuran => 'Quran';

  @override
  String get askTranslation => 'Translation';

  @override
  String get askTafsir => 'Tafsir';

  @override
  String get askHadith => 'Hadith';

  @override
  String get mosquesTitle => 'Mosques near you';

  @override
  String mosquesNear(String city) {
    return 'Near $city';
  }

  @override
  String get mosquesNone => 'No mosque is mapped within 25 km of this city.';

  @override
  String get mosquesUnnamed => 'Mosque';

  @override
  String get mosquesNote =>
      'Mosques come from OpenStreetMap volunteers and are measured from the city centre you chose, not from your exact position. Some are missing or unnamed.';

  @override
  String get mosquesNoPlace =>
      'Choose your city in Settings to see the mosques near it.';

  @override
  String distanceMeters(String n) {
    return '$n m';
  }

  @override
  String distanceKm(String n) {
    return '$n km';
  }

  @override
  String get creditMosques => 'Mosques';

  @override
  String get creditMosquesLine =>
      '© OpenStreetMap contributors, Open Database Licence 1.0 (openstreetmap.org/copyright)';

  @override
  String get mapTitle => 'Offline map';

  @override
  String get mapAttribution => '© OpenStreetMap contributors';

  @override
  String get mapZoomIn => 'Zoom in';

  @override
  String get mapZoomOut => 'Zoom out';

  @override
  String get mapRecenter => 'Back to my city';

  @override
  String get mapNote =>
      'Main roads, the coast, towns and mosques around your chosen city. No internet needed. Small roads are not drawn.';

  @override
  String get creditMap => 'Map';

  @override
  String get creditMapLine =>
      'Roads, coast and places © OpenStreetMap contributors, Open Database Licence 1.0 (openstreetmap.org/copyright)';

  @override
  String get tajweedTitle => 'Tajweed colours';

  @override
  String get tajweedShow => 'Colour the tajweed rules';

  @override
  String get tajweedNote =>
      'The colours follow the rules of Hafs as annotated by an open project (cpfair/quran-tajweed). They help you read; learn the rules from a teacher.';

  @override
  String get tajweedMadd => 'Madd';

  @override
  String get tajweedMaddHint => 'Prolong the sound';

  @override
  String get tajweedGhunnah => 'Ghunnah';

  @override
  String get tajweedGhunnahHint => 'Nasal sound on noon and meem with shaddah';

  @override
  String get tajweedIdghaam => 'Idghaam';

  @override
  String get tajweedIdghaamHint => 'Merge one letter into the next';

  @override
  String get tajweedIkhfa => 'Ikhfa';

  @override
  String get tajweedIkhfaHint => 'Hide the noon sound softly';

  @override
  String get tajweedIqlab => 'Iqlab';

  @override
  String get tajweedIqlabHint => 'Noon turns into meem before baa';

  @override
  String get tajweedQalqalah => 'Qalqalah';

  @override
  String get tajweedQalqalahHint => 'Echo on the letters of qalqalah at rest';

  @override
  String get tajweedSilent => 'Not pronounced';

  @override
  String get tajweedSilentHint => 'Letters that are written but not read';

  @override
  String get creditTajweedLine =>
      'Tajweed rule ranges: cpfair/quran-tajweed, Creative Commons Attribution 4.0 (github.com/cpfair/quran-tajweed), on the Tanzil text';

  @override
  String get mushafTitle => 'Mushaf pages';

  @override
  String get mushafHint => 'Read page by page, 1 to 604';

  @override
  String get mushafNext => 'Next page';

  @override
  String get mushafPrevious => 'Previous page';

  @override
  String get adhkarMorningTitle => 'Morning adhkar';

  @override
  String get adhkarEveningTitle => 'Evening adhkar';

  @override
  String get adhkarReminderBody =>
      'A few minutes of remembrance. Open Muslimn to read them.';

  @override
  String get adhkarRemindersHint =>
      'Fifteen minutes after Fajr and after Asr. They follow the prayer times of your city and are not affected by the lead time below.';
}
