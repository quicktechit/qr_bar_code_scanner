import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme/quick_tech_app_theme.dart';
import '../../core/utils/quick_tech_actions.dart';
import '../../core/utils/quick_tech_qr_parser.dart';
import '../../data/local/quick_tech_local_store.dart';
import '../../data/models/quick_tech_qr_record.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../providers/quick_tech_history_provider.dart';
import '../../providers/quick_tech_settings_provider.dart';
import '../../widgets/quick_tech_common.dart';
import '../premium/quick_tech_premium_sheet.dart';
import 'quick_tech_scan_result_sheet.dart';

/// Human label for 1-D / non-QR symbologies. Returns null for QR codes.
String? _barcodeLabel(BarcodeFormat f) {
  switch (f) {
    case BarcodeFormat.qrCode:
      return null;
    case BarcodeFormat.ean13:
      return 'EAN-13';
    case BarcodeFormat.ean8:
      return 'EAN-8';
    case BarcodeFormat.upcA:
      return 'UPC-A';
    case BarcodeFormat.upcE:
      return 'UPC-E';
    case BarcodeFormat.code128:
      return 'Code 128';
    case BarcodeFormat.code39:
      return 'Code 39';
    case BarcodeFormat.code93:
      return 'Code 93';
    case BarcodeFormat.codabar:
      return 'Codabar';
    case BarcodeFormat.itf14:
      return 'ITF';
    case BarcodeFormat.dataMatrix:
      return 'Data Matrix';
    case BarcodeFormat.pdf417:
      return 'PDF417';
    case BarcodeFormat.aztec:
      return 'Aztec';
    default:
      return 'Barcode';
  }
}

class ScanScreen extends HookConsumerWidget {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);

    final controller = useMemoized(
      () => MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        facing: CameraFacing.back,
      ),
      const [],
    );
    useEffect(() => controller.dispose, [controller]);

    final torchOn = useState(false);
    final paused = useState(false);
    final busy = useRef(false);

    final laser = useAnimationController(duration: const Duration(milliseconds: 2200));
    useEffect(() {
      laser.repeat(reverse: true);
      return null;
    }, [laser]);

    useEffect(() {
      final settings = ref.read(settingsProvider);
      final history = ref.read(historyProvider);
      final totalCount = history.scanned.length + history.generated.length;
      if (!settings.isPro && totalCount >= settings.freeMaxScans) {
        Future.microtask(() async {
          ref.read(navProvider.notifier).state = AppTab.home;
          if (context.mounted) {
            showToast(
              context,
              'Free limit of ${settings.freeMaxScans} scans reached. Upgrade to Pro for unlimited scans!',
              type: ToastType.error,
            );
            await showPremiumSheet(context, ref);
          }
        });
      }
      return null;
    }, const []);

    Future<void> handle(String raw, String? fmt, ScanSource source) async {
      if (busy.value) return;
      busy.value = true;

      final settings = ref.read(settingsProvider);
      final history = ref.read(historyProvider);
      final rawContent = raw.trim();
      final isAlreadyInHistory = history.scanned.any((item) => item.content == rawContent);
      final totalCount = history.scanned.length + history.generated.length;

      if (!settings.isPro && !isAlreadyInHistory && totalCount >= settings.freeMaxScans) {
        try {
          await controller.stop();
        } catch (_) {}
        busy.value = false;
        if (context.mounted) {
          ref.read(navProvider.notifier).state = AppTab.home;
          showToast(
            context,
            'Free limit of ${settings.freeMaxScans} scans reached. Upgrade to Pro for unlimited scans!',
            type: ToastType.error,
          );
          await showPremiumSheet(context, ref);
        }
        return;
      }

      final record = QrParser.parse(raw, barcodeFormat: fmt, source: source);
      scanFeedback(ref.read(settingsProvider));
      await ref.read(historyProvider.notifier).add(Bucket.scanned, record);
      ref.read(analyticsProvider).scanSuccess(type: record.type.name, source: source.name);

      try {
        await controller.stop();
      } catch (_) {}

      if (context.mounted) await showScanResultSheet(context, record);
      busy.value = false;

      // Resume the camera unless the user paused or left the tab.
      if (context.mounted && !paused.value) {
        try {
          await controller.start();
        } catch (_) {}
      }
    }

    Future<void> pickFromGallery() async {
      if (busy.value) return;
      busy.value = true;

      final settings = ref.read(settingsProvider);
      final history = ref.read(historyProvider);
      final totalCount = history.scanned.length + history.generated.length;

      if (!settings.isPro && totalCount >= settings.freeMaxScans) {
        try {
          await controller.stop();
        } catch (_) {}
        busy.value = false;
        if (context.mounted) {
          ref.read(navProvider.notifier).state = AppTab.home;
          showToast(
            context,
            'Free limit of ${settings.freeMaxScans} scans reached. Upgrade to Pro for unlimited scans!',
            type: ToastType.error,
          );
          await showPremiumSheet(context, ref);
        }
        return;
      }

      try {
        final picker = ImagePicker();
        final file = await picker.pickImage(source: ImageSource.gallery);
        if (file == null) {
          busy.value = false;
          return;
        }

        final capture = await controller.analyzeImage(file.path);
        final hit = capture?.barcodes.where((b) => (b.rawValue ?? '').isNotEmpty).firstOrNull;

        if (hit == null) {
          ref.read(analyticsProvider).scanFailed(source: 'gallery');
          if (context.mounted) {
            showToast(context, s.t('unreadable'), type: ToastType.error);
          }
          busy.value = false;
          return;
        }

        busy.value = false;
        await handle(hit.rawValue!, _barcodeLabel(hit.format), ScanSource.gallery);
      } catch (e, st) {
        debugPrint('Gallery picking error: $e\n$st');
        if (context.mounted) {
          showToast(context, s.t('unreadable'), type: ToastType.error);
        }
        busy.value = false;
      }
    }

    Future<void> togglePause() async {
      paused.value = !paused.value;
      try {
        paused.value ? await controller.stop() : await controller.start();
      } catch (_) {}
    }

    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ---------- Live camera ----------
          MobileScanner(
            controller: controller,
            onDetect: (capture) {
              if (paused.value || busy.value) return;
              for (final b in capture.barcodes) {
                final raw = b.rawValue;
                if (raw != null && raw.isNotEmpty) {
                  handle(raw, _barcodeLabel(b.format), ScanSource.camera);
                  break;
                }
              }
            },
          ),

          // Camera error / permission denied
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: controller,
            builder: (_, state, _) => state.error == null
                ? const SizedBox.shrink()
                : Container(
                    color: const Color(0xFF020617),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(32),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.no_photography_outlined, color: Colors.white54, size: 44),
                        SizedBox(height: 12),
                        Text(
                          'Camera unavailable.\nAllow camera permission in system settings, or scan from Gallery.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
          ),

          // Dim vignette + torch glow
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.1),
                  radius: 0.95,
                  colors: [
                    torchOn.value ? const Color(0xFFFEF08A).withValues(alpha: 0.18) : Colors.transparent,
                    Colors.black.withValues(alpha: 0.62),
                  ],
                  stops: const [0.45, 1],
                ),
              ),
            ),
          ),

          // ---------- Frame + laser + hint ----------
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 250,
                  height: 250,
                  child: Stack(
                    children: [
                      Positioned.fill(child: CustomPaint(painter: _BracketPainter())),
                      AnimatedBuilder(
                        animation: laser,
                        builder: (_, _) => Positioned(
                          left: 14,
                          right: 14,
                          top: 12 + laser.value * 224,
                          child: Opacity(
                            opacity: paused.value ? 0.3 : 1,
                            child: Container(
                              height: 2,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [Colors.transparent, AppColors.emerald, Colors.transparent]),
                                boxShadow: [BoxShadow(color: AppColors.emerald.withValues(alpha: 0.8), blurRadius: 12)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: paused.value ? AppColors.amber : AppColors.emerald,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        paused.value ? s.t('scanner_paused') : s.t('scanner_title'),
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ---------- Bottom controls (elevated above bottom navigation dock) ----------
          Positioned(
            left: 0,
            right: 0,
            bottom: 120 + MediaQuery.paddingOf(context).bottom,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ControlButton(
                  active: torchOn.value,
                  icon: torchOn.value ? Icons.flashlight_on : Icons.flashlight_off,
                  label: torchOn.value ? 'ON' : s.t('flash'),
                  onTap: () async {
                    try {
                      await controller.toggleTorch();
                      torchOn.value = !torchOn.value;
                    } catch (_) {}
                  },
                ),
                _ControlButton(
                  icon: Icons.photo_library_outlined,
                  label: s.t('gallery'),
                  primary: true,
                  onTap: pickFromGallery,
                ),
                _ControlButton(
                  active: paused.value,
                  icon: paused.value ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  onTap: togglePause,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.onTap,
    this.label,
    this.active = false,
    this.primary = false,
  });

  final IconData icon;
  final String? label;
  final bool active;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = active ? const Color(0xFFFCD34D) : Colors.white;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          padding: EdgeInsets.symmetric(
            horizontal: primary ? 22 : 14,
            vertical: primary ? 12 : 10,
          ),
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFFFBBF24).withValues(alpha: 0.3)
                : primary
                    ? AppColors.emerald.withValues(alpha: 0.35)
                    : Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: active
                  ? const Color(0xFFFBBF24).withValues(alpha: 0.7)
                  : primary
                      ? AppColors.emerald.withValues(alpha: 0.8)
                      : Colors.white24,
              width: primary ? 1.5 : 1.0,
            ),
            boxShadow: primary
                ? [
                    BoxShadow(
                      color: AppColors.emerald.withValues(alpha: 0.3),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: primary ? 20 : 18, color: fg),
              if (label != null) ...[
                const SizedBox(width: 8),
                Text(
                  label!,
                  style: TextStyle(
                    color: fg,
                    fontSize: primary ? 13 : 12,
                    fontWeight: primary ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Four rounded corner brackets (emerald on top, indigo on bottom).
class _BracketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const len = 38.0;
    const r = 22.0;
    final top = Paint()
      ..color = AppColors.emerald
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final bottom = Paint()
      ..color = const Color(0xFF818CF8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final w = size.width, h = size.height;

    Path corner(double x, double y, double dx, double dy) => Path()
      ..moveTo(x + dx * len, y)
      ..lineTo(x + dx * r, y)
      ..quadraticBezierTo(x, y, x, y + dy * r)
      ..lineTo(x, y + dy * len);

    canvas.drawPath(corner(0, 0, 1, 1), top);
    canvas.drawPath(corner(w, 0, -1, 1), top);
    canvas.drawPath(corner(0, h, 1, -1), bottom);
    canvas.drawPath(corner(w, h, -1, -1), bottom);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
