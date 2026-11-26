import 'package:PiliPlus/models/common/dynamic/up_panel_position.dart';
import 'package:material_ui/material_ui.dart';

class UpPanelLayout extends StatelessWidget {
  const UpPanelLayout({
    required this.position,
    required this.panel,
    required this.content,
    super.key,
  });

  final UpPanelPosition position;
  final Widget panel;
  final Widget content;

  @override
  Widget build(BuildContext context) => switch (position) {
    UpPanelPosition.top => Column(
      children: [
        panel,
        Expanded(child: content),
      ],
    ),
    UpPanelPosition.leftFixed || UpPanelPosition.rightFixed => Row(
      // Keep element order stable so changing sides preserves both scroll views.
      textDirection: position == UpPanelPosition.rightFixed
          ? TextDirection.rtl
          : TextDirection.ltr,
      children: [
        panel,
        Expanded(child: content),
      ],
    ),
    _ => content,
  };
}
