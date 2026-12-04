import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/edition_repository.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../menubar/login_item.dart';
import '../../ui/format.dart';
import '../quran/editions_ui.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import '../quran/text_size.dart';
import '../audio/player_bar.dart';
import 'about_screen.dart';
import 'prayer_settings_screen.dart';
import 'reminders_screen.dart';

/// The fourth tab: account, language and look, prayer, reading, About.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool _busy = false;
  bool _failed = false;

  // macOS: whether the app opens at login. The system owns the answer, and the person can change
  // it in System Settings, so it is read again when the window comes back.
  static const _login = LoginItem();
  LoginItemState _loginState = LoginItemState.unavailable;

  bool get _isMac => defaultTargetPlatform == TargetPlatform.macOS;

  @override
  void initState() {
    super.initState();
    if (_isMac) {
      WidgetsBinding.instance.addObserver(this);
      _readLogin();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _readLogin();
  }

  Future<void> _readLogin() async {
    final state = await _login.state();
    if (mounted) setState(() => _loginState = state);
  }

  Future<void> _setLogin(bool on) async {
    try {
      final state = await _login.set(on);
      if (mounted) setState(() => _loginState = state);
    } on Object {
      // macOS refused; show where it stands.
      await _readLogin();
    }
  }

  Future<void> _signIn() async {
    final services = context.services;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final profile = await services.auth.signIn();
      if (profile != null) await services.settings.setProfile(profile);
      if (!mounted) return;
      setState(() => _busy = false);
    } on Object {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  Future<void> _signOut() async {
    final services = context.services;
    await services.auth.signOut();
    await services.settings.setProfile(null);
  }

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final settings = services.settings;
    final l10n = context.l10n;
    final sample = services.quran.info().basmala ?? '';

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final profile = settings.profile;
        final language = settings.language;
        return MuslimnPage(
          title: l10n.settingsTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 24,
            children: [
              if (profile != null || services.auth.available)
                ui.ListSection(
                  header: Text(l10n.sectionAccount),
                  footer: Text(l10n.accountHint),
                  children: [
                    _Account(
                      profile: profile,
                      busy: _busy,
                      failed: _failed,
                      onSignIn: _signIn,
                      onSignOut: _signOut,
                    ),
                  ],
                ),
              ui.ListSection(
                header: Text(l10n.sectionLook),
                children: [
                  ui.ListRow(
                    leading: const Icon(DeenIcons.translate),
                    title: Text(l10n.language),
                    trailing: Text(
                      language == null
                          ? l10n.languageSystem
                          : _nativeName(context, language),
                    ),
                    chevron: true,
                    onClick: () => ui.showSheet<void>(
                      context,
                      builder: (_) => ui.Sheet(
                        label: l10n.language,
                        title: Text(l10n.language),
                        child: const _LanguageChoices(),
                      ),
                    ),
                  ),
                  _Segments<ThemeChoice>(
                    icon: DeenIcons.contrast,
                    title: l10n.appearance,
                    options: [
                      (ThemeChoice.system, l10n.themeSystem),
                      (ThemeChoice.light, l10n.themeLight),
                      (ThemeChoice.dark, l10n.themeDark),
                    ],
                    value: settings.theme,
                    onChanged: settings.setTheme,
                  ),
                  if (context.languageCode == 'ar')
                    ui.ListRow(
                      leading: const Icon(DeenIcons.textSize),
                      title: Text(l10n.arabicIndicDigits),
                      trailing: ui.SlideSwitch(
                        label: l10n.arabicIndicDigits,
                        checked: settings.arabicIndicDigits,
                        onCheckedChange: settings.setArabicIndicDigits,
                      ),
                    ),
                ],
              ),
              ui.ListSection(
                header: Text(l10n.sectionPrayer),
                children: [
                  ui.ListRow(
                    leading: const Icon(DeenIcons.sliders),
                    title: Text(l10n.prayerSettingsTitle),
                    subtitle: Text(context.methodName(settings.method)),
                    chevron: true,
                    onClick: () => context.push(const PrayerSettingsScreen()),
                  ),
                  ui.ListRow(
                    leading: const Icon(DeenIcons.bell),
                    title: Text(l10n.remindersTitle),
                    trailing: Text(
                      settings.remindersOn
                          ? l10n.remindersCount(settings.reminderPrayers.length)
                          : l10n.remindersOff,
                    ),
                    chevron: true,
                    onClick: () => context.push(const RemindersScreen()),
                  ),
                ],
              ),
              if (_isMac)
                ui.ListSection(
                  header: Text(l10n.sectionMac),
                  footer: _loginState == LoginItemState.approval
                      ? Text(l10n.menuBarLoginApproval)
                      : settings.menuBar
                      ? Text(l10n.menuBarHideDockHint)
                      : null,
                  children: [
                    ui.ListRow(
                      leading: const Icon(DeenIcons.mosque),
                      title: Text(l10n.menuBarShow),
                      trailing: ui.SlideSwitch(
                        label: l10n.menuBarShow,
                        checked: settings.menuBar,
                        onCheckedChange: settings.setMenuBar,
                      ),
                    ),
                    if (settings.menuBar) ...[
                      ui.ListRow(
                        leading: const Icon(DeenIcons.clock),
                        title: Text(l10n.menuBarCountdown),
                        trailing: ui.SlideSwitch(
                          label: l10n.menuBarCountdown,
                          checked: settings.menuBarCountdown,
                          onCheckedChange: settings.setMenuBarCountdown,
                        ),
                      ),
                      ui.ListRow(
                        leading: const Icon(DeenIcons.eyeSlash),
                        title: Text(l10n.menuBarHideDock),
                        trailing: ui.SlideSwitch(
                          label: l10n.menuBarHideDock,
                          checked: settings.hideDockIcon,
                          onCheckedChange: settings.setHideDockIcon,
                        ),
                      ),
                    ],
                    if (_loginState != LoginItemState.unavailable)
                      ui.ListRow(
                        leading: const Icon(DeenIcons.sunrise),
                        title: Text(l10n.menuBarLogin),
                        trailing: ui.SlideSwitch(
                          label: l10n.menuBarLogin,
                          checked: _loginState.checked,
                          onCheckedChange: _setLogin,
                        ),
                      ),
                    if (_loginState == LoginItemState.approval)
                      ui.ListRow(
                        leading: const Icon(DeenIcons.settings),
                        title: Text(l10n.menuBarLoginOpenSettings),
                        chevron: true,
                        onClick: _login.openSettings,
                      ),
                  ],
                ),
              ui.ListSection(
                header: Text(l10n.sectionReading),
                children: [
                  _Segments<bool>(
                    icon: DeenIcons.bookOpenText,
                    title: l10n.readerStyle,
                    options: [
                      (false, l10n.readerPageMode),
                      (true, l10n.readerSurahMode),
                    ],
                    value: settings.readerByVerse,
                    onChanged: settings.setReaderByVerse,
                  ),
                  _editionRow(
                    context,
                    kind: EditionKind.translation,
                    title: l10n.translationTitle,
                    icon: DeenIcons.translate,
                  ),
                  if (context.services.editions
                          .available(EditionKind.tafsir)
                          .length >
                      1)
                    _editionRow(
                      context,
                      kind: EditionKind.tafsir,
                      title: l10n.tafsirTitle,
                      icon: DeenIcons.bookOpenText,
                    ),
                  ui.ListRow(
                    leading: const Icon(DeenIcons.headphones),
                    title: Text(l10n.audioReciter),
                    subtitle: Text(
                      context.reciterName(context.services.audio.reciter),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    chevron: true,
                    onClick: () => showReciterSheet(context),
                  ),
                  ui.ListRow(
                    leading: const Icon(DeenIcons.download),
                    title: Text(l10n.audioStorage),
                    chevron: true,
                    onClick: () => context.push(const AudioStorageScreen()),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextSizePanel(sample: sample, title: true),
                  ),
                ],
              ),
              ui.ListSection(
                header: Text(l10n.sectionAbout),
                children: [
                  ui.ListRow(
                    leading: const Icon(DeenIcons.info),
                    title: Text(l10n.aboutTitle),
                    chevron: true,
                    onClick: () => context.push(const AboutScreen()),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// A row that shows the chosen translation or tafsir and opens the list of what is installed.
  Widget _editionRow(
    BuildContext context, {
    required EditionKind kind,
    required String title,
    required IconData icon,
  }) {
    final editions = context.services.editions;
    final current = kind == EditionKind.translation
        ? context.translationId
        : context.tafsirId;
    final name = current == null
        ? context.l10n.translationNone
        : editions.edition(current)?.title ?? current;
    return ui.ListRow(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      chevron: true,
      onClick: () => ui.showSheet<void>(
        context,
        builder: (_) => ui.Sheet(
          label: title,
          title: Text(title),
          child: _EditionChoices(kind: kind),
        ),
      ),
    );
  }

  static String _nativeName(BuildContext context, String code) =>
      switch (code) {
        'ar' => context.l10n.langAr,
        'fr' => context.l10n.langFr,
        _ => context.l10n.langEn,
      };
}

/// A row with an icon and title above a segmented control.
class _Segments<T> extends StatelessWidget {
  const _Segments({
    required this.icon,
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(spacing: 14, children: [Icon(icon), Text(title)]),
          ui.SegmentedControl<T>(
            label: title,
            equalWidth: true,
            value: value,
            onChange: onChanged,
            options: [
              for (final (v, label) in options)
                ui.SegmentOption<T>(value: v, label: label),
            ],
          ),
        ],
      ),
    );
  }
}

class _Account extends StatelessWidget {
  const _Account({
    required this.profile,
    required this.busy,
    required this.failed,
    required this.onSignIn,
    required this.onSignOut,
  });

  final Profile? profile;
  final bool busy;
  final bool failed;
  final VoidCallback onSignIn;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final l10n = context.l10n;
    final p = profile;
    if (p != null) {
      return ui.ListRow(
        leading: DecoratedBox(
          decoration: ShapeDecoration(
            shape: const CircleBorder(),
            color: c.primary.withValues(alpha: 0.45),
          ),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Text(
                p.display.characters.first.toUpperCase(),
                style: type.title.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          ),
        ),
        title: Text(l10n.signedInAs(p.display)),
        subtitle: p.email.isNotEmpty && p.email != p.display
            ? Text(p.email)
            : null,
        trailing: ui.Button(
          variant: ui.ButtonVariant.text,
          controlSize: ui.ControlSize.small,
          onClick: onSignOut,
          children: [Text(l10n.signOut)],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 12,
            children: [const Icon(DeenIcons.user), Text(l10n.notSignedIn)],
          ),
          ui.Button(
            variant: ui.ButtonVariant.filled,
            loading: busy,
            onClick: busy ? null : onSignIn,
            children: [Text(l10n.signInWithFeeef)],
          ),
          if (failed)
            Text(
              l10n.signInFailed,
              style: type.caption.copyWith(color: c.danger),
            ),
        ],
      ),
    );
  }
}

class _LanguageChoices extends StatelessWidget {
  const _LanguageChoices();

  @override
  Widget build(BuildContext context) {
    final settings = context.services.settings;
    final l10n = context.l10n;
    final choices = <(String?, String)>[
      (null, l10n.languageSystem),
      ('ar', l10n.langAr),
      ('fr', l10n.langFr),
      ('en', l10n.langEn),
    ];
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => ui.ListSection(
        children: [
          for (final (code, label) in choices)
            ui.ListRow(
              title: Text(label),
              trailing: settings.language == code
                  ? const Icon(DeenIcons.check)
                  : null,
              onClick: () async {
                await settings.setLanguage(code);
                if (context.mounted) Navigator.of(context).maybePop();
              },
            ),
        ],
      ),
    );
  }
}

/// The installed editions of one kind, plus `None` for translations.
class _EditionChoices extends StatelessWidget {
  const _EditionChoices({required this.kind});

  final EditionKind kind;

  @override
  Widget build(BuildContext context) {
    final settings = context.services.settings;
    final editions = context.services.editions.available(kind);
    final translation = kind == EditionKind.translation;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final current = translation ? context.translationId : context.tafsirId;
        return ui.ListSection(
          children: [
            if (translation)
              ui.ListRow(
                title: Text(context.l10n.translationNone),
                trailing: current == null ? const Icon(DeenIcons.check) : null,
                onClick: () => settings.setTranslation(''),
              ),
            for (final e in editions)
              ui.ListRow(
                title: Text(e.title),
                trailing: current == e.id ? const Icon(DeenIcons.check) : null,
                onClick: () => translation
                    ? settings.setTranslation(e.id)
                    : settings.setTafsir(e.id),
              ),
          ],
        );
      },
    );
  }
}
