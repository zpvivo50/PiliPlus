import common from '@ohos.app.ability.common';
import { HdsTabs, hdsMaterial } from '@kit.UIDesignKit';
import { StandardMessageCodec } from '@ohos/flutter_ohos';
import { BinaryMessenger } from '@ohos/flutter_ohos/src/main/ets/plugin/common/BinaryMessenger';
import MethodCall from '@ohos/flutter_ohos/src/main/ets/plugin/common/MethodCall';
import MethodChannel, { MethodCallHandler, MethodResult } from '@ohos/flutter_ohos/src/main/ets/plugin/common/MethodChannel';
import PlatformView, { Params } from '@ohos/flutter_ohos/src/main/ets/plugin/platform/PlatformView';
import PlatformViewFactory from '@ohos/flutter_ohos/src/main/ets/plugin/platform/PlatformViewFactory';

@Observed
class NavigationState {
  destinations: string[] = ['home', 'dynamics', 'mine'];
  selectedIndex: number = 0;
  immersive: boolean = true;
  smartGrip: boolean = true;
  active: boolean = true;
  dark: boolean = false;
  primary: number = 0xfffb7299;
  foreground: number = 0xff555555;
  bottomPadding: number = 0;
  dynamicBadge: string = '';

  configure(values: Map<string, Object>): void {
    const index = values.get('selectedIndex');
    if (typeof index === 'number' && Number.isInteger(index) &&
      index >= 0 && index < this.destinations.length) {
      this.selectedIndex = index;
    }
    this.immersive = values.get('immersive') === true;
    this.smartGrip = values.get('smartGrip') === true;
    this.active = values.get('active') === true;
    this.dark = values.get('dark') === true;
    const primary = values.get('primary');
    const foreground = values.get('foreground');
    const padding = values.get('bottomPadding');
    const badge = values.get('dynamicBadge');
    if (typeof primary === 'number') this.primary = primary;
    if (typeof foreground === 'number') this.foreground = foreground;
    if (typeof padding === 'number' && Number.isFinite(padding)) {
      this.bottomPadding = Math.max(0, Math.min(padding, 80));
    }
    if (typeof badge === 'string') this.dynamicBadge = badge.slice(0, 4);
  }
}

@Component
struct NativeNavigation {
  @ObjectLink state: NavigationState;
  onSelect: (index: number) => void = () => {};

  private label(name: string): string {
    if (name === 'home') return '首页';
    if (name === 'dynamics') return '动态' + this.state.dynamicBadge;
    return '我的';
  }

  private icon(name: string): Resource {
    if (name === 'home') return $r('app.media.nav_home');
    if (name === 'dynamics') return $r('app.media.nav_dynamics');
    return $r('app.media.nav_mine');
  }

  build() {
    WithTheme({ colorMode: this.state.dark ? ThemeColorMode.DARK : ThemeColorMode.LIGHT }) {
      HdsTabs({ index: this.state.selectedIndex }) {
        ForEach(this.state.destinations, (name: string) => {
          TabContent() {
            Column().width('100%').height('100%').backgroundColor(Color.Transparent)
          }
          .tabBar(new BottomTabBarStyle(this.icon(name), this.label(name))
            .labelStyle({ selectedColor: this.state.primary, unselectedColor: this.state.foreground })
            .iconStyle({ selectedColor: this.state.primary, unselectedColor: this.state.foreground }))
        }, (name: string) => name)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Transparent)
      .barOverlap(true)
      .barPosition(BarPosition.End)
      .vertical(false)
      .scrollable(false)
      .animationDuration(0)
      .barFloatingStyle({
        barBottomMargin: this.state.bottomPadding + 8,
        gradientMask: { maskColor: Color.Transparent, maskHeight: 1 },
        adaptToHandedness: this.state.smartGrip && this.state.active,
        thermoCtrl: true,
        systemMaterialEffect: {
          materialType: this.state.immersive ? hdsMaterial.MaterialType.IMMERSIVE : hdsMaterial.MaterialType.NONE,
          materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
        }
      })
      .onTabBarClick((index: number) => this.onSelect(index))
    }
  }
}

@Builder
function navigationBuilder(params: Params) {
  NativeNavigation({
    state: (params.platformView as OhosNavigationView).state,
    onSelect: (index: number) => (params.platformView as OhosNavigationView).select(index)
  })
}

class OhosNavigationView extends PlatformView implements MethodCallHandler {
  readonly state: NavigationState = new NavigationState();
  private channel: MethodChannel;

  constructor(messenger: BinaryMessenger, viewId: number, args: Object) {
    super();
    const values = args as Map<string, Object>;
    const destinations = values.get('destinations') as string[];
    if (Array.isArray(destinations)) {
      const valid = destinations.filter((name: string) =>
        name === 'home' || name === 'dynamics' || name === 'mine');
      if (valid.length >= 2 && valid.length <= 3 && new Set(valid).size === valid.length) {
        this.state.destinations = valid;
      }
    }
    this.state.configure(values);
    this.channel = new MethodChannel(messenger, 'piliplus/ohos_navigation/' + viewId);
    this.channel.setMethodCallHandler(this);
    console.info('PiliNavigation created immersive=' + this.state.immersive + ' smartGrip=' + this.state.smartGrip);
  }

  onMethodCall(call: MethodCall, result: MethodResult): void {
    if (call.method === 'configure') {
      this.state.configure(call.args as Map<string, Object>);
      result.success(null);
    } else {
      result.notImplemented();
    }
  }

  select(index: number): void {
    if (this.state.active && index >= 0 && index < this.state.destinations.length) {
      this.channel.invokeMethod('select', index);
    }
  }

  getView(): WrappedBuilder<[Params]> {
    return new WrappedBuilder(navigationBuilder);
  }

  dispose(): void {
    this.state.active = false;
    this.channel.setMethodCallHandler(null);
  }
}

export class OhosNavigationFactory extends PlatformViewFactory {
  private messenger: BinaryMessenger;

  constructor(messenger: BinaryMessenger) {
    super(new StandardMessageCodec());
    this.messenger = messenger;
  }

  create(context: common.Context, viewId: number, args: Object): PlatformView {
    return new OhosNavigationView(this.messenger, viewId, args);
  }
}
