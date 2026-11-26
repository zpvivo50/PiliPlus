import 'dart:io';

import 'package:PiliPlus/plugin/pl_player/widgets/ohos_grip_controls.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const channel = MethodChannel('piliplus/holding_hand');
  const codec = StandardMethodCodec();
  const actionsKey = ValueKey('grip-actions');
  final requests = <String>[];
  late Directory directory;
  var tapped = 0;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('pili-grip-test-');
    Hive.init(directory.path);
    GStorage.setting = await Hive.openBox('setting');
  });

  setUp(() async {
    await GStorage.setting.clear();
    requests.clear();
    tapped = 0;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    messenger.setMockMethodCallHandler(channel, (call) async {
      requests.add(call.method);
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Widget player({bool visible = true, bool ticking = true}) => TickerMode(
    enabled: ticking,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 360,
          child: OhosGripControls(
            visible: visible,
            child: Row(
              key: actionsKey,
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: '播放',
                  onPressed: () => tapped++,
                  icon: const Icon(Icons.play_arrow),
                ),
                IconButton(
                  tooltip: '弹幕',
                  onPressed: () => tapped++,
                  icon: const Icon(Icons.comment),
                ),
                IconButton(
                  tooltip: '全屏',
                  onPressed: () => tapped++,
                  icon: const Icon(Icons.fullscreen),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget app({bool visible = true, bool ticking = true}) => MaterialApp(
    home: Scaffold(
      body: player(visible: visible, ticking: ticking),
    ),
  );

  Future<void> event(WidgetTester tester, Object? value) async {
    await messenger.handlePlatformMessage(
      channel.name,
      codec.encodeSuccessEnvelope(value),
      (_) {},
    );
    await tester.pump();
  }

  Future<void> settleHand(WidgetTester tester, Object? value) async {
    await event(tester, value);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  testWidgets('shortcuts follow each hand and remain usable on both sides', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pump();
    expect(requests, ['listen']);
    expect(find.byKey(actionsKey), findsNothing);

    await settleHand(tester, 1);
    expect(find.text('左手'), findsOneWidget);
    final left = tester.getTopLeft(find.byKey(actionsKey)).dx;
    for (final tooltip in ['播放', '弹幕', '全屏']) {
      await tester.tap(find.byTooltip(tooltip));
    }

    await settleHand(tester, 2);
    expect(find.text('右手'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(actionsKey)).dx,
      greaterThan(left + 100),
    );
    for (final tooltip in ['播放', '弹幕', '全屏']) {
      await tester.tap(find.byTooltip(tooltip));
    }
    expect(tapped, 6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('brief transitions settle once and non-single-hand states hide', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await settleHand(tester, 1);
    await event(tester, 2);
    await tester.pump(const Duration(milliseconds: 150));
    await event(tester, 1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('左手'), findsOneWidget);
    expect(find.text('右手'), findsNothing);

    for (final value in [0, 3, 16, 99, '1', null]) {
      await settleHand(tester, 2);
      await settleHand(tester, value);
      expect(find.byKey(actionsKey), findsNothing);
    }
  });

  testWidgets(
    'hidden controls keep the latest hand without displaying buttons',
    (
      tester,
    ) async {
      await tester.pumpWidget(app(visible: false));
      await settleHand(tester, 2);
      expect(find.byKey(actionsKey), findsNothing);
      await tester.pumpWidget(app());
      expect(find.text('右手'), findsOneWidget);
      expect(requests, ['listen']);
    },
  );

  testWidgets(
    'switch, lifecycle and disposal release subscriptions and timers',
    (
      tester,
    ) async {
      await tester.pumpWidget(app());
      await event(tester, 1);
      await tester.runAsync(
        () => GStorage.setting.put(SettingBoxKey.ohosSmartGrip, false),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(actionsKey), findsNothing);
      expect(requests, ['listen', 'cancel']);

      await tester.runAsync(
        () => GStorage.setting.put(SettingBoxKey.ohosSmartGrip, true),
      );
      await tester.pump();
      await settleHand(tester, 2);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.byKey(actionsKey), findsNothing);
      expect(requests.last, 'cancel');
      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(requests.last, 'cancel');
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(requests.last, 'listen');
      expect(find.byKey(actionsKey), findsNothing);
      await event(tester, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
      expect(requests.last, 'cancel');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('covered routes and inactive players stop observing', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await settleHand(tester, 1);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator))
      ..push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    expect(requests.last, 'cancel');
    navigator.pop();
    await tester.pumpAndSettle();
    expect(requests.last, 'listen');
    expect(find.byKey(actionsKey), findsNothing);

    await tester.pumpWidget(app(ticking: false));
    await tester.pump();
    expect(requests.last, 'cancel');
    await tester.pumpWidget(app());
    await tester.pump();
    expect(requests.last, 'listen');
  });

  testWidgets(
    'unsupported system and permission errors leave controls hidden',
    (
      tester,
    ) async {
      await tester.pumpWidget(app());
      await settleHand(tester, 1);
      await messenger.handlePlatformMessage(
        channel.name,
        codec.encodeErrorEnvelope(code: 'holding_hand_unavailable'),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(find.byKey(actionsKey), findsNothing);
      expect(requests.last, 'cancel');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(app(visible: false));
      await tester.pump();
      expect(requests.where((e) => e == 'listen'), hasLength(1));
    },
  );
}
