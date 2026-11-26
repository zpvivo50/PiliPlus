import deviceInfo from '@ohos.deviceInfo';
import { FlutterEngine } from '@ohos/flutter_ohos';
import MethodCall from '@ohos/flutter_ohos/src/main/ets/plugin/common/MethodCall';
import MethodChannel, { MethodCallHandler, MethodResult } from '@ohos/flutter_ohos/src/main/ets/plugin/common/MethodChannel';

export default class OhosFeaturesPlugin implements MethodCallHandler {
  private channel: MethodChannel;
  private engine: FlutterEngine;
  private ready: Promise<boolean> | null = null;

  constructor(engine: FlutterEngine) {
    this.engine = engine;
    this.channel = new MethodChannel(engine.getDartExecutor(), 'piliplus/ohos_features');
    this.channel.setMethodCallHandler(this);
  }

  onMethodCall(call: MethodCall, result: MethodResult): void {
    if (call.method !== 'prepareNavigation') {
      result.notImplemented();
      return;
    }
    if (this.ready === null) {
      this.ready = this.prepareNavigation();
    }
    this.ready.then((available: boolean) => result.success(available));
  }

  private async prepareNavigation(): Promise<boolean> {
    try {
      if (deviceInfo.sdkApiVersion < 23 || !canIUse('SystemCapability.UIDesign.HDSComponent.Core') ||
        !this.engine.getFlutterNapi().isHybridCompositionEnabled()) {
        return false;
      }
      // Load HDS only after checking availability on the running device.
      const navigation = await import('./OhosNavigationView');
      const registry = this.engine.getPlatformViewsController()?.getRegistry();
      if (registry === undefined) {
        return false;
      }
      return registry.registerViewFactory('piliplus/ohos_navigation',
        new navigation.OhosNavigationFactory(this.engine.getDartExecutor()));
    } catch (error) {
      console.warn('PiliNavigation initialization failed: ' + String(error));
      return false;
    }
  }

  dispose(): void {
    this.channel.setMethodCallHandler(null);
  }
}
