
import { FlutterAbility, FlutterEngine } from '@ohos/flutter_ohos';
import { GeneratedPluginRegistrant } from '../plugins/GeneratedPluginRegistrant';
import OhosOrientationPlugin from '../orientation/OhosOrientationPlugin';
import OhosFeaturesPlugin from '../features/OhosFeaturesPlugin';

export default class EntryAbility extends FlutterAbility {
  private orientationPlugin: OhosOrientationPlugin | null = null;
  private featuresPlugin: OhosFeaturesPlugin | null = null;

  configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    GeneratedPluginRegistrant.registerWith(flutterEngine)
    this.orientationPlugin = new OhosOrientationPlugin()
    this.orientationPlugin.registerWith(flutterEngine)
    this.featuresPlugin = new OhosFeaturesPlugin(flutterEngine)
  }

  onDestroy() {
    this.featuresPlugin?.dispose();
    this.featuresPlugin = null;
    super.onDestroy();
  }
}
