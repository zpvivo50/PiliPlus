import 'dart:async';

import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Uses the system navigation material and handedness policy on HarmonyOS.
class OhosNavigationBar extends StatefulWidget {
  const OhosNavigationBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.fallback,
    required this.active,
    this.dynamicBadge = '',
    super.key,
  });

  final List<NavigationBarType> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget fallback;
  final bool active;
  final String dynamicBadge;

  @override
  State<OhosNavigationBar> createState() => _OhosNavigationBarState();
}

class _OhosNavigationBarState extends State<OhosNavigationBar>
    with WidgetsBindingObserver {
  static const _features = MethodChannel('piliplus/ohos_features');
  MethodChannel? _viewChannel;
  StreamSubscription<dynamic>? _settingsSubscription;
  bool _supported = false;
  bool _foreground = true;

  bool get _enabled => Pref.ohosImmersiveMaterial || Pref.ohosSmartGrip;

  void _releaseChannel() {
    _viewChannel?.setMethodCallHandler(null);
    _viewChannel = null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _settingsSubscription = GStorage.setting.watch().listen((event) {
      if (event.key == SettingBoxKey.ohosImmersiveMaterial ||
          event.key == SettingBoxKey.ohosSmartGrip) {
        if (!_enabled) _releaseChannel();
        if (mounted) setState(() {});
        _sync();
      }
    });
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      final supported = await _features
          .invokeMethod<bool>('prepareNavigation')
          .timeout(const Duration(seconds: 5));
      if (mounted) setState(() => _supported = supported == true);
    } on Exception catch (error) {
      debugPrint('HarmonyOS navigation unavailable: $error');
    }
  }

  Map<String, Object> get _configuration {
    final colors = Theme.of(context).colorScheme;
    return {
      'selectedIndex': widget.selectedIndex,
      'immersive': Pref.ohosImmersiveMaterial,
      'smartGrip': Pref.ohosSmartGrip,
      'active': widget.active && _foreground,
      'dark': colors.brightness == Brightness.dark,
      'primary': colors.primary.toARGB32(),
      'foreground': colors.onSurfaceVariant.toARGB32(),
      'bottomPadding': MediaQuery.viewPaddingOf(context).bottom,
      'dynamicBadge': widget.dynamicBadge,
    };
  }

  Future<void> _sync() async {
    final channel = _viewChannel;
    if (!mounted || channel == null) return;
    try {
      await channel.invokeMethod<void>('configure', _configuration);
    } on Exception catch (error) {
      debugPrint('HarmonyOS navigation update failed: $error');
      if (mounted && identical(channel, _viewChannel)) {
        _releaseChannel();
        setState(() => _supported = false);
      }
    }
  }

  void _onCreated(int id) {
    if (!mounted || !_enabled) return;
    _releaseChannel();
    final channel = MethodChannel('piliplus/ohos_navigation/$id');
    _viewChannel = channel;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'select') {
        final index = call.arguments;
        if (mounted &&
            widget.active &&
            _foreground &&
            index is int &&
            index >= 0 &&
            index < widget.destinations.length) {
          widget.onSelected(index);
        }
      }
    });
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant OhosNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void dispose() {
    _settingsSubscription?.cancel();
    _releaseChannel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported || !_enabled) {
      return widget.fallback;
    }
    return SizedBox(
      width: double.infinity,
      height: 80 + MediaQuery.viewPaddingOf(context).bottom,
      child: PlatformViewLink(
        viewType: 'piliplus/ohos_navigation',
        surfaceFactory: (context, controller) => OhosViewSurface(
          controller: controller as OhosViewController,
          hitTestBehavior: PlatformViewHitTestBehavior.opaque,
          gestureRecognizers: const {},
        ),
        onCreatePlatformView: (params) {
          // Native composition lets the system material sample Flutter content.
          return PlatformViewsService.initExpensiveOhosView(
              id: params.id,
              viewType: params.viewType,
              layoutDirection: Directionality.of(context),
              creationParamsCodec: const StandardMessageCodec(),
              creationParams: {
                ..._configuration,
                'destinations': widget.destinations
                    .map((item) => item.name)
                    .toList(),
              },
              onFocus: () => params.onFocusChanged(true),
            )
            ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
            ..addOnPlatformViewCreatedListener(_onCreated)
            ..create();
        },
      ),
    );
  }
}
