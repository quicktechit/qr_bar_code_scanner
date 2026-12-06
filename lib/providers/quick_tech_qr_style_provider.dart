import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../core/utils/quick_tech_contrast.dart';
import '../data/models/quick_tech_qr_record.dart';

/// Live customization state for the QR currently being edited.
final qrStyleProvider = NotifierProvider<QrStyleNotifier, QrStyle>(QrStyleNotifier.new);

class QrStyleNotifier extends Notifier<QrStyle> {
  @override
  QrStyle build() => const QrStyle();

  void set(QrStyle s) => state = s;
  void setFg(int c) => state = state.copyWith(fg: c);
  void setBg(int c) => state = state.copyWith(bg: c);
  void setDots(DotStyle d) => state = state.copyWith(dots: d);
  void setLogo(CenterLogo l) => state = state.copyWith(logo: l);
  void setRes(int r) => state = state.copyWith(res: r);
  void reset() => state = const QrStyle();
}

/// True when foreground/background contrast is below the scannable threshold.
final lowContrastProvider = Provider<bool>((ref) {
  final s = ref.watch(qrStyleProvider);
  return contrastRatio(s.fgColor, s.bgColor) < 3.0;
});
