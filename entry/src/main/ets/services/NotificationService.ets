import { common, WantAgent, wantAgent } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'ClashNotice';

export const VPN_NOTIFICATION_ID: number = 10086;

export interface ActiveNoticeState {
  keepAlive: boolean;
  queried: boolean;
}

export class NotificationService {
  private disconnectAgent?: WantAgent;

  private async controlAgent(running: boolean): Promise<WantAgent> {
    if (running && this.disconnectAgent) { return this.disconnectAgent; }
    const agent = await wantAgent.getWantAgent({
      wants: [{ bundleName: 'com.hmcm.clashmeta', abilityName: running ? 'DisconnectAbility' : 'ConnectAbility' }],
      actionType: wantAgent.OperationType.START_ABILITY,
      requestCode: running ? 8121 : 8122,
      wantAgentFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
    });
    if (running) { this.disconnectAgent = agent; }
    return agent;
  }

  private promptedThisSession: boolean = false;

  async ensurePermission(context: common.UIAbilityContext): Promise<boolean> {
    try {
      const enabled = await notificationManager.isNotificationEnabled();
      if (enabled) {
        return true;
      }
      if (!this.promptedThisSession) {
        this.promptedThisSession = true;
        try {
          await notificationManager.requestEnableNotification(context);
        } catch (reqErr) {
          hilog.warn(DOMAIN, TAG, 'requestEnableNotification declined: %{public}s', JSON.stringify(reqErr));
        }
        return await notificationManager.isNotificationEnabled();
      }
      return false;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'ensurePermission failed: %{public}s', JSON.stringify(err));
      return false;
    }
  }

  async publishVpnNotice(
    title: string,
    text: string,
    agentObj: WantAgent | undefined,
    running: boolean,
    actionLabel: string
  ): Promise<boolean> {
    const request: notificationManager.NotificationRequest = {
      id: running ? VPN_NOTIFICATION_ID : VPN_NOTIFICATION_ID + 1,
      notificationSlotType: notificationManager.SlotType.SERVICE_INFORMATION,
      isAlertOnce: true,
      tapDismissed: !running,
      wantAgent: agentObj,
      content: {
        notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
        normal: {
          title: title,
          text: text
        }
      }
    };

    try {
      try {
        const control = await this.controlAgent(running);
        request.actionButtons = [{ title: actionLabel, wantAgent: control }];
      } catch (err) {}
      await notificationManager.publish(request);
      return true;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'publishVpnNotice failed: %{public}s', JSON.stringify(err));
      return false;
    }
  }

  async cleanupStrayAndCheck(keepId: number = VPN_NOTIFICATION_ID): Promise<ActiveNoticeState> {
    try {
      const list = await notificationManager.getActiveNotifications();
      let keepAlive = false;
      for (let i = 0; i < list.length; i++) {
        const id = list[i].id;
        if (id !== undefined) {
          if (id === keepId) {
            keepAlive = true;
          } else {
            await this.cancel(id);
          }
        }
      }
      return { keepAlive: keepAlive, queried: true };
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'cleanupStrayAndCheck failed: %{public}s', JSON.stringify(err));
      return { keepAlive: false, queried: false };
    }
  }

  async cancel(notificationId: number): Promise<void> {
    if (notificationId <= 0) {
      return;
    }
    try {
      await notificationManager.cancel(notificationId);
    } catch (err) {
      // ignore if already removed
    }
  }

  async cancelAll(): Promise<void> {
    try {
      await notificationManager.cancelAll();
    } catch (err) {
      await this.cancel(VPN_NOTIFICATION_ID);
      await this.cancel(VPN_NOTIFICATION_ID + 1);
    }
  }
}

export const notificationService = new NotificationService();
