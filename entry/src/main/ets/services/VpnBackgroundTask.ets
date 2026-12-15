import { common, wantAgent, WantAgent } from '@kit.AbilityKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { statistics } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { APP_BUNDLE_NAME, formatSpeed } from '../model/Types';
import { notificationService } from './NotificationService';
import { storageService } from './StorageService';

const DOMAIN = 0x0000;
const TAG = 'ClashBgTask';
const DEFAULT_NOTIFICATION_ID = 10086;

export class VpnBackgroundTask {
  private uiContext: common.UIAbilityContext | null = null;
  private running: boolean = false;
  private notificationId: number = DEFAULT_NOTIFICATION_ID;
  private agentObj: WantAgent | null = null;
  private pollTimer: number = -1;
  private lastRx: number = 0;
  private lastTx: number = 0;
  private lastTs: number = 0;
  private profileName: string = '';
  private showTraffic: boolean = true;
  private connectedTitle: string = 'Clash NEXT 已连接';
  private cancelListenerBound: boolean = false;
  private opGeneration: number = 0;

  init(context: common.UIAbilityContext): void {
    this.uiContext = context;
    const prefs = storageService.loadPreferences();
    this.showTraffic = prefs.showTrafficInNotice;

    if (!this.cancelListenerBound) {
      this.cancelListenerBound = true;
      try {
        backgroundTaskManager.on('continuousTaskCancel', () => {
          hilog.warn(DOMAIN, TAG, 'continuousTaskCancel received from system');
          this.stopTimer();
          this.running = false;
        });
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'bind continuousTaskCancel failed: %{public}s', JSON.stringify(err));
      }
    }
  }

  setNoticeTitle(title: string): void {
    if (title.length > 0) {
      this.connectedTitle = title;
      if (this.running) {
        this.publishCurrentText().catch(() => {});
      }
    }
  }

  setShowTraffic(enabled: boolean): void {
    this.showTraffic = enabled;
    if (this.running) {
      this.publishCurrentText().catch(() => {});
    }
  }

  async start(profileName: string, connectedTitle?: string): Promise<void> {
    if (this.uiContext === null) {
      return;
    }
    const myGen = ++this.opGeneration;
    this.profileName = profileName.length > 0 ? profileName : 'VPN';
    if (connectedTitle !== undefined && connectedTitle.length > 0) {
      this.connectedTitle = connectedTitle;
    }
    this.showTraffic = storageService.loadPreferences().showTrafficInNotice;

    await notificationService.ensurePermission(this.uiContext);
    if (myGen !== this.opGeneration) {
      return;
    }

    if (this.agentObj === null) {
      try {
        const wantAgentInfo: wantAgent.WantAgentInfo = {
          wants: [
            {
              bundleName: APP_BUNDLE_NAME,
              abilityName: 'EntryAbility'
            }
          ],
          actionType: wantAgent.OperationType.START_ABILITY,
          requestCode: 0,
          wantAgentFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
        };
        this.agentObj = await wantAgent.getWantAgent(wantAgentInfo);
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'getWantAgent failed: %{public}s', JSON.stringify(err));
      }
    }
    if (myGen !== this.opGeneration) {
      return;
    }

    if (!this.running && this.agentObj !== null) {
      try {
        const modes: string[] = ['dataTransfer'];
        const info = await backgroundTaskManager.startBackgroundRunning(
          this.uiContext,
          modes,
          this.agentObj
        );
        if (info && info.notificationId > 0) {
          this.notificationId = info.notificationId;
        }
        this.running = true;
        hilog.info(DOMAIN, TAG, 'Background continuous task started, notifyId=%{public}d', this.notificationId);
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'startBackgroundRunning error: %{public}s', JSON.stringify(err));
        this.running = true;
      }
    }
    if (myGen !== this.opGeneration) {
      await this.stop();
      return;
    }

    this.lastRx = 0;
    this.lastTx = 0;
    this.lastTs = Date.now();
    await this.publishTrafficTick(true);
    if (myGen === this.opGeneration && this.running) {
      this.startTimer();
    }
  }

  async stop(): Promise<void> {
    this.opGeneration++;
    this.stopTimer();
    const prevId = this.notificationId;
    const wasRunning = this.running;
    this.running = false;
    this.lastRx = 0;
    this.lastTx = 0;
    this.lastTs = 0;

    await notificationService.cancel(prevId);
    if (wasRunning && this.uiContext !== null) {
      try {
        await backgroundTaskManager.stopBackgroundRunning(this.uiContext);
        hilog.info(DOMAIN, TAG, 'Background continuous task stopped');
      } catch (err) {
        // ignore if already stopped
      }
    }
  }

  reconcile(): void {
    if (this.uiContext === null) {
      return;
    }
    const vpnState = storageService.loadVpnState();
    if (vpnState.running) {
      this.start(vpnState.activeProfileName).catch(() => {});
    } else if (this.running) {
      this.stop().catch(() => {});
    }
  }

  private startTimer(): void {
    this.stopTimer();
    this.pollTimer = setInterval(() => {
      this.publishTrafficTick(false).catch(() => {});
    }, 2000);
  }

  private stopTimer(): void {
    if (this.pollTimer >= 0) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  private async publishCurrentText(): Promise<void> {
    if (!this.running) {
      return;
    }
    if (!this.showTraffic) {
      await notificationService.publishVpnLiveNotice(
        this.notificationId,
        this.connectedTitle,
        this.profileName,
        this.agentObj ?? undefined
      );
      return;
    }
    await this.publishTrafficTick(true);
  }

  private async publishTrafficTick(forcePublish: boolean): Promise<void> {
    const vpnState = storageService.loadVpnState();
    if (!vpnState.running) {
      await this.stop();
      return;
    }
    if (vpnState.activeProfileName.length > 0) {
      this.profileName = vpnState.activeProfileName;
    }

    if (!this.showTraffic) {
      if (forcePublish) {
        await notificationService.publishVpnLiveNotice(
          this.notificationId,
          this.connectedTitle,
          this.profileName,
          this.agentObj ?? undefined
        );
      }
      return;
    }

    let text = this.profileName;
    try {
      const rx = await statistics.getIfaceRxBytes('vpn-tun');
      const tx = await statistics.getIfaceTxBytes('vpn-tun');
      const now = Date.now();
      if (this.lastTs > 0 && now > this.lastTs && this.lastRx > 0 && rx >= this.lastRx && tx >= this.lastTx) {
        const dtSec = Math.max(0.5, (now - this.lastTs) / 1000);
        const rxRate = (rx - this.lastRx) / dtSec;
        const txRate = (tx - this.lastTx) / dtSec;
        text = `${this.profileName} · ↑ ${formatSpeed(txRate)} · ↓ ${formatSpeed(rxRate)}`;
      } else {
        text = `${this.profileName} · ↑ 0 B/s · ↓ 0 B/s`;
      }
      this.lastRx = rx;
      this.lastTx = tx;
      this.lastTs = now;
    } catch (err) {
      text = this.profileName;
    }

    await notificationService.publishVpnLiveNotice(
      this.notificationId,
      this.connectedTitle,
      text,
      this.agentObj ?? undefined
    );
  }
}

export const vpnBackgroundTask = new VpnBackgroundTask();
