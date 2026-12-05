// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class L10nFr extends L10n {
  L10nFr([String locale = 'fr']) : super(locale);

  @override
  String get appName => 'مسلمٌ';

  @override
  String get tabToday => 'Aujourd’hui';

  @override
  String get tabQuran => 'Coran';

  @override
  String get tabQibla => 'Qibla';

  @override
  String get tabSettings => 'Réglages';

  @override
  String get obWelcomeTitle =>
      'Coran, heures de prière et qibla. Tout sur votre appareil.';

  @override
  String get obWelcomeBody =>
      'Aucun compte requis. Gratuit, open source et privé. Seul l’audio des récitations utilise Internet.';

  @override
  String get obStart => 'Commencer';

  @override
  String get obContinue => 'Continuer';

  @override
  String get obBack => 'Retour';

  @override
  String get obSkip => 'Passer';

  @override
  String get obLanguageTitle => 'Choisissez votre langue';

  @override
  String get obPlaceTitle => 'Où êtes-vous ?';

  @override
  String get obPlaceBody =>
      'Les heures de prière et la qibla dépendent de votre ville. Elle reste sur cet appareil.';

  @override
  String get obPlaceSearch => 'Rechercher une ville';

  @override
  String get obSignInTitle => 'Vous avez un compte Feeef ?';

  @override
  String get obSignInBody =>
      'Connectez-vous pour être reconnu dans les applications Feeef. مسلمٌ fonctionne exactement pareil sans compte.';

  @override
  String get signInWithFeeef => 'Se connecter avec Feeef';

  @override
  String get continueWithout => 'Continuer sans compte';

  @override
  String get signInFailed =>
      'La connexion n’a pas abouti. Vous pouvez réessayer depuis les réglages.';

  @override
  String welcomeUser(String name) {
    return 'Bienvenue, $name';
  }

  @override
  String get obReadyTitle => 'Tout est prêt';

  @override
  String get obReadyBody =>
      'Le Coran, les traductions et les heures de prière sont sur cet appareil et fonctionnent hors ligne. La récitation est diffusée, ou jouée hors ligne une fois téléchargée.';

  @override
  String get obOpenApp => 'Ouvrir مسلمٌ';

  @override
  String stepOf(int step, int total) {
    return 'Étape $step sur $total';
  }

  @override
  String get quranTitle => 'Coran';

  @override
  String get segSurahs => 'Sourates';

  @override
  String get segJuz => 'Juz';

  @override
  String get continueReading => 'Reprendre la lecture';

  @override
  String get startReading => 'Commencer la lecture';

  @override
  String get meccan => 'Mecquoise';

  @override
  String get medinan => 'Médinoise';

  @override
  String ayahCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count versets',
      one: '1 verset',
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
  String get readerSurahMode => 'Sourate';

  @override
  String get readerPageMode => 'Page';

  @override
  String get textSize => 'Taille du texte';

  @override
  String get copyAyah => 'Copier le verset';

  @override
  String get copyWithReference => 'Copier avec la référence';

  @override
  String get bookmarkAdd => 'Ajouter un signet';

  @override
  String get bookmarkRemove => 'Retirer le signet';

  @override
  String get copied => 'Copié';

  @override
  String ayahPosition(int juz, int page) {
    return 'Juz $juz · Page $page';
  }

  @override
  String get sajdahRecommended => 'Prosternation (recommandée)';

  @override
  String get sajdahObligatory => 'Prosternation (obligatoire)';

  @override
  String ayahRef(String surah, String number) {
    return '$surah $number';
  }

  @override
  String get bookmarks => 'Signets';

  @override
  String get noBookmarks => 'Aucun signet. Touchez un verset pour en ajouter.';

  @override
  String openSurah(String name) {
    return 'Ouvrir $name';
  }

  @override
  String get searchTitle => 'Recherche';

  @override
  String get searchHint => 'Rechercher dans le Coran';

  @override
  String get searchEmpty =>
      'Tapez un mot. Les signes diacritiques et les variantes d’écriture sont gérés.';

  @override
  String searchNone(String query) {
    return 'Aucun verset ne correspond à « $query »';
  }

  @override
  String searchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count résultats',
      one: '1 résultat',
    );
    return '$_temp0';
  }

  @override
  String get searchArabicOnly => 'La recherche porte sur le texte arabe.';

  @override
  String get clear => 'Effacer';

  @override
  String get close => 'Fermer';

  @override
  String get prayerFajr => 'Fajr';

  @override
  String get prayerSunrise => 'Lever du soleil';

  @override
  String get prayerDhuhr => 'Dhor';

  @override
  String get prayerAsr => 'Asr';

  @override
  String get prayerMaghrib => 'Maghrib';

  @override
  String get prayerIsha => 'Isha';

  @override
  String get nextPrayer => 'Prochaine prière';

  @override
  String inDuration(String duration) {
    return 'dans $duration';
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
    return 'Demain $time';
  }

  @override
  String get today => 'Aujourd’hui';

  @override
  String get nowPrayer => 'Maintenant';

  @override
  String get nightMiddle => 'Milieu de la nuit';

  @override
  String get nightLastThird => 'Dernier tiers de la nuit';

  @override
  String get nightTitle => 'La nuit';

  @override
  String get methodTitle => 'Méthode de calcul';

  @override
  String get methodAlgeria => 'Ministère algérien des Affaires religieuses';

  @override
  String get methodMuslimWorldLeague => 'Ligue islamique mondiale';

  @override
  String get methodEgyptian => 'Autorité égyptienne de topographie';

  @override
  String get methodKarachi => 'Université des sciences islamiques, Karachi';

  @override
  String get methodUmmAlQura => 'Université Oumm al-Qora, La Mecque';

  @override
  String get methodDubai => 'Région du Golfe (Dubaï)';

  @override
  String get methodKuwait => 'Koweït';

  @override
  String get methodQatar => 'Qatar';

  @override
  String get methodSingapore => 'Singapour';

  @override
  String get methodTehran => 'Université de Téhéran';

  @override
  String get methodTurkey => 'Diyanet, Turquie';

  @override
  String get methodMoonsighting => 'Comité d’observation de la lune';

  @override
  String get methodNorthAmerica => 'ISNA, Amérique du Nord';

  @override
  String methodAngles(String fajr, String isha) {
    return 'Fajr $fajr · Isha $isha';
  }

  @override
  String ishaAfterMaghrib(int m) {
    return '$m min après Maghrib';
  }

  @override
  String get asrTitle => 'Asr';

  @override
  String get asrStandard => 'Standard (chaféite, malikite, hanbalite)';

  @override
  String get asrHanafi => 'Hanafite';

  @override
  String get changePlace => 'Changer de lieu';

  @override
  String get placeTitle => 'Lieu';

  @override
  String get timeFormat24 => 'Format 24 heures';

  @override
  String get am => 'AM';

  @override
  String get pm => 'PM';

  @override
  String get polarTitle => 'Le soleil ne se couche pas ici';

  @override
  String get polarBody =>
      'À cette latitude et à cette date, les angles de prière ne sont pas atteints. Choisissez un autre lieu ou une autre méthode.';

  @override
  String get qiblaTitle => 'Qibla';

  @override
  String qiblaBearing(String deg) {
    return '$deg depuis le nord';
  }

  @override
  String qiblaDistance(String km) {
    return '$km km jusqu’à la Kaaba';
  }

  @override
  String qiblaNoSensor(String direction) {
    return 'Pas de boussole sur cet appareil. Tournez-vous vers $direction.';
  }

  @override
  String get qiblaFromTrueNorth => 'Mesuré depuis le nord vrai';

  @override
  String qiblaMagnetic(String deg, String decl) {
    return 'Boussole magnétique : $deg (déclinaison $decl)';
  }

  @override
  String get dirN => 'le nord';

  @override
  String get dirNE => 'le nord-est';

  @override
  String get dirE => 'l’est';

  @override
  String get dirSE => 'le sud-est';

  @override
  String get dirS => 'le sud';

  @override
  String get dirSW => 'le sud-ouest';

  @override
  String get dirW => 'l’ouest';

  @override
  String get dirNW => 'le nord-ouest';

  @override
  String get compassN => 'N';

  @override
  String get compassE => 'E';

  @override
  String get compassS => 'S';

  @override
  String get compassW => 'O';

  @override
  String get settingsTitle => 'Réglages';

  @override
  String get sectionAccount => 'Compte';

  @override
  String get sectionLook => 'Langue et apparence';

  @override
  String get sectionPrayer => 'Heures de prière';

  @override
  String get sectionReading => 'Lecture';

  @override
  String get sectionAbout => 'À propos';

  @override
  String get language => 'Langue';

  @override
  String get languageSystem => 'Langue de l’appareil';

  @override
  String get langAr => 'العربية';

  @override
  String get langFr => 'Français';

  @override
  String get langEn => 'English';

  @override
  String get appearance => 'Apparence';

  @override
  String get themeSystem => 'Système';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeDark => 'Sombre';

  @override
  String get arabicIndicDigits => 'Chiffres arabes orientaux (٠١٢)';

  @override
  String get notSignedIn => 'Non connecté';

  @override
  String signedInAs(String name) {
    return 'Connecté en tant que $name';
  }

  @override
  String get signOut => 'Se déconnecter';

  @override
  String get accountHint => 'Facultatif. Rien dans مسلمٌ n’exige de compte.';

  @override
  String get aboutTitle => 'À propos de مسلمٌ';

  @override
  String get aboutTagline =>
      'Un compagnon open source du Coran et de la prière, pensé pour le hors ligne.';

  @override
  String version(String v) {
    return 'Version $v';
  }

  @override
  String get aboutPrivacyTitle => 'Privé par conception';

  @override
  String get aboutPrivacyBody =>
      'Votre lieu, vos signets et votre position de lecture restent sur cet appareil. مسلمٌ n’a ni statistiques ni publicités.';

  @override
  String get creditsTitle => 'Données et crédits';

  @override
  String get creditsBody =>
      'مسلمٌ s’appuie sur le travail d’autres personnes. Chaque source ci-dessous demande le crédit indiqué.';

  @override
  String get creditQuran => 'Texte du Coran';

  @override
  String get creditPlaces => 'Noms et coordonnées des villes';

  @override
  String get creditPlacesLine =>
      'GeoNames (geonames.org), Creative Commons Attribution 4.0 ; certains noms arabes viennent de Wikidata (CC0)';

  @override
  String get creditFonts => 'Polices';

  @override
  String get creditFontsLine =>
      'Amiri Quran et IBM Plex Sans Arabic, SIL Open Font License 1.1';

  @override
  String get creditMethod => 'Méthode des heures de prière';

  @override
  String get creditMethodLine =>
      'Les paramètres suivent le ministère algérien des Affaires religieuses et des Wakfs. Les heures sont calculées sur votre appareil, non recopiées des tableaux publiés.';

  @override
  String get creditPhotos => 'Photos de fond';

  @override
  String get creditPhotosLine =>
      'Licence Unsplash (libre d’usage) : Alim, Elina Sitnikova, Asfand Yar, Esmonde Yong et Nouman Younas, unsplash.com';

  @override
  String packLabel(String id, String version) {
    return 'Pack de contenu $id $version';
  }

  @override
  String licenseLabel(String license) {
    return 'Licence : $license';
  }

  @override
  String get openSource => 'Open source';

  @override
  String get verifiedPack => 'Signé et vérifié sur cet appareil';

  @override
  String get mistakeNote =>
      'Une erreur dans le texte ? Signalez-la pour qu’elle soit revue par des savants.';

  @override
  String searchCountMore(int count) {
    return 'Plus de $count résultats';
  }

  @override
  String get qiblaAligned => 'Vous faites face à la qibla';

  @override
  String get qiblaTurnHint => 'Tournez jusqu’à ce que la Kaaba soit en haut.';

  @override
  String get prayerSettingsTitle => 'Réglages de prière';

  @override
  String get asrStandardShort => 'Standard';

  @override
  String get timeFormatTitle => 'Horloge';

  @override
  String get readerStyle => 'Mode de lecture';

  @override
  String get codeLicenseLine => 'Code : MIT ou Apache 2.0, au choix';

  @override
  String get licenseVerbatim => 'copies conformes uniquement';

  @override
  String get remindersTitle => 'Rappels';

  @override
  String get remindersSwitch => 'Rappels de prière';

  @override
  String get remindersHint =>
      'Une notification pour chaque prière choisie. مسلمٌ les programme sur cet appareil et n’envoie rien nulle part.';

  @override
  String get remindersDenied =>
      'Les notifications sont désactivées pour مسلمٌ. Activez-les dans les réglages de l’appareil.';

  @override
  String get remindersWhich => 'Me rappeler';

  @override
  String get remindersWhen => 'Quand';

  @override
  String get reminderAtTime => 'À l’heure de la prière';

  @override
  String reminderMinutesBefore(int minutes) {
    return '$minutes min avant';
  }

  @override
  String reminderBodyAt(String prayer, String place) {
    return 'C’est l’heure de $prayer à $place.';
  }

  @override
  String reminderBodyBefore(String prayer, int minutes, String place) {
    return '$prayer dans $minutes min · $place';
  }

  @override
  String get remindersOff => 'Désactivés';

  @override
  String remindersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count prières',
      one: '1 prière',
    );
    return '$_temp0';
  }

  @override
  String get hijriTitle => 'Date hégirienne';

  @override
  String get hijriYearSuffix => 'H';

  @override
  String get hijriAdjustFooter =>
      'Calculée selon une règle : elle peut différer d’un jour de l’annonce officielle de votre pays. Décalez-la ici pour la faire coïncider.';

  @override
  String get hijriDayShift => 'Décalage en jours';

  @override
  String get remindersExactTitle => 'L’heure exacte est désactivée';

  @override
  String get remindersExactBody =>
      'Android peut retarder les rappels jusqu’à une heure. Autorisez « Alarmes et rappels » pour مسلمٌ afin qu’ils arrivent à la minute près.';

  @override
  String get remindersExactButton => 'Ouvrir les réglages';

  @override
  String get sectionMac => 'Mac';

  @override
  String get menuBarShow => 'Afficher dans la barre des menus';

  @override
  String get menuBarCountdown => 'Prochaine prière à côté de l’icône';

  @override
  String get menuBarHideDock => 'Masquer l’icône du Dock';

  @override
  String get menuBarHideDockHint =>
      'مسلمٌ reste alors dans la barre des menus. Ouvrez-le depuis là.';

  @override
  String get menuBarLogin => 'Ouvrir à la connexion';

  @override
  String get menuBarLoginApproval =>
      'Autorisez مسلمٌ dans Réglages Système, sous Éléments de connexion, pour terminer.';

  @override
  String get menuBarLoginOpenSettings => 'Ouvrir les éléments de connexion';

  @override
  String get menuBarQuit => 'Quitter';

  @override
  String get menuBarNoPlace =>
      'Choisissez votre ville dans l’app pour voir ici les horaires de prière.';

  @override
  String get tafsirTitle => 'Tafsir';

  @override
  String get translationTitle => 'Traduction';

  @override
  String get translationNone => 'Aucune';

  @override
  String get footnotesTitle => 'Notes';

  @override
  String tafsirCovers(int from, int to) {
    return 'Couvre les versets $from à $to';
  }

  @override
  String editionSource(String name) {
    return 'Source : $name';
  }

  @override
  String get playAyah => 'Lire à partir d’ici';

  @override
  String get audioListen => 'Écouter';

  @override
  String get audioPause => 'Pause';

  @override
  String get audioNext => 'Verset suivant';

  @override
  String get audioPrevious => 'Verset précédent';

  @override
  String get audioRepeatOff => 'Répétition : non';

  @override
  String get audioRepeatAyah => 'Répétition : verset';

  @override
  String get audioRepeatSurah => 'Répétition : sourate';

  @override
  String get audioSpeed => 'Vitesse';

  @override
  String get audioReciter => 'Récitateur';

  @override
  String get audioStop => 'Fermer le lecteur';

  @override
  String get audioOffline =>
      'Récitation inaccessible. Vérifiez la connexion ou téléchargez la sourate.';

  @override
  String get audioCredit => 'Récitation d’EveryAyah.com';

  @override
  String get audioStorage => 'Récitations sur cet appareil';

  @override
  String get audioDownload => 'Télécharger la sourate';

  @override
  String get audioRemove => 'Supprimer le téléchargement';

  @override
  String get audioDownloaded => 'Sur cet appareil';

  @override
  String get audioNone => 'Aucune récitation téléchargée.';

  @override
  String audioUsed(String size) {
    return 'Occupe $size';
  }

  @override
  String get warshNote =>
      'Récitation de Warsh. Le texte affiché est celui de Hafs.';

  @override
  String get tabLibrary => 'Bibliothèque';

  @override
  String get libraryTitle => 'Bibliothèque';

  @override
  String get hadithTitle => 'Hadiths';

  @override
  String get hadithUngraded => 'Sans degré';

  @override
  String get hadithUngradedNote =>
      'Aucun degré d\'authenticité n\'est affiché : Muslimn n\'a pas de source de degrés sous licence. Demandez à un savant avant de vous appuyer sur un hadith.';

  @override
  String get hadithSearchHint => 'Rechercher dans ce recueil';

  @override
  String get hadithShowMore => 'Afficher plus';

  @override
  String get hadithPrevious => 'Précédent';

  @override
  String get hadithNext => 'Suivant';

  @override
  String hadithCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hadiths',
      one: '1 hadith',
    );
    return '$_temp0';
  }

  @override
  String hadithNone(String query) {
    return 'Aucun hadith ne correspond à « $query »';
  }

  @override
  String hadithNumber(String number) {
    return 'Hadith $number';
  }

  @override
  String get adhkarTitle => 'Adhkar et invocations';

  @override
  String get adhkarDone => 'Terminé';

  @override
  String get adhkarReset => 'Recommencer';

  @override
  String get adhkarTapHint => 'Touchez pour compter';

  @override
  String get adhkarSourceQuran => 'Coran';

  @override
  String get askTitle => 'Interroger les sources';

  @override
  String get askHint => 'Posez votre question en arabe, français ou anglais';

  @override
  String get askEmpty =>
      'Cherchez à la fois dans le Coran, les traductions, le tafsir et les hadiths. Muslimn montre ce que disent les sources, mot pour mot.';

  @override
  String get askNone => 'Rien dans les sources ne correspond.';

  @override
  String get askRulingNotice =>
      'Cette question demande un avis juridique. Muslimn n\'en donne pas : voici ce que disent les sources, et un savant qualifié doit répondre.';

  @override
  String get askLatinNote => 'Les hadiths sont recherchés en arabe seulement.';

  @override
  String get askAiButton => 'Résumer avec l\'IA';

  @override
  String get askAiWorking => 'Lecture des passages…';

  @override
  String get askAiLabel =>
      'Résumé IA des passages ci-dessus. Il ne fait que les reformuler : vérifiez chaque référence.';

  @override
  String get askAiFailed =>
      'Le résumé IA n\'est pas disponible pour le moment.';

  @override
  String get askAiUnverified =>
      'Le résumé IA n\'a pas pu être vérifié par rapport aux passages ; il est masqué. Les passages ci-dessus sont la réponse.';

  @override
  String get askAiLimit =>
      'La limite de résumés IA pour aujourd\'hui est atteinte.';

  @override
  String get askQuran => 'Coran';

  @override
  String get askTranslation => 'Traduction';

  @override
  String get askTafsir => 'Tafsir';

  @override
  String get askHadith => 'Hadith';

  @override
  String get mosquesTitle => 'Mosquées proches';

  @override
  String mosquesNear(String city) {
    return 'Près de $city';
  }

  @override
  String get mosquesNone =>
      'Aucune mosquée n\'est cartographiée à moins de 25 km de cette ville.';

  @override
  String get mosquesUnnamed => 'Mosquée';

  @override
  String get mosquesNote =>
      'Les mosquées viennent des bénévoles d\'OpenStreetMap et sont mesurées depuis le centre de la ville choisie, pas depuis votre position exacte. Certaines manquent ou n\'ont pas de nom.';

  @override
  String get mosquesNoPlace =>
      'Choisissez votre ville dans les réglages pour voir les mosquées proches.';

  @override
  String distanceMeters(String n) {
    return '$n m';
  }

  @override
  String distanceKm(String n) {
    return '$n km';
  }

  @override
  String get creditMosques => 'Mosquées';

  @override
  String get creditMosquesLine =>
      '© contributeurs d\'OpenStreetMap, licence ODbL 1.0 (openstreetmap.org/copyright)';

  @override
  String get mapTitle => 'Carte hors ligne';

  @override
  String get mapAttribution => '© contributeurs d\'OpenStreetMap';

  @override
  String get mapZoomIn => 'Zoom avant';

  @override
  String get mapZoomOut => 'Zoom arrière';

  @override
  String get mapRecenter => 'Retour à ma ville';

  @override
  String get mapNote =>
      'Routes principales, côte, villes et mosquées autour de la ville choisie. Aucune connexion nécessaire. Les petites routes ne sont pas dessinées.';

  @override
  String get creditMap => 'Carte';

  @override
  String get creditMapLine =>
      'Routes, côte et lieux © contributeurs d\'OpenStreetMap, licence ODbL 1.0 (openstreetmap.org/copyright)';

  @override
  String get tajweedTitle => 'Couleurs du tajwid';

  @override
  String get tajweedShow => 'Colorer les règles du tajwid';

  @override
  String get tajweedNote =>
      'Les couleurs suivent les règles de Hafs annotées par un projet ouvert (cpfair/quran-tajweed). Elles aident à lire ; apprenez les règles auprès d\'un enseignant.';

  @override
  String get tajweedMadd => 'Madd';

  @override
  String get tajweedMaddHint => 'Allonger le son';

  @override
  String get tajweedGhunnah => 'Ghunna';

  @override
  String get tajweedGhunnahHint => 'Son nasal sur noun et mim avec chadda';

  @override
  String get tajweedIdghaam => 'Idgham';

  @override
  String get tajweedIdghaamHint => 'Fondre une lettre dans la suivante';

  @override
  String get tajweedIkhfa => 'Ikhfa';

  @override
  String get tajweedIkhfaHint => 'Voiler doucement le son du noun';

  @override
  String get tajweedIqlab => 'Iqlab';

  @override
  String get tajweedIqlabHint => 'Le noun devient mim devant le ba';

  @override
  String get tajweedQalqalah => 'Qalqala';

  @override
  String get tajweedQalqalahHint =>
      'Écho sur les lettres de la qalqala au repos';

  @override
  String get tajweedSilent => 'Non prononcé';

  @override
  String get tajweedSilentHint => 'Lettres écrites mais non lues';

  @override
  String get creditTajweedLine =>
      'Plages des règles du tajwid : cpfair/quran-tajweed, Creative Commons Attribution 4.0 (github.com/cpfair/quran-tajweed), sur le texte de Tanzil';

  @override
  String get mushafTitle => 'Pages du mushaf';

  @override
  String get mushafHint => 'Lire page par page, de 1 à 604';

  @override
  String get mushafNext => 'Page suivante';

  @override
  String get mushafPrevious => 'Page précédente';

  @override
  String get adhkarMorningTitle => 'Adhkar du matin';

  @override
  String get adhkarEveningTitle => 'Adhkar du soir';

  @override
  String get adhkarReminderBody =>
      'Quelques minutes de rappel. Ouvrez Muslimn pour les lire.';

  @override
  String get adhkarRemindersHint =>
      'Quinze minutes après Fajr et après Asr. Ils suivent les heures de prière de votre ville et ne dépendent pas du délai choisi plus bas.';
}
