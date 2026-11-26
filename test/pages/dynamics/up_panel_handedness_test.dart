import 'dart:io';

import 'package:PiliPlus/common/widgets/ohos_holding_hand_builder.dart';
import 'package:PiliPlus/models/common/dynamic/up_panel_position.dart';
import 'package:PiliPlus/pages/dynamics/widgets/up_panel_layout.dart';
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
  const panelKey = ValueKey('authors');
  final requests = <String>[];
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('pili-dynamics-grip-');
    Hive.init(directory.path);
    GStorage.setting = await Hive.openBox('setting');
  });

  setUp(() async {
    await GStorage.setting.clear();
    requests.clear();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    messenger.setMockMethodCallHandler(channel, (call) async {
      requests.add(call.method);
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> event(WidgetTester tester, Object? value) async {
    await messenger.handlePlatformMessage(
      channel.name,
      codec.encodeSuccessEnvelope(value),
      (_) {},
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  Widget app({
    UpPanelPosition configured = UpPanelPosition.leftFixed,
    bool active = true,
    Widget panel = const SizedBox(width: 64, key: panelKey),
    Widget content = const Text('动态内容'),
  }) => MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 360,
        height: 400,
        child: OhosHoldingHandBuilder(
          active: active,
          retainLastHand: true,
          builder: (context, hand) => UpPanelLayout(
            position: hand == null
                ? configured
                : configured.onSide(right: hand == OhosHoldingHand.right),
            panel: panel,
            content: content,
          ),
        ),
      ),
    ),
  );

  double panelX(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(panelKey)).dx;

  testWidgets('fixed panel follows hands and retains its side without a hand', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    expect(panelX(tester), 0);
    await event(tester, 2);
    expect(panelX(tester), 296);
    for (final value in [0, 3, 16, 99, '1']) {
      await event(tester, value);
      expect(panelX(tester), 296);
    }
    await event(tester, 1);
    expect(panelX(tester), 0);
  });

  testWidgets('switch and active page restore the configured position', (
    tester,
  ) async {
    await tester.pumpWidget(app(configured: UpPanelPosition.rightFixed));
    expect(panelX(tester), 296);
    await event(tester, 1);
    expect(panelX(tester), 0);
    await tester.runAsync(
      () => GStorage.setting.put(SettingBoxKey.ohosSmartGrip, false),
    );
    await tester.pumpAndSettle();
    expect(panelX(tester), 296);
    expect(requests.last, 'cancel');
    await tester.runAsync(
      () => GStorage.setting.put(SettingBoxKey.ohosSmartGrip, true),
    );
    await tester.pump();
    expect(requests.last, 'listen');
    await event(tester, 1);
    await tester.pumpWidget(
      app(configured: UpPanelPosition.rightFixed, active: false),
    );
    await tester.pump();
    expect(panelX(tester), 296);
    expect(requests.last, 'cancel');
  });

  testWidgets('moving the panel preserves selection and both scroll offsets', (
    tester,
  ) async {
    const panelState = ValueKey('panel-state');
    const contentState = ValueKey('content-state');
    final panelScroll = ScrollController();
    final contentScroll = ScrollController();
    await tester.pumpWidget(
      app(
        panel: SizedBox(
          key: panelKey,
          width: 64,
          child: _ScrollableSelection(key: panelState, controller: panelScroll),
        ),
        content: _ScrollableSelection(
          key: contentState,
          controller: contentScroll,
        ),
      ),
    );
    await tester.tap(find.text('博主 0').first);
    panelScroll.jumpTo(96);
    contentScroll.jumpTo(360);
    await tester.pump();
    final originalPanel = tester.state<_ScrollableSelectionState>(
      find.byKey(panelState),
    );
    final originalContent = tester.state<_ScrollableSelectionState>(
      find.byKey(contentState),
    );
    await event(tester, 2);
    await event(tester, 1);
    expect(tester.state(find.byKey(panelState)), same(originalPanel));
    expect(tester.state(find.byKey(contentState)), same(originalContent));
    expect(originalPanel.selected, 0);
    expect(panelScroll.offset, 96);
    expect(contentScroll.offset, 360);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    panelScroll.dispose();
    contentScroll.dispose();
  });

  testWidgets('consumers share one native subscription until both deactivate', (
    tester,
  ) async {
    Widget consumers(bool first, bool second) => MaterialApp(
      home: Column(
        children: [
          OhosHoldingHandBuilder(
            active: first,
            builder: (_, hand) => Text('first:${hand?.name}'),
          ),
          OhosHoldingHandBuilder(
            active: second,
            builder: (_, hand) => Text('second:${hand?.name}'),
          ),
        ],
      ),
    );
    await tester.pumpWidget(consumers(true, true));
    await tester.pump();
    expect(requests, ['listen']);
    await event(tester, 2);
    expect(find.text('first:right'), findsOneWidget);
    expect(find.text('second:right'), findsOneWidget);
    await tester.pumpWidget(consumers(false, true));
    await tester.pump();
    expect(requests, ['listen']);
    await tester.pumpWidget(consumers(false, false));
    await tester.pump();
    expect(requests, ['listen', 'cancel']);
  });

  test('handedness preserves top placement and fixed or drawer mode', () {
    for (final right in [false, true]) {
      expect(UpPanelPosition.top.onSide(right: right), UpPanelPosition.top);
      for (final value in [
        UpPanelPosition.leftFixed,
        UpPanelPosition.rightFixed,
      ]) {
        expect(
          value.onSide(right: right),
          right ? UpPanelPosition.rightFixed : UpPanelPosition.leftFixed,
        );
      }
      for (final value in [
        UpPanelPosition.leftDrawer,
        UpPanelPosition.rightDrawer,
      ]) {
        expect(
          value.onSide(right: right),
          right ? UpPanelPosition.rightDrawer : UpPanelPosition.leftDrawer,
        );
      }
    }
  });
}

class _ScrollableSelection extends StatefulWidget {
  const _ScrollableSelection({required this.controller, super.key});
  final ScrollController controller;

  @override
  State<_ScrollableSelection> createState() => _ScrollableSelectionState();
}

class _ScrollableSelectionState extends State<_ScrollableSelection> {
  int? selected;

  @override
  Widget build(BuildContext context) => ListView.builder(
    controller: widget.controller,
    itemExtent: 48,
    itemCount: 40,
    itemBuilder: (_, index) => TextButton(
      onPressed: () => setState(() => selected = index),
      child: Text('博主 $index'),
    ),
  );
}
