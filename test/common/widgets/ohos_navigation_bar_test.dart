import 'dart:io';

import 'package:PiliPlus/common/widgets/ohos_navigation_bar.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const features = MethodChannel('piliplus/ohos_features');
  final configurations = <Map<dynamic, dynamic>>[];
  final created = <int>[];
  final disposed = <int>[];
  late Directory directory;
  var available = true;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('pili-navigation-test-');
    Hive.init(directory.path);
    GStorage.setting = await Hive.openBox('setting');
  });

  setUp(() async {
    await GStorage.setting.clear();
    configurations.clear();
    created.clear();
    disposed.clear();
    available = true;
    messenger.setMockMethodCallHandler(features, (_) async => available);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views_2, (
      call,
    ) async {
      if (call.method == 'dispose') {
        final id = (call.arguments as Map<dynamic, dynamic>)['id'] as int;
        disposed.add(id);
        messenger.setMockMethodCallHandler(
          MethodChannel('piliplus/ohos_navigation/$id'),
          null,
        );
      }
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      final args = call.arguments as Map<dynamic, dynamic>;
      final id = args['id'] as int;
      if (call.method == 'create') {
        created.add(id);
        messenger.setMockMethodCallHandler(
          MethodChannel('piliplus/ohos_navigation/$id'),
          (call) async {
            configurations.add(call.arguments as Map<dynamic, dynamic>);
            return null;
          },
        );
        return id;
      }
      if (call.method == 'dispose') {
        disposed.add(id);
        messenger.setMockMethodCallHandler(
          MethodChannel('piliplus/ohos_navigation/$id'),
          null,
        );
      }
      if (call.method == 'resize') {
        return {
          'width': (args['width'] as num).toInt(),
          'height': (args['height'] as num).toInt(),
        };
      }
      return null;
    });
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(features, null)
      ..setMockMethodCallHandler(SystemChannels.platform_views, null)
      ..setMockMethodCallHandler(SystemChannels.platform_views_2, null);
    for (final id in created) {
      messenger.setMockMethodCallHandler(
        MethodChannel('piliplus/ohos_navigation/$id'),
        null,
      );
    }
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Widget navigation({
    ValueChanged<int>? onSelected,
    bool active = true,
    bool dark = false,
    int index = 0,
  }) => MaterialApp(
    theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
    home: Scaffold(
      bottomNavigationBar: OhosNavigationBar(
        destinations: NavigationBarType.values,
        selectedIndex: index,
        onSelected: onSelected ?? (_) {},
        fallback: const Text('fallback'),
        active: active,
      ),
    ),
  );

  Future<void> select(int index) async {
    await messenger.handlePlatformMessage(
      'piliplus/ohos_navigation/${created.last}',
      const StandardMethodCodec().encodeMethodCall(MethodCall('select', index)),
      (_) {},
    );
  }

  testWidgets('unsupported devices retain Flutter navigation', (tester) async {
    available = false;
    await tester.pumpWidget(navigation());
    await tester.pumpAndSettle();
    expect(find.text('fallback'), findsOneWidget);
    expect(created, isEmpty);
  });

  testWidgets('unavailable plugin retains Flutter navigation', (tester) async {
    messenger.setMockMethodCallHandler(
      features,
      (_) async => throw MissingPluginException(),
    );
    await tester.pumpWidget(navigation());
    await tester.pumpAndSettle();
    expect(find.text('fallback'), findsOneWidget);
    expect(created, isEmpty);
  });

  testWidgets('native selection validates bounds and route visibility', (
    tester,
  ) async {
    final selected = <int>[];
    await tester.pumpWidget(navigation(onSelected: selected.add));
    await tester.pumpAndSettle();
    await select(2);
    await select(-1);
    await select(3);
    expect(selected, [2]);
    await tester.pumpWidget(
      navigation(onSelected: selected.add, active: false),
    );
    await tester.pumpAndSettle();
    await select(1);
    expect(selected, [2]);
    expect(configurations.last['active'], isFalse);
  });

  testWidgets('both switches can be disabled and enabled repeatedly', (
    tester,
  ) async {
    await tester.pumpWidget(navigation(index: 2));
    await tester.pumpAndSettle();
    for (var cycle = 0; cycle < 2; cycle++) {
      await tester.runAsync(
        () => GStorage.setting.putAll({
          SettingBoxKey.ohosImmersiveMaterial: false,
          SettingBoxKey.ohosSmartGrip: false,
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('fallback'), findsOneWidget);
      expect(disposed.length, cycle + 1);
      await tester.runAsync(
        () => GStorage.setting.put(SettingBoxKey.ohosSmartGrip, true),
      );
      await tester.pumpAndSettle();
      expect(find.byType(OhosViewSurface), findsOneWidget);
      expect(configurations.last['immersive'], isFalse);
      expect(configurations.last['smartGrip'], isTrue);
      expect(configurations.last['selectedIndex'], 2);
    }
  });

  testWidgets('theme and application lifecycle update native navigation', (
    tester,
  ) async {
    await tester.pumpWidget(navigation());
    await tester.pumpAndSettle();
    await tester.pumpWidget(navigation(dark: true, index: 1));
    await tester.pumpAndSettle();
    expect(configurations.last['dark'], isTrue);
    expect(configurations.last['selectedIndex'], 1);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();
    expect(configurations.last['active'], isFalse);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(configurations.last['active'], isTrue);
  });
}
