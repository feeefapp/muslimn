import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'مسلمٌ'**
  String get appName;

  /// No description provided for @tabToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get tabToday;

  /// No description provided for @tabQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get tabQuran;

  /// No description provided for @tabQibla.
  ///
  /// In en, this message translates to:
  /// **'Qibla'**
  String get tabQibla;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @obWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Quran, prayer times and qibla. All on your device.'**
  String get obWelcomeTitle;

  /// No description provided for @obWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'No account needed. Free, open source, and private. Only recitation audio uses the internet.'**
  String get obWelcomeBody;

  /// No description provided for @obStart.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get obStart;

  /// No description provided for @obContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get obContinue;

  /// No description provided for @obBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get obBack;

  /// No description provided for @obSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get obSkip;

  /// No description provided for @obLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your language'**
  String get obLanguageTitle;

  /// No description provided for @obPlaceTitle.
  ///
  /// In en, this message translates to:
  /// **'Where are you?'**
  String get obPlaceTitle;

  /// No description provided for @obPlaceBody.
  ///
  /// In en, this message translates to:
  /// **'Prayer times and the qibla depend on your city. It stays on this device.'**
  String get obPlaceBody;

  /// No description provided for @obPlaceSearch.
  ///
  /// In en, this message translates to:
  /// **'Search a city'**
  String get obPlaceSearch;

  /// No description provided for @obSignInTitle.
  ///
  /// In en, this message translates to:
  /// **'Have a Feeef account?'**
  String get obSignInTitle;

  /// No description provided for @obSignInBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to be recognised across Feeef apps. مسلمٌ works exactly the same without it.'**
  String get obSignInBody;

  /// No description provided for @signInWithFeeef.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Feeef'**
  String get signInWithFeeef;

  /// No description provided for @continueWithout.
  ///
  /// In en, this message translates to:
  /// **'Continue without an account'**
  String get continueWithout;

  /// No description provided for @signInFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign-in did not finish. You can try again from Settings.'**
  String get signInFailed;

  /// No description provided for @welcomeUser.
  ///
  /// In en, this message translates to:
  /// **'Welcome, {name}'**
  String welcomeUser(String name);

  /// No description provided for @obReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'You are ready'**
  String get obReadyTitle;

  /// No description provided for @obReadyBody.
  ///
  /// In en, this message translates to:
  /// **'The Quran, translations and prayer times are on this device and work offline. Recitation streams, or plays offline once downloaded.'**
  String get obReadyBody;

  /// No description provided for @obOpenApp.
  ///
  /// In en, this message translates to:
  /// **'Open مسلمٌ'**
  String get obOpenApp;

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String stepOf(int step, int total);

  /// No description provided for @quranTitle.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get quranTitle;

  /// No description provided for @segSurahs.
  ///
  /// In en, this message translates to:
  /// **'Surahs'**
  String get segSurahs;

  /// No description provided for @segJuz.
  ///
  /// In en, this message translates to:
  /// **'Juz'**
  String get segJuz;

  /// No description provided for @continueReading.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get continueReading;

  /// No description provided for @startReading.
  ///
  /// In en, this message translates to:
  /// **'Start reading'**
  String get startReading;

  /// No description provided for @meccan.
  ///
  /// In en, this message translates to:
  /// **'Meccan'**
  String get meccan;

  /// No description provided for @medinan.
  ///
  /// In en, this message translates to:
  /// **'Medinan'**
  String get medinan;

  /// No description provided for @ayahCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 ayah} other{{count} ayat}}'**
  String ayahCount(int count);

  /// No description provided for @juzTitle.
  ///
  /// In en, this message translates to:
  /// **'Juz {n}'**
  String juzTitle(int n);

  /// No description provided for @pageTitle.
  ///
  /// In en, this message translates to:
  /// **'Page {n}'**
  String pageTitle(int n);

  /// No description provided for @readerSurahMode.
  ///
  /// In en, this message translates to:
  /// **'Surah'**
  String get readerSurahMode;

  /// No description provided for @readerPageMode.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get readerPageMode;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSize;

  /// No description provided for @copyAyah.
  ///
  /// In en, this message translates to:
  /// **'Copy ayah'**
  String get copyAyah;

  /// No description provided for @copyWithReference.
  ///
  /// In en, this message translates to:
  /// **'Copy with reference'**
  String get copyWithReference;

  /// No description provided for @bookmarkAdd.
  ///
  /// In en, this message translates to:
  /// **'Add bookmark'**
  String get bookmarkAdd;

  /// No description provided for @bookmarkRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get bookmarkRemove;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @ayahPosition.
  ///
  /// In en, this message translates to:
  /// **'Juz {juz} · Page {page}'**
  String ayahPosition(int juz, int page);

  /// No description provided for @sajdahRecommended.
  ///
  /// In en, this message translates to:
  /// **'Prostration (recommended)'**
  String get sajdahRecommended;

  /// No description provided for @sajdahObligatory.
  ///
  /// In en, this message translates to:
  /// **'Prostration (obligatory)'**
  String get sajdahObligatory;

  /// No description provided for @ayahRef.
  ///
  /// In en, this message translates to:
  /// **'{surah} {number}'**
  String ayahRef(String surah, String number);

  /// No description provided for @bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get bookmarks;

  /// No description provided for @noBookmarks.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet. Tap an ayah to add one.'**
  String get noBookmarks;

  /// No description provided for @openSurah.
  ///
  /// In en, this message translates to:
  /// **'Open {name}'**
  String openSurah(String name);

  /// No description provided for @searchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchTitle;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search the Quran'**
  String get searchHint;

  /// No description provided for @searchEmpty.
  ///
  /// In en, this message translates to:
  /// **'Type a word. Diacritics and spelling variants are matched for you.'**
  String get searchEmpty;

  /// No description provided for @searchNone.
  ///
  /// In en, this message translates to:
  /// **'No ayah matches “{query}”'**
  String searchNone(String query);

  /// No description provided for @searchCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 result} other{{count} results}}'**
  String searchCount(int count);

  /// No description provided for @searchArabicOnly.
  ///
  /// In en, this message translates to:
  /// **'Search runs on the Arabic text.'**
  String get searchArabicOnly;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @prayerFajr.
  ///
  /// In en, this message translates to:
  /// **'Fajr'**
  String get prayerFajr;

  /// No description provided for @prayerSunrise.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get prayerSunrise;

  /// No description provided for @prayerDhuhr.
  ///
  /// In en, this message translates to:
  /// **'Dhuhr'**
  String get prayerDhuhr;

  /// No description provided for @prayerAsr.
  ///
  /// In en, this message translates to:
  /// **'Asr'**
  String get prayerAsr;

  /// No description provided for @prayerMaghrib.
  ///
  /// In en, this message translates to:
  /// **'Maghrib'**
  String get prayerMaghrib;

  /// No description provided for @prayerIsha.
  ///
  /// In en, this message translates to:
  /// **'Isha'**
  String get prayerIsha;

  /// No description provided for @nextPrayer.
  ///
  /// In en, this message translates to:
  /// **'Next prayer'**
  String get nextPrayer;

  /// No description provided for @inDuration.
  ///
  /// In en, this message translates to:
  /// **'in {duration}'**
  String inDuration(String duration);

  /// No description provided for @durHM.
  ///
  /// In en, this message translates to:
  /// **'{h} h {m} min'**
  String durHM(int h, int m);

  /// No description provided for @durM.
  ///
  /// In en, this message translates to:
  /// **'{m} min'**
  String durM(int m);

  /// No description provided for @tomorrowAt.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow {time}'**
  String tomorrowAt(String time);

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @nowPrayer.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get nowPrayer;

  /// No description provided for @nightMiddle.
  ///
  /// In en, this message translates to:
  /// **'Middle of the night'**
  String get nightMiddle;

  /// No description provided for @nightLastThird.
  ///
  /// In en, this message translates to:
  /// **'Last third of the night'**
  String get nightLastThird;

  /// No description provided for @nightTitle.
  ///
  /// In en, this message translates to:
  /// **'The night'**
  String get nightTitle;

  /// No description provided for @methodTitle.
  ///
  /// In en, this message translates to:
  /// **'Calculation method'**
  String get methodTitle;

  /// No description provided for @methodAlgeria.
  ///
  /// In en, this message translates to:
  /// **'Algerian Ministry of Religious Affairs'**
  String get methodAlgeria;

  /// No description provided for @methodMuslimWorldLeague.
  ///
  /// In en, this message translates to:
  /// **'Muslim World League'**
  String get methodMuslimWorldLeague;

  /// No description provided for @methodEgyptian.
  ///
  /// In en, this message translates to:
  /// **'Egyptian General Authority of Survey'**
  String get methodEgyptian;

  /// No description provided for @methodKarachi.
  ///
  /// In en, this message translates to:
  /// **'University of Islamic Sciences, Karachi'**
  String get methodKarachi;

  /// No description provided for @methodUmmAlQura.
  ///
  /// In en, this message translates to:
  /// **'Umm al-Qura University, Makkah'**
  String get methodUmmAlQura;

  /// No description provided for @methodDubai.
  ///
  /// In en, this message translates to:
  /// **'Gulf Region (Dubai)'**
  String get methodDubai;

  /// No description provided for @methodKuwait.
  ///
  /// In en, this message translates to:
  /// **'Kuwait'**
  String get methodKuwait;

  /// No description provided for @methodQatar.
  ///
  /// In en, this message translates to:
  /// **'Qatar'**
  String get methodQatar;

  /// No description provided for @methodSingapore.
  ///
  /// In en, this message translates to:
  /// **'Singapore'**
  String get methodSingapore;

  /// No description provided for @methodTehran.
  ///
  /// In en, this message translates to:
  /// **'University of Tehran'**
  String get methodTehran;

  /// No description provided for @methodTurkey.
  ///
  /// In en, this message translates to:
  /// **'Diyanet, Turkey'**
  String get methodTurkey;

  /// No description provided for @methodMoonsighting.
  ///
  /// In en, this message translates to:
  /// **'Moonsighting Committee'**
  String get methodMoonsighting;

  /// No description provided for @methodNorthAmerica.
  ///
  /// In en, this message translates to:
  /// **'ISNA, North America'**
  String get methodNorthAmerica;

  /// No description provided for @methodAngles.
  ///
  /// In en, this message translates to:
  /// **'Fajr {fajr} · Isha {isha}'**
  String methodAngles(String fajr, String isha);

  /// No description provided for @ishaAfterMaghrib.
  ///
  /// In en, this message translates to:
  /// **'{m} min after Maghrib'**
  String ishaAfterMaghrib(int m);

  /// No description provided for @asrTitle.
  ///
  /// In en, this message translates to:
  /// **'Asr'**
  String get asrTitle;

  /// No description provided for @asrStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard (Shafi’i, Maliki, Hanbali)'**
  String get asrStandard;

  /// No description provided for @asrHanafi.
  ///
  /// In en, this message translates to:
  /// **'Hanafi'**
  String get asrHanafi;

  /// No description provided for @changePlace.
  ///
  /// In en, this message translates to:
  /// **'Change place'**
  String get changePlace;

  /// No description provided for @placeTitle.
  ///
  /// In en, this message translates to:
  /// **'Place'**
  String get placeTitle;

  /// No description provided for @timeFormat24.
  ///
  /// In en, this message translates to:
  /// **'24-hour time'**
  String get timeFormat24;

  /// No description provided for @am.
  ///
  /// In en, this message translates to:
  /// **'AM'**
  String get am;

  /// No description provided for @pm.
  ///
  /// In en, this message translates to:
  /// **'PM'**
  String get pm;

  /// No description provided for @polarTitle.
  ///
  /// In en, this message translates to:
  /// **'The sun does not set here'**
  String get polarTitle;

  /// No description provided for @polarBody.
  ///
  /// In en, this message translates to:
  /// **'At this latitude and date the prayer angles are not reached. Pick another place or method.'**
  String get polarBody;

  /// No description provided for @qiblaTitle.
  ///
  /// In en, this message translates to:
  /// **'Qibla'**
  String get qiblaTitle;

  /// No description provided for @qiblaBearing.
  ///
  /// In en, this message translates to:
  /// **'{deg} from north'**
  String qiblaBearing(String deg);

  /// No description provided for @qiblaDistance.
  ///
  /// In en, this message translates to:
  /// **'{km} km to the Kaaba'**
  String qiblaDistance(String km);

  /// No description provided for @qiblaNoSensor.
  ///
  /// In en, this message translates to:
  /// **'No compass sensor here. Face {direction} to pray.'**
  String qiblaNoSensor(String direction);

  /// No description provided for @qiblaFromTrueNorth.
  ///
  /// In en, this message translates to:
  /// **'Measured from true north'**
  String get qiblaFromTrueNorth;

  /// No description provided for @qiblaMagnetic.
  ///
  /// In en, this message translates to:
  /// **'Magnetic compass: {deg} (declination {decl})'**
  String qiblaMagnetic(String deg, String decl);

  /// No description provided for @dirN.
  ///
  /// In en, this message translates to:
  /// **'north'**
  String get dirN;

  /// No description provided for @dirNE.
  ///
  /// In en, this message translates to:
  /// **'north-east'**
  String get dirNE;

  /// No description provided for @dirE.
  ///
  /// In en, this message translates to:
  /// **'east'**
  String get dirE;

  /// No description provided for @dirSE.
  ///
  /// In en, this message translates to:
  /// **'south-east'**
  String get dirSE;

  /// No description provided for @dirS.
  ///
  /// In en, this message translates to:
  /// **'south'**
  String get dirS;

  /// No description provided for @dirSW.
  ///
  /// In en, this message translates to:
  /// **'south-west'**
  String get dirSW;

  /// No description provided for @dirW.
  ///
  /// In en, this message translates to:
  /// **'west'**
  String get dirW;

  /// No description provided for @dirNW.
  ///
  /// In en, this message translates to:
  /// **'north-west'**
  String get dirNW;

  /// No description provided for @compassN.
  ///
  /// In en, this message translates to:
  /// **'N'**
  String get compassN;

  /// No description provided for @compassE.
  ///
  /// In en, this message translates to:
  /// **'E'**
  String get compassE;

  /// No description provided for @compassS.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get compassS;

  /// No description provided for @compassW.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get compassW;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @sectionAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get sectionAccount;

  /// No description provided for @sectionLook.
  ///
  /// In en, this message translates to:
  /// **'Language and look'**
  String get sectionLook;

  /// No description provided for @sectionPrayer.
  ///
  /// In en, this message translates to:
  /// **'Prayer times'**
  String get sectionPrayer;

  /// No description provided for @sectionReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get sectionReading;

  /// No description provided for @sectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get sectionAbout;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Device language'**
  String get languageSystem;

  /// No description provided for @langAr.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get langAr;

  /// No description provided for @langFr.
  ///
  /// In en, this message translates to:
  /// **'Français'**
  String get langFr;

  /// No description provided for @langEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get langEn;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @arabicIndicDigits.
  ///
  /// In en, this message translates to:
  /// **'Arabic-Indic digits (٠١٢)'**
  String get arabicIndicDigits;

  /// No description provided for @notSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get notSignedIn;

  /// No description provided for @signedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {name}'**
  String signedInAs(String name);

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @accountHint.
  ///
  /// In en, this message translates to:
  /// **'Optional. Nothing in مسلمٌ needs an account.'**
  String get accountHint;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About مسلمٌ'**
  String get aboutTitle;

  /// No description provided for @aboutTagline.
  ///
  /// In en, this message translates to:
  /// **'An open-source, offline-first Quran and prayer companion.'**
  String get aboutTagline;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version {v}'**
  String version(String v);

  /// No description provided for @aboutPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Private by design'**
  String get aboutPrivacyTitle;

  /// No description provided for @aboutPrivacyBody.
  ///
  /// In en, this message translates to:
  /// **'Your place, bookmarks and reading position stay on this device. مسلمٌ has no analytics and no ads.'**
  String get aboutPrivacyBody;

  /// No description provided for @creditsTitle.
  ///
  /// In en, this message translates to:
  /// **'Data and credits'**
  String get creditsTitle;

  /// No description provided for @creditsBody.
  ///
  /// In en, this message translates to:
  /// **'مسلمٌ is built on the work of others. Each source below asks for the credit shown.'**
  String get creditsBody;

  /// No description provided for @creditQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran text'**
  String get creditQuran;

  /// No description provided for @creditPlaces.
  ///
  /// In en, this message translates to:
  /// **'City names and coordinates'**
  String get creditPlaces;

  /// No description provided for @creditPlacesLine.
  ///
  /// In en, this message translates to:
  /// **'GeoNames (geonames.org), Creative Commons Attribution 4.0; some Arabic names from Wikidata (CC0)'**
  String get creditPlacesLine;

  /// No description provided for @creditFonts.
  ///
  /// In en, this message translates to:
  /// **'Fonts'**
  String get creditFonts;

  /// No description provided for @creditFontsLine.
  ///
  /// In en, this message translates to:
  /// **'Amiri Quran and IBM Plex Sans Arabic, SIL Open Font License 1.1'**
  String get creditFontsLine;

  /// No description provided for @creditMethod.
  ///
  /// In en, this message translates to:
  /// **'Prayer-time method'**
  String get creditMethod;

  /// No description provided for @creditMethodLine.
  ///
  /// In en, this message translates to:
  /// **'Parameters follow the Algerian Ministry of Religious Affairs and Wakfs. Times are computed on your device, not copied from published tables.'**
  String get creditMethodLine;

  /// No description provided for @creditPhotos.
  ///
  /// In en, this message translates to:
  /// **'Background photos'**
  String get creditPhotos;

  /// No description provided for @creditPhotosLine.
  ///
  /// In en, this message translates to:
  /// **'Unsplash License (free to use): Alim, Elina Sitnikova, Asfand Yar, Esmonde Yong and Nouman Younas, unsplash.com'**
  String get creditPhotosLine;

  /// No description provided for @packLabel.
  ///
  /// In en, this message translates to:
  /// **'Content pack {id} {version}'**
  String packLabel(String id, String version);

  /// No description provided for @licenseLabel.
  ///
  /// In en, this message translates to:
  /// **'License: {license}'**
  String licenseLabel(String license);

  /// No description provided for @openSource.
  ///
  /// In en, this message translates to:
  /// **'Open source'**
  String get openSource;

  /// No description provided for @verifiedPack.
  ///
  /// In en, this message translates to:
  /// **'Signed and verified on this device'**
  String get verifiedPack;

  /// No description provided for @mistakeNote.
  ///
  /// In en, this message translates to:
  /// **'Found a mistake in the text? Please tell us so it can be reviewed by scholars.'**
  String get mistakeNote;

  /// No description provided for @searchCountMore.
  ///
  /// In en, this message translates to:
  /// **'More than {count} results'**
  String searchCountMore(int count);

  /// No description provided for @qiblaAligned.
  ///
  /// In en, this message translates to:
  /// **'You face the qibla'**
  String get qiblaAligned;

  /// No description provided for @qiblaTurnHint.
  ///
  /// In en, this message translates to:
  /// **'Turn until the Kaaba points up.'**
  String get qiblaTurnHint;

  /// No description provided for @prayerSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Prayer settings'**
  String get prayerSettingsTitle;

  /// No description provided for @asrStandardShort.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get asrStandardShort;

  /// No description provided for @timeFormatTitle.
  ///
  /// In en, this message translates to:
  /// **'Clock'**
  String get timeFormatTitle;

  /// No description provided for @readerStyle.
  ///
  /// In en, this message translates to:
  /// **'Reading style'**
  String get readerStyle;

  /// No description provided for @codeLicenseLine.
  ///
  /// In en, this message translates to:
  /// **'Code: MIT or Apache 2.0, your choice'**
  String get codeLicenseLine;

  /// No description provided for @licenseVerbatim.
  ///
  /// In en, this message translates to:
  /// **'verbatim copies only'**
  String get licenseVerbatim;

  /// No description provided for @remindersTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get remindersTitle;

  /// No description provided for @remindersSwitch.
  ///
  /// In en, this message translates to:
  /// **'Prayer reminders'**
  String get remindersSwitch;

  /// No description provided for @remindersHint.
  ///
  /// In en, this message translates to:
  /// **'A notification for each prayer you choose. مسلمٌ schedules them on this device and sends nothing anywhere.'**
  String get remindersHint;

  /// No description provided for @remindersDenied.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off for مسلمٌ. Turn them on in your device settings.'**
  String get remindersDenied;

  /// No description provided for @remindersWhich.
  ///
  /// In en, this message translates to:
  /// **'Remind me of'**
  String get remindersWhich;

  /// No description provided for @remindersWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get remindersWhen;

  /// No description provided for @reminderAtTime.
  ///
  /// In en, this message translates to:
  /// **'At prayer time'**
  String get reminderAtTime;

  /// No description provided for @reminderMinutesBefore.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min before'**
  String reminderMinutesBefore(int minutes);

  /// No description provided for @reminderBodyAt.
  ///
  /// In en, this message translates to:
  /// **'It is time for {prayer} in {place}.'**
  String reminderBodyAt(String prayer, String place);

  /// No description provided for @reminderBodyBefore.
  ///
  /// In en, this message translates to:
  /// **'{prayer} starts in {minutes} min · {place}'**
  String reminderBodyBefore(String prayer, int minutes, String place);

  /// No description provided for @remindersOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get remindersOff;

  /// No description provided for @remindersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 prayer} other{{count} prayers}}'**
  String remindersCount(int count);

  /// No description provided for @hijriTitle.
  ///
  /// In en, this message translates to:
  /// **'Hijri date'**
  String get hijriTitle;

  /// No description provided for @hijriYearSuffix.
  ///
  /// In en, this message translates to:
  /// **'AH'**
  String get hijriYearSuffix;

  /// No description provided for @hijriAdjustFooter.
  ///
  /// In en, this message translates to:
  /// **'Worked out by rule, so it can differ by a day from your country’s announcement. Shift it here to match.'**
  String get hijriAdjustFooter;

  /// No description provided for @hijriDayShift.
  ///
  /// In en, this message translates to:
  /// **'Shift by days'**
  String get hijriDayShift;

  /// No description provided for @remindersExactTitle.
  ///
  /// In en, this message translates to:
  /// **'Exact timing is off'**
  String get remindersExactTitle;

  /// No description provided for @remindersExactBody.
  ///
  /// In en, this message translates to:
  /// **'Android may hold reminders for up to an hour. Allow “Alarms & reminders” for مسلمٌ so they arrive on the minute.'**
  String get remindersExactBody;

  /// No description provided for @remindersExactButton.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get remindersExactButton;

  /// No description provided for @sectionMac.
  ///
  /// In en, this message translates to:
  /// **'Mac'**
  String get sectionMac;

  /// No description provided for @menuBarShow.
  ///
  /// In en, this message translates to:
  /// **'Show in the menu bar'**
  String get menuBarShow;

  /// No description provided for @menuBarCountdown.
  ///
  /// In en, this message translates to:
  /// **'Next prayer beside the icon'**
  String get menuBarCountdown;

  /// No description provided for @menuBarHideDock.
  ///
  /// In en, this message translates to:
  /// **'Hide the Dock icon'**
  String get menuBarHideDock;

  /// No description provided for @menuBarHideDockHint.
  ///
  /// In en, this message translates to:
  /// **'مسلمٌ then lives in the menu bar. Open it from there.'**
  String get menuBarHideDockHint;

  /// No description provided for @menuBarLogin.
  ///
  /// In en, this message translates to:
  /// **'Open at login'**
  String get menuBarLogin;

  /// No description provided for @menuBarLoginApproval.
  ///
  /// In en, this message translates to:
  /// **'Allow مسلمٌ in System Settings, under Login Items, to finish.'**
  String get menuBarLoginApproval;

  /// No description provided for @menuBarLoginOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Login Items'**
  String get menuBarLoginOpenSettings;

  /// No description provided for @menuBarQuit.
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get menuBarQuit;

  /// No description provided for @menuBarNoPlace.
  ///
  /// In en, this message translates to:
  /// **'Choose your city in the app to see prayer times here.'**
  String get menuBarNoPlace;

  /// No description provided for @tafsirTitle.
  ///
  /// In en, this message translates to:
  /// **'Tafsir'**
  String get tafsirTitle;

  /// No description provided for @translationTitle.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get translationTitle;

  /// No description provided for @translationNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get translationNone;

  /// No description provided for @footnotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get footnotesTitle;

  /// No description provided for @tafsirCovers.
  ///
  /// In en, this message translates to:
  /// **'Covers ayat {from} to {to}'**
  String tafsirCovers(int from, int to);

  /// No description provided for @editionSource.
  ///
  /// In en, this message translates to:
  /// **'Source: {name}'**
  String editionSource(String name);

  /// No description provided for @playAyah.
  ///
  /// In en, this message translates to:
  /// **'Play from here'**
  String get playAyah;

  /// No description provided for @audioListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get audioListen;

  /// No description provided for @audioPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get audioPause;

  /// No description provided for @audioNext.
  ///
  /// In en, this message translates to:
  /// **'Next ayah'**
  String get audioNext;

  /// No description provided for @audioPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous ayah'**
  String get audioPrevious;

  /// No description provided for @audioRepeatOff.
  ///
  /// In en, this message translates to:
  /// **'Repeat: off'**
  String get audioRepeatOff;

  /// No description provided for @audioRepeatAyah.
  ///
  /// In en, this message translates to:
  /// **'Repeat: ayah'**
  String get audioRepeatAyah;

  /// No description provided for @audioRepeatSurah.
  ///
  /// In en, this message translates to:
  /// **'Repeat: surah'**
  String get audioRepeatSurah;

  /// No description provided for @audioSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get audioSpeed;

  /// No description provided for @audioReciter.
  ///
  /// In en, this message translates to:
  /// **'Reciter'**
  String get audioReciter;

  /// No description provided for @audioStop.
  ///
  /// In en, this message translates to:
  /// **'Close player'**
  String get audioStop;

  /// No description provided for @audioOffline.
  ///
  /// In en, this message translates to:
  /// **'Can’t reach the recitation. Check your connection, or download the surah.'**
  String get audioOffline;

  /// No description provided for @audioCredit.
  ///
  /// In en, this message translates to:
  /// **'Recitation from EveryAyah.com'**
  String get audioCredit;

  /// No description provided for @audioStorage.
  ///
  /// In en, this message translates to:
  /// **'Recitations on this device'**
  String get audioStorage;

  /// No description provided for @audioDownload.
  ///
  /// In en, this message translates to:
  /// **'Download surah'**
  String get audioDownload;

  /// No description provided for @audioRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove download'**
  String get audioRemove;

  /// No description provided for @audioDownloaded.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get audioDownloaded;

  /// No description provided for @audioNone.
  ///
  /// In en, this message translates to:
  /// **'No downloaded recitations yet.'**
  String get audioNone;

  /// No description provided for @audioUsed.
  ///
  /// In en, this message translates to:
  /// **'Uses {size}'**
  String audioUsed(String size);

  /// No description provided for @warshNote.
  ///
  /// In en, this message translates to:
  /// **'Warsh recitation. The text on screen is Hafs.'**
  String get warshNote;

  /// No description provided for @tabLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get tabLibrary;

  /// No description provided for @libraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryTitle;

  /// No description provided for @hadithTitle.
  ///
  /// In en, this message translates to:
  /// **'Hadith'**
  String get hadithTitle;

  /// No description provided for @hadithUngraded.
  ///
  /// In en, this message translates to:
  /// **'Ungraded'**
  String get hadithUngraded;

  /// No description provided for @hadithUngradedNote.
  ///
  /// In en, this message translates to:
  /// **'No grade is shown: Muslimn has no licensed source of hadith grades. Ask a scholar before relying on a hadith.'**
  String get hadithUngradedNote;

  /// No description provided for @hadithSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search this collection'**
  String get hadithSearchHint;

  /// No description provided for @hadithShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get hadithShowMore;

  /// No description provided for @hadithPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get hadithPrevious;

  /// No description provided for @hadithNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get hadithNext;

  /// No description provided for @hadithCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 hadith} other{{count} hadith}}'**
  String hadithCount(int count);

  /// No description provided for @hadithNone.
  ///
  /// In en, this message translates to:
  /// **'No hadith matches “{query}”'**
  String hadithNone(String query);

  /// No description provided for @hadithNumber.
  ///
  /// In en, this message translates to:
  /// **'Hadith {number}'**
  String hadithNumber(String number);

  /// No description provided for @adhkarTitle.
  ///
  /// In en, this message translates to:
  /// **'Adhkar and duas'**
  String get adhkarTitle;

  /// No description provided for @adhkarDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get adhkarDone;

  /// No description provided for @adhkarReset.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get adhkarReset;

  /// No description provided for @adhkarTapHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to count'**
  String get adhkarTapHint;

  /// No description provided for @adhkarSourceQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get adhkarSourceQuran;

  /// No description provided for @askTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask the sources'**
  String get askTitle;

  /// No description provided for @askHint.
  ///
  /// In en, this message translates to:
  /// **'Ask in Arabic, French or English'**
  String get askHint;

  /// No description provided for @askEmpty.
  ///
  /// In en, this message translates to:
  /// **'Search the Quran, the translations, the tafsir and the hadith at once. Muslimn shows what the sources say, word for word.'**
  String get askEmpty;

  /// No description provided for @askNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing in the sources matches.'**
  String get askNone;

  /// No description provided for @askRulingNotice.
  ///
  /// In en, this message translates to:
  /// **'This question asks for a ruling. Muslimn gives no rulings: here is what the sources say, and a qualified scholar should answer.'**
  String get askRulingNotice;

  /// No description provided for @askLatinNote.
  ///
  /// In en, this message translates to:
  /// **'Hadith are searched in Arabic only.'**
  String get askLatinNote;

  /// No description provided for @askAiButton.
  ///
  /// In en, this message translates to:
  /// **'Summarise with AI'**
  String get askAiButton;

  /// No description provided for @askAiWorking.
  ///
  /// In en, this message translates to:
  /// **'Reading the passages…'**
  String get askAiWorking;

  /// No description provided for @askAiLabel.
  ///
  /// In en, this message translates to:
  /// **'AI summary of the passages above. It only rephrases them; check each reference.'**
  String get askAiLabel;

  /// No description provided for @askAiFailed.
  ///
  /// In en, this message translates to:
  /// **'The AI summary is not available right now.'**
  String get askAiFailed;

  /// No description provided for @askAiUnverified.
  ///
  /// In en, this message translates to:
  /// **'The AI summary could not be checked against the passages, so it is hidden. The passages above are the answer.'**
  String get askAiUnverified;

  /// No description provided for @askAiLimit.
  ///
  /// In en, this message translates to:
  /// **'The AI summary limit for today is reached.'**
  String get askAiLimit;

  /// No description provided for @askQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get askQuran;

  /// No description provided for @askTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get askTranslation;

  /// No description provided for @askTafsir.
  ///
  /// In en, this message translates to:
  /// **'Tafsir'**
  String get askTafsir;

  /// No description provided for @askHadith.
  ///
  /// In en, this message translates to:
  /// **'Hadith'**
  String get askHadith;

  /// No description provided for @mosquesTitle.
  ///
  /// In en, this message translates to:
  /// **'Mosques near you'**
  String get mosquesTitle;

  /// No description provided for @mosquesNear.
  ///
  /// In en, this message translates to:
  /// **'Near {city}'**
  String mosquesNear(String city);

  /// No description provided for @mosquesNone.
  ///
  /// In en, this message translates to:
  /// **'No mosque is mapped within 25 km of this city.'**
  String get mosquesNone;

  /// No description provided for @mosquesUnnamed.
  ///
  /// In en, this message translates to:
  /// **'Mosque'**
  String get mosquesUnnamed;

  /// No description provided for @mosquesNote.
  ///
  /// In en, this message translates to:
  /// **'Mosques come from OpenStreetMap volunteers and are measured from the city centre you chose, not from your exact position. Some are missing or unnamed.'**
  String get mosquesNote;

  /// No description provided for @mosquesNoPlace.
  ///
  /// In en, this message translates to:
  /// **'Choose your city in Settings to see the mosques near it.'**
  String get mosquesNoPlace;

  /// No description provided for @distanceMeters.
  ///
  /// In en, this message translates to:
  /// **'{n} m'**
  String distanceMeters(String n);

  /// No description provided for @distanceKm.
  ///
  /// In en, this message translates to:
  /// **'{n} km'**
  String distanceKm(String n);

  /// No description provided for @creditMosques.
  ///
  /// In en, this message translates to:
  /// **'Mosques'**
  String get creditMosques;

  /// No description provided for @creditMosquesLine.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap contributors, Open Database Licence 1.0 (openstreetmap.org/copyright)'**
  String get creditMosquesLine;

  /// No description provided for @mapTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline map'**
  String get mapTitle;

  /// No description provided for @mapAttribution.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap contributors'**
  String get mapAttribution;

  /// No description provided for @mapZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get mapZoomIn;

  /// No description provided for @mapZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get mapZoomOut;

  /// No description provided for @mapRecenter.
  ///
  /// In en, this message translates to:
  /// **'Back to my city'**
  String get mapRecenter;

  /// No description provided for @mapNote.
  ///
  /// In en, this message translates to:
  /// **'Main roads, the coast, towns and mosques around your chosen city. No internet needed. Small roads are not drawn.'**
  String get mapNote;

  /// No description provided for @creditMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get creditMap;

  /// No description provided for @creditMapLine.
  ///
  /// In en, this message translates to:
  /// **'Roads, coast and places © OpenStreetMap contributors, Open Database Licence 1.0 (openstreetmap.org/copyright)'**
  String get creditMapLine;

  /// No description provided for @tajweedTitle.
  ///
  /// In en, this message translates to:
  /// **'Tajweed colours'**
  String get tajweedTitle;

  /// No description provided for @tajweedShow.
  ///
  /// In en, this message translates to:
  /// **'Colour the tajweed rules'**
  String get tajweedShow;

  /// No description provided for @tajweedNote.
  ///
  /// In en, this message translates to:
  /// **'The colours follow the rules of Hafs as annotated by an open project (cpfair/quran-tajweed). They help you read; learn the rules from a teacher.'**
  String get tajweedNote;

  /// No description provided for @tajweedMadd.
  ///
  /// In en, this message translates to:
  /// **'Madd'**
  String get tajweedMadd;

  /// No description provided for @tajweedMaddHint.
  ///
  /// In en, this message translates to:
  /// **'Prolong the sound'**
  String get tajweedMaddHint;

  /// No description provided for @tajweedGhunnah.
  ///
  /// In en, this message translates to:
  /// **'Ghunnah'**
  String get tajweedGhunnah;

  /// No description provided for @tajweedGhunnahHint.
  ///
  /// In en, this message translates to:
  /// **'Nasal sound on noon and meem with shaddah'**
  String get tajweedGhunnahHint;

  /// No description provided for @tajweedIdghaam.
  ///
  /// In en, this message translates to:
  /// **'Idghaam'**
  String get tajweedIdghaam;

  /// No description provided for @tajweedIdghaamHint.
  ///
  /// In en, this message translates to:
  /// **'Merge one letter into the next'**
  String get tajweedIdghaamHint;

  /// No description provided for @tajweedIkhfa.
  ///
  /// In en, this message translates to:
  /// **'Ikhfa'**
  String get tajweedIkhfa;

  /// No description provided for @tajweedIkhfaHint.
  ///
  /// In en, this message translates to:
  /// **'Hide the noon sound softly'**
  String get tajweedIkhfaHint;

  /// No description provided for @tajweedIqlab.
  ///
  /// In en, this message translates to:
  /// **'Iqlab'**
  String get tajweedIqlab;

  /// No description provided for @tajweedIqlabHint.
  ///
  /// In en, this message translates to:
  /// **'Noon turns into meem before baa'**
  String get tajweedIqlabHint;

  /// No description provided for @tajweedQalqalah.
  ///
  /// In en, this message translates to:
  /// **'Qalqalah'**
  String get tajweedQalqalah;

  /// No description provided for @tajweedQalqalahHint.
  ///
  /// In en, this message translates to:
  /// **'Echo on the letters of qalqalah at rest'**
  String get tajweedQalqalahHint;

  /// No description provided for @tajweedSilent.
  ///
  /// In en, this message translates to:
  /// **'Not pronounced'**
  String get tajweedSilent;

  /// No description provided for @tajweedSilentHint.
  ///
  /// In en, this message translates to:
  /// **'Letters that are written but not read'**
  String get tajweedSilentHint;

  /// No description provided for @creditTajweedLine.
  ///
  /// In en, this message translates to:
  /// **'Tajweed rule ranges: cpfair/quran-tajweed, Creative Commons Attribution 4.0 (github.com/cpfair/quran-tajweed), on the Tanzil text'**
  String get creditTajweedLine;

  /// No description provided for @mushafTitle.
  ///
  /// In en, this message translates to:
  /// **'Mushaf pages'**
  String get mushafTitle;

  /// No description provided for @mushafHint.
  ///
  /// In en, this message translates to:
  /// **'Read page by page, 1 to 604'**
  String get mushafHint;

  /// No description provided for @mushafNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get mushafNext;

  /// No description provided for @mushafPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get mushafPrevious;

  /// No description provided for @adhkarMorningTitle.
  ///
  /// In en, this message translates to:
  /// **'Morning adhkar'**
  String get adhkarMorningTitle;

  /// No description provided for @adhkarEveningTitle.
  ///
  /// In en, this message translates to:
  /// **'Evening adhkar'**
  String get adhkarEveningTitle;

  /// No description provided for @adhkarReminderBody.
  ///
  /// In en, this message translates to:
  /// **'A few minutes of remembrance. Open Muslimn to read them.'**
  String get adhkarReminderBody;

  /// No description provided for @adhkarRemindersHint.
  ///
  /// In en, this message translates to:
  /// **'Fifteen minutes after Fajr and after Asr. They follow the prayer times of your city and are not affected by the lead time below.'**
  String get adhkarRemindersHint;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return L10nAr();
    case 'en':
      return L10nEn();
    case 'fr':
      return L10nFr();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
