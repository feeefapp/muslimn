import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../notify/reminder.dart' show AdhkarKind;
import 'models.dart';

enum ThemeChoice { system, light, dark }

/// The five obligatory prayers, reminded about unless the person turns one off.
const defaultReminderPrayers = {
  Prayer.fajr,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
};

/// The user's choices, saved on the device. Reading is synchronous after [load]; every change
/// saves in the background and notifies listeners.
class Settings extends ChangeNotifier {
  Settings._(this._prefs);

  /// [deviceCountry] picks the numeral default: the Maghreb writes Arabic with 0-9, the rest of
  /// the Arabic-speaking world with ٠-٩.
  static Future<Settings> load([
    SharedPreferences? prefs,
    String? deviceCountry,
  ]) async {
    final s = Settings._(prefs ?? await SharedPreferences.getInstance());
    s._deviceCountry = deviceCountry;
    s._read(deviceCountry);
    return s;
  }

  final SharedPreferences _prefs;
  String? _deviceCountry;

  String? _language; // null follows the device
  ThemeChoice _theme = ThemeChoice.system;
  bool _arabicIndicDigits = false;
  bool _use24h = true;
  String?
  _method; // null: Algeria for Algerian places, else Muslim World League
  bool _hanafiAsr = false;
  int _hijriAdjust = 0;
  Place? _place;
  int _quranSize = 1;
  bool _readerByVerse = false;
  bool _tajweed = false;
  String? _translation; // null: the language's default; '' none; else a pack id
  String _tafsir = 'tafsir-ar-muyassar';
  String _reciter = 'alafasy';
  double _speed = 1;
  int _repeat = 0; // 0 off, 1 the ayah, 2 the surah
  bool _onboarded = false;
  bool _remindersOn = false;
  Set<Prayer> _reminderPrayers = {...defaultReminderPrayers};
  int _reminderLead = 0;
  Set<AdhkarKind> _reminderAdhkar = {};
  Profile? _profile;
  final Set<String> _bookmarks = {};
  String? _lastRead;
  bool _menuBar = true;
  bool _menuBarCountdown = true;
  bool _hideDockIcon = false;

  /// `ar`, `fr`, `en`, or null to follow the device.
  String? get language => _language;
  ThemeChoice get theme => _theme;
  bool get arabicIndicDigits => _arabicIndicDigits;
  bool get use24h => _use24h;
  bool get hanafiAsr => _hanafiAsr;

  /// Days (-2 to 2) added to the calculated Hijri date to match the country's announcement.
  int get hijriAdjust => _hijriAdjust;
  Place? get place => _place;
  int get quranSize => _quranSize;

  /// Reader layout: false flows the text like a mushaf page, true shows one ayah per block.
  bool get readerByVerse => _readerByVerse;

  /// Colour the tajweed rules in the reader.
  bool get tajweed => _tajweed;

  /// The translation pack id the person chose: `''` for none, null to follow the language.
  String? get translation => _translation;

  /// The tafsir pack id shown under an ayah's actions.
  String get tafsir => _tafsir;

  /// The reciter id (see `audio/reciters.dart`).
  String get reciter => _reciter;

  /// Playback speed, 0.5 to 2.
  double get speed => _speed;

  /// 0 off, 1 repeat the ayah, 2 repeat the surah.
  int get repeat => _repeat;
  bool get onboarded => _onboarded;

  /// Whether prayer reminders are on. Off until the person turns them on, which is also when the
  /// system asks for notification permission.
  bool get remindersOn => _remindersOn;

  /// The prayers to remind about (sunrise is offered but off by default).
  Set<Prayer> get reminderPrayers => Set.unmodifiable(_reminderPrayers);

  /// Minutes before the prayer time; 0 reminds at the time.
  int get reminderLead => _reminderLead;

  /// The adhkar reminders asked for (morning after Fajr, evening after Asr); none by default.
  Set<AdhkarKind> get reminderAdhkar => Set.unmodifiable(_reminderAdhkar);
  Profile? get profile => _profile;
  Set<String> get bookmarks => Set.unmodifiable(_bookmarks);

  /// `surah:ayah` of the last ayah the reader showed.
  String? get lastRead => _lastRead;

  /// macOS: show the next prayer in the menu bar, with a panel of the day's times.
  bool get menuBar => _menuBar;

  /// macOS: write the next prayer and the time left beside the menu bar icon.
  bool get menuBarCountdown => _menuBarCountdown;

  /// macOS: leave the Dock; the app lives in the menu bar. Only while the menu bar item is on.
  bool get hideDockIcon => _hideDockIcon && _menuBar;

  /// The calculation method: the user's pick, else the authority that fits the place.
  String get method =>
      _method ?? (_place?.country == 'DZ' ? 'algeria' : 'muslim_world_league');
  bool get methodIsDefault => _method == null;

  void _read(String? deviceCountry) {
    _language = _prefs.getString('language');
    _theme =
        ThemeChoice.values.asNameMap()[_prefs.getString('theme')] ??
        ThemeChoice.system;
    // 0-9 everywhere by default, Arabic included; ٠-٩ is an opt-in in Settings.
    _arabicIndicDigits = _prefs.getBool('arabicIndicDigits') ?? false;
    _use24h = _prefs.getBool('use24h') ?? true;
    _method = _prefs.getString('method');
    _hanafiAsr = _prefs.getBool('hanafiAsr') ?? false;
    _hijriAdjust = (_prefs.getInt('hijriAdjust') ?? 0).clamp(-2, 2);
    _quranSize = (_prefs.getInt('quranSize') ?? 1).clamp(0, 3);
    _readerByVerse = _prefs.getBool('readerByVerse') ?? false;
    _tajweed = _prefs.getBool('tajweed') ?? false;
    _translation = _prefs.getString('translation');
    _tafsir = _prefs.getString('tafsir') ?? _tafsir;
    _reciter = _prefs.getString('reciter') ?? _reciter;
    _speed = (_prefs.getDouble('speed') ?? 1).clamp(0.5, 2.0);
    _repeat = (_prefs.getInt('repeat') ?? 0).clamp(0, 2);
    _onboarded = _prefs.getBool('onboarded') ?? false;
    _remindersOn = _prefs.getBool('remindersOn') ?? false;
    final stored = _prefs.getStringList('reminderPrayers');
    if (stored != null) {
      _reminderPrayers = {
        for (final name in stored) ?Prayer.values.asNameMap()[name],
      };
    }
    _reminderLead = _prefs.getInt('reminderLead') ?? 0;
    _reminderAdhkar = {
      for (final name
          in _prefs.getStringList('reminderAdhkar') ?? const <String>[])
        ...AdhkarKind.values.where((k) => k.name == name),
    };
    _lastRead = _prefs.getString('lastRead');
    _menuBar = _prefs.getBool('menuBar') ?? true;
    _menuBarCountdown = _prefs.getBool('menuBarCountdown') ?? true;
    _hideDockIcon = _prefs.getBool('hideDockIcon') ?? false;
    _bookmarks
      ..clear()
      ..addAll(_prefs.getStringList('bookmarks') ?? const []);
    _place = _decode(_prefs.getString('place'), Place.fromJson);
    _profile = _decode(_prefs.getString('profile'), Profile.fromJson);
  }

  /// Reads the saved values again. A second Flutter engine in the same process (the macOS menu
  /// bar panel) calls this to follow what the main window saved.
  Future<void> reload() async {
    await _prefs.reload();
    _read(_deviceCountry);
    notifyListeners();
  }

  static T? _decode<T>(String? raw, T Function(Map<String, dynamic>) from) {
    if (raw == null) return null;
    try {
      return from(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null; // A damaged value resets to the default instead of crashing at launch.
    }
  }

  Future<void> _save(Future<bool> Function() write) async {
    notifyListeners();
    await write();
  }

  Future<void> setLanguage(String? v) {
    _language = v;
    return _save(
      () => v == null
          ? _prefs.remove('language')
          : _prefs.setString('language', v),
    );
  }

  Future<void> setTheme(ThemeChoice v) {
    _theme = v;
    return _save(() => _prefs.setString('theme', v.name));
  }

  Future<void> setArabicIndicDigits(bool v) {
    _arabicIndicDigits = v;
    return _save(() => _prefs.setBool('arabicIndicDigits', v));
  }

  Future<void> setUse24h(bool v) {
    _use24h = v;
    return _save(() => _prefs.setBool('use24h', v));
  }

  Future<void> setMethod(String? v) {
    _method = v;
    return _save(
      () => v == null ? _prefs.remove('method') : _prefs.setString('method', v),
    );
  }

  Future<void> setHanafiAsr(bool v) {
    _hanafiAsr = v;
    return _save(() => _prefs.setBool('hanafiAsr', v));
  }

  Future<void> setHijriAdjust(int days) {
    _hijriAdjust = days.clamp(-2, 2);
    return _save(() => _prefs.setInt('hijriAdjust', _hijriAdjust));
  }

  Future<void> setPlace(Place v) {
    _place = v;
    return _save(() => _prefs.setString('place', jsonEncode(v.toJson())));
  }

  Future<void> setQuranSize(int v) {
    _quranSize = v.clamp(0, 3);
    return _save(() => _prefs.setInt('quranSize', _quranSize));
  }

  Future<void> setTranslation(String? v) {
    _translation = v;
    return _save(
      () => v == null
          ? _prefs.remove('translation')
          : _prefs.setString('translation', v),
    );
  }

  Future<void> setTafsir(String v) {
    _tafsir = v;
    return _save(() => _prefs.setString('tafsir', v));
  }

  Future<void> setReciter(String v) {
    _reciter = v;
    return _save(() => _prefs.setString('reciter', v));
  }

  Future<void> setSpeed(double v) {
    _speed = v.clamp(0.5, 2.0);
    return _save(() => _prefs.setDouble('speed', _speed));
  }

  Future<void> setRepeat(int v) {
    _repeat = v.clamp(0, 2);
    return _save(() => _prefs.setInt('repeat', _repeat));
  }

  Future<void> setTajweed(bool v) {
    _tajweed = v;
    return _save(() => _prefs.setBool('tajweed', v));
  }

  Future<void> setReaderByVerse(bool v) {
    _readerByVerse = v;
    return _save(() => _prefs.setBool('readerByVerse', v));
  }

  Future<void> setRemindersOn(bool v) {
    _remindersOn = v;
    return _save(() => _prefs.setBool('remindersOn', v));
  }

  Future<void> setReminderPrayer(Prayer p, {required bool on}) {
    on ? _reminderPrayers.add(p) : _reminderPrayers.remove(p);
    return _save(
      () => _prefs.setStringList('reminderPrayers', [
        for (final x in Prayer.values)
          if (_reminderPrayers.contains(x)) x.name,
      ]),
    );
  }

  Future<void> setReminderAdhkar(AdhkarKind kind, {required bool on}) {
    on ? _reminderAdhkar.add(kind) : _reminderAdhkar.remove(kind);
    return _save(
      () => _prefs.setStringList('reminderAdhkar', [
        for (final k in AdhkarKind.values)
          if (_reminderAdhkar.contains(k)) k.name,
      ]),
    );
  }

  Future<void> setReminderLead(int minutes) {
    _reminderLead = minutes;
    return _save(() => _prefs.setInt('reminderLead', minutes));
  }

  Future<void> setMenuBar(bool v) {
    _menuBar = v;
    return _save(() => _prefs.setBool('menuBar', v));
  }

  Future<void> setMenuBarCountdown(bool v) {
    _menuBarCountdown = v;
    return _save(() => _prefs.setBool('menuBarCountdown', v));
  }

  Future<void> setHideDockIcon(bool v) {
    _hideDockIcon = v;
    return _save(() => _prefs.setBool('hideDockIcon', v));
  }

  Future<void> completeOnboarding() {
    _onboarded = true;
    return _save(() => _prefs.setBool('onboarded', true));
  }

  Future<void> setProfile(Profile? v) {
    _profile = v;
    return _save(
      () => v == null
          ? _prefs.remove('profile')
          : _prefs.setString('profile', jsonEncode(v.toJson())),
    );
  }

  Future<void> toggleBookmark(String key) {
    if (!_bookmarks.remove(key)) _bookmarks.add(key);
    return _save(
      () => _prefs.setStringList('bookmarks', _bookmarks.toList()..sort()),
    );
  }

  Future<void> setLastRead(String key) {
    if (_lastRead == key) return Future.value();
    _lastRead = key;
    // Reading position changes while scrolling; it is saved but does not rebuild the app.
    return _prefs.setString('lastRead', key).then((_) {});
  }
}
