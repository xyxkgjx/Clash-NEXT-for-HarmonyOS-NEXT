import { common, ConfigurationConstant, Want } from '@kit.AbilityKit';
import { connection, vpnExtension } from '@kit.NetworkKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import clashNative from 'libclash_napi.so';
import {
  APP_BUNDLE_NAME,
  APP_VERSION_NAME,
  AppLocaleStrings,
  AppPreferences,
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
import { storageService } from '../services/StorageService';
import { vpnBackgroundTask } from '../services/VpnBackgroundTask';
import { showToast } from '../utils/FileHelper';
import { parseImportDeepLink } from '../utils/DeepLinkHelper';
import { DashboardView } from '../components/DashboardView';
import { LogsView } from '../components/LogsView';
import { ProfilesView } from '../components/ProfilesView';
import { ProxiesView } from '../components/ProxiesView';
import { SettingsView } from '../components/SettingsView';

const DOMAIN = 0x0000;
const TAG = 'ClashIndex';
const HISTORY_LEN = 60;

@Entry
@Component
struct Index {
  @StorageProp('statusBarHeight') statusBarHeight: number = 38;
  @StorageProp('navBarHeight') navBarHeight: number = 24;
  @StorageProp('windowWidthVp') windowWidthVp: number = 390;
  @StorageProp('systemColorMode') @Watch('onSystemColorChanged') systemColorMode: number =
    ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
  @StorageProp('systemLanguage') @Watch('onSystemLanguageChanged') systemLanguage: string = 'zh-Hans';
  @StorageProp('isForeground') @Watch('onForegroundChanged') isForeground: boolean = true;
  @StorageProp('pendingDeepLinkSeq') @Watch('onPendingDeepLinkChanged') pendingDeepLinkSeq: number = 0;

  @State private activeTab: NavTab = 'dashboard';
  @State private settingsSubPage: string = '';
  @State private rootWidthVp: number = 0;

  @State private prefs: AppPreferences = new AppPreferences();
  @State private netSettings: NetworkSettings = new NetworkSettings();
  @State private overrideSettings: OverrideSettings = new OverrideSettings();
  @State private metaSettings: MetaFeatureSettings = new MetaFeatureSettings();
  @State private profiles: ProfileItem[] = [];
  @State private geoStatuses: GeoFileStatus[] = [];

  @State private palette: ThemePalette = LIGHT_PALETTE;
  @State private resolvedLocale: string = 'zh-Hans';
  @State private strings: AppLocaleStrings = ZH_STRINGS;
  @State private coreVersion: string = MIHOMO_CORE_VERSION;

  @State private isRunning: boolean = false;
  @State private isBusy: boolean = false;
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

  @State private groups: ProxyGroup[] = [];
  @State private nodeMap: Record<string, ProxyNode> = {};
  @State private activeGroupIndex: number = 0;
  @State private proxyProviders: ProxyProviderItem[] = [];
  @State private ruleProviders: RuleProviderItem[] = [];
  @State private isTestingDelay: boolean = false;
  @State private testingNodeName: string = '';
  @State private updatingProviderName: string = '';

  @State private updatingProfileIds: string[] = [];
  @State private isUpdatingAllProfiles: boolean = false;

  @State private logs: LogEntry[] = [];
  @State private connections: ConnectionItem[] = [];
  @State private logsPaused: boolean = false;
  @State private vpnErrorReason: string = '';
  @State private vpnErrorDetail: string = '';
  @State private pressedKey: string = '';

  private touchStartX: number = 0;
  private touchStartY: number = 0;
  private lastLogSeq: number = 0;
  private pollTimer: number = -1;
  private pollInFlight: boolean = false;
  private lastHandledDeepLinkSeq: number = 0;
  private isCoreReady: boolean = false;
  private isImportingDeepLink: boolean = false;
  private modeSwitchLockUntil: number = 0;

  aboutToAppear(): void {
    const context = this.getHostContext();
    storageService.init(context);
    localeService.init(context);
    vpnBackgroundTask.init(context);

    this.prefs = storageService.loadPreferences();
    this.currentMode = this.prefs.selectedMode;
    this.snapshot.mode = this.currentMode;
    this.netSettings = storageService.loadNetworkSettings();
    this.overrideSettings = storageService.loadOverrideSettings();
    this.metaSettings = storageService.loadMetaSettings();
    this.profiles = storageService.loadProfiles();
    this.geoStatuses = getGeoAssetStatuses(context);

    this.syncTheme();
    this.syncLocale();
    this.initHistoryArrays();

    ensureGeoAssets(context).then(() => {
      this.geoStatuses = getGeoAssetStatuses(context);
      try {
        clashNative.initCore(getClashHomeDir(context), APP_VERSION_NAME);
        this.coreVersion = clashNative.getCoreVersion();
      } catch (e) {
        hilog.warn(DOMAIN, TAG, 'initCore warning: %{public}s', JSON.stringify(e));
      }
      this.syncRuntimeState();
      this.isCoreReady = true;
      this.consumePendingDeepLink();
    });

    this.startPolling();
  }

  aboutToDisappear(): void {
    this.stopPolling();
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
    if (this.isForeground) {
      this.syncRuntimeState();
      this.startPolling();
    } else {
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

  private syncTheme(): void {
    let dark = false;
    if (this.prefs.themeMode === 'dark') {
      dark = true;
    } else if (this.prefs.themeMode === 'light') {
      dark = false;
    } else {
      dark = this.systemColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    }
    this.palette = dark ? DARK_PALETTE : LIGHT_PALETTE;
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

  private syncLocale(): void {
    const nextLocale = resolveLocaleCode(this.prefs.languageMode, this.systemLanguage);
    this.resolvedLocale = nextLocale;
    this.strings = localeService.getStrings(nextLocale);
    vpnBackgroundTask.setNoticeTitle(this.strings.noticeConnectedTitle);
  }

  onBackPress(): boolean {
    if (this.vpnErrorReason.length > 0) {
      this.vpnErrorReason = '';
      this.vpnErrorDetail = '';
      return true;
    }
    if (this.activeTab === 'settings' && this.settingsSubPage.length > 0) {
      if (this.settingsSubPage === 'access_control') {
        this.settingsSubPage = 'network';
      } else if (this.settingsSubPage === 'language') {
        this.settingsSubPage = 'app';
      } else {
        this.settingsSubPage = '';
      }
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

  private async syncRuntimeState(): Promise<void> {
    const vpnState = storageService.loadVpnState();
    clashApiService.configure(
      vpnState.controllerHost,
      vpnState.controllerPort > 1024 ? vpnState.controllerPort : DEFAULT_CONTROLLER_PORT,
      vpnState.secret
    );
    if (!vpnState.running) {
      this.isRunning = false;
      vpnBackgroundTask.stop().catch(() => {});
      this.snapshot = {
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
      return;
    }
    const stats = await clashApiService.fetchStats();
    if (stats !== null && stats.running) {
      this.isRunning = true;
      this.currentMode = stats.mode;
      this.snapshot = stats;
      vpnBackgroundTask.start(vpnState.activeProfileName, this.strings.noticeConnectedTitle).catch(() => {});
      await this.refreshProxiesAndProviders();
    } else {
      this.isRunning = false;
      storageService.saveVpnState({
        running: false,
        controllerHost: vpnState.controllerHost,
        controllerPort: vpnState.controllerPort,
        secret: '',
        startedAt: 0,
        activeProfileId: vpnState.activeProfileId,
        activeProfileName: vpnState.activeProfileName,
        mode: vpnState.mode,
        error: vpnState.error
      });
      vpnBackgroundTask.stop().catch(() => {});
    }
  }

  private async pollTick(): Promise<void> {
    if (this.pollInFlight) {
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
          this.connections = await clashApiService.fetchConnections();
        }
      } else if (this.isRunning && !this.isBusy) {
        this.isRunning = false;
      }
    } finally {
      this.pollInFlight = false;
    }
  }

  private async refreshProxiesAndProviders(): Promise<void> {
    if (!this.isRunning) {
      return;
    }
    const res = await clashApiService.fetchProxies(this.snapshot.mode);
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

  private showVpnStartError(rawDetail: string, otherVpnActive: boolean): void {
    const lower = rawDetail.toLowerCase();
    let reason = this.strings.vpnErrUnknown;
    if (lower.indexOf('2203002') >= 0 || lower.indexOf('exist already') >= 0 || lower.indexOf('already exist') >= 0) {
      reason = this.strings.vpnErrConflict;
    } else if (otherVpnActive && (rawDetail === 'TIMEOUT' || lower.indexOf('2203') >= 0 || lower.indexOf('tun') >= 0 || lower.indexOf('vpn') >= 0)) {
      reason = this.strings.vpnErrConflict;
    } else if (lower.indexOf('2203001') >= 0 || lower.indexOf('denied') >= 0 || lower.indexOf('cancel') >= 0 || lower.indexOf('reject') >= 0) {
      reason = this.strings.vpnErrDenied;
    } else if (lower.indexOf('2200001') >= 0 || lower.indexOf('invalid parameter') >= 0) {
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
    } else if (rawDetail === 'TIMEOUT') {
      reason = otherVpnActive ? this.strings.vpnErrConflict : this.strings.vpnErrTimeout;
    }
    this.vpnErrorReason = reason;
    this.vpnErrorDetail = rawDetail === 'TIMEOUT' ? '' : rawDetail;
  }

  private async handleToggleVpn(): Promise<void> {
    if (this.isBusy) {
      return;
    }
    const want: Want = {
      bundleName: APP_BUNDLE_NAME,
      abilityName: 'ClashVpnExtAbility'
    };

    if (this.isRunning) {
      this.isBusy = true;
      try {
        await vpnExtension.stopVpnExtensionAbility(want);
        await vpnBackgroundTask.stop();
        this.isRunning = false;
        this.groups = [];
        this.nodeMap = {};
        this.connections = [];
        this.snapshot = {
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
      } catch (err) {
        const msg = err instanceof Error ? err.message : JSON.stringify(err);
        showToast(this.getUIContext(), msg);
      } finally {
        this.isBusy = false;
      }
      return;
    }

    const activeProf = this.getActiveProfile();
    if (activeProf === null) {
      showToast(this.getUIContext(), this.strings.pleaseSelectProfile);
      this.activeTab = 'profiles';
      return;
    }

    this.vpnErrorReason = '';
    this.vpnErrorDetail = '';
    this.isBusy = true;
    try {
      const check = await profileService.validateYamlFileAsync(activeProf.filePath);
      if (!check.ok) {
        this.showVpnStartError(check.error, false);
        return;
      }
      await notificationService.ensurePermission(this.getHostContext());
      storageService.saveVpnState({
        running: false,
        controllerHost: '127.0.0.1',
        controllerPort: this.overrideSettings.controllerPort,
        secret: '',
        startedAt: 0,
        activeProfileId: activeProf.id,
        activeProfileName: activeProf.name,
        mode: this.currentMode,
        error: ''
      });
      await vpnExtension.startVpnExtensionAbility(want);

      let started = false;
      let errMsg = '';
      for (let attempt = 0; attempt < 20; attempt++) {
        await new Promise<void>((resolve) => setTimeout(resolve, 400));
        const st = storageService.loadVpnState();
        if (st.error.length > 0) {
          errMsg = st.error;
          break;
        }
        if (st.running) {
          clashApiService.configure(st.controllerHost, st.controllerPort, st.secret);
          const stats = await clashApiService.fetchStats();
          if (stats !== null && stats.running) {
            started = true;
            this.isRunning = true;
            this.currentMode = stats.mode;
            this.snapshot = stats;
            await vpnBackgroundTask.start(activeProf.name, this.strings.noticeConnectedTitle);
            await this.refreshProxiesAndProviders();
            break;
          }
        }
      }
      if (!started) {
        await vpnExtension.stopVpnExtensionAbility(want).catch(() => {});
        const otherVpn = await this.hasOtherActiveVpn();
        this.showVpnStartError(errMsg.length > 0 ? errMsg : 'TIMEOUT', otherVpn);
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      hilog.error(DOMAIN, TAG, 'startVpnExtensionAbility failed: %{public}s', msg);
      const otherVpn = await this.hasOtherActiveVpn();
      this.showVpnStartError(msg, otherVpn);
    } finally {
      this.isBusy = false;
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
      showToast(this.getUIContext(), `${this.strings.modePresetPrefix}${modeName}`);
    }
  }

  private async handleSelectProxy(groupName: string, proxyName: string): Promise<void> {
    const ok = await clashApiService.selectProxy(groupName, proxyName);
    if (ok) {
      await this.refreshProxiesAndProviders();
    }
  }

  private async handleTestGroupDelay(groupName: string): Promise<void> {
    if (!this.isRunning || this.isTestingDelay) {
      return;
    }
    this.isTestingDelay = true;
    try {
      await clashApiService.testGroupDelay(groupName, this.prefs.testUrl, 5000);
      await this.refreshProxiesAndProviders();
    } finally {
      this.isTestingDelay = false;
    }
  }

  private async handleTestSingleDelay(proxyName: string): Promise<void> {
    if (!this.isRunning || this.testingNodeName.length > 0) {
      return;
    }
    this.testingNodeName = proxyName;
    try {
      const delay = await clashApiService.testProxyDelay(proxyName, this.prefs.testUrl, 5000);
      const existing = this.nodeMap[proxyName];
      const nextMap: Record<string, ProxyNode> = {};
      const keys = Object.keys(this.nodeMap);
      for (let i = 0; i < keys.length; i++) {
        nextMap[keys[i]] = this.nodeMap[keys[i]];
      }
      nextMap[proxyName] = {
        name: proxyName,
        type: existing !== undefined ? existing.type : 'Proxy',
        delay: delay,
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
      showToast(this.getUIContext(), this.strings.startVpnToManageProxies);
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

  private handleActivateProfile(id: string): void {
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
        active: p.id === id
      });
    }
    this.profiles = next;
    storageService.saveProfiles(next);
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
          next.push(this.profiles[i].id === id ? res.profile : this.profiles[i]);
        }
        this.profiles = next;
        storageService.saveProfiles(next);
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

  private async handleImportLocalFile(name: string): Promise<boolean> {
    const res = await profileService.importFromLocalFile(this.getHostContext(), name, this.profiles);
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
    if (removedActive && next.length > 0) {
      next[0].active = true;
    }
    this.profiles = next;
    storageService.saveProfiles(next);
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

  private toggleNavRail(): void {
    const next = this.prefs.clone();
    next.railCollapsed = !next.railCollapsed;
    storageService.savePreferences(next);
    this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
      this.prefs = next;
    });
  }

  @Builder
  buildNavRail() {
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
          .backgroundColor(this.pressedKey === 'rail_expand' ? this.palette.bgPressed : this.palette.bgElevated)
          .border({ width: 1, color: this.palette.border })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('rail_expand', ev);
          })
          .onClick(() => {
            this.toggleNavRail();
          })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ top: Math.max(16, this.statusBarHeight + 8), bottom: 16 })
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
          .backgroundColor(this.pressedKey === 'rail_collapse' ? this.palette.bgPressed : this.palette.bgElevated)
          .border({ width: 1, color: this.palette.border })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('rail_collapse', ev);
          })
          .onClick(() => {
            this.toggleNavRail();
          })
        }
        .width('100%')
        .padding({ left: 14, right: 12, top: Math.max(16, this.statusBarHeight + 8), bottom: 20 })
      }

      Column({ space: 6 }) {
        ForEach(['dashboard', 'proxies', 'profiles', 'logs', 'settings'], (tab: string) => {
          Row({ space: this.prefs.railCollapsed ? 0 : 12 }) {
            Image(this.getNavIconResource(tab as NavTab, this.activeTab === tab))
              .width(this.prefs.railCollapsed ? 22 : 20)
              .height(this.prefs.railCollapsed ? 22 : 20)
              .fillColor(this.activeTab === tab ? this.palette.accent : this.palette.textSecondary)

            if (!this.prefs.railCollapsed) {
              Text(this.getNavLabel(tab as NavTab))
                .fontSize(this.sz(14.5))
                .fontWeight(this.activeTab === tab ? 600 : FontWeight.Medium)
                .fontColor(this.activeTab === tab ? this.palette.accent : this.palette.textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
            }
          }
          .width(this.prefs.railCollapsed ? 48 : '100%')
          .height(44)
          .justifyContent(this.prefs.railCollapsed ? FlexAlign.Center : FlexAlign.Start)
          .padding(this.prefs.railCollapsed ? 0 : { left: 14, right: 12 })
          .borderRadius(12)
          .backgroundColor(
            this.pressedKey === `rail_tab_${tab}`
              ? this.palette.bgPressed
              : (this.activeTab === tab ? this.palette.bgChipActive : Color.Transparent)
          )
          .onTouch((ev: TouchEvent) => {
            this.handleTouch(`rail_tab_${tab}`, ev);
          })
          .onClick(() => {
            if (tab === 'settings') {
              this.settingsSubPage = '';
            }
            this.activeTab = tab as NavTab;
            if (tab === 'proxies' && this.isRunning) {
              this.refreshProxiesAndProviders();
            }
          })
        }, (tab: string) => `${tab}_${this.activeTab === tab}_${this.prefs.railCollapsed}`)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ left: 10, right: 10 })

      Blank()

      if (this.prefs.railCollapsed) {
        Stack({ alignContent: Alignment.TopEnd }) {
          Row() {
            if (this.isBusy) {
              LoadingProgress().width(20).height(20).color(this.palette.accent)
            } else {
              Image($r('app.media.ic_nav_power'))
                .width(20)
                .height(20)
                .fillColor(this.isRunning ? this.palette.success : this.palette.textSecondary)
            }
          }
          .width(46)
          .height(46)
          .justifyContent(FlexAlign.Center)
          .borderRadius(14)
          .backgroundColor(
            this.pressedKey === 'rail_vpn_collapsed'
              ? this.palette.bgPressed
              : (this.isRunning ? this.palette.bgChipActive : this.palette.bgElevated)
          )
          .border({ width: 1, color: this.isRunning ? this.palette.borderActive : this.palette.border })

          if (!this.isBusy) {
            Column()
              .width(8)
              .height(8)
              .borderRadius(4)
              .backgroundColor(this.isRunning ? this.palette.success : this.palette.textMuted)
              .margin({ top: 5, right: 5 })
          }
        }
        .margin({ bottom: Math.max(16, this.navBarHeight + 10) })
        .enabled(!this.isBusy)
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
              Text(this.isRunning ? '■' : '▶')
                .fontSize(this.sz(10))
                .fontColor(this.isRunning ? this.palette.danger : this.palette.accent)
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
        .margin({ left: 12, right: 12, bottom: Math.max(16, this.navBarHeight + 10) })
        .borderRadius(14)
        .backgroundColor(
          this.pressedKey === 'rail_vpn_expanded'
            ? this.palette.bgPressed
            : (this.isRunning ? this.palette.bgChipActive : this.palette.bgElevated)
        )
        .border({ width: 1, color: this.isRunning ? this.palette.borderActive : this.palette.border })
        .enabled(!this.isBusy)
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
    .width(this.prefs.railCollapsed ? 72 : 228)
    .height('100%')
    .backgroundColor(this.palette.bgRail)
    .border({ width: { right: 1 }, color: this.palette.divider })
  }

  @Builder
  buildBottomBar() {
    Row() {
      ForEach(['dashboard', 'proxies', 'profiles', 'logs', 'settings'], (tab: string) => {
        Column({ space: 3 }) {
          Image(this.getNavIconResource(tab as NavTab, this.activeTab === tab))
            .width(21)
            .height(21)
            .fillColor(this.activeTab === tab ? this.palette.accent : this.palette.textMuted)
          Text(this.getNavLabel(tab as NavTab))
            .fontSize(11)
            .fontWeight(this.activeTab === tab ? 600 : FontWeight.Normal)
            .fontColor(this.activeTab === tab ? this.palette.accent : this.palette.textMuted)
        }
        .layoutWeight(1)
        .height(54)
        .justifyContent(FlexAlign.Center)
        .borderRadius(10)
        .margin({ left: 4, right: 4, top: 3, bottom: 3 })
        .backgroundColor(this.pressedKey === `bottom_tab_${tab}` ? this.palette.bgPressed : Color.Transparent)
        .onTouch((ev: TouchEvent) => {
          this.handleTouch(`bottom_tab_${tab}`, ev);
        })
        .onClick(() => {
          if (tab === 'settings') {
            this.settingsSubPage = '';
          }
          this.activeTab = tab as NavTab;
          if (tab === 'proxies' && this.isRunning) {
            this.refreshProxiesAndProviders();
          }
        })
      }, (tab: string) => `${tab}_${this.activeTab === tab}`)
    }
    .width('100%')
    .padding({ bottom: Math.max(6, this.navBarHeight) })
    .backgroundColor(this.palette.bgRail)
    .border({ width: { top: 1 }, color: this.palette.divider })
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
            .fontSize(this.sz(17))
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
            Text(this.isRunning ? '■' : '▶')
              .fontSize(this.sz(10))
              .fontColor(this.isRunning ? this.palette.danger : this.palette.accent)
          }
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(14)
          .backgroundColor(
            this.pressedKey === 'top_vpn_pill'
              ? this.palette.bgPressed
              : (this.isRunning ? this.palette.bgChipActive : this.palette.bgCard)
          )
          .border({ width: 1, color: this.isRunning ? this.palette.borderActive : this.palette.border })
          .enabled(!this.isBusy)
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
      } else {
        Column().height(Math.max(8, this.statusBarHeight))
      }

      Column() {
        if (this.activeTab === 'dashboard') {
          DashboardView({
            isRunning: this.isRunning,
            isBusy: this.isBusy,
            currentMode: this.currentMode,
            snapshot: this.snapshot,
            activeProfile: this.getActiveProfile(),
            primaryGroup: this.getPrimaryGroup(),
            primaryNodeDelay: this.getPrimaryNodeDelay(),
            downHistory: this.downHistory,
            upHistory: this.upHistory,
            historyTick: this.historyTick,
            isWideScreen: this.isWideScreen(),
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
            onJumpLogs: () => {
              this.activeTab = 'logs';
            },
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
        } else if (this.activeTab === 'proxies') {
          ProxiesView({
            isRunning: this.isRunning,
            mode: this.currentMode,
            groups: this.groups,
            nodeMap: this.nodeMap,
            proxyProviders: this.proxyProviders,
            ruleProviders: this.ruleProviders,
            activeGroupIndex: this.activeGroupIndex,
            sortMode: this.prefs.proxySort,
            isTesting: this.isTestingDelay,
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
              this.prefs = next;
              storageService.savePreferences(next);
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
        } else if (this.activeTab === 'profiles') {
          ProfilesView({
            profiles: this.profiles,
            updatingIds: this.updatingProfileIds,
            isUpdatingAll: this.isUpdatingAllProfiles,
            isWideScreen: this.isWideScreen(),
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
            onImportLocalFile: async (name: string): Promise<boolean> => {
              return await this.handleImportLocalFile(name);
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
        } else if (this.activeTab === 'logs') {
          LogsView({
            isRunning: this.isRunning,
            logs: this.logs,
            connections: this.connections,
            logsPaused: this.logsPaused,
            fontScale: this.prefs.fontScale,
            palette: this.palette,
            strings: this.strings,
            onTogglePause: () => {
              this.logsPaused = !this.logsPaused;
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
            onRefreshConnections: () => {
              if (this.isRunning) {
                clashApiService.fetchConnections().then((list) => {
                  this.connections = list;
                });
              }
            }
          })
        } else {
          SettingsView({
            subPage: $settingsSubPage,
            isRunning: this.isRunning,
            coreVersion: this.coreVersion,
            prefs: this.prefs,
            netSettings: this.netSettings,
            overrideSettings: this.overrideSettings,
            metaSettings: this.metaSettings,
            geoStatuses: this.geoStatuses,
            fontScale: this.prefs.fontScale,
            resolvedLocale: this.resolvedLocale,
            palette: this.palette,
            strings: this.strings,
            onUpdatePrefs: (next: AppPreferences) => {
              this.prefs = next;
              storageService.savePreferences(next);
              vpnBackgroundTask.setShowTraffic(next.showTrafficInNotice);
              this.syncTheme();
              this.syncLocale();
            },
            onUpdateNetwork: (next: NetworkSettings) => {
              this.netSettings = next;
              storageService.saveNetworkSettings(next);
            },
            onUpdateOverride: (next: OverrideSettings) => {
              this.overrideSettings = next;
              storageService.saveOverrideSettings(next);
            },
            onResetOverride: () => {
              const reset = new OverrideSettings();
              this.overrideSettings = reset;
              storageService.saveOverrideSettings(reset);
            },
            onUpdateMeta: (next: MetaFeatureSettings) => {
              this.metaSettings = next;
              storageService.saveMetaSettings(next);
            },
            onResetMeta: () => {
              const reset = new MetaFeatureSettings();
              this.metaSettings = reset;
              storageService.saveMetaSettings(reset);
            },
            onImportGeoFile: (fileName: string) => {
              importCustomGeoFile(this.getHostContext(), fileName).then((ok: boolean) => {
                if (ok) {
                  this.geoStatuses = getGeoAssetStatuses(this.getHostContext());
                  showToast(this.getUIContext(), `${this.strings.importedGeoToast}${fileName}`);
                }
              });
            }
          })
        }
      }
      .layoutWeight(1)
      .width('100%')
      .alignItems(HorizontalAlign.Center)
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
        .backgroundColor(this.palette.bgOverlay)
        .onClick(() => {
          this.vpnErrorReason = '';
          this.vpnErrorDetail = '';
        })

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
            .fontSize(this.sz(17))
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
          .height(42)
          .fontSize(this.sz(14.5))
          .fontWeight(600)
          .fontColor('#FFFFFF')
          .backgroundColor(this.pressedKey === 'vpn_err_ok' ? this.palette.bgAccentPressed : this.palette.accent)
          .borderRadius(12)
          .stateEffect(false)
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('vpn_err_ok', ev);
          })
          .onClick(() => {
            this.vpnErrorReason = '';
            this.vpnErrorDetail = '';
          })
      }
      .width('88%')
      .constraintSize({ maxWidth: 400 })
      .padding(20)
      .borderRadius(20)
      .backgroundColor(this.palette.bgCard)
      .border({ width: 1, color: this.palette.border })
    }
    .width('100%')
    .height('100%')
  }

  build() {
    Stack() {
      Column() {
        if (this.isWideScreen()) {
          Row() {
            this.buildNavRail()
            this.buildMainContent()
          }
          .width('100%')
          .height('100%')
        } else {
          Column() {
            this.buildMainContent()
            this.buildBottomBar()
          }
          .width('100%')
          .height('100%')
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.palette.bgPage)
      .onAreaChange((_oldVal: Area, newVal: Area) => {
        const w = Number(newVal.width);
        if (w > 0 && Math.abs(w - this.rootWidthVp) >= 1) {
          this.rootWidthVp = w;
        }
      })

      if (this.vpnErrorReason.length > 0) {
        this.buildVpnErrorModal()
      }
    }
    .width('100%')
    .height('100%')
  }
}
