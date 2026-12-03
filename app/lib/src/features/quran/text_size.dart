import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../ui/format.dart';
import '../../ui/theme.dart';

/// Quran text size: minus, four steps, plus, and a live sample in the reader's own font.
class TextSizePanel extends StatelessWidget {
  const TextSizePanel({required this.sample, this.title = false, super.key});

  final String sample;

  /// Whether to show the "Text size" heading above the controls.
  final bool title;

  @override
  Widget build(BuildContext context) {
    final settings = context.services.settings;
    final c = context.colors;
    final type = context.type;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final step = settings.quranSize;
        final style = type.quran(step, c.ink);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title) ...[
              Text(context.l10n.textSize, style: type.title),
              const SizedBox(height: 14),
            ],
            Row(
              spacing: 8,
              children: [
                ui.IconButton(
                  ariaLabel: '−',
                  variant: ui.ButtonVariant.tonal,
                  icon: const Icon(DeenIcons.minus),
                  disabled: step == 0,
                  onClick: () => settings.setQuranSize(step - 1),
                ),
                Expanded(
                  child: ui.SegmentedControl<int>(
                    label: context.l10n.textSize,
                    equalWidth: true,
                    value: step,
                    onChange: settings.setQuranSize,
                    options: [
                      for (var i = 0; i < 4; i++)
                        ui.SegmentOption<int>(
                          value: i,
                          label: context.muslimn.number(
                            const [24, 28, 34, 40][i],
                          ),
                        ),
                    ],
                  ),
                ),
                ui.IconButton(
                  ariaLabel: '+',
                  variant: ui.ButtonVariant.tonal,
                  icon: const Icon(DeenIcons.plus),
                  disabled: step == 3,
                  onClick: () => settings.setQuranSize(step + 1),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DecoratedBox(
              decoration: ShapeDecoration(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                color: c.soft,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    sample,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: style,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
