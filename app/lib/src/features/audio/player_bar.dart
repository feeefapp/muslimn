import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';
import 'package:muslimn_design/muslimn_design.dart';

import '../../app/services.dart';
import '../../audio/audio_controller.dart';
import '../../audio/reciters.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

extension ReciterNames on BuildContext {
  /// The reciter's name in the app's language.
  String reciterName(Reciter r) => muslimn.lang.isArabic ? r.nameAr : r.nameEn;
}

const _speeds = [0.75, 1.0, 1.25, 1.5];

/// The strip that floats over the reader while a recitation is loaded: previous, play or pause,
/// next, what is playing, repeat and speed.
class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = context.services.audio;
    return ListenableBuilder(
      listenable: audio,
      builder: (context, _) {
        if (!audio.active) return const SizedBox.shrink();
        final l10n = context.l10n;
        final c = context.colors;
        final type = context.type;
        final muslimn = context.muslimn;
        final settings = context.services.settings;
        final quran = context.services.quran;
        final surah = quran.surah(audio.surah!);
        final reciter = audio.reciter;
        final repeat = settings.repeat;
        final speed = settings.speed;
        final subtitle = audio.error != null
            ? l10n.audioOffline
            : '${context.surahName(surah)} ${muslimn.number(audio.ayah ?? 1)}';
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: c.soft,
              shape: ui.SuperellipseBorder(
                radius: 22,
                side: BorderSide(color: c.line),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                spacing: 2,
                children: [
                  ui.IconButton(
                    variant: ui.ButtonVariant.text,
                    ariaLabel: l10n.audioPrevious,
                    icon: const Icon(DeenIcons.skipBack),
                    onClick: audio.previous,
                  ),
                  ui.IconButton(
                    variant: ui.ButtonVariant.filled,
                    ariaLabel: audio.playing ? l10n.audioPause : l10n.audioListen,
                    icon: Icon(audio.playing ? DeenIcons.pause : DeenIcons.play),
                    onClick: audio.toggle,
                  ),
                  ui.IconButton(
                    variant: ui.ButtonVariant.text,
                    ariaLabel: l10n.audioNext,
                    icon: const Icon(DeenIcons.skipForward),
                    onClick: audio.next,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showReciterSheet(context),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.reciterName(reciter),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.label,
                          ),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: type.caption.copyWith(
                              color: audio.error != null ? c.warn : c.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  ui.IconButton(
                    variant: repeat == 0
                        ? ui.ButtonVariant.text
                        : ui.ButtonVariant.tonal,
                    ariaLabel: switch (repeat) {
                      1 => l10n.audioRepeatAyah,
                      2 => l10n.audioRepeatSurah,
                      _ => l10n.audioRepeatOff,
                    },
                    icon: const Icon(DeenIcons.repeat),
                    onClick: () => audio.setRepeat((repeat + 1) % 3),
                  ),
                  ui.Button(
                    variant: ui.ButtonVariant.text,
                    controlSize: ui.ControlSize.small,
                    onClick: () => audio.setSpeed(
                      _speeds[(_speeds.indexOf(speed) + 1) % _speeds.length],
                    ),
                    children: [Text(muslimn.digits('${speed}x'))],
                  ),
                  ui.IconButton(
                    variant: ui.ButtonVariant.text,
                    ariaLabel: l10n.audioStop,
                    icon: const Icon(DeenIcons.x),
                    onClick: audio.stop,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The list of reciters; choosing one switches playback in place.
Future<void> showReciterSheet(BuildContext context) => ui.showSheet<void>(
  context,
  builder: (_) => ui.Sheet(
    label: context.l10n.audioReciter,
    title: Text(context.l10n.audioReciter),
    child: const ReciterChoices(),
  ),
);

class _ReciterNote extends StatelessWidget {
  const _ReciterNote();

  @override
  Widget build(BuildContext context) {
    final settings = context.services.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final warsh = reciterById(settings.reciter).riwaya == Riwaya.warsh;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            warsh
                ? '${context.l10n.audioCredit}\n${context.l10n.warshNote}'
                : context.l10n.audioCredit,
            style: context.type.caption.copyWith(color: context.colors.muted),
          ),
        );
      },
    );
  }
}

class ReciterChoices extends StatelessWidget {
  const ReciterChoices({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = context.services.audio;
    final settings = context.services.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => ui.ListSection(
        footer: const _ReciterNote(),
        children: [
          for (final r in reciters)
            ui.ListRow(
              title: Text(context.reciterName(r)),
              subtitle: Text(
                '${r.style} · ${r.riwaya == Riwaya.warsh ? 'Warsh' : 'Hafs'}',
              ),
              trailing: settings.reciter == r.id
                  ? const Icon(DeenIcons.check)
                  : null,
              onClick: () => audio.setReciter(r.id),
            ),
        ],
      ),
    );
  }
}

/// Starts or toggles the recitation of [surah] from [ayah]; used by the reader and the ayah sheet.
Future<void> playAyah(BuildContext context, int surah, int ayah) =>
    context.services.audio.play(surah, ayah);

String formatBytes(int bytes) => bytes < 1024 * 1024
    ? '${(bytes / 1024).round()} KB'
    : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

/// Downloaded recitations: per surah download and removal, and what they cost.
class AudioStorageScreen extends StatelessWidget {
  const AudioStorageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = context.services.audio;
    final l10n = context.l10n;
    final quran = context.services.quran;
    final muslimn = context.muslimn;
    return MuslimnPage(
      title: l10n.audioStorage,
      child: ListenableBuilder(
        listenable: audio,
        builder: (context, _) {
          final reciter = audio.reciter;
          final progress = audio.downloading;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              ui.ListSection(
                children: [
                  ui.ListRow(
                    leading: const Icon(DeenIcons.headphones),
                    title: Text(context.reciterName(reciter)),
                    subtitle: Text(
                      muslimn.digits(l10n.audioUsed(formatBytes(audio.usedBytes()))),
                    ),
                    chevron: true,
                    onClick: () => showReciterSheet(context),
                  ),
                ],
              ),
              ui.ListSection(
                children: [
                  for (var n = 1; n <= 114; n++)
                    _row(context, audio, quran.surah(n), progress[n]),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(
    BuildContext context,
    AudioController audio,
    dynamic surah,
    double? progress,
  ) {
    final l10n = context.l10n;
    final id = surah.id as int;
    final done = audio.isDownloaded(id);
    return ui.ListRow(
      title: Text('${context.muslimn.number(id)}  ${context.surahName(surah)}'),
      subtitle: done ? Text(l10n.audioDownloaded) : null,
      trailing: progress != null
          ? Text(context.muslimn.digits('${(progress * 100).round()}%'))
          : Icon(done ? DeenIcons.trash : DeenIcons.download),
      onClick: progress != null
          ? () => audio.cancelDownload(id)
          : done
          ? () => audio.remove(id)
          : () => audio.download(id),
    );
  }
}
