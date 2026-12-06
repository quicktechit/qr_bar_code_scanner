import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:gal/gal.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/quick_tech_app_theme.dart';
import '../../data/models/quick_tech_qr_record.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../providers/quick_tech_history_provider.dart';
import '../../providers/quick_tech_qr_style_provider.dart';
import '../../providers/quick_tech_settings_provider.dart';
import '../../widgets/quick_tech_common.dart';
import '../../widgets/quick_tech_styled_qr.dart';
import '../premium/quick_tech_premium_sheet.dart';

const _fgSwatches = [
  0xFF0F172A,
  0xFF10B981,
  0xFF4F46E5,
  0xFFE11D48,
  0xFFD97706,
  0xFF7C3AED,
];
const _bgSwatches = [
  0xFFFFFFFF,
  0xFFF8FAFC,
  0xFFECFDF5,
  0xFFEEF2FF,
  0xFFFEF3C7,
  0xFF0F172A,
];

/// Step 3 of Create: live preview + customizer + export. Also reused from History.
class QrPreviewScreen extends HookConsumerWidget {
  const QrPreviewScreen({super.key, required this.recordId});

  final String recordId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isPro = ref.watch(settingsProvider.select((x) => x.isPro));
    final style = ref.watch(qrStyleProvider);
    final lowContrast = ref.watch(lowContrastProvider);
    final record = ref.watch(
      historyProvider.select(
        (h) => h.generated.where((r) => r.id == recordId).firstOrNull,
      ),
    );
    final captureKey = useMemoized(() => GlobalKey());
    final busy = useState(false);

    // Persist style edits onto the saved record.
    ref.listen<QrStyle>(qrStyleProvider, (_, next) {
      ref.read(historyProvider.notifier).updateStyle(recordId, next);
    });

    if (record == null) {
      return Scaffold(body: Center(child: Text(s.t('empty_history'))));
    }

    Future<Uint8List?> capture() async {
      final boundary =
          captureKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final ratio = style.res / boundary.size.width;
      final image = await boundary.toImage(pixelRatio: ratio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    }

    Future<void> save() async {
      busy.value = true;
      try {
        final bytes = await capture();
        if (bytes == null) throw Exception('capture failed');
        if (!await Gal.hasPermission(toAlbum: true)) {
          await Gal.requestPermission(toAlbum: true);
        }
        await Gal.putImageBytes(bytes, album: 'Quick QR');
        ref
            .read(analyticsProvider)
            .qrExported(resolution: style.res, action: 'save');
        if (context.mounted) showToast(context, 'Saved PNG (${style.res}px)');
      } catch (_) {
        if (context.mounted) {
          showToast(context, 'Could not save image', type: ToastType.error);
        }
      } finally {
        busy.value = false;
      }
    }

    Future<void> share() async {
      busy.value = true;
      try {
        final bytes = await capture();
        if (bytes == null) throw Exception('capture failed');
        final dir = await getTemporaryDirectory();
        final file = File(
          '${dir.path}/quick-qr-${DateTime.now().millisecondsSinceEpoch}.png',
        );
        await file.writeAsBytes(bytes);
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], text: record.title),
        );
        ref
            .read(analyticsProvider)
            .qrExported(resolution: style.res, action: 'share');
      } catch (_) {
        if (context.mounted) {
          showToast(context, 'Could not share image', type: ToastType.error);
        }
      } finally {
        busy.value = false;
      }
    }

    Widget swatchRow(
      List<int> colors,
      int selected,
      ValueChanged<int> onPick,
    ) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in colors)
          GestureDetector(
            onTap: () => onPick(c),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: Color(c),
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected == c
                      ? AppColors.emerald
                      : context.borderColor,
                  width: selected == c ? 3 : 1.5,
                ),
              ),
            ),
          ),
      ],
    );

    Widget segmented<T>(
      List<T> values,
      T selected,
      String Function(T) label,
      ValueChanged<T> onPick, {
      Color active = AppColors.emerald,
    }) => Row(
      children: [
        for (final v in values)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: GestureDetector(
                onTap: () => onPick(v),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected == v
                        ? active.withValues(alpha: 0.15)
                        : context.chipColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected == v ? active : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    label(v),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected == v ? active : context.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    Widget label(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        t,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: context.muted,
        ),
      ),
    );

    final notifier = ref.read(qrStyleProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          children: [
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.t('customize_qr'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: notifier.reset,
                  child: Text(s.t('reset_default')),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // ---------- Live preview (also the export surface) ----------
            AppCard(
              radius: 28,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  RepaintBoundary(
                    key: captureKey,
                    child: Container(
                      padding: const EdgeInsets.all(16), // quiet zone
                      color: style.bgColor,
                      child: StyledQr(
                        data: record.content,
                        style: style,
                        size: 200,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    record.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (lowContrast) ...[
                    const SizedBox(height: 8),
                    _Warn(
                      icon: Icons.warning_amber_rounded,
                      color: AppColors.rose,
                      text: s.t('low_contrast_warn'),
                    ),
                  ],
                  if (style.logo != CenterLogo.none) ...[
                    const SizedBox(height: 8),
                    _Warn(
                      icon: Icons.info_outline,
                      color: AppColors.amber,
                      text: s.t('logo_warn'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ---------- Controls ----------
            AppCard(
              radius: 24,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            label(s.t('fg_color')),
                            swatchRow(_fgSwatches, style.fg, notifier.setFg),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            label(s.t('bg_color')),
                            swatchRow(_bgSwatches, style.bg, notifier.setBg),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  label(s.t('dot_style')),
                  segmented<DotStyle>(
                    DotStyle.values,
                    style.dots,
                    (d) => d.name,
                    notifier.setDots,
                  ),
                  const SizedBox(height: 16),
                  label(s.t('center_logo')),
                  segmented<CenterLogo>(
                    CenterLogo.values,
                    style.logo,
                    (l) => l.name,
                    notifier.setLogo,
                    active: AppColors.indigo,
                  ),
                  const SizedBox(height: 16),
                  label(s.t('export_res')),
                  segmented<int>(
                    const [512, 1024, 2048],
                    style.res,
                    (r) => r == 2048 && !isPro ? '2048px 👑' : '${r}px',
                    (r) {
                      if (r == 2048 && !isPro) {
                        showPremiumSheet(context, ref);
                        return;
                      }
                      notifier.setRes(r);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ---------- Save & Share ----------
            Row(
              children: [
                Expanded(
                  child: GradientButton(
                    label: s.t('save_png'),
                    icon: Icons.download_rounded,
                    onPressed: busy.value ? null : save,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SoftButton(
                    label: s.t('share'),
                    icon: Icons.share_rounded,
                    onPressed: busy.value ? null : share,
                    color: context.cardColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Warn extends StatelessWidget {
  const _Warn({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha:0.3)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );
}
