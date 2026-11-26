import deviceInfo from '@ohos.deviceInfo';
import { FlutterEngine } from '@ohos/flutter_ohos';
import EventChannel, { EventSink, StreamHandler } from '@ohos/flutter_ohos/src/main/ets/plugin/common/EventChannel';

export default class OhosGripPlugin implements StreamHandler {
  private channel: EventChannel;
  private events: EventSink | null = null;
  private stopMonitoring: (() => void) | null = null;
  private foreground: boolean = true;
  private generation: number = 0;

  constructor(engine: FlutterEngine) {
    this.channel = new EventChannel(engine.getDartExecutor(), 'piliplus/holding_hand');
    this.channel.setStreamHandler(this);
  }

  onListen(_args: Object, events: EventSink): void {
    this.stop();
    this.events = events;
    this.start();
  }

  onCancel(_args: Object): void {
    this.events = null;
    this.stop();
  }

  setForeground(foreground: boolean): void {
    if (this.foreground === foreground) return;
    this.foreground = foreground;
    this.stop();
    if (foreground) this.start();
  }

  private async start(): Promise<void> {
    const events = this.events;
    if (!this.foreground || events === null) return;
    const generation = ++this.generation;
    try {
      if (deviceInfo.sdkApiVersion < 20 || !canIUse('SystemCapability.MultimodalAwareness.Motion')) {
        throw new Error('Holding hand detection is unavailable on this device');
      }
      const monitor = await import('./HoldingHandMonitor');
      if (generation !== this.generation) return;
      events.success(16);
      this.stopMonitoring = monitor.startHoldingHandMonitor((status: number): void => {
        if (generation === this.generation && this.foreground) events.success(status);
      });
    } catch (error) {
      if (generation !== this.generation) return;
      console.warn('PiliGrip unavailable: ' + String(error));
      events.error('holding_hand_unavailable', String(error), null);
      events.endOfStream();
      this.events = null;
    }
  }

  private stop(): void {
    ++this.generation;
    const stop = this.stopMonitoring;
    this.stopMonitoring = null;
    try {
      stop?.();
    } catch (error) {
      console.warn('PiliGrip unsubscribe failed: ' + String(error));
    }
  }

  dispose(): void {
    this.events = null;
    this.stop();
    this.channel.setStreamHandler(null);
  }
}
