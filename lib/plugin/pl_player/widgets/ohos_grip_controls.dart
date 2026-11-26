import 'dart:async';

import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum _HoldingHand { left, right }

/// Places player shortcuts next to the hand reported by HarmonyOS.
class OhosGripControls extends StatefulWidget {
  const OhosGripControls({
    required this.child,
    required this.visible,
    super.key,
  });

  final Widget child;
  final bool visible;

  @override
  State<OhosGripControls> createState() => _OhosGripControlsState();
}

class _OhosGripControlsState extends State<OhosGripControls>
    with WidgetsBindingObserver {
  static final _events = const EventChannel(
    'piliplus/holding_hand',
  ).receiveBroadcastStream();
  StreamSubscription<dynamic>? _subscription;
  StreamSubscription<dynamic>? _settingsSubscription;
  Timer? _settleTimer;
  _HoldingHand? _hand;
  _HoldingHand? _pendingHand;
  bool _foreground = true;
  bool _routeActive = true;
  bool _unavailable = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _settingsSubscription = GStorage.setting
        .watch(key: SettingBoxKey.ohosSmartGrip)
        .listen((_) => _syncSubscription());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeActive =
        (ModalRoute.isCurrentOf(context) ?? true) &&
        TickerMode.valuesOf(context).enabled;
    _syncSubscription();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncSubscription();
  }

  void _syncSubscription() {
    if (!_foreground || !_routeActive || !Pref.ohosSmartGrip) {
      _stopListening();
      _unavailable = false;
      return;
    }
    if (_subscription != null || _unavailable) return;
    final generation = ++_generation;
    _subscription = _events.listen(
      (event) {
        if (mounted && generation == _generation) _onHandChanged(event);
      },
      onError: (Object error) {
        if (!mounted || generation != _generation) return;
        debugPrint('HarmonyOS holding hand unavailable: $error');
        _unavailable = true;
        _stopListening();
      },
      onDone: () {
        if (!mounted || generation != _generation) return;
        _unavailable = true;
        _stopListening();
      },
    );
  }

  void _onHandChanged(dynamic event) {
    final hand = event is int
        ? switch (event) {
            1 => _HoldingHand.left,
            2 => _HoldingHand.right,
            _ => null,
          }
        : null;
    if (_pendingHand == hand) return;
    _pendingHand = hand;
    _settleTimer?.cancel();
    // Allow brief transitions between hands without moving the buttons twice.
    _settleTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted && _hand != hand) setState(() => _hand = hand);
    });
  }

  void _stopListening() {
    ++_generation;
    _subscription?.cancel();
    _subscription = null;
    _settleTimer?.cancel();
    _pendingHand = null;
    if (_hand != null && mounted) setState(() => _hand = null);
  }

  @override
  void dispose() {
    ++_generation;
    _subscription?.cancel();
    _settingsSubscription?.cancel();
    _settleTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hand = _hand;
    if (hand == null || !widget.visible) return const SizedBox.shrink();
    final left = hand == _HoldingHand.left;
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
                  widget.child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
