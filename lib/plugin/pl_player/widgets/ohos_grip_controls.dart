import 'package:PiliPlus/common/widgets/ohos_holding_hand_builder.dart';
import 'package:material_ui/material_ui.dart';

/// Places player shortcuts next to the hand reported by HarmonyOS.
class OhosGripControls extends StatelessWidget {
  const OhosGripControls({
    required this.child,
    required this.visible,
    super.key,
  });

  final Widget child;
  final bool visible;

  @override
  Widget build(BuildContext context) => OhosHoldingHandBuilder(
    builder: (context, hand) => _buildShortcuts(hand),
  );

  Widget _buildShortcuts(OhosHoldingHand? hand) {
    if (hand == null || !visible) return const SizedBox.shrink();
    final left = hand == OhosHoldingHand.left;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedAlign(
        heightFactor: 1,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        alignment: left ? Alignment.centerLeft : Alignment.centerRight,
        child: Semantics(
          label: left ? '左手快捷操作' : '右手快捷操作',
          container: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xBB202124),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white24),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      left ? '左手' : '右手',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
