import 'dart:async';

import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum OhosHoldingHand { left, right }

/// Shares the system holding-hand stream between visible HarmonyOS surfaces.
class OhosHoldingHandBuilder extends StatefulWidget {
  const OhosHoldingHandBuilder({
    required this.builder,
    this.active = true,
    this.retainLastHand = false,
    super.key,
  });

  final Widget Function(BuildContext, OhosHoldingHand?) builder;
  final bool active;
  final bool retainLastHand;

  @override
  State<OhosHoldingHandBuilder> createState() => _OhosHoldingHandBuilderState();
}

class _OhosHoldingHandBuilderState extends State<OhosHoldingHandBuilder>
    with WidgetsBindingObserver {
  static final _events = const EventChannel(
    'piliplus/holding_hand',
  ).receiveBroadcastStream();
  StreamSubscription<dynamic>? _subscription;
  StreamSubscription<dynamic>? _settingsSubscription;
  Timer? _settleTimer;
  OhosHoldingHand? _hand;
  OhosHoldingHand? _pendingHand;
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
  void didUpdateWidget(covariant OhosHoldingHandBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSubscription();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncSubscription();
  }

  void _syncSubscription() {
    if (!widget.active ||
        !_foreground ||
        !_routeActive ||
        !Pref.ohosSmartGrip) {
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
            1 => OhosHoldingHand.left,
            2 => OhosHoldingHand.right,
            _ => null,
          }
        : null;
    if (_pendingHand == hand) return;
    _pendingHand = hand;
    _settleTimer?.cancel();
    if (hand == null && widget.retainLastHand) return;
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
  Widget build(BuildContext context) => widget.builder(context, _hand);
}
