import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../data/models/quick_tech_qr_record.dart';

class StyledQr extends StatelessWidget {
  const StyledQr({super.key, required this.data, required this.style, this.size = 200});

  final String data;
  final QrStyle style;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fg = style.fgColor;
    final eyeShape = style.dots == DotStyle.square ? QrEyeShape.square : QrEyeShape.circle;
    final moduleShape = style.dots == DotStyle.dots ? QrDataModuleShape.circle : QrDataModuleShape.square;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          QrImageView(
            data: data.isEmpty ? ' ' : data,
            version: QrVersions.auto,
            size: size,
            padding: EdgeInsets.zero,
            backgroundColor: style.bgColor,
            errorCorrectionLevel: QrErrorCorrectLevel.H,
            eyeStyle: QrEyeStyle(eyeShape: eyeShape, color: fg),
            dataModuleStyle: QrDataModuleStyle(dataModuleShape: moduleShape, color: fg),
            errorStateBuilder: (_, _) => const Center(
              child: Text('Content too long for a QR code', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.red)),
            ),
          ),
          if (style.logo != CenterLogo.none) _LogoBadge(logo: style.logo, size: size * 0.22, bg: style.bgColor),
        ],
      ),
    );
  }
}

class _LogoBadge extends StatelessWidget {
  const _LogoBadge({required this.logo, required this.size, required this.bg});
  final CenterLogo logo;
  final double size;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (logo) {
      CenterLogo.qr => (Icons.qr_code_2_rounded, const Color(0xFF10B981)),
      CenterLogo.wifi => (Icons.wifi, const Color(0xFF4F46E5)),
      CenterLogo.link => (Icons.link, const Color(0xFF0EA5E9)),
      CenterLogo.contact => (Icons.person, const Color(0xFF8B5CF6)),
      CenterLogo.none => (Icons.circle, Colors.transparent),
    };
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.28)),
      child: Container(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * 0.24)),
        child: Icon(icon, color: Colors.white, size: size * 0.6),
      ),
    );
  }
}
