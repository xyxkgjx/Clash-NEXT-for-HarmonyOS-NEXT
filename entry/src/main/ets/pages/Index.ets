import { HdsTabs, HdsTabsFloatingStyle, hdsMaterial } from '@kit.UIDesignKit';
import { DialogMask, GlassSurface, MenuAnchor, surfaceTint, settle, layerTransition } from '../components/Glass';
import { common, ConfigurationConstant, Want } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { connection, vpnExtension } from '@kit.NetworkKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import clashNative from 'libclash_napi.so';
import {
  APP_BUNDLE_NAME,
  APP_VERSION_NAME,
  AppLocaleStrings,
  AppPreferences,
  BackgroundMode,
  DEFAULT_BACKGROUND_DARK_COLOR,
  DEFAULT_BACKGROUND_LIGHT_COLOR,
  ConnectionItem,
  DARK_PALETTE,
  DEFAULT_CONTROLLER_PORT,
  formatSpeed,
  GeoFileStatus,
  LIGHT_PALETTE,
  LogEntry,
  MetaFeatureSettings,
  MIHOMO_CORE_VERSION,
  NavTab,
  NetworkSettings,
  OverrideSettings,
  ProfileItem,
  ProxyGroup,
  ProxyNode,
  ProxyProviderItem,
  ProxySortMode,
  RuleProviderItem,
  ThemePalette,
  TrafficSnapshot,
  TunnelMode,
  ZH_STRINGS
} from '../model/Types';
import { clashApiService } from '../services/ClashApiService';
import { ensureGeoAssets, getClashHomeDir, getGeoAssetStatuses, importCustomGeoFile } from '../services/GeoAssetService';
import { localeService, resolveLocaleCode } from '../services/LocaleService';
import { notificationService } from '../services/NotificationService';
import { profileService } from '../services/ProfileService';
import { storageService, TrafficLedger, ReloadRequest } from '../services/StorageService';
import { vpnBackgroundTask } from '../services/VpnBackgroundTask';
import { UpdateCheckResult, UpdateProxyConfig, updateService } from '../services/UpdateService';
import { backgroundImageUri } from '../services/BackgroundService';
import { openExternalUrl, showToast } from '../utils/FileHelper';
import { parseImportDeepLink } from '../utils/DeepLinkHelper';
import { SlidingSelection } from '../components/SlidingSelection';
import { DashboardView } from '../components/DashboardView';
import { LogsView } from '../components/LogsView';
import { MarkdownView } from '../components/MarkdownView';
import { ProfilesView } from '../components/ProfilesView';
import { ProxiesView } from '../components/ProxiesView';
import { SettingsView } from '../components/SettingsView';

const DOMAIN = 0x0000;
const TAG = 'ClashIndex';
const HISTORY_LEN = 60;

@CustomDialog
struct DisclaimerDialog {
  controller: CustomDialogController;
  @Prop palette: ThemePalette = LIGHT_PALETTE;
  @Prop strings: AppLocaleStrings = ZH_STRINGS;
  @Prop terms: string = '';
  @Prop fontScale: number = 1;

  build() {
    Column({ space: 16 }) {
      Scroll() {
        Column({ space: 14 }) {
          Image($r('app.media.launch_rounded')).width(56).height(56).draggable(false)
          Text(this.strings.disclaimerTitle)
            .fontSize(20 * this.fontScale).fontWeight(700).textAlign(TextAlign.Center)
            .fontColor(this.palette.textPrimary)
          Text(this.strings.disclaimerBody)
            .width('100%').fontSize(14 * this.fontScale).lineHeight(22 * this.fontScale)
            .textAlign(TextAlign.Start).fontColor(this.palette.textSecondary)
          Divider().color(this.palette.divider).strokeWidth(0.5)
          Text(this.strings.extra['terms'])
            .width('100%').fontSize(16 * this.fontScale).fontWeight(600)
            .textAlign(TextAlign.Start).fontColor(this.palette.textPrimary)
          Text(this.terms)
            .width('100%').fontSize(14 * this.fontScale).lineHeight(22 * this.fontScale)
            .textAlign(TextAlign.Start).fontColor(this.palette.textSecondary)
        }.width('100%').padding({ left: 6, right: 6 })
      }
      .width('100%').flexShrink(1).align(Alignment.Top).scrollBar(BarState.Auto)
      Button(this.strings.confirm, { type: ButtonType.Capsule })
        .width('100%').height(44).flexShrink(0)
        .fontSize(16 * this.fontScale).fontWeight(600)
        .fontColor(Color.White).backgroundColor(this.palette.accent)
        .onClick(() => { this.controller.close(); })
    }
    .width('90%')
    .constraintSize({ maxWidth: 460, maxHeight: '84%' })
    .padding({ top: 24, bottom: 18, left: 20, right: 20 })
    .attributeModifier(new GlassSurface(this.palette, 'dialog'))
    .clip(true)
  }
}

interface PreviewRequest {
  configPath: string;
  overrideJson: string;
  metaJson: string;
  systemDns: string[];
  choicesJson: string;
  testUrl: string;
  names: string[];
}

interface NodeChoice {
  group: string;
  node: string;
}

@Entry
@Component
struct Index {
  @StorageProp('statusBarHeight') statusBarHeight: number = 38;
  @StorageProp('navBarHeight') @Watch('syncDockInset') navBarHeight: number = 24;
  @StorageProp('windowWidthVp') windowWidthVp: number = 390;
  @StorageProp('systemColorMode') @Watch('onSystemColorChanged') systemColorMode: number =
    ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
  @StorageProp('systemLanguage') @Watch('onSystemLanguageChanged') systemLanguage: string = 'zh-Hans';
  @StorageProp('isForeground') @Watch('onForegroundChanged') isForeground: boolean = true;
  @StorageProp('pendingDeepLinkSeq') @Watch('onPendingDeepLinkChanged') pendingDeepLinkSeq: number = 0;

  @Provide dockInset: number = 0;
  @Provide dockHidden: boolean = false;
  @Provide dialogOwner: string = '';
  @Provide dialogBack: number = 0;
  @State private railLightY: number = 0;
  @State private railTouched: boolean = false;
  @State private railViewport: number = 0;
  @State private railExtent: number = 0;
  @State private dockX: number = 0;
  @State private dockY: number = 0;
  @State private dockTracking: boolean = false;
  private dockTarget: number = -1;
  private dockWidth: number = 0;

  @Provide sharedMenu: MenuAnchor = new MenuAnchor();
  @State @Watch('onTabChanged') private activeTab: NavTab = 'dashboard';
  @State @Watch('flushAccessChanges') private settingsSubPage: string = '';
  @State private rootWidthVp: number = 0;
  @State private rootHeightVp: number = 0;

  @State private prefs: AppPreferences = new AppPreferences();
  @State private netSettings: NetworkSettings = new NetworkSettings();
  @State private overrideSettings: OverrideSettings = new OverrideSettings();
  @State private metaSettings: MetaFeatureSettings = new MetaFeatureSettings();
  @State private profiles: ProfileItem[] = [];
  @State private geoStatuses: GeoFileStatus[] = [];

  @State private palette: ThemePalette = LIGHT_PALETTE;
  @State private backgroundMode: BackgroundMode = 'gradient';
  @State private activeBackgroundImage: string = '';
  @State private resolvedLocale: string = 'zh-Hans';
  @State private strings: AppLocaleStrings = ZH_STRINGS;
  @State private coreVersion: string = MIHOMO_CORE_VERSION;

  @State private ledger: TrafficLedger = { session: 0, date: '', up: 0, down: 0, todayUp: 0, todayDown: 0, lastUp: 0, lastDown: 0 };
  @State private isRunning: boolean = false;
  @State private isBusy: boolean = false;
  @State private applyingTitle: string = '';
  @State private applyingTarget: string = '';
  @State private applyingSeconds: number = 0;
  @State private currentMode: TunnelMode = 'rule';
  @State private snapshot: TrafficSnapshot = {
    running: false,
    upNow: 0,
    downNow: 0,
    upTotal: 0,
    downTotal: 0,
    connections: 0,
    memory: 0,
    mode: 'rule',
    uptimeSec: 0,
    coreVersion: MIHOMO_CORE_VERSION
  };
  @State private downHistory: number[] = [];
  @State private upHistory: number[] = [];
  @State private historyTick: number = 0;

  @State private loadingPreview: boolean = false;
  private previewEpoch: number = 0;
  @State private groups: ProxyGroup[] = [];
  @State private nodeMap: Record<string, ProxyNode> = {};
  @State private activeGroupIndex: number = 0;
  @State private proxyProviders: ProxyProviderItem[] = [];
  @State private ruleProviders: RuleProviderItem[] = [];
  @State private testingGroupName: string = '';
  @State private testingNodeName: string = '';
  @State private updatingProviderName: string = '';

  @State private updatingProfileIds: string[] = [];
  @State private isUpdatingAllProfiles: boolean = false;

  @State private logs: LogEntry[] = [];
  @State private logSection: 'logs' | 'connections' = 'logs';
  @State private logQuery: string = '';
  @State private connections: ConnectionItem[] = [];
  @State private logsPaused: boolean = false;
  @State private vpnErrorReason: string = '';
  @State private vpnErrorDetail: string = '';
  @State private pressedKey: string = '';
  @State private hoveredKey: string = '';
  @State private isCheckingUpdate: boolean = false;
  @State private updateModalInfo: UpdateCheckResult | null = null;
  @State private latestVersionFound: string = '';

  private touchStartX: number = 0;
  private touchStartY: number = 0;
  private hoverStack: string[] = [];
  private lastLogSeq: number = 0;
  private pollTimer: number = -1;
  private autoUpdateTimer: number = -1;
  private pendingAccessBase: NetworkSettings | null = null;
  private accessControlApplyTimer: number = -1;
  private pollInFlight: boolean = false;
  private lastHandledDeepLinkSeq: number = 0;
  private isCoreReady: boolean = false;
  private isImportingDeepLink: boolean = false;
  private modeSwitchLockUntil: number = 0;
  private consecutiveStatsFails: number = 0;
  private lastAutoRecoverAt: number = 0;

  @State private agreed: boolean = false;
  @StorageProp('proxyCommandSeq') @Watch('consumeControl') commandSeq: number = 0;

  private consumeControl(): void {
    if (!this.agreed || !this.isCoreReady || this.isBusy) { return; }
    const action = AppStorage.get<string>('proxyCommand') ?? '';
    if (!action) { return; }
    AppStorage.setOrCreate<string>('proxyCommand', '');
    const running = storageService.loadVpnState().running;
    if ((action === 'start') !== running) {
      this.isRunning = running;
      this.handleToggleVpn();
    }
  }

  aboutToAppear(): void {
    const context = this.getHostContext();
    storageService.init(context);
    localeService.init(context);
    vpnBackgroundTask.init(context);

    this.ledger = storageService.traffic();
    this.prefs = storageService.loadPreferences();
    this.logsPaused = this.prefs.logsPaused;
    this.currentMode = this.prefs.selectedMode;
    this.snapshot.mode = this.currentMode;
    this.netSettings = storageService.loadNetworkSettings();
    this.overrideSettings = storageService.loadOverrideSettings();
    this.metaSettings = storageService.loadMetaSettings();
    this.profiles = storageService.loadProfiles();
    this.syncPresetDns();
    this.geoStatuses = getGeoAssetStatuses(context);

    this.syncTheme();
    this.syncLocale();
    this.initHistoryArrays();

    this.agreed = storageService.hasAgreement();
    if (this.agreed) { this.startSession(); }
  }

  private startSession(): void {
    const context = this.getHostContext();
    ensureGeoAssets(context).then(async () => {
      this.geoStatuses = getGeoAssetStatuses(context);
      try {
        clashNative.initCore(getClashHomeDir(context), APP_VERSION_NAME);
        this.coreVersion = clashNative.getCoreVersion();
      } catch (e) {
        hilog.warn(DOMAIN, TAG, 'initCore warning: %{public}s', JSON.stringify(e));
      }
      await this.syncRuntimeState();
      this.isCoreReady = true;
      if (this.activeTab === 'proxies' && !this.isRunning) { this.loadPreview(); }
      this.consumeControl();
      this.consumePendingDeepLink();
    });

    this.startPolling();
    if (this.prefs.autoCheckUpdate) {
      this.autoUpdateTimer = setTimeout(() => {
        this.handleCheckUpdate(true);
      }, 1800);
    }
  }

  aboutToDisappear(): void {
    this.clearPreview();
    this.stopPolling();
    if (this.autoUpdateTimer >= 0) {
      clearTimeout(this.autoUpdateTimer);
      this.autoUpdateTimer = -1;
    }
    this.cancelAccessControlApply();
  }

  onSystemColorChanged(): void {
    this.syncTheme();
  }

  onSystemLanguageChanged(): void {
    this.syncLocale();
  }

  onPendingDeepLinkChanged(): void {
    if (this.isCoreReady) {
      this.consumePendingDeepLink();
    }
  }

  private async consumePendingDeepLink(): Promise<void> {
    if (this.isImportingDeepLink || this.pendingDeepLinkSeq <= this.lastHandledDeepLinkSeq) {
      return;
    }
    const rawUri = AppStorage.get<string>('pendingDeepLinkUri') ?? '';
    if (rawUri.length === 0) {
      return;
    }
    this.lastHandledDeepLinkSeq = this.pendingDeepLinkSeq;
    AppStorage.setOrCreate<string>('pendingDeepLinkUri', '');

    const parsed = parseImportDeepLink(rawUri);
    if (parsed === null) {
      hilog.warn(DOMAIN, TAG, 'Ignored unrecognized deep link: %{public}s', rawUri);
      return;
    }

    this.activeTab = 'profiles';
    this.isImportingDeepLink = true;
    try {
      showToast(this.getUIContext(), this.strings.importingSubToast);
      await this.handleImportUrl(parsed.name, parsed.url, 0);
    } finally {
      this.isImportingDeepLink = false;
      if (this.pendingDeepLinkSeq > this.lastHandledDeepLinkSeq) {
        this.consumePendingDeepLink();
      }
    }
  }

  onForegroundChanged(): void {
    if (!this.agreed) { return; }
    if (this.isForeground) {
      this.syncRuntimeState();
      this.startPolling();
    } else {
      if (this.loadingPreview) { this.clearPreview(); }
      this.stopPolling();
    }
  }

  private getHostContext(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private initHistoryArrays(): void {
    const d: number[] = [];
    const u: number[] = [];
    for (let i = 0; i < HISTORY_LEN; i++) {
      d.push(0);
      u.push(0);
    }
    this.downHistory = d;
    this.upHistory = u;
  }

  private sz(base: number): number {
    return Math.round(base * this.prefs.fontScale);
  }

  private getEffectiveWidth(): number {
    return this.rootWidthVp > 0 ? this.rootWidthVp : this.windowWidthVp;
  }

  private isWideScreen(): boolean {
    return this.getEffectiveWidth() >= 720;
  }

  private isCompactHeight(): boolean {
    return this.rootHeightVp > 0 && this.rootHeightVp < 420;
  }

  private getUpdateNotesMaxHeight(): number {
    if (this.rootHeightVp <= 0) {
      return 240;
    }
    const reserve = this.isCompactHeight() ? 205 : 245;
    const avail = Math.round(this.rootHeightVp * 0.86) - reserve;
    return Math.max(76, Math.min(300, avail));
  }

  private syncTheme(): void {
    let dark = false;
    if (this.prefs.themeMode === 'dark') {
      dark = true;
    } else if (this.prefs.themeMode === 'light') {
      dark = false;
    } else {
      dark = this.systemColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    }
    const palette = JSON.parse(JSON.stringify(dark ? DARK_PALETTE : LIGHT_PALETTE)) as ThemePalette;
    palette.liquid = this.prefs.liquidGlass;
    const configuredMode: BackgroundMode = dark ? this.prefs.backgroundDarkMode : this.prefs.backgroundLightMode;
    const configuredColor = dark ? this.prefs.backgroundDarkColor : this.prefs.backgroundLightColor;
    const configuredImage = dark ? this.prefs.backgroundDarkImage : this.prefs.backgroundLightImage;
    let mode = configuredMode;
    if (mode === 'image' && configuredImage.length === 0) {
      mode = 'gradient';
    }
    const defaultBg = dark ? DEFAULT_BACKGROUND_DARK_COLOR : DEFAULT_BACKGROUND_LIGHT_COLOR;
    if (mode === 'default') {
      palette.bgPage = defaultBg;
    } else if (mode === 'color') {
      palette.bgPage = configuredColor;
    } else if (mode === 'image') {
      palette.bgPage = defaultBg;
    }
    this.backgroundMode = mode;
    this.activeBackgroundImage = mode === 'image' ? configuredImage : '';
    if (palette.liquid) {
      const amount = this.prefs.transparency;
      palette.bgCard = surfaceTint(dark ? '232934' : 'FFFFFF', amount);
      palette.bgRail = surfaceTint(dark ? '161B24' : 'FFFFFF', amount);
      // Keep an opaque contribution under menu labels even at the slider maximum.
      palette.bgMenu = surfaceTint(dark ? '111821' : 'FFFFFF',
        amount * (dark ? 0.72 : 0.9) / (1 + amount / 100));
      palette.bgElevated = surfaceTint(dark ? '383F4B' : 'F1F4F9', amount);
      palette.bgFloating = surfaceTint(dark ? '212631' : 'FAFBFF', amount * 0.55);
      palette.bgChipActive = surfaceTint(dark ? '254874' : 'CDE5FF', amount * 0.5);
      palette.border = dark ? '#24FFFFFF' : '#16627DA6';
    } else {
      if (mode !== 'gradient') {
        palette.border = dark ? '#44536A' : '#BCC8D9';
      }
      palette.bgCard = dark ? '#222731' : '#FFFFFF';
      palette.bgFloating = palette.bgCard;
      palette.bgMenu = palette.bgCard;
      palette.bgRail = dark ? '#171A20' : '#F9FBFF';
      palette.bgElevated = dark ? '#2D333D' : '#F1F5FA';
      palette.bgChipActive = dark ? '#223B60' : '#DFEAFF';
    }
    this.palette = palette;
    if (deviceInfo.deviceType !== '2in1') {
      try {
        window.getLastWindow(this.getHostContext()).then((win: window.Window) => {
          win.setWindowSystemBarProperties({
            statusBarContentColor: dark ? '#F0F6FC' : '#0F172A',
            navigationBarContentColor: dark ? '#F0F6FC' : '#0F172A'
          }).catch(() => {});
        }).catch(() => {});
      } catch (e) {
        // ignore
      }
    }
  }

  private syncLocale(): void {
    const nextLocale = resolveLocaleCode(this.prefs.languageMode, this.systemLanguage);
    this.resolvedLocale = nextLocale;
    this.strings = localeService.getStrings(nextLocale);
    if (this.prefs.noticeTitle !== this.strings.noticeConnectedTitle) {
      const next = this.prefs.clone();
      next.noticeTitle = this.strings.noticeConnectedTitle;
      this.prefs = next;
      storageService.savePreferences(next);
    }
  }

  closeMenu(): void {
    this.sharedMenu = new MenuAnchor();
  }

  onBackPress(): boolean {
    if (!this.agreed) { return true; }
    if (this.sharedMenu.key.length > 0) {
      this.closeMenu();
      return true;
    }
    if (this.applyingTitle.length > 0) { return true; }
    if (this.updateModalInfo !== null) {
      this.updateModalInfo = null;
      this.clearHover();
      return true;
    }
    if (this.vpnErrorReason.length > 0) {
      this.vpnErrorReason = '';
      this.vpnErrorDetail = '';
      this.clearHover();
      return true;
    }
    if (this.dialogOwner.length > 0) {
      this.dialogBack++;
      return true;
    }
    if (this.activeTab === 'settings' && this.settingsSubPage.length > 0) {
      this.getUIContext().animateTo({ duration: 310, curve: settle() }, () => {
      if (this.settingsSubPage === 'access_control') {
        this.settingsSubPage = 'network';
      } else if (this.settingsSubPage === 'language' || this.settingsSubPage === 'background') {
        this.settingsSubPage = 'app';
      } else {
        this.settingsSubPage = '';
      }
      });
      return true;
    }
    if (this.activeTab !== 'dashboard') {
      this.activeTab = 'dashboard';
      return true;
    }
    return false;
  }

  private startPolling(): void {
    if (this.pollTimer >= 0) {
      return;
    }
    this.pollTimer = setInterval(() => {
      if (this.isForeground && (this.isRunning || this.isBusy)) {
        this.pollTick();
      }
    }, 1000);
  }

  private stopPolling(): void {
    if (this.pollTimer >= 0) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  private async fetchStatsWithRetry(attempts: number, delayMs: number): Promise<TrafficSnapshot | null> {
    for (let i = 0; i < attempts; i++) {
      const st = storageService.loadVpnState();
      if (st.secret.length > 0) {
        clashApiService.configure(
          st.controllerHost,
          st.controllerPort > 1024 ? st.controllerPort : DEFAULT_CONTROLLER_PORT,
          st.secret
        );
      }
      const stats = await clashApiService.fetchStats();
      if (stats !== null && stats.running) {
        return stats;
      }
      if (i + 1 < attempts) {
        await new Promise<void>((resolve) => setTimeout(resolve, delayMs));
      }
    }
    return null;
  }

  private createStoppedSnapshot(): TrafficSnapshot {
    return {
      running: false,
      upNow: 0,
      downNow: 0,
      upTotal: 0,
      downTotal: 0,
      connections: 0,
      memory: 0,
      mode: this.currentMode,
      uptimeSec: 0,
      coreVersion: this.coreVersion
    };
  }

  private async syncRuntimeState(): Promise<void> {
    if (this.isBusy) {
      return;
    }
    const vpnState = storageService.loadVpnState();
    clashApiService.configure(
      vpnState.controllerHost,
      vpnState.controllerPort > 1024 ? vpnState.controllerPort : DEFAULT_CONTROLLER_PORT,
      vpnState.secret
    );
    if (vpnState.running) {
      const vpnNetUp = await this.hasOtherActiveVpn();
      const stats = await this.fetchStatsWithRetry(vpnNetUp ? 5 : 3, 350);
      if (this.isBusy || storageService.loadVpnState().startedAt !== vpnState.startedAt) { return; }
      if (stats !== null && stats.running) {
        this.consecutiveStatsFails = 0;
        this.isRunning = true;
        this.currentMode = stats.mode;
        this.snapshot = stats;
        await vpnBackgroundTask.stopLegacyTask();
        await this.refreshProxiesAndProviders();
        return;
      }
      // The VPN can outlive a failed loopback request during physical network handover.
      if (vpnState.desiredRunning && (vpnNetUp || !(await this.hasActiveNonVpnNetwork()))) {
        this.isRunning = true;
        this.consecutiveStatsFails = 0;
        return;
      }
    }

    if (this.isBusy || storageService.loadVpnState().startedAt !== vpnState.startedAt) { return; }
    if (vpnState.desiredRunning === true && this.prefs.autoRestart === true && (Date.now() - this.lastAutoRecoverAt) > 15000) {
      const otherVpn = await this.hasOtherActiveVpn();
      if (!otherVpn) {
        this.lastAutoRecoverAt = Date.now();
        hilog.warn(DOMAIN, TAG, 'Detected unexpected VPN stop, auto-recovering tunnel...');
        const recovered = await this.startVpnCore(true);
        if (recovered) {
          return;
        }
      }
    }

    const wasRunning = this.isRunning;
    this.isRunning = false;
    if (wasRunning) { this.clearPreview(); }
    this.consecutiveStatsFails = 0;
    this.snapshot = this.createStoppedSnapshot();
    storageService.saveVpnState({
      running: false,
      controllerHost: vpnState.controllerHost,
      controllerPort: vpnState.controllerPort,
      secret: '',
      startedAt: 0,
      activeProfileId: vpnState.activeProfileId,
      activeProfileName: vpnState.activeProfileName,
      mode: vpnState.mode,
      error: vpnState.error,
      desiredRunning: false
    });
    vpnBackgroundTask.clearNotifications().catch(() => {});
    if (this.activeTab === 'proxies' && !this.groups.length) { this.loadPreview(); }
  }

  private async pollTick(): Promise<void> {
    if (this.pollInFlight || this.isBusy) {
      return;
    }
    this.pollInFlight = true;
    try {
      const vpnState = storageService.loadVpnState();
      if (vpnState.secret.length > 0) {
        clashApiService.configure(vpnState.controllerHost, vpnState.controllerPort, vpnState.secret);
      }
      const stats = await clashApiService.fetchStats();
      if (stats !== null && stats.running) {
        this.consecutiveStatsFails = 0;
        if (!vpnState.running || this.isBusy) { return; }
        this.ledger = storageService.addTraffic(storageService.traffic(), vpnState.startedAt, stats.upTotal, stats.downTotal, false);
        const justStarted = !this.isRunning;
        this.isRunning = true;
        if (Date.now() >= this.modeSwitchLockUntil) {
          this.currentMode = stats.mode;
        } else {
          stats.mode = this.currentMode;
        }
        this.snapshot = stats;
        this.coreVersion = stats.coreVersion;

        const nextDown = this.downHistory.slice(1);
        nextDown.push(stats.downNow);
        this.downHistory = nextDown;

        const nextUp = this.upHistory.slice(1);
        nextUp.push(stats.upNow);
        this.upHistory = nextUp;
        this.historyTick++;

        if (justStarted) {
          await this.refreshProxiesAndProviders();
        }

        if (!this.logsPaused && (this.activeTab === 'logs' || justStarted)) {
          const logRes = await clashApiService.fetchLogs(this.lastLogSeq, 150);
          if (logRes.logs.length > 0) {
            const combined = this.logs.concat(logRes.logs);
            this.logs = combined.length > 500 ? combined.slice(combined.length - 500) : combined;
            this.lastLogSeq = logRes.lastSeq;
          }
        }
        if (this.activeTab === 'logs') {
          await this.refreshConnections();
        }
      } else if (this.isRunning && !this.isBusy) {
        this.consecutiveStatsFails++;
        if (this.consecutiveStatsFails >= 3) {
          await this.syncRuntimeState();
        }
      }
    } finally {
      this.pollInFlight = false;
    }
  }

  private async refreshConnections(): Promise<void> {
    if (!this.isRunning) { this.connections = []; return; }
    const items = await clashApiService.fetchConnections();
    if (this.isRunning) { this.connections = items; }
  }

  private openLogSection(section: 'logs' | 'connections'): void {
    this.logSection = section;
    this.logQuery = '';
    this.selectTab('logs');
    if (section === 'connections') { this.refreshConnections(); }
  }

  private clearPreview(): void {
    this.previewEpoch++;
    if (this.loadingPreview) { clashNative.cancelPreview(); }
    this.loadingPreview = false;
    if (!this.isRunning) {
      this.groups = [];
      this.nodeMap = {};
      this.activeGroupIndex = 0;
    }
  }

  private previewSystemDns(): string[] {
    if (!this.overrideSettings.appendSystemDns) { return []; }
    try {
      const net = connection.getDefaultNetSync();
      if (connection.getNetCapabilitiesSync(net).bearerTypes.indexOf(connection.NetBearType.BEARER_VPN) < 0) {
        return (connection.getConnectionPropertiesSync(net).dnses ?? []).map((ip: connection.NetAddress) => ip.address);
      }
    } catch (err) {}
    return [];
  }

  private async loadPreview(names: string[] = []): Promise<void> {
    const profile = this.getActiveProfile();
    if (!profile || !this.isCoreReady || this.isRunning || this.isBusy || this.loadingPreview) { return; }
    const epoch = ++this.previewEpoch;
    this.loadingPreview = true;
    try {
      if (names.length > 0) { clashNative.refreshPhysicalNetwork(); }
      const req: PreviewRequest = {
        configPath: profile.filePath, choicesJson: profile.choicesJson ?? '[]',
        overrideJson: JSON.stringify(this.overrideSettings), metaJson: JSON.stringify(this.metaSettings),
        systemDns: this.previewSystemDns(), testUrl: this.prefs.testUrl, names: names
      };
      const body = await clashNative.previewAsync(JSON.stringify(req));
      if (epoch !== this.previewEpoch || this.isRunning || this.getActiveProfile()?.id !== profile.id) { return; }
      const res = clashApiService.parseProxies(body, this.currentMode);
      // A selection made while a batch was running takes priority over its snapshot.
      if (req.choicesJson !== (this.getActiveProfile()?.choicesJson ?? '[]')) {
        res.groups.forEach((g: ProxyGroup) => {
          const previous = this.groups.find((entry: ProxyGroup) => entry.name === g.name);
          if (previous && g.all.indexOf(previous.now) >= 0) { g.now = previous.now; }
        });
      }
      const tested = new Set<string>(names);
      Object.keys(res.nodeMap).forEach((key: string) => {
        if (!tested.has(key) && this.nodeMap[key]) { res.nodeMap[key] = this.nodeMap[key]; }
      });
      this.groups = res.groups;
      this.nodeMap = res.nodeMap;
      if (this.activeGroupIndex >= res.groups.length) { this.activeGroupIndex = 0; }
    } catch (err) {
      if (epoch === this.previewEpoch) { showToast(this.getUIContext(), this.strings.extra['applyError']); }
    } finally {
      if (epoch === this.previewEpoch) { this.loadingPreview = false; }
    }
  }

  private async refreshProxiesAndProviders(): Promise<void> {
    if (!this.isRunning) {
      return;
    }
    const id = this.getActiveProfile()?.id;
    const res = await clashApiService.fetchProxies(this.snapshot.mode);
    if (!this.isRunning || id !== this.getActiveProfile()?.id) { return; }
    this.groups = res.groups;
    this.nodeMap = res.nodeMap;
    if (this.activeGroupIndex >= res.groups.length) {
      this.activeGroupIndex = 0;
    }
    this.proxyProviders = await clashApiService.fetchProxyProviders();
    this.ruleProviders = await clashApiService.fetchRuleProviders();
  }

  private getActiveProfile(): ProfileItem | null {
    return storageService.getActiveProfile(this.profiles);
  }

  private isActiveProfileUpdating(): boolean {
    const ap = this.getActiveProfile();
    if (ap === null) {
      return false;
    }
    return this.updatingProfileIds.indexOf(ap.id) >= 0;
  }

  private getPrimaryGroup(): ProxyGroup | null {
    if (this.groups.length === 0) {
      return null;
    }
    const idx = Math.max(0, Math.min(this.groups.length - 1, this.activeGroupIndex));
    return this.groups[idx];
  }

  private getPrimaryNodeDelay(): number {
    const g = this.getPrimaryGroup();
    if (g === null || g.now.length === 0) {
      return 0;
    }
    const n = this.nodeMap[g.now];
    return n !== undefined ? n.delay : 0;
  }

  private async hasOtherActiveVpn(): Promise<boolean> {
    try {
      const nets = await connection.getAllNets();
      for (let i = 0; i < nets.length; i++) {
        try {
          const caps = await connection.getNetCapabilities(nets[i]);
          if (caps.bearerTypes && caps.bearerTypes.indexOf(connection.NetBearType.BEARER_VPN) >= 0) {
            return true;
          }
        } catch (innerErr) {
          // ignore per-net query failure
        }
      }
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'hasOtherActiveVpn check skipped: %{public}s', JSON.stringify(err));
    }
    return false;
  }

  private async hasActiveNonVpnNetwork(): Promise<boolean> {
    try {
      const nets = await connection.getAllNets();
      for (let i = 0; i < nets.length; i++) {
        try {
          const caps = await connection.getNetCapabilities(nets[i]);
          if (caps.bearerTypes) {
            for (let j = 0; j < caps.bearerTypes.length; j++) {
              if (caps.bearerTypes[j] !== connection.NetBearType.BEARER_VPN) {
                return true;
              }
            }
          }
        } catch (innerErr) {
          // ignore per-net query failure
        }
      }
      return false;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'hasActiveNonVpnNetwork check skipped: %{public}s', JSON.stringify(err));
      return true;
    }
  }

  private showVpnStartError(
    rawDetail: string,
    otherVpnBeforeStart: boolean,
    extReportedRunning: boolean,
    lastApiError: string,
    hasNetwork: boolean
  ): void {
    const lower = rawDetail.toLowerCase();
    let reason = this.strings.vpnErrUnknown;
    let detail = rawDetail;

    if (lower.indexOf('2203002') >= 0 || lower.indexOf('exist already') >= 0 || lower.indexOf('already exist') >= 0) {
      reason = this.strings.vpnErrConflict;
    } else if (lower.indexOf('2203001') >= 0 || lower.indexOf('denied') >= 0 || lower.indexOf('cancel') >= 0 || lower.indexOf('reject') >= 0) {
      reason = this.strings.vpnErrDenied;
    } else if (lower.indexOf('2200002') >= 0 || lower.indexOf('cannot connect to service') >= 0) {
      reason = this.strings.vpnErrServiceUnavail;
    } else if (lower.indexOf('2200001') >= 0 || lower.indexOf('2203004') >= 0 || lower.indexOf('invalid parameter') >= 0) {
      reason = this.strings.vpnErrInvalidParam;
    } else if (
      lower.indexOf('yaml') >= 0 ||
      lower.indexOf('unmarshal') >= 0 ||
      lower.indexOf('parse') >= 0 ||
      lower.indexOf('config') >= 0 ||
      lower.indexOf('address already in use') >= 0 ||
      lower.indexOf('bind') >= 0 ||
      lower.indexOf('clashstart') >= 0 ||
      lower.indexOf('proxy') >= 0
    ) {
      reason = this.strings.vpnErrCoreConfig;
    } else if (rawDetail.length > 0) {
      reason = this.strings.vpnErrUnknown;
    } else if (extReportedRunning) {
      reason = this.strings.vpnErrAppNetworkBlocked;
      const ctrlPort = this.overrideSettings.controllerPort > 1024 ? this.overrideSettings.controllerPort : DEFAULT_CONTROLLER_PORT;
      const errSuffix = lastApiError.length > 0 ? lastApiError : 'connection blocked';
      detail = `Controller 127.0.0.1:${ctrlPort} unreachable (${errSuffix})`;
    } else if (otherVpnBeforeStart) {
      reason = this.strings.vpnErrConflict;
      detail = 'Another BEARER_VPN interface was already active before starting tunnel';
    } else if (!hasNetwork) {
      reason = this.strings.vpnErrNoNetwork;
      detail = 'No active WLAN/Cellular network interface detected';
    } else {
      reason = this.strings.vpnErrTimeout;
      detail = lastApiError;
    }

    this.vpnErrorReason = reason;
    this.vpnErrorDetail = detail;
  }

  private normalizedAccessPackages(packages: string[]): string[] {
    const out: string[] = [];
    for (let i = 0; i < packages.length; i++) {
      const pkg = packages[i].trim();
      if (pkg.length > 0 && out.indexOf(pkg) < 0) {
        out.push(pkg);
      }
    }
    out.sort((a: string, b: string): number => a < b ? -1 : (a > b ? 1 : 0));
    return out;
  }

  private accessControlChanged(prev: NetworkSettings, next: NetworkSettings): boolean {
    if (prev.accessControlMode !== next.accessControlMode) {
      return true;
    }
    const prevPackages = this.normalizedAccessPackages(prev.accessControlPackages);
    const nextPackages = this.normalizedAccessPackages(next.accessControlPackages);
    if (prevPackages.length !== nextPackages.length) {
      return true;
    }
    for (let i = 0; i < prevPackages.length; i++) {
      if (prevPackages[i] !== nextPackages[i]) {
        return true;
      }
    }
    return false;
  }

  private cancelAccessControlApply(): void {
    this.pendingAccessBase = null;
    if (this.accessControlApplyTimer >= 0) {
      clearTimeout(this.accessControlApplyTimer);
      this.accessControlApplyTimer = -1;
    }
  }

  // Saving the selection and restarting the VPN are separate operations.
  private flushAccessChanges(): void {
    if (this.pendingAccessBase === null) { return; }
    if (this.activeTab === 'settings' && this.settingsSubPage === 'access_control') { return; }
    if (!this.isRunning || !this.accessControlChanged(this.pendingAccessBase, this.netSettings)) {
      this.cancelAccessControlApply();
      return;
    }
    if (this.isBusy) {
      if (this.accessControlApplyTimer < 0) {
        this.accessControlApplyTimer = setTimeout(() => {
          this.accessControlApplyTimer = -1;
          this.flushAccessChanges();
        }, 350);
      }
      return;
    }
    this.cancelAccessControlApply();
    this.applyAccessControlChanges().catch((err: Object) => {
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      hilog.warn(DOMAIN, TAG, 'applyAccessControlChanges failed: %{public}s', msg);
    });
  }

  private async applyAccessControlChanges(): Promise<void> {
    if (this.isBusy || !this.isRunning) {
      return;
    }
    const want: Want = {
      bundleName: APP_BUNDLE_NAME,
      abilityName: 'ClashVpnExtAbility'
    };
    const startedAt = Date.now();
    this.isBusy = true;
    this.applyingTitle = this.strings.extra['applying'];
    this.applyingTarget = this.strings.accessControlMode;
    this.applyingSeconds = 0;
    const progressTimer = setInterval(() => {
      this.applyingSeconds = Math.floor((Date.now() - startedAt) / 1000);
    }, 1000);
    try {
      const prevState = storageService.loadVpnState();
      storageService.saveVpnState({
        running: prevState.running,
        controllerHost: prevState.controllerHost,
        controllerPort: prevState.controllerPort,
        secret: prevState.secret,
        startedAt: prevState.startedAt,
        activeProfileId: prevState.activeProfileId,
        activeProfileName: prevState.activeProfileName,
        mode: prevState.mode,
        error: '',
        desiredRunning: false
      });
      await vpnExtension.stopVpnExtensionAbility(want);
      await new Promise<void>((resolve) => setTimeout(resolve, 350));
      await vpnBackgroundTask.clearNotifications();
      this.ledger = storageService.traffic();
      this.consecutiveStatsFails = 0;
      this.isRunning = false;
      this.groups = [];
      this.nodeMap = {};
      this.connections = [];
      this.snapshot = this.createStoppedSnapshot();

      this.isBusy = false;
      await this.startVpnCore(false);
    } catch (err) {
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      hilog.error(DOMAIN, TAG, 'Access control restart failed: %{public}s', msg);
      showToast(this.getUIContext(), msg);
    } finally {
      clearInterval(progressTimer);
      this.applyingTitle = '';
      this.applyingTarget = '';
      this.applyingSeconds = 0;
      this.isBusy = false;
    }
  }

  private async handleToggleVpn(): Promise<void> {
    if (this.isBusy) {
      return;
    }
    this.cancelAccessControlApply();
    const want: Want = {
      bundleName: APP_BUNDLE_NAME,
      abilityName: 'ClashVpnExtAbility'
    };

    if (this.isRunning) {
      this.isBusy = true;
      try {
        const prevState = storageService.loadVpnState();
        storageService.saveVpnState({
          running: prevState.running,
          controllerHost: prevState.controllerHost,
          controllerPort: prevState.controllerPort,
          secret: prevState.secret,
          startedAt: prevState.startedAt,
          activeProfileId: prevState.activeProfileId,
          activeProfileName: prevState.activeProfileName,
          mode: prevState.mode,
          error: '',
          desiredRunning: false
        });
        await vpnExtension.stopVpnExtensionAbility(want);
        await vpnBackgroundTask.clearNotifications();
        this.ledger = storageService.traffic();
        this.consecutiveStatsFails = 0;
        this.isRunning = false;
        if (this.prefs.showTrafficInNotice) {
          await notificationService.publishVpnNotice('Clash Via', this.strings.statusStopped, undefined, false,
            this.strings.extra['connect']);
        }
        this.groups = [];
        this.nodeMap = {};
        this.connections = [];
        this.snapshot = this.createStoppedSnapshot();
      } catch (err) {
        const msg = err instanceof Error ? err.message : JSON.stringify(err);
        showToast(this.getUIContext(), msg);
      } finally {
        this.isBusy = false;
        if (!this.isRunning && this.activeTab === 'proxies') { this.loadPreview(); }
      }
      return;
    }

    await this.startVpnCore(false);
  }

  private async startVpnCore(silent: boolean): Promise<boolean> {
    if (this.isBusy) {
      return false;
    }
    this.cancelAccessControlApply();
    const activeProf = this.getActiveProfile();
    if (activeProf === null) {
      if (!silent) {
        showToast(this.getUIContext(), this.strings.pleaseSelectProfile);
        this.activeTab = 'profiles';
      }
      return false;
    }

    const want: Want = {
      bundleName: APP_BUNDLE_NAME,
      abilityName: 'ClashVpnExtAbility'
    };

    this.vpnErrorReason = '';
    this.vpnErrorDetail = '';
    this.isBusy = true;
    this.clearPreview();
    const otherVpnBeforeStart = await this.hasOtherActiveVpn();
    try {
      const check = await profileService.validateYamlFileAsync(activeProf.filePath);
      if (!check.ok) {
        if (!silent) {
          this.showVpnStartError(check.error, otherVpnBeforeStart, false, '', true);
        }
        return false;
      }
      if (this.prefs.showTrafficInNotice) { await notificationService.ensurePermission(this.getHostContext()); }
      await vpnBackgroundTask.clearNotifications();
      storageService.saveVpnState({
        running: false,
        controllerHost: '127.0.0.1',
        controllerPort: this.overrideSettings.controllerPort,
        secret: '',
        startedAt: 0,
        activeProfileId: activeProf.id,
        activeProfileName: activeProf.name,
        mode: this.currentMode,
        error: '',
        desiredRunning: false
      });
      await vpnExtension.startVpnExtensionAbility(want);

      let started = false;
      let errMsg = '';
      let extReportedRunning = false;
      let apiFailCountAfterRunning = 0;
      let lastApiError = '';
      for (let attempt = 0; attempt < 20; attempt++) {
        await new Promise<void>((resolve) => setTimeout(resolve, 400));
        const st = storageService.loadVpnState();
        if (st.error.length > 0) {
          errMsg = st.error;
          break;
        }
        if (st.running) {
          extReportedRunning = true;
          clashApiService.configure(st.controllerHost, st.controllerPort, st.secret);
          const stats = await clashApiService.fetchStats();
          if (stats !== null && stats.running) {
            started = true;
            this.consecutiveStatsFails = 0;
            this.isRunning = true;
            this.currentMode = stats.mode;
            this.snapshot = stats;
            await this.refreshProxiesAndProviders();
            break;
          }
          lastApiError = clashApiService.getLastError();
          apiFailCountAfterRunning++;
          if (apiFailCountAfterRunning >= 5) {
            break;
          }
        }
      }
      if (!started) {
        await vpnExtension.stopVpnExtensionAbility(want).catch(() => {});
        await vpnBackgroundTask.clearNotifications();
        storageService.saveVpnState({
          running: false,
          controllerHost: '127.0.0.1',
          controllerPort: this.overrideSettings.controllerPort,
          secret: '',
          startedAt: 0,
          activeProfileId: activeProf.id,
          activeProfileName: activeProf.name,
          mode: this.currentMode,
          error: errMsg,
          desiredRunning: false
        });
        if (!silent) {
          const hasNetwork = await this.hasActiveNonVpnNetwork();
          this.showVpnStartError(errMsg, otherVpnBeforeStart, extReportedRunning, lastApiError, hasNetwork);
        }
        return false;
      }
      return true;
    } catch (err) {
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      hilog.error(DOMAIN, TAG, 'startVpnExtensionAbility failed: %{public}s', msg);
      if (!silent) {
        const hasNetwork = await this.hasActiveNonVpnNetwork();
        this.showVpnStartError(msg, otherVpnBeforeStart, false, '', hasNetwork);
      }
      return false;
    } finally {
      this.isBusy = false;
      if (!this.isRunning && this.activeTab === 'proxies') { this.loadPreview(); }
    }
  }

  private getModeDisplayLabel(mode: TunnelMode): string {
    if (mode === 'global') {
      return this.strings.modeGlobal;
    }
    if (mode === 'direct') {
      return this.strings.modeDirect;
    }
    return this.strings.modeRule;
  }

  private async handleSwitchMode(mode: TunnelMode): Promise<void> {
    this.modeSwitchLockUntil = Date.now() + 2500;
    this.currentMode = mode;

    const nextPrefs = this.prefs.clone();
    nextPrefs.selectedMode = mode;
    this.prefs = nextPrefs;
    storageService.savePreferences(nextPrefs);

    this.snapshot = {
      running: this.snapshot.running,
      upNow: this.snapshot.upNow,
      downNow: this.snapshot.downNow,
      upTotal: this.snapshot.upTotal,
      downTotal: this.snapshot.downTotal,
      connections: this.snapshot.connections,
      memory: this.snapshot.memory,
      mode: mode,
      uptimeSec: this.snapshot.uptimeSec,
      coreVersion: this.snapshot.coreVersion
    };

    const modeName = this.getModeDisplayLabel(mode);
    if (this.isRunning) {
      const ok = await clashApiService.patchMode(mode);
      if (ok) {
        this.activeGroupIndex = 0;
        await this.refreshProxiesAndProviders();
        showToast(this.getUIContext(), `${this.strings.switchedModePrefix}${modeName}`);
      } else {
        showToast(this.getUIContext(), this.strings.modeSwitchFailedToast);
      }
    } else {
      this.clearPreview();
      showToast(this.getUIContext(), `${this.strings.modePresetPrefix}${modeName}`);
    }
  }

  private async handleSelectProxy(groupName: string, proxyName: string): Promise<void> {
    const profile = this.getActiveProfile();
    const group = this.groups.find((entry: ProxyGroup) => entry.name === groupName);
    if (!profile || !group || group.all.indexOf(proxyName) < 0 || this.isBusy) { return; }
    if (this.isRunning && !(await clashApiService.selectProxy(groupName, proxyName))) { return; }
    const active = this.getActiveProfile();
    if (!active || profile.id !== active.id) { return; }
    let choices: NodeChoice[] = [];
    try {
      const prior = JSON.parse(active.choicesJson ?? '[]') as NodeChoice[];
      choices = prior.filter((item: NodeChoice) => item.group !== groupName);
    } catch (err) {}
    choices.push({ group: groupName, node: proxyName });
    active.choicesJson = JSON.stringify(choices);
    storageService.saveProfiles(this.profiles);
    if (this.isRunning) {
      await this.refreshProxiesAndProviders();
    } else {
      group.now = proxyName;
      this.groups = this.groups.slice();
    }
  }

  private async handleTestGroupDelay(groupName: string): Promise<void> {
    if (this.isBusy || this.loadingPreview || this.testingGroupName.length > 0) {
      return;
    }
    this.testingGroupName = groupName;
    try {
      const group = this.groups.find((item: ProxyGroup) => item.name === groupName);
      if (!this.isRunning) {
        if (group) { await this.loadPreview(group.all); }
        return;
      }
      // Limit simultaneous handshakes for selectors. Keep native group tests for
      // URLTest/Fallback groups, which can use their own health-check URLs.
      if (group && group.type === 'Selector' && group.all.length > 8) {
        const profileId = this.getActiveProfile()?.id;
        const url = this.prefs.testUrl;
        const names = Array.from(new Set<string>(group.all));
        let cursor = 0;
        const worker = async (): Promise<void> => {
          while (cursor < names.length && this.isRunning && !this.isBusy &&
            this.getActiveProfile()?.id === profileId) {
            const name = names[cursor++];
            await clashApiService.testProxyDelay(name, url, 5000);
          }
        };
        const workers: Promise<void>[] = [];
        for (let i = 0; i < 8; i++) { workers.push(worker()); }
        await Promise.all(workers);
      } else {
        await clashApiService.testGroupDelay(groupName, this.prefs.testUrl, 5000);
      }
      await this.refreshProxiesAndProviders();
    } finally {
      this.testingGroupName = '';
    }
  }

  private async handleTestSingleDelay(proxyName: string): Promise<void> {
    if (this.isBusy || this.loadingPreview || this.testingNodeName.length > 0) {
      return;
    }
    this.testingNodeName = proxyName;
    try {
      if (!this.isRunning) { await this.loadPreview([proxyName]); return; }
      const id = this.getActiveProfile()?.id;
      const delay = await clashApiService.testProxyDelay(proxyName, this.prefs.testUrl, 5000);
      if (!this.isRunning || id !== this.getActiveProfile()?.id) { return; }
      const existing = this.nodeMap[proxyName];
      const nextMap: Record<string, ProxyNode> = {};
      const keys = Object.keys(this.nodeMap);
      for (let i = 0; i < keys.length; i++) {
        nextMap[keys[i]] = this.nodeMap[keys[i]];
      }
      nextMap[proxyName] = {
        name: proxyName,
        type: existing !== undefined ? existing.type : 'Proxy',
        delay: delay > 0 ? delay : -1,
        alive: delay > 0,
        udp: existing !== undefined ? existing.udp : false
      };
      this.nodeMap = nextMap;
    } finally {
      this.testingNodeName = '';
    }
  }

  private async handleTestAllLatency(): Promise<void> {
    if (!this.isRunning) {
      if (!this.getActiveProfile()) { showToast(this.getUIContext(), this.strings.pleaseSelectProfile); return; }
      if (this.loadingPreview || this.isBusy) { return; }
      if (!this.groups.length) { await this.loadPreview(); }
      const primary = this.getPrimaryGroup();
      if (!primary || this.isRunning) { return; }
      this.testingGroupName = primary.name;
      try {
        const names = new Set<string>();
        this.groups.forEach((g: ProxyGroup) => g.all.forEach((n: string) => { names.add(n); }));
        await this.loadPreview(Array.from(names));
      } finally { this.testingGroupName = ''; }
      return;
    }
    const grp = this.getPrimaryGroup();
    if (grp !== null) {
      await this.handleTestGroupDelay(grp.name);
      showToast(this.getUIContext(), this.strings.delayTestBtn);
    }
  }

  private async handleUpdateProxyProvider(name: string): Promise<void> {
    this.updatingProviderName = name;
    try {
      await clashApiService.updateProxyProvider(name);
      await this.refreshProxiesAndProviders();
    } finally {
      this.updatingProviderName = '';
    }
  }

  private async handleUpdateRuleProvider(name: string): Promise<void> {
    this.updatingProviderName = name;
    try {
      await clashApiService.updateRuleProvider(name);
      await this.refreshProxiesAndProviders();
    } finally {
      this.updatingProviderName = '';
    }
  }

  private async handleUpdateAllProviders(): Promise<void> {
    for (let i = 0; i < this.proxyProviders.length; i++) {
      this.updatingProviderName = this.proxyProviders[i].name;
      await clashApiService.updateProxyProvider(this.proxyProviders[i].name);
    }
    for (let i = 0; i < this.ruleProviders.length; i++) {
      this.updatingProviderName = this.ruleProviders[i].name;
      await clashApiService.updateRuleProvider(this.ruleProviders[i].name);
    }
    this.updatingProviderName = '';
    await this.refreshProxiesAndProviders();
  }

  private async applyLive(id: string, action: string = 'refresh'): Promise<boolean> {
    if (this.isBusy) { return false; }
    if (!this.isRunning) {
      this.clearPreview();
      if (this.activeTab === 'proxies' && action !== 'switch') { this.loadPreview(); }
      return true;
    }
    this.isBusy = true;
    const profile = this.profiles.find((item: ProfileItem) => item.id === id);
    this.applyingTarget = profile?.name || '';
    this.applyingSeconds = 0;
    this.applyingTitle = action === 'switch' ? (this.strings.extra['switching']) :
      (action === 'lan' ? (this.strings.extra['sharingProgress']) :
        (this.strings.extra['applying']));
    const started = Date.now();
    try {
      const state = storageService.loadVpnState();
      const request: ReloadRequest = { token: Date.now(), session: state.startedAt, profileId: id, result: '' };
      storageService.writeReload(request, false);
      for (let i = 0; i < 150; i++) {
        await new Promise<void>(resolve => setTimeout(resolve, 200));
        this.applyingSeconds = Math.floor((Date.now() - started) / 1000);
        const reply = storageService.readReload(true);
        if (!reply || reply.token !== request.token || reply.session !== request.session) { continue; }
        if (reply.result !== 'ok') { break; }
        this.groups = [];
        this.nodeMap = {};
        this.connections = [];
        this.activeGroupIndex = 0;
        this.refreshProxiesAndProviders().catch(() => {});
        return true;
      }
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Live reload unavailable');
    } finally {
      this.applyingTitle = '';
      this.applyingTarget = '';
      this.isBusy = false;
    }
    showToast(this.getUIContext(), this.strings.extra['applyError']);
    return false;
  }

  private syncPresetDns(): void {
    const settings = this.overrideSettings.clone();
    settings.oneClickDns = this.getActiveProfile()?.presetDns === true;
    this.overrideSettings = settings;
  }

  private setPresetDns(id: string, enabled: boolean): void {
    const profile = this.profiles.find((item: ProfileItem) => item.id === id);
    if (!profile) { return; }
    profile.presetDns = enabled;
    storageService.saveProfiles(this.profiles);
  }

  private async saveMeta(next: MetaFeatureSettings): Promise<void> {
    if (this.isBusy) { return; }
    const prev = this.metaSettings;
    const active = this.getActiveProfile();
    this.metaSettings = next;
    storageService.saveMetaSettings(next);
    if (active && prev.unifiedDelay !== next.unifiedDelay && !(await this.applyLive(active.id, 'delay'))) {
      this.metaSettings = prev;
      storageService.saveMetaSettings(prev);
    }
  }

  private async saveOverride(next: OverrideSettings): Promise<void> {
    const prev = this.overrideSettings;
    const active = this.getActiveProfile();
    if (this.isBusy) { return; }
    const presetChanged = prev.oneClickDns !== next.oneClickDns;
    if (presetChanged && !active) { return; }
    if (active && (presetChanged || active.presetDns)) {
      this.setPresetDns(active.id, next.oneClickDns);
    }
    this.overrideSettings = next;
    storageService.saveOverrideSettings(next);
    const dnsChanged = prev.oneClickDns !== next.oneClickDns || prev.appendSystemDns !== next.appendSystemDns ||
      prev.dnsProxyNameserver !== next.dnsProxyNameserver;
    if ((prev.allowLan !== next.allowLan || dnsChanged) && active &&
      !(await this.applyLive(active.id, dnsChanged ? 'dns' : 'lan'))) {
      if (presetChanged) { this.setPresetDns(active.id, prev.oneClickDns); }
      this.overrideSettings = prev;
      storageService.saveOverrideSettings(prev);
    }
  }

  private async handleActivateProfile(id: string): Promise<void> {
    if (this.isBusy || this.getActiveProfile()?.id === id) { return; }
    if (this.updatingProfileIds.length > 0) {
      showToast(this.getUIContext(), this.strings.extra['wait']);
      return;
    }
    if (!(await this.applyLive(id, 'switch'))) { return; }
    const next: ProfileItem[] = [];
    for (let i = 0; i < this.profiles.length; i++) {
      const p = this.profiles[i];
      next.push({
        id: p.id,
        name: p.name,
        type: p.type,
        url: p.url,
        filePath: p.filePath,
        updatedAt: p.updatedAt,
        updateIntervalMin: p.updateIntervalMin,
        upload: p.upload,
        download: p.download,
        total: p.total,
        expire: p.expire,
        choicesJson: p.choicesJson,
        presetDns: p.presetDns,
        active: p.id === id
      });
    }
    this.profiles = next;
    storageService.saveProfiles(next);
    this.syncPresetDns();
    showToast(this.getUIContext(), this.strings.profileActivated);
  }

  private async handleRefreshProfile(id: string): Promise<void> {
    let target: ProfileItem | null = null;
    for (let i = 0; i < this.profiles.length; i++) {
      if (this.profiles[i].id === id) {
        target = this.profiles[i];
        break;
      }
    }
    if (target === null) {
      return;
    }
    this.updatingProfileIds = this.updatingProfileIds.concat([id]);
    try {
      const res = await profileService.refreshProfile(target);
      if (res.ok && res.profile !== null) {
        const next: ProfileItem[] = [];
        for (let i = 0; i < this.profiles.length; i++) {
          if (this.profiles[i].id === id) {
            res.profile.active = this.profiles[i].active;
            res.profile.choicesJson = this.profiles[i].choicesJson;
            res.profile.presetDns = this.profiles[i].presetDns;
          }
          next.push(this.profiles[i].id === id ? res.profile : this.profiles[i]);
        }
        this.profiles = next;
        storageService.saveProfiles(next);
        if (res.profile.active && !(await this.applyLive(id))) { return; }
        showToast(this.getUIContext(), this.strings.profileUpdatedToast);
      } else {
        showToast(this.getUIContext(), `${this.strings.profileUpdateFailedToast}${res.error}`);
      }
    } finally {
      const remaining: string[] = [];
      for (let i = 0; i < this.updatingProfileIds.length; i++) {
        if (this.updatingProfileIds[i] !== id) {
          remaining.push(this.updatingProfileIds[i]);
        }
      }
      this.updatingProfileIds = remaining;
    }
  }

  private async handleRefreshAllProfiles(): Promise<void> {
    if (this.isUpdatingAllProfiles) {
      return;
    }
    this.isUpdatingAllProfiles = true;
    try {
      for (let i = 0; i < this.profiles.length; i++) {
        if (this.profiles[i].type === 'url') {
          await this.handleRefreshProfile(this.profiles[i].id);
        }
      }
    } finally {
      this.isUpdatingAllProfiles = false;
    }
  }

  private async handleImportUrl(name: string, url: string, intervalMin: number): Promise<boolean> {
    const res = await profileService.importFromUrl(name, url, intervalMin, this.profiles);
    if (res.ok && res.profile !== null) {
      const next = this.profiles.concat([res.profile]);
      this.profiles = next;
      storageService.saveProfiles(next);
      showToast(this.getUIContext(), this.strings.profileUpdatedToast);
      return true;
    }
    showToast(this.getUIContext(), `${this.strings.profileUpdateFailedToast}${res.error}`);
    return false;
  }

  private async handleImportLocalFile(name: string, uri: string): Promise<boolean> {
    const res = await profileService.importFromLocalFile(uri, name, this.profiles);
    if (res.ok && res.profile !== null) {
      const next = this.profiles.concat([res.profile]);
      this.profiles = next;
      storageService.saveProfiles(next);
      showToast(this.getUIContext(), this.strings.profileUpdatedToast);
      return true;
    }
    if (res.error !== 'CANCELLED') {
      showToast(this.getUIContext(), `${this.strings.profileUpdateFailedToast}${res.error}`);
    }
    return false;
  }

  private handleCreateManual(name: string, yamlText: string): boolean {
    const res = profileService.createManualProfile(name, yamlText, this.profiles);
    if (res.ok && res.profile !== null) {
      const next = this.profiles.concat([res.profile]);
      this.profiles = next;
      storageService.saveProfiles(next);
      showToast(this.getUIContext(), this.strings.yamlValidToast);
      return true;
    }
    showToast(this.getUIContext(), `${this.strings.yamlInvalidToast}${res.error}`);
    return false;
  }

  private handleSaveProfileMeta(id: string, name: string, url: string, intervalMin: number): void {
    const next: ProfileItem[] = [];
    for (let i = 0; i < this.profiles.length; i++) {
      const p = this.profiles[i];
      if (p.id === id) {
        next.push({
          id: p.id,
          name: name.trim().length > 0 ? name.trim() : p.name,
          type: p.type,
          url: url.trim(),
          filePath: p.filePath,
          updatedAt: p.updatedAt,
          updateIntervalMin: intervalMin,
          upload: p.upload,
          download: p.download,
          total: p.total,
          expire: p.expire,
          choicesJson: p.choicesJson,
          presetDns: p.presetDns,
          active: p.active
        });
      } else {
        next.push(p);
      }
    }
    this.profiles = next;
    storageService.saveProfiles(next);
  }

  private handleLoadYaml(id: string): string {
    for (let i = 0; i < this.profiles.length; i++) {
      if (this.profiles[i].id === id) {
        return storageService.readProfileYaml(this.profiles[i].filePath);
      }
    }
    return '';
  }

  private handleSaveYaml(id: string, yamlText: string): string {
    const res = profileService.validateYamlContent(yamlText);
    if (!res.ok) {
      return res.error;
    }
    for (let i = 0; i < this.profiles.length; i++) {
      if (this.profiles[i].id === id) {
        storageService.writeProfileYaml(this.profiles[i].filePath, yamlText);
        if (this.profiles[i].active) { this.applyLive(id); }
        showToast(this.getUIContext(), this.strings.yamlValidToast);
        break;
      }
    }
    return '';
  }

  private handleDuplicateProfile(id: string): void {
    for (let i = 0; i < this.profiles.length; i++) {
      if (this.profiles[i].id === id) {
        const copy = profileService.duplicateProfile(this.profiles[i]);
        const next = this.profiles.concat([copy]);
        this.profiles = next;
        storageService.saveProfiles(next);
        break;
      }
    }
  }

  private handleDeleteProfile(id: string): void {
    if (this.isBusy || (this.isRunning && this.getActiveProfile()?.id === id)) {
      showToast(this.getUIContext(), this.strings.extra['stopFirst']);
      return;
    }
    const next: ProfileItem[] = [];
    let removedActive = false;
    for (let i = 0; i < this.profiles.length; i++) {
      const p = this.profiles[i];
      if (p.id === id) {
        removedActive = p.active;
        storageService.deleteProfileYaml(p.filePath);
      } else {
        next.push(p);
      }
    }
    if (removedActive) { this.clearPreview(); }
    if (removedActive && next.length > 0) {
      next[0].active = true;
    }
    this.profiles = next;
    storageService.saveProfiles(next);
    this.syncPresetDns();
    showToast(this.getUIContext(), this.strings.profileDeletedToast);
  }

  private getNavLabel(tab: NavTab): string {
    if (tab === 'dashboard') { return this.strings.navDashboard; }
    if (tab === 'proxies') { return this.strings.navProxies; }
    if (tab === 'profiles') { return this.strings.navProfiles; }
    if (tab === 'logs') { return this.strings.navLogs; }
    return this.strings.navSettings;
  }

  private getNavIconResource(tab: NavTab, active: boolean): Resource {
    if (tab === 'dashboard') {
      return active ? $r('app.media.ic_nav_dashboard_active') : $r('app.media.ic_nav_dashboard');
    }
    if (tab === 'proxies') {
      return active ? $r('app.media.ic_nav_proxies_active') : $r('app.media.ic_nav_proxies');
    }
    if (tab === 'profiles') {
      return active ? $r('app.media.ic_nav_profiles_active') : $r('app.media.ic_nav_profiles');
    }
    if (tab === 'logs') {
      return active ? $r('app.media.ic_nav_logs_active') : $r('app.media.ic_nav_logs');
    }
    return active ? $r('app.media.ic_nav_settings_active') : $r('app.media.ic_nav_settings');
  }

  private handleTouch(key: string, event: TouchEvent): void {
    if (event.type === TouchType.Down) {
      if (event.touches.length > 0) {
        this.touchStartX = event.touches[0].windowX;
        this.touchStartY = event.touches[0].windowY;
      }
      this.pressedKey = key;
    } else if (event.type === TouchType.Move) {
      if (this.pressedKey === key && event.touches.length > 0) {
        const dx = Math.abs(event.touches[0].windowX - this.touchStartX);
        const dy = Math.abs(event.touches[0].windowY - this.touchStartY);
        if (dx > 10 || dy > 10) {
          this.pressedKey = '';
        }
      }
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      if (this.pressedKey === key) {
        this.pressedKey = '';
      }
    }
  }

  private handleHover(key: string, isHover: boolean): void {
    const next: string[] = [];
    for (let i = 0; i < this.hoverStack.length; i++) {
      if (this.hoverStack[i] !== key) {
        next.push(this.hoverStack[i]);
      }
    }
    if (isHover) {
      next.push(key);
    }
    this.hoverStack = next;
    this.hoveredKey = next.length > 0 ? next[next.length - 1] : '';
  }

  private clearHover(): void {
    if (this.hoverStack.length > 0 || this.hoveredKey.length > 0) {
      this.hoverStack = [];
      this.hoveredKey = '';
    }
  }

  private resolveBg(
    key: string,
    normalBg: ResourceColor,
    hoverBg: ResourceColor,
    pressedBg: ResourceColor
  ): ResourceColor {
    if (this.pressedKey === key) {
      return pressedBg;
    }
    if (this.hoveredKey === key) {
      return hoverBg;
    }
    return normalBg;
  }

  private async resolveLocalUpdateProxy(): Promise<UpdateProxyConfig | undefined> {
    if (!this.isRunning) {
      return undefined;
    }
    let port = await clashApiService.fetchLocalProxyPort();
    if (port <= 0) {
      if (this.overrideSettings.mixedPort > 0) {
        port = this.overrideSettings.mixedPort;
      } else if (this.overrideSettings.httpPort > 0) {
        port = this.overrideSettings.httpPort;
      } else {
        port = 7890;
      }
    }
    let username: string | undefined = undefined;
    let password: string | undefined = undefined;
    const authRaw = this.overrideSettings.authentication.trim();
    if (authRaw.length > 0) {
      const entries = authRaw.split(/[\r\n,]+/);
      for (let i = 0; i < entries.length; i++) {
        const entry = entries[i].trim();
        if (entry.length === 0) {
          continue;
        }
        const colonIdx = entry.indexOf(':');
        if (colonIdx > 0 && colonIdx < entry.length - 1) {
          username = entry.substring(0, colonIdx);
          password = entry.substring(colonIdx + 1);
        }
        break;
      }
    }
    const cfg: UpdateProxyConfig = {
      host: '127.0.0.1',
      port: port,
      username: username,
      password: password
    };
    return cfg;
  }

  private async handleCheckUpdate(silent: boolean): Promise<void> {
    if (this.isCheckingUpdate) {
      return;
    }
    this.isCheckingUpdate = true;
    try {
      const localProxy = await this.resolveLocalUpdateProxy();
      const beta = this.prefs.receiveBeta;
      const res = await updateService.checkForUpdates(localProxy, beta);
      if (beta !== this.prefs.receiveBeta) { return; }
      if (!res.success) {
        if (!silent) {
          const code = res.errorMessage.match(/HTTP [0-9]{3}/);
          const restricted = code && (code[0] === 'HTTP 403' || code[0] === 'HTTP 429');
          const msg = restricted ? (this.strings.updateCheckFailed.startsWith('检查') ?
            'GitHub 拒绝请求或已限流，请稍后重试 (' + code[0] + ')' : 'GitHub API · ' + code[0]) :
            code ? this.strings.updateCheckFailed + ' (' + code[0] + ')' : this.strings.updateCheckFailed;
          showToast(this.getUIContext(), msg);
        }
        return;
      }
      if (res.hasUpdate) {
        this.latestVersionFound = res.latestVersion;
        if (!silent) {
          this.updateModalInfo = res;
        }
      } else {
        this.latestVersionFound = '';
        if (!silent) {
          showToast(this.getUIContext(), `${this.strings.updateAlreadyLatest} (v${res.currentVersion})`);
        }
      }
    } finally {
      this.isCheckingUpdate = false;
    }
  }

  private toggleNavRail(): void {
    this.clearHover();
    const next = this.prefs.clone();
    next.railCollapsed = !next.railCollapsed;
    storageService.savePreferences(next);
    this.getUIContext().animateTo({ duration: 360, curve: settle() }, () => {
      this.prefs = next;
    });
  }

  @State private navPreview: string = '';
  private readonly tabs: NavTab[] = ['dashboard', 'proxies', 'profiles', 'logs', 'settings'];
  private previousTab: NavTab = 'dashboard';
  private pageDirection: number = 1;

  private onTabChanged(): void {
    this.flushAccessChanges();
    if (this.dialogOwner.length > 0) { this.dialogBack++; }
    this.closeMenu();
    this.pageDirection = this.tabs.indexOf(this.activeTab) > this.tabs.indexOf(this.previousTab) ? 1 : -1;
    this.previousTab = this.activeTab;
    if (this.activeTab === 'proxies' && !this.isRunning) { this.loadPreview(); }
  }

  private tabTransitionEffect(): TransitionEffect {
    const delta = this.pageDirection * 22;
    const enter = TransitionEffect.translate({
      x: this.isWideScreen() ? 0 : delta, y: this.isWideScreen() ? delta : 0
    }).combine(TransitionEffect.opacity(0)).animation({ duration: 330, curve: settle() });
    return TransitionEffect.asymmetric(enter, TransitionEffect.opacity(0).animation({ duration: 90, curve: Curve.EaseIn }));
  }

  private selectTab(tab: NavTab): void {
    this.clearHover();
    if (tab === 'settings') {
      this.closeMenu();
      this.settingsSubPage = '';
    }
    this.activeTab = tab;
    if (tab === 'proxies' && this.isRunning) { this.refreshProxiesAndProviders(); }
  }

  private previewTab(index: number): void {
    this.navPreview = index < 0 ? '' : this.tabs[index];
  }

  private syncDockInset(): void {
    this.dockInset = this.isWideScreen() ? 0 : 70 + Math.max(10, this.navBarHeight + 6);
  }

  private railItemHeight(): number {
    if (this.prefs.railCollapsed) { return this.isCompactHeight() ? 52 : 60; }
    return this.isCompactHeight() ? 40 : 46;
  }

  @Builder
  buildNavRail() {
    Stack() {
      if (this.palette.liquid) {
        Column().width('100%').height('100%').borderRadius(28)
          .attributeModifier(new GlassSurface(this.palette, 'railLight'))
          .hitTestBehavior(HitTestMode.None)
      }

      // A real color layer is always painted, even when the system drops the material.
      Column().width('100%').height('100%')
        .backgroundColor(this.palette.bgRail)
        .hitTestBehavior(HitTestMode.None)

      if (this.palette.liquid) {
        Column().width('100%').height('100%')
          .linearGradient({ angle: 145, colors: this.palette.isDark ?
            [['#24D5EAFF', 0], ['#03162842', 0.32], ['#144EA0B4', 1]] :
            [['#80FFFFFF', 0], ['#07FFFFFF', 0.35], ['#1D8EBDED', 1]] })
          .borderRadius(28)
          .border({ width: 0.8, color: this.palette.isDark ? '#35E2F3FF' : '#CCFFFFFF' })
          .hitTestBehavior(HitTestMode.None)
        Column().width('100%').height('100%')
          .radialGradient({ center: ['50%', this.railLightY], radius: this.prefs.railCollapsed ? 80 : 138,
            colors: [[this.palette.isDark ? '#4269C3FF' : '#5282CEFF', 0], ['#0080CFFF', 1]] })
          .opacity(this.railTouched ? 1 : 0)
          .hitTestBehavior(HitTestMode.None)
      }
      this.buildRailContent()
    }
    .width(this.prefs.railCollapsed ? 88 : 220)
    .height('100%').borderRadius(28).clip(true)
    .onTouch((event: TouchEvent) => {
      if (!this.palette.liquid) { return; }
      if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseOut }, () => { this.railTouched = false; });
      } else if (event.touches.length > 0) {
        this.railLightY = Math.max(0, Math.min(this.railViewport, event.touches[0].y));
        this.railTouched = true;
      }
    })
  }

  @Builder
  buildRailContent() {
    Scroll() {
      Column() {
        Column() {
          if (this.prefs.railCollapsed) {
            Column({ space: 10 }) {
              Image($r('app.media.startIcon'))
                .width(36)
                .height(36)
                .borderRadius(10)
                .clip(true)
                .objectFit(ImageFit.Cover)

              Row() {
                Image($r('app.media.ic_sidebar_expand'))
                  .width(18)
                  .height(18)
                  .fillColor(this.palette.textSecondary)
              }
              .width(38)
              .height(30)
              .justifyContent(FlexAlign.Center)
              .borderRadius(9)
              .backgroundColor(this.resolveBg('rail_expand', this.palette.bgElevated, this.palette.bgHover, this.palette.bgPressed))
              .border({ width: 1, color: this.hoveredKey === 'rail_expand' ? this.palette.borderHover : this.palette.border })
              .hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                this.handleHover('rail_expand', isHover);
              })
              .onTouch((ev: TouchEvent) => {
                this.handleTouch('rail_expand', ev);
              })
              .onClick(() => {
                this.toggleNavRail();
              })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Center)
            .padding({
              top: this.isCompactHeight() ? 10 : 16,
              bottom: this.isCompactHeight() ? 10 : 16
            })
          } else {
            Row({ space: 10 }) {
              Image($r('app.media.startIcon'))
                .width(36)
                .height(36)
                .borderRadius(10)
                .clip(true)
                .objectFit(ImageFit.Cover)

              Column({ space: 1 }) {
                Text(this.strings.appName)
                  .fontSize(this.sz(16))
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette.textPrimary)
                  .maxLines(1)
                Text('HarmonyOS NEXT')
                  .fontSize(this.sz(11))
                  .fontColor(this.palette.textMuted)
                  .maxLines(1)
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Row() {
                Image($r('app.media.ic_sidebar_collapse'))
                  .width(18)
                  .height(18)
                  .fillColor(this.palette.textSecondary)
              }
              .width(32)
              .height(32)
              .justifyContent(FlexAlign.Center)
              .borderRadius(9)
              .backgroundColor(this.resolveBg('rail_collapse', this.palette.bgElevated, this.palette.bgHover, this.palette.bgPressed))
              .border({ width: 1, color: this.hoveredKey === 'rail_collapse' ? this.palette.borderHover : this.palette.border })
              .hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                this.handleHover('rail_collapse', isHover);
              })
              .onTouch((ev: TouchEvent) => {
                this.handleTouch('rail_collapse', ev);
              })
              .onClick(() => {
                this.toggleNavRail();
              })
            }
            .width('100%')
            .padding({
              left: 14,
              right: 12,
              top: this.isCompactHeight() ? 10 : 16,
              bottom: this.isCompactHeight() ? 10 : 20
            })
          }

          Column() {
            SlidingSelection({
              selected: this.tabs.indexOf(this.activeTab), count: this.tabs.length, vertical: true,
              allowDrag: this.railViewport > 0 && this.railExtent <= this.railViewport + 0.5,
              gap: this.isCompactHeight() ? 4 : 6, itemHeight: this.railItemHeight(),
              radius: this.prefs.railCollapsed ? 14 : 20, fill: this.palette.bgChipActive, indicatorStroke: Color.Transparent,
              onPreview: (index: number) => this.previewTab(index),
              onSelect: (index: number) => this.selectTab(this.tabs[index])
            }) {
              Column({ space: this.isCompactHeight() ? 4 : 6 }) {
                ForEach(this.tabs, (tab: string) => {
                  Flex({
                    direction: this.prefs.railCollapsed ? FlexDirection.Column : FlexDirection.Row,
                    alignItems: ItemAlign.Center,
                    justifyContent: this.prefs.railCollapsed ? FlexAlign.Center : FlexAlign.Start
                  }) {
                    Stack({ alignContent: Alignment.TopEnd }) {
                      Image(this.getNavIconResource(tab as NavTab, (this.navPreview || this.activeTab) === tab))
                        .width(this.prefs.railCollapsed ? 22 : 20)
                        .height(this.prefs.railCollapsed ? 22 : 20)
                        .fillColor((this.navPreview || this.activeTab) === tab ? this.palette.accent : this.palette.textSecondary)

                      if (tab === 'settings' && this.latestVersionFound.length > 0) {
                        Column()
                          .width(7)
                          .height(7)
                          .borderRadius(3.5)
                          .backgroundColor(this.palette.danger)
                          .margin({ top: -2, right: -3 })
                      }
                    }
                    if (this.prefs.railCollapsed) {
                      Text(this.getNavLabel(tab as NavTab))
                        .fontSize(this.sz(11)).minFontSize(9).maxFontSize(this.sz(11))
                        .fontWeight((this.navPreview || this.activeTab) === tab ? 600 : 400)
                        .fontColor((this.navPreview || this.activeTab) === tab ? this.palette.accent : this.palette.textSecondary)
                        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                        .textAlign(TextAlign.Center).width('100%').margin({ top: 3 })
                    } else {
                      Text(this.getNavLabel(tab as NavTab))
                        .margin({ left: 12 })
                        .fontSize(this.sz(14.5))
                        .fontWeight((this.navPreview || this.activeTab) === tab ? 600 : FontWeight.Medium)
                        .fontColor((this.navPreview || this.activeTab) === tab ? this.palette.accent : this.palette.textPrimary)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .flexShrink(1)
                    }
                  }
                  .width('100%')
                  .height(this.railItemHeight())
                  .padding(this.prefs.railCollapsed ? 3 : { left: 14, right: 12 })
                  .borderRadius(this.prefs.railCollapsed ? 14 : 20)
                  .backgroundColor(this.navPreview.length > 0 || this.activeTab === tab ? Color.Transparent :
                    this.resolveBg(`rail_tab_${tab}`, Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
                  .hoverEffect(HoverEffect.None)
                  .onHover((isHover: boolean) => {
                    this.handleHover(`rail_tab_${tab}`, isHover);
                  })
                  .onTouch((ev: TouchEvent) => {
                    this.handleTouch(`rail_tab_${tab}`, ev);
                  })
                  .onClick(() => this.selectTab(tab as NavTab))
                }, (tab: string) => `${tab}_${this.activeTab === tab}_${this.prefs.railCollapsed}_${tab === 'settings' && this.latestVersionFound.length > 0}`)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          }
          .width(this.prefs.railCollapsed ? 70 : '100%')
          .padding(this.prefs.railCollapsed ? 0 : { left: 10, right: 10 })
        }
        .width('100%')

        Column() {
          if (this.prefs.railCollapsed) {
            Column({ space: 5 }) {
              if (this.isBusy) {
                LoadingProgress().width(22).height(22).color(this.palette.accent)
              } else {
                SymbolGlyph($r('sys.symbol.power')).fontSize(22)
                  .fontColor([this.isRunning ? this.palette.success : this.palette.textSecondary])
              }
              if (this.isRunning) {
                Text('↓ ' + formatSpeed(this.snapshot.downNow))
                  .fontSize(11).minFontSize(8).maxFontSize(11).maxLines(1)
                  .width('100%').textAlign(TextAlign.Center).fontColor(this.palette.textPrimary)
                Text('↑ ' + formatSpeed(this.snapshot.upNow))
                  .fontSize(11).minFontSize(8).maxFontSize(11).maxLines(1)
                  .width('100%').textAlign(TextAlign.Center).fontColor(this.palette.textSecondary)
              } else {
                Text(this.strings.statusStopped).fontSize(11).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(this.palette.textSecondary)
              }
            }
            .width(70).padding({ top: 10, bottom: 10, left: 3, right: 3 })
            .borderRadius(14)
            .backgroundColor(this.resolveBg('rail_vpn_collapsed',
              this.isRunning ? this.palette.bgChipActive : this.palette.bgElevated,
              this.palette.bgHover, this.palette.bgPressed))
            .accessibilityText(this.isRunning ? this.strings.tapToStop : this.strings.tapToStart)
            .margin({ top: 12, bottom: this.isCompactHeight() ? 10 : 16 })
            .enabled(!this.isBusy)
            .hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              if (!this.isBusy) {
                this.handleHover('rail_vpn_collapsed', isHover);
              }
            })
            .onTouch((ev: TouchEvent) => {
              if (!this.isBusy) {
                this.handleTouch('rail_vpn_collapsed', ev);
              }
            })
            .onClick(() => {
              this.handleToggleVpn();
            })
          } else {
            Column({ space: 6 }) {
              Row({ space: 8 }) {
                if (this.isBusy) {
                  LoadingProgress().width(12).height(12).color(this.palette.accent)
                } else {
                  Column()
                    .width(8)
                    .height(8)
                    .borderRadius(4)
                    .backgroundColor(this.isRunning ? this.palette.success : this.palette.textMuted)
                }
                Text(this.isRunning ? this.strings.statusRunning : this.strings.statusStopped)
                  .fontSize(this.sz(12.5))
                  .fontWeight(600)
                  .fontColor(this.palette.textPrimary)
                  .layoutWeight(1)

                Row() {
                  SymbolGlyph($r('sys.symbol.power'))
                .fontSize(this.sz(16))
                .fontColor([this.isRunning ? this.palette.success : this.palette.accent])
                }
                .width(24)
                .height(24)
                .justifyContent(FlexAlign.Center)
                .borderRadius(8)
                .backgroundColor(this.isRunning ? this.palette.bgDangerSoft : this.palette.bgChipActive)
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              if (this.isRunning) {
                Text(`↓ ${formatSpeed(this.snapshot.downNow)} · ↑ ${formatSpeed(this.snapshot.upNow)}`)
                  .fontSize(this.sz(11.5))
                  .fontColor(this.palette.textSecondary)
                  .maxLines(1)
                  .alignSelf(ItemAlign.Start)
              } else {
                Text(this.strings.tapToStartVpn)
                  .fontSize(this.sz(11))
                  .fontColor(this.palette.accent)
                  .maxLines(1)
                  .alignSelf(ItemAlign.Start)
              }
            }
            .width('100%')
            .padding(12)
            .borderRadius(14)
            .backgroundColor(
              this.resolveBg(
                'rail_vpn_expanded',
                this.isRunning ? this.palette.bgChipActive : this.palette.bgElevated,
                this.isRunning ? this.palette.bgChipActiveHover : this.palette.bgHover,
                this.palette.bgPressed
              )
            )
            .border({
              width: 1,
              color: this.isRunning
                ? this.palette.borderActive
                : (this.hoveredKey === 'rail_vpn_expanded' ? this.palette.borderHover : this.palette.border)
            })
            .enabled(!this.isBusy)
            .hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              if (!this.isBusy) {
                this.handleHover('rail_vpn_expanded', isHover);
              }
            })
            .onTouch((ev: TouchEvent) => {
              if (!this.isBusy) {
                this.handleTouch('rail_vpn_expanded', ev);
              }
            })
            .onClick(() => {
              this.handleToggleVpn();
            })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding(
          this.prefs.railCollapsed
            ? 0
            : { left: 12, right: 12, top: 12, bottom: this.isCompactHeight() ? 10 : 16 }
        )
      }
      .width('100%')
      .constraintSize({ minHeight: this.railViewport })
      .justifyContent(FlexAlign.SpaceBetween)
      .onAreaChange((_: Area, area: Area) => { this.railExtent = Number(area.height); })
    }
    .width('100%')
    .onAreaChange((_: Area, area: Area) => { this.railViewport = Number(area.height); })
    .scrollable(ScrollDirection.Vertical)
    .enableScrollInteraction(this.railViewport > 0 && this.railExtent > this.railViewport + 0.5)
    .edgeEffect(EdgeEffect.None)
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Auto)
    .backgroundColor(Color.Transparent)
  }

  private trackDock(event: GestureEvent): void {
    const finger = event.fingerList[0];
    if (!finger || this.dockWidth <= 10) { return; }
    this.dockTracking = true;
    this.dockX = 2 * Math.tanh(event.offsetX / 100);
    this.dockY = 1.5 * Math.tanh(event.offsetY / 60);
    const index = Math.floor((finger.localX - 5) * this.tabs.length / (this.dockWidth - 10));
    this.dockTarget = Math.max(0, Math.min(this.tabs.length - 1, index));
  }

  private releaseDock(commit: boolean): void {
    const target = this.dockTarget >= 0 ? this.tabs[this.dockTarget] : this.activeTab;
    this.dockTarget = -1;
    this.dockTracking = false;
    this.dockX = 0;
    this.dockY = 0;
    if (commit && target !== this.activeTab) { this.selectTab(target); }
  }

  @Builder
  buildLegacyBar() {
    Row() {
      ForEach(this.tabs, (tab: string) => {
        Column({ space: 3 }) {
          Stack({ alignContent: Alignment.TopEnd }) {
            Image(this.getNavIconResource(tab as NavTab, this.activeTab === tab))
              .width(23)
              .height(23)
              .fillColor(this.activeTab === tab ? this.palette.accent : this.palette.textPrimary)

            if (tab === 'settings' && this.latestVersionFound.length > 0) {
              Column()
                .width(7)
                .height(7)
                .borderRadius(3.5)
                .backgroundColor(this.palette.danger)
                .margin({ top: -2, right: -3 })
            }
          }
          Text(this.getNavLabel(tab as NavTab))
            .fontSize(11)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontWeight(this.activeTab === tab ? 600 : FontWeight.Normal)
            .fontColor(this.activeTab === tab ? this.palette.accent : this.palette.textPrimary)
        }
        .layoutWeight(1)
        .height(52)
        .justifyContent(FlexAlign.Center)
        .animation({ duration: 210, curve: settle() })
        .borderRadius(26)
        .backgroundColor(this.activeTab === tab ? Color.Transparent :
          this.resolveBg(`bottom_tab_${tab}`, Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
        .hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          this.handleHover(`bottom_tab_${tab}`, isHover);
        })
        .onTouch((ev: TouchEvent) => {
          this.handleTouch(`bottom_tab_${tab}`, ev);
        })
        .onClick(() => this.selectTab(tab as NavTab))
      }, (tab: string) => tab)
    }
    .width('90%')
    .constraintSize({ maxWidth: 328 })
    .padding(5)
    .borderRadius(31)
    .backgroundColor(this.palette.bgRail)
    .shadow({ radius: 14, offsetY: 3, color: '#1A142133' })
    .translate({ x: this.dockX, y: this.dockY })
    .scale({ x: this.dockTracking ? 1.012 : 1, y: this.dockTracking ? 1.018 : 1 })
    .animation(this.dockTracking ? undefined : { duration: 340, curve: settle() })
    .margin({ bottom: Math.max(10, this.navBarHeight + 6) })
    .onAreaChange((_: Area, area: Area) => { this.dockWidth = Number(area.width); })
    .priorityGesture(PanGesture({ direction: PanDirection.All, distance: 4 })
      .onActionStart((ev: GestureEvent) => this.trackDock(ev))
      .onActionUpdate((ev: GestureEvent) => this.trackDock(ev))
      .onActionEnd(() => this.releaseDock(true))
      .onActionCancel(() => this.releaseDock(false)))
  }

  private hideDock(): boolean {
    return this.dockHidden || this.dialogOwner.length > 0;
  }

  private floatingStyle(background: ResourceColor): HdsTabsFloatingStyle {
    if (deviceInfo.apiAvailable(23)) {
      const style: HdsTabsFloatingStyle = {
        barSideMargin: 16,
        barBottomMargin: Math.max(10, this.navBarHeight + 4),
        barOpacity: this.hideDock() ? 0 : 1,
        adaptToHandedness: false,
        thermoCtrl: true,
        systemMaterialEffect: {
          materialType: this.palette.liquid ? hdsMaterial.MaterialType.ADAPTIVE : hdsMaterial.MaterialType.NONE,
          materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
        }
      };
      if (deviceInfo.apiAvailable('26.0.1')) {
        style.barBackgroundColor = background;
      }
      return style;
    }
    return {};
  }

  @Builder
  buildPage(fixedTab?: NavTab) {
    Stack() {
      if ((fixedTab ?? this.activeTab) === 'dashboard') {
        DashboardView({
          ledger: this.ledger,
          isRunning: this.isRunning,
          isBusy: this.isBusy,
          currentMode: this.currentMode,
          snapshot: this.snapshot,
          activeProfile: this.getActiveProfile(),
          primaryGroup: this.getPrimaryGroup(),
          primaryNodeDelay: this.getPrimaryNodeDelay(),
          testingPrimaryDelay: (this.testingGroupName.length > 0 && this.testingGroupName === this.getPrimaryGroup()?.name) ||
            (this.testingNodeName.length > 0 && this.testingNodeName === this.getPrimaryGroup()?.now),
          downHistory: this.downHistory,
          upHistory: this.upHistory,
          historyTick: this.historyTick,
          fontScale: this.prefs.fontScale,
          palette: this.palette,
          strings: this.strings,
          isUpdatingProfile: this.isActiveProfileUpdating(),
          onToggleVpn: () => {
            this.handleToggleVpn();
          },
          onSwitchMode: (m: TunnelMode) => {
            this.handleSwitchMode(m);
          },
          onJumpProxies: () => {
            this.activeTab = 'proxies';
            if (this.isRunning) {
              this.refreshProxiesAndProviders();
            }
          },
          onJumpProfiles: () => {
            this.activeTab = 'profiles';
          },
          onJumpLogs: () => { this.openLogSection('logs'); },
          onJumpConnections: () => { this.openLogSection('connections'); },
          onJumpNetworkSettings: () => {
            this.settingsSubPage = 'network';
            this.activeTab = 'settings';
          },
          onTestAllLatency: () => {
            this.handleTestAllLatency();
          },
          onRefreshActiveProfile: () => {
            const ap = this.getActiveProfile();
            if (ap !== null && ap.type === 'url') {
              this.handleRefreshProfile(ap.id);
            } else {
              this.activeTab = 'profiles';
            }
          }
        })
        .transition(this.tabTransitionEffect())
      } else if ((fixedTab ?? this.activeTab) === 'proxies') {
        ProxiesView({
          previewHint: this.loadingPreview ? this.strings.loadingGroupsHint :
            (this.getActiveProfile() ? this.strings.noProxyGroupsHint : this.strings.pleaseSelectProfile),
          isRunning: this.isRunning,
          mode: this.currentMode,
          groups: this.groups,
          nodeMap: this.nodeMap,
          proxyProviders: this.proxyProviders,
          ruleProviders: this.ruleProviders,
          activeGroupIndex: this.activeGroupIndex,
          sortMode: this.prefs.proxySort,
          listLayout: this.prefs.proxyColumns === 1,
          onChangeLayout: (list: boolean) => {
            const next = this.prefs.clone();
            next.proxyColumns = list ? 1 : 0;
            this.prefs = next;
            storageService.savePreferences(next);
          },
          testingGroupName: this.testingGroupName,
          testingNodeName: this.testingNodeName,
          updatingProviderName: this.updatingProviderName,
          isWideScreen: this.isWideScreen(),
          fontScale: this.prefs.fontScale,
          palette: this.palette,
          strings: this.strings,
          onSelectGroup: (idx: number) => {
            this.activeGroupIndex = idx;
          },
          onSelectProxy: (grp: string, node: string) => {
            this.handleSelectProxy(grp, node);
          },
          onTestGroupDelay: (grp: string) => {
            this.handleTestGroupDelay(grp);
          },
          onTestSingleDelay: (node: string) => {
            this.handleTestSingleDelay(node);
          },
          onChangeSortMode: (mode: ProxySortMode) => {
            const next = this.prefs.clone();
            next.proxySort = mode;
            if (next.receiveBeta !== this.prefs.receiveBeta) { this.latestVersionFound = ''; }
            const changedNotice = next.showTrafficInNotice !== this.prefs.showTrafficInNotice;
            this.prefs = next;
            storageService.savePreferences(next);
            if (changedNotice && !next.showTrafficInNotice) { vpnBackgroundTask.clearNotifications(); }
            if (changedNotice && next.showTrafficInNotice && this.isRunning) {
              notificationService.ensurePermission(this.getHostContext());
            }
          },
          onUpdateProxyProvider: (name: string) => {
            this.handleUpdateProxyProvider(name);
          },
          onUpdateRuleProvider: (name: string) => {
            this.handleUpdateRuleProvider(name);
          },
          onUpdateAllProviders: () => {
            this.handleUpdateAllProviders();
          }
        })
        .transition(this.tabTransitionEffect())
      } else if ((fixedTab ?? this.activeTab) === 'profiles') {
        ProfilesView({
          profiles: this.profiles,
          updatingIds: this.updatingProfileIds,
          isUpdatingAll: this.isUpdatingAllProfiles,
          fontScale: this.prefs.fontScale,
          palette: this.palette,
          strings: this.strings,
          onActivateProfile: (id: string) => {
            this.handleActivateProfile(id);
          },
          onRefreshProfile: (id: string) => {
            this.handleRefreshProfile(id);
          },
          onRefreshAll: () => {
            this.handleRefreshAllProfiles();
          },
          onImportUrl: async (name: string, url: string, intervalMin: number): Promise<boolean> => {
            return await this.handleImportUrl(name, url, intervalMin);
          },
          onPickFile: () => profileService.chooseLocalFile(this.getHostContext()),
          onImportLocalFile: async (name: string, uri: string): Promise<boolean> => {
            return await this.handleImportLocalFile(name, uri);
          },
          onCreateManual: (name: string, yamlText: string): boolean => {
            return this.handleCreateManual(name, yamlText);
          },
          onSaveProfileMeta: (id: string, name: string, url: string, intervalMin: number) => {
            this.handleSaveProfileMeta(id, name, url, intervalMin);
          },
          onLoadYaml: (id: string): string => {
            return this.handleLoadYaml(id);
          },
          onValidateYamlText: (yamlText: string): string => {
            const r = profileService.validateYamlContent(yamlText);
            return r.ok ? '' : r.error;
          },
          onSaveYaml: (id: string, yamlText: string): string => {
            return this.handleSaveYaml(id, yamlText);
          },
          onDuplicateProfile: (id: string) => {
            this.handleDuplicateProfile(id);
          },
          onDeleteProfile: (id: string) => {
            this.handleDeleteProfile(id);
          }
        })
        .transition(this.tabTransitionEffect())
      } else if ((fixedTab ?? this.activeTab) === 'logs') {
        LogsView({
          subTab: $logSection,
          searchQuery: $logQuery,
          isRunning: this.isRunning,
          logs: this.logs,
          connections: this.connections,
          logsPaused: this.logsPaused,
          fontScale: this.prefs.fontScale,
          palette: this.palette,
          strings: this.strings,
          onTogglePause: () => {
            this.logsPaused = !this.logsPaused;
            const next = this.prefs.clone();
            next.logsPaused = this.logsPaused;
            if (next.receiveBeta !== this.prefs.receiveBeta) { this.latestVersionFound = ''; }
            const changedNotice = next.showTrafficInNotice !== this.prefs.showTrafficInNotice;
            this.prefs = next;
            storageService.savePreferences(next);
            if (changedNotice && !next.showTrafficInNotice) { vpnBackgroundTask.clearNotifications(); }
            if (changedNotice && next.showTrafficInNotice && this.isRunning) {
              notificationService.ensurePermission(this.getHostContext());
            }
          },
          onClearLogs: () => {
            this.logs = [];
          },
          onCloseConnection: (id: string) => {
            clashApiService.closeConnection(id).then(() => {
              clashApiService.fetchConnections().then((list) => {
                this.connections = list;
              });
            });
          },
          onCloseAllConnections: () => {
            clashApiService.closeAllConnections().then(() => {
              this.connections = [];
            });
          },
          onRefreshConnections: () => { this.refreshConnections(); }
        })
        .transition(this.tabTransitionEffect())
      } else {
        SettingsView({
          onViewAgreement: () => { this.disclaimerDialog.open(); },
          isBusy: this.isBusy,
          subPage: $settingsSubPage,
          isRunning: this.isRunning,
          coreVersion: this.coreVersion,
          isCheckingUpdate: this.isCheckingUpdate,
          latestVersionFound: this.latestVersionFound,
          prefs: this.prefs,
          netSettings: this.netSettings,
          dnsProfilePath: this.getActiveProfile()?.filePath ?? '',
          dnsProfileName: this.getActiveProfile()?.name ?? '',
          overrideSettings: this.overrideSettings,
          metaSettings: this.metaSettings,
          geoStatuses: this.geoStatuses,
          fontScale: this.prefs.fontScale,
          resolvedLocale: this.resolvedLocale,
          palette: this.palette,
          strings: this.strings,
          onUpdatePrefs: (next: AppPreferences) => {
            if (next.receiveBeta !== this.prefs.receiveBeta) { this.latestVersionFound = ''; }
            const changedNotice = next.showTrafficInNotice !== this.prefs.showTrafficInNotice;
            this.prefs = next;
            storageService.savePreferences(next);
            if (changedNotice && !next.showTrafficInNotice) { vpnBackgroundTask.clearNotifications(); }
            if (changedNotice && next.showTrafficInNotice && this.isRunning) {
              notificationService.ensurePermission(this.getHostContext());
            }
            this.syncTheme();
            this.syncLocale();
          },
          onUpdateNetwork: (next: NetworkSettings) => {
            const prev = this.netSettings;
            if ((this.isRunning || this.isBusy) && next.accessControlMode !== prev.accessControlMode) { return; }
            this.netSettings = next;
            storageService.saveNetworkSettings(next);
            if (this.isRunning && this.accessControlChanged(prev, next)) {
              if (this.pendingAccessBase === null) { this.pendingAccessBase = prev.clone(); }
              this.flushAccessChanges();
            }
          },
          onUpdateOverride: (next: OverrideSettings) => {
            this.saveOverride(next);
          },
          onResetOverride: () => {
            const reset = new OverrideSettings();
            this.saveOverride(reset);
          },
          onUpdateMeta: (next: MetaFeatureSettings) => {
            this.saveMeta(next);
          },
          onResetMeta: () => {
            this.saveMeta(new MetaFeatureSettings());
          },
          onImportGeoFile: (fileName: string) => {
            importCustomGeoFile(this.getHostContext(), fileName).then((ok: boolean) => {
              if (ok) {
                this.geoStatuses = getGeoAssetStatuses(this.getHostContext());
                showToast(this.getUIContext(), `${this.strings.importedGeoToast}${fileName}`);
              }
            });
          },
          onRestoring: (active: boolean) => {
            this.isBusy = active;
            this.applyingTitle = active ? this.strings.extra['applying'] : '';
          },
          onRestored: () => {
            storageService.refreshForms();
            this.latestVersionFound = '';
            this.prefs = storageService.loadPreferences();
            this.netSettings = storageService.loadNetworkSettings();
            this.overrideSettings = storageService.loadOverrideSettings();
            this.metaSettings = storageService.loadMetaSettings();
            this.clearPreview();
            this.profiles = storageService.loadProfiles();
            this.syncPresetDns();
            this.logsPaused = this.prefs.logsPaused;
            this.currentMode = this.prefs.selectedMode;
            this.syncTheme();
            this.syncLocale();
            if (!this.prefs.showTrafficInNotice) { vpnBackgroundTask.clearNotifications(); }
          },
          onCheckUpdate: () => {
            this.handleCheckUpdate(false);
          }
        })
        .transition(this.tabTransitionEffect())
      }
    }
    .height('100%')
    .width('100%')
    .clip(true)
  }

  @Builder
  buildPageWithFallbackBar() {
    Stack({ alignContent: Alignment.Bottom }) {
      this.buildPage()
      if (!this.isWideScreen() && !this.hideDock()) { this.buildLegacyBar() }
    }.width('100%').layoutWeight(1)
  }

  @Builder
  buildMainContent() {
    Column() {
      if (!this.isWideScreen()) {
        Row({ space: 10 }) {
          Image($r('app.media.startIcon'))
            .width(26)
            .height(26)
            .borderRadius(7)
            .clip(true)
            .objectFit(ImageFit.Cover)
          Text(this.strings.appName)
            .fontSize(this.sz(20))
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.textPrimary)
          Blank()
          Row({ space: 6 }) {
            if (this.isBusy) {
              LoadingProgress().width(12).height(12).color(this.palette.accent)
            } else {
              Column()
                .width(7)
                .height(7)
                .borderRadius(3.5)
                .backgroundColor(this.isRunning ? this.palette.success : this.palette.textMuted)
            }
            Text(this.isRunning ? formatSpeed(this.snapshot.downNow) : this.strings.statusStopped)
              .fontSize(this.sz(12))
              .fontWeight(600)
              .fontColor(this.isRunning ? this.palette.accent : this.palette.textSecondary)
            SymbolGlyph($r('sys.symbol.power'))
                .fontSize(this.sz(16))
                .fontColor([this.isRunning ? this.palette.success : this.palette.accent])
          }
          .padding({ left: 13, right: 13, top: 8, bottom: 8 })
          .borderRadius(22)
          .attributeModifier(new GlassSurface(this.palette, 'control', this.resolveBg(
              'top_vpn_pill',
              this.isRunning ? this.palette.bgChipActive : this.palette.bgCard,
              this.isRunning ? this.palette.bgChipActiveHover : this.palette.bgHover,
              this.palette.bgPressed
            )))
          .enabled(!this.isBusy)
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            if (!this.isBusy) {
              this.handleHover('top_vpn_pill', isHover);
            }
          })
          .onTouch((ev: TouchEvent) => {
            if (!this.isBusy) {
              this.handleTouch('top_vpn_pill', ev);
            }
          })
          .onClick(() => {
            this.handleToggleVpn();
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: Math.max(8, this.statusBarHeight), bottom: 4 })
        .enabled(this.dialogOwner.length === 0)
        .opacity(this.dialogOwner.length > 0 ? 0.68 : 1)
      } else {
        Column().height(this.isCompactHeight() ? 4 : Math.max(8, this.statusBarHeight))
      }

      if (this.isWideScreen() || !canIUse('SystemCapability.UIDesign.HDSComponent.Core')) {
        this.buildPageWithFallbackBar()
      } else if (deviceInfo.apiAvailable(23)) {
        HdsTabs({ barPosition: BarPosition.End, index: this.tabs.indexOf(this.activeTab) }) {
          ForEach(this.tabs, (tab: NavTab) => {
            TabContent() {
              // Keep the destination populated even before HDS reports the new index.
              this.buildPage(tab)
            }
            .tabBar(BottomTabBarStyle.of(this.getNavIconResource(tab, false),
              this.getNavLabel(tab) + (tab === 'settings' && this.latestVersionFound.length > 0 ? ' •' : ''))
              .layoutMode(LayoutMode.VERTICAL)
              .iconStyle({ selectedColor: this.palette.accent, unselectedColor: this.palette.textPrimary })
              .labelStyle({ selectedColor: this.palette.accent, unselectedColor: this.palette.textPrimary }))
          }, (tab: NavTab) => tab)
        }
        .vertical(false)
        .barOverlap(true)
        .animationDuration(0)
        .barHeight(this.hideDock() ? 0 : 56)
        // Apply the tint once. Changing barOpacity would also fade labels and icons.
        .barBackgroundColor(deviceInfo.apiAvailable('26.0.1') ? Color.Transparent : this.palette.bgRail)
        .barFloatingStyle(this.hideDock() ? undefined : this.floatingStyle(this.palette.bgRail))
        .scrollable(false)
        .onChange((index: number) => {
          if (!this.hideDock() && index >= 0 && index < this.tabs.length && this.tabs[index] !== this.activeTab) {
            this.selectTab(this.tabs[index]);
          }
        })
        .onTabBarClick((index: number) => {
          if (this.tabs[index] === this.activeTab && this.activeTab === 'settings') { this.selectTab('settings'); }
        })
        .width('100%').layoutWeight(1)
      } else {
        this.buildPageWithFallbackBar()
      }
    }
    .layoutWeight(1)
    .height('100%')
  }

  @Builder
  buildVpnErrorModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .attributeModifier(new DialogMask(this.palette.isDark))
        .onClick(() => {
          this.vpnErrorReason = '';
          this.vpnErrorDetail = '';
          this.clearHover();
        })

      Column() {
        Scroll() {
          Column({ space: 14 }) {
            Row({ space: 10 }) {
              Row() {
                Text('!')
                  .fontSize(this.sz(16))
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette.danger)
              }
              .width(32)
              .height(32)
              .justifyContent(FlexAlign.Center)
              .borderRadius(16)
              .backgroundColor(this.palette.bgDangerSoft)

              Text(this.strings.vpnStartFailTitle)
                .fontSize(this.sz(19))
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.textPrimary)
                .layoutWeight(1)
            }
            .width('100%')

            Text(this.vpnErrorReason)
              .fontSize(this.sz(14))
              .lineHeight(this.sz(20))
              .fontColor(this.palette.textSecondary)
              .alignSelf(ItemAlign.Start)

            if (this.vpnErrorDetail.length > 0) {
              Column({ space: 4 }) {
                Text(this.strings.vpnErrDetailLabel)
                  .fontSize(this.sz(11.5))
                  .fontWeight(600)
                  .fontColor(this.palette.textMuted)
                Text(this.vpnErrorDetail)
                  .fontSize(this.sz(11.5))
                  .fontColor(this.palette.textMuted)
                  .maxLines(4)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding(10)
              .borderRadius(10)
              .backgroundColor(this.palette.bgInput)
            }

            Button(this.strings.gotItBtn)
              .width('100%')
              .height(44)
              .fontSize(this.sz(14.5))
              .fontWeight(600)
              .fontColor('#FFFFFF')
              .backgroundColor(this.resolveBg('vpn_err_ok', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed))
              .borderRadius(22)
              .hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                this.handleHover('vpn_err_ok', isHover);
              })
              .onTouch((ev: TouchEvent) => {
                this.handleTouch('vpn_err_ok', ev);
              })
              .onClick(() => {
                this.vpnErrorReason = '';
                this.vpnErrorDetail = '';
                this.clearHover();
              })
          }
          .width('100%')
        }
        .width('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Auto)
      }
      .width('88%')
      .constraintSize({ maxWidth: 400, maxHeight: '88%' })
      .padding({ top: 24, left: 20, right: 20, bottom: 18 })
      .attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildUpdateModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .attributeModifier(new DialogMask(this.palette.isDark))
        .onClick(() => {
          this.updateModalInfo = null;
          this.clearHover();
        })

      Column({ space: this.isCompactHeight() ? 10 : 14 }) {
        Row({ space: 10 }) {
          Row() {
            Text('↑')
              .fontSize(this.sz(16))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.accent)
          }
          .width(34)
          .height(34)
          .justifyContent(FlexAlign.Center)
          .borderRadius(17)
          .backgroundColor(this.palette.bgChipActive)

          Text(this.strings.updateAvailableTitle)
            .fontSize(this.sz(19))
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.textPrimary)
            .layoutWeight(1)
        }
        .width('100%')

        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text(this.strings.updateCurrentVersionLabel)
              .fontSize(this.sz(11))
              .fontColor(this.palette.textMuted)
            Text(`v${this.updateModalInfo?.currentVersion ?? APP_VERSION_NAME}`)
              .fontSize(this.sz(14))
              .fontWeight(600)
              .fontColor(this.palette.textSecondary)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          .padding(10)
          .borderRadius(10)
          .backgroundColor(this.palette.bgInput)

          Column({ space: 2 }) {
            Text(this.strings.updateLatestVersionLabel)
              .fontSize(this.sz(11))
              .fontColor(this.palette.textMuted)
            Text(`v${this.updateModalInfo?.latestVersion ?? ''}`)
              .fontSize(this.sz(14))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.accent)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          .padding(10)
          .borderRadius(10)
          .backgroundColor(this.palette.bgChipActive)
        }
        .width('100%')

        Column({ space: 6 }) {
          Text(this.strings.updateReleaseNotesLabel)
            .fontSize(this.sz(12))
            .fontWeight(600)
            .fontColor(this.palette.textMuted)

          Scroll() {
            Column() {
              if ((this.updateModalInfo?.releaseNotes ?? '').length > 0) {
                MarkdownView({
                  content: this.updateModalInfo?.releaseNotes ?? '',
                  fontScale: this.prefs.fontScale,
                  palette: this.palette
                })
              } else {
                Text(this.strings.updateNoNotes)
                  .fontSize(this.sz(12.5))
                  .lineHeight(this.sz(19))
                  .fontColor(this.palette.textSecondary)
                  .alignSelf(ItemAlign.Start)
              }
            }
            .width('100%')
            .padding({ right: 6 })
          }
          .width('100%')
          .constraintSize({ minHeight: 56, maxHeight: this.getUpdateNotesMaxHeight() })
          .align(Alignment.Top)
          .scrollBar(BarState.Auto)
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding(12)
        .borderRadius(22)
        .backgroundColor(this.palette.bgInput)

        Row({ space: 10 }) {
          Button(this.strings.updateLater)
            .labelStyle({ maxLines: 2, minFontSize: 10, maxFontSize: this.sz(14) })
            .layoutWeight(1)
            .height(44)
            .fontSize(this.sz(14))
            .fontColor(this.palette.textPrimary)
            .backgroundColor(this.resolveBg('update_later', this.palette.bgChip, this.palette.bgChipHover, this.palette.bgPressed))
            .borderRadius(22)
            .hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              this.handleHover('update_later', isHover);
            })
            .onTouch((ev: TouchEvent) => {
              this.handleTouch('update_later', ev);
            })
            .onClick(() => {
              this.updateModalInfo = null;
              this.clearHover();
            })

          Button(this.strings.updateGoDownload)
            .labelStyle({ maxLines: 2, minFontSize: 10, maxFontSize: this.sz(14) })
            .layoutWeight(1)
            .height(44)
            .fontSize(this.sz(14))
            .fontWeight(600)
            .fontColor('#FFFFFF')
            .backgroundColor(this.resolveBg('update_download', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed))
            .borderRadius(22)
            .hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              this.handleHover('update_download', isHover);
            })
            .onTouch((ev: TouchEvent) => {
              this.handleTouch('update_download', ev);
            })
            .onClick(() => {
              const targetUrl = this.updateModalInfo?.releaseUrl ?? '';
              this.updateModalInfo = null;
              this.clearHover();
              if (targetUrl.length > 0) {
                openExternalUrl(targetUrl, this.getUIContext());
              }
            })
        }
        .width('100%')
      }
      .width('90%')
      .constraintSize({ maxWidth: 480, maxHeight: '88%' })
      .padding(this.isCompactHeight() ? 14 : 20)
      .attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildApplyProgress() {
    Stack() {
      Column().width('100%').height('100%').attributeModifier(new DialogMask(this.palette.isDark)).hitTestBehavior(HitTestMode.Block)
      Row({ space: 16 }) {
        LoadingProgress().width(32).height(32).color(this.palette.accent)
        Column({ space: 5 }) {
          Text(this.applyingTitle).fontSize(this.sz(16)).fontWeight(600).fontColor(this.palette.textPrimary)
          Text(this.applyingTarget).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontSize(this.sz(13)).fontColor(this.palette.textSecondary)
          if (this.applyingSeconds >= 3) {
            Text(this.strings.extra['waiting'] + ' · ' + this.applyingSeconds + ' s')
              .fontSize(this.sz(12)).fontColor(this.palette.textMuted)
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('84%').constraintSize({ maxWidth: 326 }).padding(21).attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())

    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Block)
  }

  @Builder
  buildImageBackdrop() {
    Stack() {
      Image(backgroundImageUri(this.activeBackgroundImage))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)
        .draggable(false)
      Column().width('100%').height('100%')
        .backgroundColor(this.palette.isDark ? '#28101825' : '#18FFFFFF')
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }

  @Builder
  buildGlassBackdrop() {
    Stack() {
      Column().width('100%').height('100%')
        .linearGradient({ angle: 148, colors: this.palette.isDark ?
          [['#131F30', 0], ['#101419', 0.53], ['#11171E', 1]] :
          [['#DEEDFF', 0], ['#F3F5F8', 0.54], ['#EEF3F7', 1]] })
      Column().width('100%').height('100%')
        .radialGradient({ center: ['14%', '23%'], radius: '59%', colors: this.palette.isDark ?
          [['#48316CB6', 0], ['#00416EB1', 1]] : [['#74A4D0FF', 0], ['#0087BDFF', 1]] })
      Column().width('100%').height('100%')
        .radialGradient({ center: ['81%', '46%'], radius: '49%', colors: this.palette.isDark ?
          [['#30398382', 0], ['#00398382', 1]] : [['#4B89E6CE', 0], ['#0089E6CE', 1]] })
      Column().width('100%').height('100%')
        .radialGradient({ center: ['34%', '96%'], radius: '53%', colors: this.palette.isDark ?
          [['#292A4773', 0], ['#0036858F', 1]] : [['#38C5D6F8', 0], ['#0084DFE0', 1]] })
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }

  private agreementText(): string {
    return this.strings.extra['terms1'] + '\n\n' + this.strings.extra['terms2'] + '\n\n' + this.strings.extra['terms3'];
  }

  private disclaimerDialog: CustomDialogController = new CustomDialogController({
    builder: DisclaimerDialog({
      palette: this.palette,
      strings: this.strings,
      terms: this.agreementText(),
      fontScale: this.prefs.fontScale
    }),
    alignment: DialogAlignment.Center,
    autoCancel: true,
    customStyle: true
  });

  @Builder
  buildAgreement() {
    Stack() {
      Column().width('100%').height('100%')
        .backgroundColor(this.palette.bgPage)
        .hitTestBehavior(HitTestMode.Block)
      Scroll() {
        Column({ space: 18 }) {
          Image($r('app.media.launch_rounded')).width(62).height(62)
          Text(this.strings.extra['terms'])
            .fontSize(21).fontWeight(700).fontColor(this.palette.textPrimary)
          Text(this.agreementText())
            .fontSize(15).lineHeight(24).fontColor(this.palette.textSecondary)
          Row({ space: 12 }) {
            Button(this.strings.extra['exit'])
              .layoutWeight(1).backgroundColor(this.palette.bgInput).fontColor(this.palette.textPrimary)
              .onClick(() => { this.getHostContext().terminateSelf(); })
            Button(this.strings.extra['accept'])
              .layoutWeight(1).backgroundColor(this.palette.accent)
              .onClick(() => {
                if (storageService.acceptAgreement()) { this.agreed = true; this.startSession(); }
              })
          }.width('100%')
        }.width('92%').constraintSize({ maxWidth: 500 }).padding(24)
        .attributeModifier(new GlassSurface(this.palette, 'dialog'))
        .margin({ top: 42, bottom: 36 })
      }.width('100%').constraintSize({ maxHeight: '100%' })
    }.width('100%').height('100%')
  }

  build() {
    Stack() {
      if (!this.agreed) {
        this.buildAgreement()
      } else {
      if (this.backgroundMode === 'gradient') {
        this.buildGlassBackdrop()
      } else if (this.backgroundMode === 'image' && this.activeBackgroundImage.length > 0) {
        this.buildImageBackdrop()
      } else {
        Column().width('100%').height('100%').backgroundColor(this.palette.bgPage)
      }
      if (this.dialogOwner.length > 0) {
        // A single continuous tint behind the entire layout, including the rail and system insets.
        Column().width('100%').height('100%').attributeModifier(new DialogMask(this.palette.isDark))
          .hitTestBehavior(HitTestMode.None)
      }
      Column() {
        if (this.isWideScreen()) {
          Row() {
            Column() {
              this.buildNavRail()
            }
            .enabled(this.dialogOwner.length === 0)
            .opacity(this.dialogOwner.length > 0 ? 0.68 : 1)
            .height('100%')
            .padding({
              left: 12, top: this.statusBarHeight + (this.isCompactHeight() ? 4 : 10),
              bottom: this.navBarHeight + (this.isCompactHeight() ? 4 : 10)
            })
            this.buildMainContent()
          }
          .width('100%')
          .height('100%')
        } else {
          this.buildMainContent()
        }
      }
      .width('100%')
      .height('100%')
      .onMouse((ev: MouseEvent) => {
        if (ev.button === MouseButton.Back && ev.action === MouseAction.Press) {
          ev.stopPropagation();
          this.onBackPress();
        }
      })
      .onAreaChange((_oldVal: Area, newVal: Area) => {
        const w = Number(newVal.width);
        const h = Number(newVal.height);
        if (w > 0 && Math.abs(w - this.rootWidthVp) >= 1) {
          this.rootWidthVp = w;
          this.syncDockInset();
        }
        if (h > 0 && Math.abs(h - this.rootHeightVp) >= 1) {
          this.rootHeightVp = h;
        }
      })

      if (this.vpnErrorReason.length > 0) {
        this.buildVpnErrorModal()
      }

      if (this.updateModalInfo !== null) {
        this.buildUpdateModal()
      }
      if (this.applyingTitle.length > 0) {
        this.buildApplyProgress()
      }
      }
    }
    .width('100%')
    .height('100%')
  }
}
