import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { storageService } from '../services/StorageService';
import { vpnBackgroundTask } from '../services/VpnBackgroundTask';

const DOMAIN = 0x0000;
const TAG = 'ClashAbility';

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onCreate');
    storageService.init(this.context);
    vpnBackgroundTask.init(this.context);
    const colorMode = this.context.config.colorMode ?? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    const sysLang = this.context.config.language ?? 'zh-Hans';
    const sysFontScale = this.context.config.fontSizeScale ?? 1.0;
    AppStorage.setOrCreate<number>('systemColorMode', colorMode);
    AppStorage.setOrCreate<string>('systemLanguage', sysLang);
    AppStorage.setOrCreate<number>('systemFontScale', sysFontScale);
    AppStorage.setOrCreate<number>('statusBarHeight', 38);
    AppStorage.setOrCreate<number>('navBarHeight', 24);
    AppStorage.setOrCreate<number>('windowWidthVp', 390);
    AppStorage.setOrCreate<boolean>('isForeground', true);
    AppStorage.setOrCreate<string>('pendingDeepLinkUri', '');
    AppStorage.setOrCreate<number>('pendingDeepLinkSeq', 0);
    this.handleIncomingWant(want);
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onNewWant');
    this.handleIncomingWant(want);
  }

  private handleIncomingWant(want: Want): void {
    if (want && want.uri && want.uri.length > 0) {
      hilog.info(DOMAIN, TAG, 'Received deep link URI: %{public}s', want.uri);
      const prevSeq = AppStorage.get<number>('pendingDeepLinkSeq') ?? 0;
      const nextSeq = Math.max(Date.now(), prevSeq + 1);
      AppStorage.setOrCreate<string>('pendingDeepLinkUri', want.uri);
      AppStorage.setOrCreate<number>('pendingDeepLinkSeq', nextSeq);
    }
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    if (newConfig.colorMode !== undefined) {
      AppStorage.setOrCreate<number>('systemColorMode', newConfig.colorMode);
    }
    if (newConfig.language !== undefined) {
      AppStorage.setOrCreate<string>('systemLanguage', newConfig.language);
    }
    if (newConfig.fontSizeScale !== undefined) {
      AppStorage.setOrCreate<number>('systemFontScale', newConfig.fontSizeScale);
    }
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onDestroy');
    if (!storageService.loadVpnState().running) {
      vpnBackgroundTask.stop().catch(() => {});
    }
    if (this.mainWindow !== null) {
      try {
        this.mainWindow.off('windowSizeChange');
        this.mainWindow.off('avoidAreaChange');
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'Window listener off failed: %{public}s', JSON.stringify(err));
      }
      this.mainWindow = null;
    }
  }

  private syncWindowMetrics(win: window.Window): void {
    try {
      const uiContext = win.getUIContext();
      const sysArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const props = win.getWindowProperties();
      const topVp = Math.round(uiContext.px2vp(sysArea.topRect.height));
      const bottomVp = Math.round(uiContext.px2vp(navArea.bottomRect.height));
      const widthVp = Math.round(uiContext.px2vp(props.windowRect.width));
      AppStorage.setOrCreate<number>('statusBarHeight', topVp > 0 ? topVp : 0);
      AppStorage.setOrCreate<number>('navBarHeight', bottomVp > 0 ? bottomVp : 0);
      if (widthVp > 0) {
        AppStorage.setOrCreate<number>('windowWidthVp', widthVp);
      }
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'syncWindowMetrics failed: %{public}s', JSON.stringify(err));
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onWindowStageCreate');
    try {
      const win = windowStage.getMainWindowSync();
      this.mainWindow = win;
      win.setWindowLayoutFullScreen(true).catch((err: Error) => {
        hilog.warn(DOMAIN, TAG, 'setWindowLayoutFullScreen err: %{public}s', err.message);
      });
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'getMainWindowSync err: %{public}s', JSON.stringify(err));
    }

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'Failed to load content: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, TAG, 'Succeeded in loading pages/Index');
      this.syncMissionLabel();
      if (this.mainWindow !== null) {
        const win = this.mainWindow;
        this.syncWindowMetrics(win);
        try {
          win.on('windowSizeChange', () => {
            this.syncWindowMetrics(win);
          });
          win.on('avoidAreaChange', () => {
            this.syncWindowMetrics(win);
          });
        } catch (listenErr) {
          hilog.warn(DOMAIN, TAG, 'Window listeners err: %{public}s', JSON.stringify(listenErr));
        }
      }
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onWindowStageDestroy');
  }

  private syncMissionLabel(): void {
    try {
      this.context.setMissionLabel('Clash NEXT').catch((err: Error) => {
        hilog.warn(DOMAIN, TAG, 'setMissionLabel err: %{public}s', err.message);
      });
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'setMissionLabel failed: %{public}s', JSON.stringify(err));
    }
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onForeground');
    AppStorage.setOrCreate<boolean>('isForeground', true);
    this.syncMissionLabel();
    vpnBackgroundTask.reconcile();
    if (this.context.config.colorMode !== undefined) {
      AppStorage.setOrCreate<number>('systemColorMode', this.context.config.colorMode);
    }
    if (this.context.config.language !== undefined) {
      AppStorage.setOrCreate<string>('systemLanguage', this.context.config.language);
    }
    if (this.context.config.fontSizeScale !== undefined) {
      AppStorage.setOrCreate<number>('systemFontScale', this.context.config.fontSizeScale);
    }
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onBackground');
    AppStorage.setOrCreate<boolean>('isForeground', false);
  }
}
