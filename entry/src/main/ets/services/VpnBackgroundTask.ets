import { common } from '@kit.AbilityKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { notificationService } from './NotificationService';

export class VpnBackgroundTask {
  private uiContext: common.UIAbilityContext | null = null;

  init(context: common.UIAbilityContext): void {
    this.uiContext = context;
    this.stopLegacyTask().catch(() => {});
  }

  async stopLegacyTask(): Promise<void> {
    if (this.uiContext === null) {
      return;
    }
    try {
      await backgroundTaskManager.stopBackgroundRunning(this.uiContext);
    } catch (err) {
      // ignore if no continuous task is running
    }
  }

  async clearNotifications(): Promise<void> {
    await this.stopLegacyTask();
    await notificationService.cancelAll();
  }
}

export const vpnBackgroundTask = new VpnBackgroundTask();
