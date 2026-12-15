import { common, WantAgent } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'ClashNotice';

export class NotificationService {
  private promptedThisSession: boolean = false;
  private liveViewUnsupported: boolean = false;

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

  async publishVpnLiveNotice(
    notificationId: number,
    title: string,
    text: string,
    agentObj?: WantAgent
  ): Promise<void> {
    if (!this.liveViewUnsupported) {
      const templateData: Record<string, Object> = {
        'title': title,
        'fileName': text,
        'progressValue': 0
      };
      const request: notificationManager.NotificationRequest = {
        id: notificationId,
        notificationSlotType: notificationManager.SlotType.LIVE_VIEW,
        isAlertOnce: true,
        isOngoing: true,
        isUnremovable: true,
        tapDismissed: false,
        wantAgent: agentObj,
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_SYSTEM_LIVE_VIEW,
          systemLiveView: {
            typeCode: 8,
            title: title,
            text: text
          }
        },
        template: {
          name: 'downloadTemplate',
          data: templateData
        }
      };

      try {
        await notificationManager.publish(request);
        return;
      } catch (liveErr) {
        const errStr = JSON.stringify(liveErr);
        if (errStr.indexOf('202') >= 0 || errStr.indexOf('1600029') >= 0) {
          this.liveViewUnsupported = true;
        }
        hilog.warn(DOMAIN, TAG, 'LIVE_VIEW publish fallback: %{public}s', errStr);
      }
    }

    const fallbackRequest: notificationManager.NotificationRequest = {
      id: notificationId,
      notificationSlotType: notificationManager.SlotType.SERVICE_INFORMATION,
      isAlertOnce: true,
      isOngoing: true,
      isUnremovable: true,
      tapDismissed: false,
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
      await notificationManager.publish(fallbackRequest);
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'fallback notification publish failed: %{public}s', JSON.stringify(err));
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
}

export const notificationService = new NotificationService();
