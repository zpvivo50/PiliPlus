# HarmonyOS 版本

本工程使用支持 OHOS 的 Flutter SDK 构建，保留 Flutter 页面和业务逻辑，通过 ArkTS 接入鸿蒙窗口、原生播放器和系统导航组件。

## 沉浸光感与智感握姿

入口：我的 → 设置 → 外观设置。

- **沉浸光感**：首页底部导航使用 `HdsTabs` 的 `IMMERSIVE` 系统材质，效果强度采用 `ADAPTIVE`，跟随系统材质设置。导航同步应用的浅色、深色和主题颜色。
- **智感握姿**：视频播放器通过 `motion.on('holdingHandChanged')` 接收系统握持状态。展开控制栏时，播放／暂停、弹幕和全屏快捷按钮随单手握持移动到左侧或右侧，并显示“左手”或“右手”。双手握持、未握持或未识别时收起快捷区，原有控制栏始终保留。
- 动态页的 UP 主头像栏同样随左右手握持换边，保留当前博主选择、头像列表及动态内容的滚动位置。双手握持、未握持或未识别时保留最近一侧；关闭智感握姿后恢复设置中的位置。顶部显示方式保持不变，侧边抽屉保持抽屉方式，已打开的抽屉在关闭后再换边。
- 两个开关默认开启，修改后立即生效。全部关闭时使用原有 Flutter 底部导航。
- 沉浸光感作用于首页底部导航，首页横屏继续使用侧栏。原生导航还启用了 `HdsTabs.barFloatingStyle.adaptToHandedness`，该系统功能在八栅格及以上宽屏布局生效。
- 播放器快捷区支持普通播放和全屏播放，握持状态稳定 300 毫秒后调整位置。控制栏隐藏或锁定时不显示快捷区；可用区域小于 240 × 200 逻辑像素时只保留原有控制栏。
- 离开相关页面、切换到其他首页导航、应用退到后台或关闭智感握姿开关时，取消对应的握持监听。动态页和播放器共用一个原生事件流，最后一个使用方退出后才取消原生订阅。设备不支持或权限不可用时，使用原有布局。
- 保留首页、动态和我的之间的切换，以及导航顺序、主题颜色和动态未读提示。

原生导航需要 HarmonyOS API 23 及以上、HDS 组件能力和支持 OHOS 混合合成的 Flutter 引擎。运行时会检查这些条件，条件不满足时使用 Flutter 导航。

播放器握持识别需要 HarmonyOS API 20 及以上、`SystemCapability.MultimodalAwareness.Motion` 和 `ohos.permission.DETECT_GESTURE` 权限，还需设备支持并开启系统智感握姿。握持接口在能力检查通过后按需加载，不依赖 HDS 导航组件。

`ohos/entry/src/main/resources/rawfile/buildinfo.json5` 启用了 `enable_ohos_hybrid_composition`。原生导航通过 `PlatformViewLink` 和 `initExpensiveOhosView` 合成，使系统材质能够模糊后方的 Flutter 内容。

系统接口说明：[HdsTabs](https://developer.huawei.com/consumer/en/doc/doccenter-references/api/ui-design-hdstabs)、[悬浮页签](https://developer.huawei.com/consumer/en/doc/HarmonyOS-Guides/ui-design-hds-tabs-bar-floating/)、[系统材质](https://developer.huawei.com/consumer/en/doc/HarmonyOS-Guides/ui-design-hds-component-material/)。

握持接口说明：[动作感知](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-awareness-motion/)。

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
| `ohos/entry/src/main/ets/features/OhosGripPlugin.ets` | 检查握持能力，管理事件订阅及原生前后台状态 |
| `ohos/entry/src/main/ets/features/HoldingHandMonitor.ets` | 订阅系统握持事件并释放监听 |
| `lib/common/widgets/ohos_holding_hand_builder.dart` | 管理共享握持事件、功能开关、页面可见性和状态防抖 |
| `lib/plugin/pl_player/widgets/ohos_grip_controls.dart` | 根据握持状态调整播放器快捷区位置 |
| `lib/plugin/pl_player/widgets/bottom_control.dart` | 将播放、弹幕和全屏操作连接到快捷按钮 |
| `lib/pages/dynamics/view.dart` | 根据握持状态选择 UP 主侧栏或抽屉的位置 |
| `lib/pages/dynamics/widgets/up_panel_layout.dart` | 调整侧栏方向，保持列表组件及滚动状态 |
| `lib/pages/setting/models/style_settings.dart` | 提供两个功能开关 |
| `lib/plugin/pl_player/ohos_video.dart` | 对接鸿蒙原生视频播放器 |
| `ohos/entry/src/main/ets/orientation/OhosOrientationPlugin.ets` | 将鸿蒙传感器方向提供给 Flutter |

## 验证

自动化测试覆盖导航兼容性、主题和页面切换，播放器左右手移动及快捷按钮点击，动态侧栏换边后的选择和滚动状态，以及快速换手、双手或未知状态、功能开关、前后台切换、共享订阅和权限错误：

```sh
flutter test --no-pub test/common/widgets/ohos_navigation_bar_test.dart test/plugin/pl_player/ohos_grip_controls_test.dart test/pages/dynamics/up_panel_handedness_test.dart
```

设备检查包括系统材质显示、浅色和深色主题、导航切换、两个开关的四种组合、横竖屏切换、进入视频播放和返回首页。系统左右手识别需要真实握持条件；自动化点击和模拟屏幕旋转不能覆盖物理握持识别。
