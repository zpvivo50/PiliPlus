import motion from '@ohos.multimodalAwareness.motion';

export function startHoldingHandMonitor(onChanged: (status: number) => void): () => void {
  const callback = (status: motion.HoldingHandStatus): void => {
    console.info('PiliGrip holdingHand=' + status);
    onChanged(status);
  };
  motion.on('holdingHandChanged', callback);
  console.info('PiliGrip subscribed');
  return (): void => {
    motion.off('holdingHandChanged', callback);
    console.info('PiliGrip unsubscribed');
  };
}
