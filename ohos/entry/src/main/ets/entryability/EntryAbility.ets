
import { FlutterAbility, FlutterEngine } from '@ohos/flutter_ohos';
import { GeneratedPluginRegistrant } from '../plugins/GeneratedPluginRegistrant';
import OhosOrientationPlugin from '../orientation/OhosOrientationPlugin';
import OhosFeaturesPlugin from '../features/OhosFeaturesPlugin';
import OhosGripPlugin from '../features/OhosGripPlugin';

export default class EntryAbility extends FlutterAbility {
  private orientationPlugin: OhosOrientationPlugin | null = null;
  private featuresPlugin: OhosFeaturesPlugin | null = null;
  private gripPlugin: OhosGripPlugin | null = null;

  configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    GeneratedPluginRegistrant.registerWith(flutterEngine)
    this.orientationPlugin = new OhosOrientationPlugin()
    this.orientationPlugin.registerWith(flutterEngine)
    this.featuresPlugin = new OhosFeaturesPlugin(flutterEngine)
    this.gripPlugin = new OhosGripPlugin(flutterEngine)
  }

  onForeground() {
    super.onForeground();
    this.gripPlugin?.setForeground(true);
  }

  onBackground() {
    this.gripPlugin?.setForeground(false);
    super.onBackground();
  }

  onDestroy() {
    this.gripPlugin?.dispose();
    this.gripPlugin = null;
    this.featuresPlugin?.dispose();
    this.featuresPlugin = null;
    super.onDestroy();
  }
}
