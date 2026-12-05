import 'package:material_ui/material_ui.dart';

import 'mascot.dart';

/// App 的 logo（變色龍）。舊名稱 SealLogo 保留，所有用到的地方會自動換成新 logo。
class SealLogo extends StatelessWidget {
  final double size;

  const SealLogo({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) => HualaLogo(size: size);
}
