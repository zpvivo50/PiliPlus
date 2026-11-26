# HarmonyOS 版本

本工程使用支持 OHOS 的 Flutter SDK 构建，保留 Flutter 页面和业务逻辑，通过 ArkTS 接入鸿蒙窗口、原生播放器和系统导航组件。

## 沉浸光感与智感握姿

入口：我的 → 设置 → 外观设置。

- **沉浸光感**：首页底部导航使用 `HdsTabs` 的 `IMMERSIVE` 系统材质，效果强度采用 `ADAPTIVE`，跟随系统材质设置。导航同步应用的浅色、深色和主题颜色。
- **智感握姿**：通过 `HdsTabs.barFloatingStyle.adaptToHandedness` 启用系统随手显示。系统根据左右手操作识别结果调整导航位置，需要设备支持并开启系统智感握姿。
- 两个开关默认开启，修改后立即生效。全部关闭时使用原有 Flutter 底部导航。
- 这些效果作用于竖屏首页底部导航。横屏继续使用侧栏；进入其他页面或应用退到后台时，关闭底部导航的随手响应。
- 保留首页、动态和我的之间的切换，以及导航顺序、主题颜色和动态未读提示。

原生导航需要 HarmonyOS API 23 及以上、HDS 组件能力和支持 OHOS 混合合成的 Flutter 引擎。运行时会检查这些条件，条件不满足时使用 Flutter 导航。

`ohos/entry/src/main/resources/rawfile/buildinfo.json5` 启用了 `enable_ohos_hybrid_composition`。原生导航通过 `PlatformViewLink` 和 `initExpensiveOhosView` 合成，使系统材质能够模糊后方的 Flutter 内容。

系统接口说明：[HdsTabs](https://developer.huawei.com/consumer/en/doc/doccenter-references/api/ui-design-hdstabs)、[悬浮页签](https://developer.huawei.com/consumer/en/doc/HarmonyOS-Guides/ui-design-hds-tabs-bar-floating/)、[系统材质](https://developer.huawei.com/consumer/en/doc/HarmonyOS-Guides/ui-design-hds-component-material/)。

## 构建与安装

已使用以下环境构建：

- Flutter `3.47.9+ohos-0.0.1`，framework revision `f765cc860b`，engine revision `89c39edfdf`。
- DevEco Studio 配套 HarmonyOS SDK `6.1.1`，API 24。
- arm64 真机，HarmonyOS API 26。

Flutter SDK 需提供 `Platform.isOhos`、`initExpensiveOhosView`、`OhosViewSurface` 及对应的 OHOS 混合合成实现。将 Flutter、Hvigor、OHPM 和 HDC 的可执行文件目录加入 `PATH`。

从 `ohos/build-profile.example.json5` 创建本机的 `ohos/build-profile.json5`，填入本机签名信息。该文件已被 Git 忽略。

在工程根目录执行：

```sh
flutter pub get
flutter build hap --debug --target-platform ohos-arm64
hdc -t YOUR_DEVICE_ID install -r build/ohos/hap/entry-default-signed.hap
hdc -t YOUR_DEVICE_ID shell aa start -a EntryAbility -b com.example.piliplus
```

## 实现位置

| 文件 | 职责 |
| --- | --- |
| `lib/common/widgets/ohos_navigation_bar.dart` | 管理功能开关、原生视图、主题、导航事件和前后台状态 |
| `ohos/entry/src/main/ets/features/OhosFeaturesPlugin.ets` | 检查系统能力，按需加载并注册原生导航 |
| `ohos/entry/src/main/ets/features/OhosNavigationView.ets` | 构建 HDS 导航，设置系统材质和随手显示 |
| `lib/pages/setting/models/style_settings.dart` | 提供两个功能开关 |
| `lib/plugin/pl_player/ohos_video.dart` | 对接鸿蒙原生视频播放器 |
| `ohos/entry/src/main/ets/orientation/OhosOrientationPlugin.ets` | 将鸿蒙传感器方向提供给 Flutter |

## 验证

导航自动化测试覆盖不支持系统能力、插件不可用、导航事件范围校验、页面可见性、重复关闭和开启、主题变化以及前后台切换：

```sh
flutter test --no-pub test/common/widgets/ohos_navigation_bar_test.dart
```

设备检查包括系统材质显示、浅色和深色主题、导航切换、两个开关的四种组合、横竖屏切换、进入视频播放和返回首页。系统左右手识别需要真实握持条件；自动化点击和模拟屏幕旋转不能覆盖物理握持识别。
