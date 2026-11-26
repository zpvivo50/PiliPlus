import 'dart:io';

import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/common/widgets/progress_bar/audio_video_progress_bar.dart';
import 'package:PiliPlus/common/widgets/progress_bar/segment_progress_bar.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/view/view.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/ohos_grip_controls.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class BottomControl extends StatelessWidget {
  const BottomControl({
    super.key,
    required this.maxWidth,
    required this.maxHeight,
    required this.isFullScreen,
    required this.animCtr,
    required this.controller,
    required this.buildBottomControl,
    required this.videoDetailController,
  });

  final double maxWidth;
  final double maxHeight;
  final bool isFullScreen;
  final AnimationController animCtr;
  final PlPlayerController controller;
  final ValueGetter<Widget> buildBottomControl;
  final VideoDetailController videoDetailController;

  void onDragStart(ThumbDragDetails duration) {
    feedBack();
    controller.onSeekStart(duration.seconds);
  }

  void onDragUpdate(ThumbDragDetails duration) {
    if (!controller.isFileSource && controller.showSeekPreview) {
      controller.updatePreviewIndex(duration.seconds);
      if (controller.hoverDx != null) {
        controller.hoverDx = duration.localPosition.dx;
      }
    }
    controller.seekPosition.value = duration.seconds;
  }

  void onSeek(int milliseconds) {
    controller
      ..hoverDx = null
      ..position.value = milliseconds ~/ 1000
      ..onSeekEnd()
      ..seekTo(Duration(milliseconds: milliseconds));
  }

  void _onHover(double dx, int seconds) {
    if (animCtr.isAnimating) return;
    if (controller.isSeeking.rawValue) return;
    controller
      ..hoverDx = dx
      ..seekPosition.value = seconds
      ..updatePreviewIndex(seconds);
  }

  void _onExit() {
    if (controller.isSeeking.rawValue || controller.hoverDx == null) {
      return;
    }
    controller
      ..hidePreview()
      ..hideTaskControls();
  }

  Widget _gripActions() {
    final player = controller.ohosVideoPlayerController!;
    const style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(44, 44)),
      padding: WidgetStatePropertyAll(EdgeInsets.zero),
      foregroundColor: WidgetStatePropertyAll(Colors.white),
      iconSize: WidgetStatePropertyAll(22),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder(
          valueListenable: player,
          builder: (context, value, child) => IconButton(
            style: style,
            tooltip: value.isPlaying ? '暂停' : '播放',
            onPressed: controller.onDoubleTapCenter,
            icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
          ),
        ),
        Obx(() {
          final enabled = controller.enableShowDanmaku.value;
          return IconButton(
            style: style,
            tooltip: enabled ? '关闭弹幕' : '开启弹幕',
            icon: Icon(enabled ? CustomIcons.dm_on : CustomIcons.dm_off),
            onPressed: () {
              controller.enableShowDanmaku.value = !enabled;
              if (!controller.tempPlayerConf) {
                GStorage.setting.put(SettingBoxKey.enableShowDanmaku, !enabled);
              }
            },
          );
        }),
        IconButton(
          style: style,
          tooltip: isFullScreen ? '退出全屏' : '全屏',
          onPressed: () => controller.triggerFullScreen(status: !isFullScreen),
          icon: Icon(isFullScreen ? Icons.fullscreen_exit : Icons.fullscreen),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final primary = colorScheme.isLight
        ? colorScheme.inversePrimary
        : colorScheme.primary;
    final thumbGlowColor = primary.withAlpha(80);
    final bufferedBarColor = primary.withValues(alpha: 0.4);

    final enableHover =
        PlatformUtils.isDesktop &&
        controller.showSeekPreview &&
        !controller.isFileSource;

    return Padding(
      padding: const .symmetric(horizontal: 10, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (Platform.isOhos &&
              maxWidth >= 240 &&
              maxHeight >= 200 &&
              controller.ohosVideoPlayerController != null)
            Obx(
              () => OhosGripControls(
                visible:
                    controller.showControls.value &&
                    !controller.controlsLock.value,
                child: _gripActions(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 7),
            child: Obx(
              () => Offstage(
                offstage: !controller.showControls.value,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    Obx(
                      () => ProgressBar(
                        progress: controller.progress,
                        buffered: controller.buffered.value,
                        total: controller.duration.value,
                        progressBarColor: primary,
                        baseBarColor: const Color(0x33FFFFFF),
                        bufferedBarColor: bufferedBarColor,
                        thumbColor: primary,
                        thumbGlowColor: thumbGlowColor,
                        barHeight: 3.5,
                        thumbRadius: 7,
                        thumbGlowRadius: 25,
                        onDragStart: onDragStart,
                        onDragUpdate: onDragUpdate,
                        onSeek: onSeek,
                        onHover: enableHover ? _onHover : null,
                        onExit: enableHover ? _onExit : null,
                      ),
                    ),
                    if (controller.enableBlock &&
                        videoDetailController.segmentProgressList.isNotEmpty)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 5.25,
                        child: SegmentProgressBar(
                          segments: videoDetailController.segmentProgressList,
                        ),
                      ),
                    if (controller.showViewPoints &&
                        videoDetailController.viewPointList.isNotEmpty &&
                        videoDetailController.showVP.value)
                      Padding(
                        padding: const .only(bottom: 8.75),
                        child: ViewPointSegmentProgressBar(
                          segments: videoDetailController.viewPointList,
                          onSeek: PlatformUtils.isDesktop
                              ? controller.seekTo
                              : null,
                        ),
                      ),
                    if (videoDetailController.showDmTrendChart.value)
                      if (videoDetailController.dmTrend.value?.dataOrNull
                          case final list?)
                        buildDmChart(primary, list, videoDetailController, 4.5),
                  ],
                ),
              ),
            ),
          ),
          buildBottomControl(),
        ],
      ),
    );
  }
}
