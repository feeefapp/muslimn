import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../ui/emblem.dart';
import '../../ui/format.dart';
import '../../ui/theme.dart';
import '../../ui/kit.dart';
import '../places/place_picker.dart';

/// First launch: language, place, an optional Feeef account, done. Nothing here needs the
/// network, and the account step is skipped entirely when the build has no Feeef client.
///
/// The steps are the pages of one kit navigation stack, so the back button, the swipe back and
/// the slide between steps are the kit's. The stack is controlled by the step index: with
/// [initialStep] above 0 the earlier steps are already underneath.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({this.initialStep = 0, super.key});

  final int initialStep;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

enum _Step { welcome, place, account, ready }

class _OnboardingFlowState extends State<OnboardingFlow> {
  late int _index = widget.initialStep;
  bool _signingIn = false;
  bool _signInFailed = false;

  List<_Step> _steps(BuildContext context) => [
    _Step.welcome,
    _Step.place,
    if (context.services.auth.available) _Step.account,
    _Step.ready,
  ];

  Future<void> _finish() async {
    await context.services.settings.completeOnboarding();
  }

  Future<void> _signIn() async {
    final services = context.services;
    setState(() {
      _signingIn = true;
      _signInFailed = false;
    });
    try {
      final profile = await services.auth.signIn();
      if (profile != null) await services.settings.setProfile(profile);
      if (!mounted) return;
      setState(() => _signingIn = false);
      if (profile != null) _next();
    } on Object {
      if (!mounted) return;
      setState(() {
        _signingIn = false;
        _signInFailed = true;
      });
    }
  }

  void _next() => setState(() => _index++);
  void _back() => setState(() => _index = (_index - 1).clamp(0, 99));

  Widget _page(_Step step, int position, int total) {
    final key = ValueKey(step);
    final count = _StepCount(position: position + 1, total: total);
    return switch (step) {
      _Step.welcome => _Welcome(key: key, onStart: _next),
      _Step.place => _PlaceStep(key: key, count: count, onContinue: _next),
      _Step.account => _AccountStep(
        key: key,
        count: count,
        signingIn: _signingIn,
        failed: _signInFailed,
        onSignIn: _signIn,
        onSkip: _next,
        onContinue: _next,
      ),
      _Step.ready => _Ready(key: key, count: count, onOpen: _finish),
    };
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps(context);
    final top = _index.clamp(0, steps.length - 1);
    return ListenableBuilder(
      listenable: context.services.settings,
      builder: (context, _) => ui.NavigationStack(
        label: context.l10n.appName,
        onBack: _back,
        children: [
          for (var i = 0; i <= top; i++) _page(steps[i], i, steps.length),
        ],
      ),
    );
  }
}

/// "Step 2 of 4" as a glass pill at the end of the bar.
class _StepCount extends StatelessWidget {
  const _StepCount({required this.position, required this.total});

  final int position;
  final int total;

  @override
  Widget build(BuildContext context) {
    final label = context.muslimn.digits(context.l10n.stepOf(position, total));
    return ui.ToolbarGroup(
      label: label,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(label, style: context.type.label),
        ),
      ],
    );
  }
}

/// The dock every step floats over its bottom edge: one wide primary action.
class _StepDock extends StatelessWidget {
  const _StepDock({
    required this.label,
    required this.onClick,
    this.disabled = false,
    this.loading = false,
  });

  final String label;
  final VoidCallback onClick;
  final bool disabled;
  final bool loading;

  @override
  Widget build(BuildContext context) => ui.Dock(
    label: label,
    align: ui.DockAlign.stretch,
    children: [
      Expanded(
        child: ui.Button(
          variant: ui.ButtonVariant.filled,
          controlSize: ui.ControlSize.large,
          disabled: disabled,
          loading: loading,
          onClick: onClick,
          children: [Text(label)],
        ),
      ),
    ],
  );
}

/// Scrolling content has no height of its own, so a layout centred on the page asks for the
/// screen's: less the safe areas and the room the bar and dock take.
class _Centered extends StatelessWidget {
  const _Centered({required this.child, this.reserved = 100});

  final Widget child;
  final double reserved;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: media.size.height - media.padding.vertical - reserved,
      ),
      child: Center(child: child),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onStart, super.key});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.type;
    final c = context.colors;
    final settings = context.services.settings;
    final current = settings.language ?? context.languageCode;
    // The emblem is the hero on a tall screen and gives way on a short one.
    final emblem = (MediaQuery.sizeOf(context).height * 0.28).clamp(
      150.0,
      236.0,
    );

    return MuslimnPage(
      title: l10n.appName,
      titleDisplay: ui.TitleDisplay.inline,
      hideBar: true,
      bottom: _StepDock(label: l10n.obStart, onClick: onStart),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: ui.ToolbarGroup(
                label: l10n.language,
                children: [
                  Flexible(
                    child: ui.SegmentedControl<String>(
                      label: l10n.language,
                      equalWidth: true,
                      value: current,
                      onChange: settings.setLanguage,
                      options: const [
                        ui.SegmentOption(value: 'ar', label: 'العربية'),
                        ui.SegmentOption(value: 'fr', label: 'Français'),
                        ui.SegmentOption(value: 'en', label: 'English'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _Centered(
            reserved: 170,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MuslimnEmblem(size: emblem),
                  const SizedBox(height: 18),
                  Text(
                    l10n.appName,
                    textDirection: TextDirection.rtl,
                    style: type.headline.copyWith(
                      color: c.ink,
                      fontSize: 34,
                      fontWeight: FontWeight.w300,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.obWelcomeTitle,
                      textAlign: TextAlign.center,
                      style: type.headline.copyWith(
                        fontSize: type.lang.isArabic ? 28 : 30,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.obWelcomeBody,
                    textAlign: TextAlign.center,
                    style: type.body.copyWith(color: c.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaceStep extends StatelessWidget {
  const _PlaceStep({required this.count, required this.onContinue, super.key});

  final Widget count;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = context.services.settings;

    return MuslimnPage(
      title: l10n.obPlaceTitle,
      titleDisplay: ui.TitleDisplay.large,
      subtitle: Text(l10n.obPlaceBody),
      trailing: count,
      bottom: _StepDock(
        label: l10n.obContinue,
        disabled: settings.place == null,
        onClick: onContinue,
      ),
      child: PlaceSearch(selected: settings.place, onPick: settings.setPlace),
    );
  }
}

class _AccountStep extends StatelessWidget {
  const _AccountStep({
    required this.count,
    required this.signingIn,
    required this.failed,
    required this.onSignIn,
    required this.onSkip,
    required this.onContinue,
    super.key,
  });

  final Widget count;
  final bool signingIn;
  final bool failed;
  final VoidCallback onSignIn;
  final VoidCallback onSkip;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.type;
    final c = context.colors;
    final profile = context.services.settings.profile;

    return MuslimnPage(
      title: l10n.obSignInTitle,
      titleDisplay: ui.TitleDisplay.large,
      subtitle: Text(l10n.obSignInBody),
      trailing: count,
      bottom: profile != null
          ? _StepDock(label: l10n.obContinue, onClick: onContinue)
          : _StepDock(
              label: l10n.signInWithFeeef,
              loading: signingIn,
              onClick: onSignIn,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          ui.ListSection(
            label: l10n.obSignInTitle,
            children: [
              ui.ListRow(
                leading: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: const CircleBorder(),
                    color: c.primary.withValues(alpha: 0.30),
                  ),
                  child: const SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(child: Icon(DeenIcons.user, size: 24)),
                  ),
                ),
                title: Text(
                  profile == null
                      ? l10n.notSignedIn
                      : l10n.welcomeUser(profile.display),
                ),
                subtitle: Text(profile?.email ?? l10n.accountHint),
                subtitleWrap: true,
              ),
            ],
          ),
          if (failed)
            Text(
              l10n.signInFailed,
              textAlign: TextAlign.center,
              style: type.bodySmall.copyWith(color: c.danger),
            ),
          if (profile == null)
            ui.Button(
              variant: ui.ButtonVariant.text,
              controlSize: ui.ControlSize.large,
              onClick: onSkip,
              children: [Text(l10n.continueWithout)],
            ),
        ],
      ),
    );
  }
}

class _Ready extends StatelessWidget {
  const _Ready({required this.count, required this.onOpen, super.key});

  final Widget count;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.type;
    final c = context.colors;

    return MuslimnPage(
      title: l10n.obReadyTitle,
      titleDisplay: ui.TitleDisplay.large,
      subtitle: Text(l10n.obReadyBody),
      trailing: count,
      bottom: _StepDock(label: l10n.obOpenApp, onClick: onOpen),
      child: _Centered(
        reserved: 260,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 22,
          children: [
            const MuslimnEmblem(size: 180),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Icon(DeenIcons.checkCircle, size: Metrics.icon, color: c.focus),
                Text(
                  l10n.verifiedPack,
                  style: type.caption.copyWith(color: c.focus),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
