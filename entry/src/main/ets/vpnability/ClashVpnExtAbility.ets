import { Want, wantAgent, WantAgent } from '@kit.AbilityKit';
import { connection, VpnExtensionAbility, vpnExtension } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { power } from '@kit.BasicServicesKit';
import clashNative, { TrafficResult } from 'libclash_napi.so';
import {
  APP_BUNDLE_NAME,
  APP_VERSION_NAME,
  AppPreferences,
  BYPASS_PRIVATE_ROUTES_V4,
  BYPASS_PRIVATE_ROUTES_V6,
  DEFAULT_CONTROLLER_PORT,
  formatSpeed,
  NetworkSettings,
  OverrideSettings,
  RuntimeVpnState
} from '../model/Types';
import { ensureGeoAssets, getClashHomeDir } from '../services/GeoAssetService';
import { localeService, resolveLocaleCode } from '../services/LocaleService';
import { notificationService, VPN_NOTIFICATION_ID } from '../services/NotificationService';
import { storageService } from '../services/StorageService';

const DOMAIN = 0x0000;
const TAG = 'ClashVpnExt';

const TUN_GATEWAY_V4 = '172.19.0.1';
const TUN_PREFIX_V4 = 30;
const TUN_DNS_V4 = '172.19.0.2';

const TUN_GATEWAY_V6 = 'fdfe:dcba:9876::1';
const TUN_PREFIX_V6 = 126;
const TUN_DNS_V6 = 'fdfe:dcba:9876::2';

const TUN_MTU = 1500;

interface CoreStartPayload {
  choicesJson: string;
  configPath: string;
  overrideJson: string;
  systemDns: string[];
  metaJson: string;
  tunFd: number;
  tunStack: string;
  gateway: string;
  portal: string;
  dns: string;
  mtu: number;
  controllerAddr: string;
  secret: string;
  dnsHijack: boolean;
  mode: string;
}

function generateSecret(): string {
  const chars = '0123456789abcdef';
  let out = '';
  for (let i = 0; i < 24; i++) {
    out += chars.charAt(Math.floor(Math.random() * chars.length));
  }
  return out;
}

interface ErrorLike {
  code?: number;
  message?: string;
}

function formatVpnError(err: Object): string {
  const e = err as ErrorLike;
  if (e.code !== undefined && e.message !== undefined && e.message.length > 0) {
    return `[${e.code}] ${e.message}`;
  }
  if (e.code !== undefined) {
    return `[${e.code}]`;
  }
  if (err instanceof Error && err.message.length > 0) {
    return err.message;
  }
  return JSON.stringify(err);
}

export default class ClashVpnExtAbility extends VpnExtensionAbility {
  private vpnConn: vpnExtension.VpnConnection | null = null;
  private netConn: connection.NetConnection | null = null;
  private isTearingDown: boolean = false;
  private activeProfileName: string = '';
  private agentObj: WantAgent | null = null;
  private session: number = 0;
  private lastRequest: number = 0;
  private maintenanceTimer: number = -1;
  private configWatcher: fs.Watcher | null = null;
  private noticePrefs: AppPreferences | null = null;
  private prefsReadAt: number = 0;
  private noticeCheckedAt: number = 0;
  private lastSave: number = 0;
  private savedTotal: number = 0;
  private lastActivity: number = 0;
  private previousTotal: number = 0;
  private noticeDelay: number = 2000;
  private networkTimer: number = -1;
  private physicalId: number = 0;
  private activePayload: CoreStartPayload | null = null;
  private useSystemDns: boolean = false;
  private offline: boolean = false;
  private validated: boolean | undefined = undefined;
  private lastNetCheck: number = 0;
  private noticeTimer: number = -1;
  private noticeTickInFlight: boolean = false;
  private noticeLocale: string = '';
  private disconnectLabel: string = '';
  private lastNoticeTitle: string = '';
  private lastNoticeText: string = '';

  onCreate(want: Want): void {
    hilog.info(DOMAIN, TAG, 'ClashVpnExtAbility onCreate');
    this.startTunnelPipeline().catch((err: Object) => {
      const msg = formatVpnError(err);
      hilog.error(DOMAIN, TAG, 'startTunnelPipeline error: %{public}s', msg);
      this.writeErrorState(msg);
    });
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'ClashVpnExtAbility onDestroy');
    this.teardown();
  }

  private writeErrorState(errorMsg: string): void {
    const prev = storageService.loadVpnState();
    const state: RuntimeVpnState = {
      running: false,
      controllerHost: prev.controllerHost,
      controllerPort: prev.controllerPort,
      secret: '',
      startedAt: 0,
      activeProfileId: prev.activeProfileId,
      activeProfileName: prev.activeProfileName,
      mode: prev.mode,
      error: errorMsg,
      desiredRunning: false
    };
    storageService.saveVpnState(state);
  }

  private physicalDns(netId: number): string[] {
    if (netId <= 0) { return []; }
    try {
      const handle = connection.getAllNetsSync().find((item: connection.NetHandle) => item.netId === netId);
      if (!handle || connection.getNetCapabilitiesSync(handle).bearerTypes.indexOf(connection.NetBearType.BEARER_VPN) >= 0) {
        return [];
      }
      const servers = connection.getConnectionPropertiesSync(handle).dnses ?? [];
      return servers.map((item: connection.NetAddress) => item.address).sort();
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Physical DNS unavailable');
      return [];
    }
  }

  private runtimeOverrides(presetDns: boolean): OverrideSettings {
    const settings = storageService.loadOverrideSettings();
    settings.oneClickDns = presetDns;
    if (settings.allowLan === 'true') {
      // Do not inherit a subscription's loopback or previous Wi-Fi address when sharing.
      // The app's explicit advanced bind address and access controls still take precedence.
      if (!settings.bindAddress.trim()) { settings.bindAddress = '*'; }
      if (settings.mixedPort <= 0) { settings.mixedPort = 7890; }
    }
    return settings;
  }

  private async startTunnelPipeline(): Promise<void> {
    storageService.init(this.context);
    await ensureGeoAssets(this.context);

    const profiles = storageService.loadProfiles();
    const activeProfile = storageService.getActiveProfile(profiles);
    if (activeProfile === null) {
      this.writeErrorState('No active profile selected');
      return;
    }
    this.activeProfileName = activeProfile.name;

    const netCfg = storageService.loadNetworkSettings();
    const overrideCfg = this.runtimeOverrides(activeProfile.presetDns);
    const metaCfg = storageService.loadMetaSettings();
    const prefs = storageService.loadPreferences();

    const clashHome = getClashHomeDir(this.context);
    clashNative.initCore(clashHome, APP_VERSION_NAME);

    this.vpnConn = vpnExtension.createVpnConnection(this.context);
    try {
      await this.vpnConn.protectProcessNet();
      hilog.info(DOMAIN, TAG, 'protectProcessNet enabled');
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'protectProcessNet skipped: %{public}s', JSON.stringify(err));
    }

    let tunFd = -1;
    if (netCfg.routeSystemTraffic) {
      const vpnConfig = this.buildVpnConfig(netCfg);
      try {
        tunFd = await this.vpnConn.create(vpnConfig);
        hilog.info(DOMAIN, TAG, 'VPN TUN established fd=%{public}d', tunFd);
      } catch (createErr) {
        const msg = formatVpnError(createErr as Object);
        hilog.error(DOMAIN, TAG, 'vpnConn.create failed: %{public}s', msg);
        throw new Error(msg);
      }
    }

    const ctrlPort = overrideCfg.controllerPort > 1024 ? overrideCfg.controllerPort : DEFAULT_CONTROLLER_PORT;
    const secret = generateSecret();

    const gatewayStr = netCfg.allowIpv6
      ? `${TUN_GATEWAY_V4}/${TUN_PREFIX_V4},${TUN_GATEWAY_V6}/${TUN_PREFIX_V6}`
      : `${TUN_GATEWAY_V4}/${TUN_PREFIX_V4}`;
    const portalStr = netCfg.allowIpv6 ? `${TUN_DNS_V4},${TUN_DNS_V6}` : TUN_DNS_V4;
    const dnsStr = netCfg.dnsHijacking
      ? (netCfg.allowIpv6 ? '0.0.0.0,::' : '0.0.0.0')
      : portalStr;

    const payload: CoreStartPayload = {
      choicesJson: activeProfile.choicesJson ?? '[]',
      configPath: activeProfile.filePath,
      overrideJson: JSON.stringify(overrideCfg),
      systemDns: overrideCfg.appendSystemDns ? this.physicalDns(clashNative.refreshPhysicalNetwork()) : [],
      metaJson: JSON.stringify(metaCfg),
      tunFd: tunFd,
      tunStack: netCfg.stackMode,
      gateway: gatewayStr,
      portal: portalStr,
      dns: dnsStr,
      mtu: TUN_MTU,
      controllerAddr: `127.0.0.1:${ctrlPort}`,
      secret: secret,
      dnsHijack: netCfg.dnsHijacking,
      mode: prefs.selectedMode
    };

    const startErr = clashNative.startCore(JSON.stringify(payload));
    if (startErr.length > 0) {
      hilog.error(DOMAIN, TAG, 'ClashStart failed: %{public}s', startErr);
      this.writeErrorState(startErr);
      if (this.vpnConn !== null) {
        this.vpnConn.destroy().catch(() => {});
        this.vpnConn = null;
      }
      return;
    }

    this.activePayload = payload;
    this.useSystemDns = overrideCfg.appendSystemDns;
    this.session = Date.now();
    this.registerNetworkObserver();
    this.scheduleNetworkRefresh();
    this.watchConfig();
    // Recover a missed event before the 15 s request expiry.
    this.maintenanceTimer = setInterval(() => {
      if (this.isTearingDown) { return; }
      if (Date.now() - this.lastNetCheck >= 11000 && this.networkTimer < 0) {
        this.scheduleNetworkRefresh();
      }
      this.checkReload();
    }, this.configWatcher ? 6000 : 1000);
    const state: RuntimeVpnState = {
      running: true,
      controllerHost: '127.0.0.1',
      controllerPort: ctrlPort,
      secret: secret,
      startedAt: this.session,
      activeProfileId: activeProfile.id,
      activeProfileName: activeProfile.name,
      mode: prefs.selectedMode,
      error: '',
      desiredRunning: true
    };
    storageService.saveVpnState(state);
    await this.startNoticeLoop();
    hilog.info(DOMAIN, TAG, 'Clash Via VPN tunnel active on port %{public}d', ctrlPort);
  }

  private watchConfig(): void {
    try {
      // reload.json arrives by rename, preferences.json by close after write.
      const closeWrite = 0x08;
      const movedTo = 0x80;
      const watcher = fs.createWatcher(this.context.filesDir + '/config', closeWrite | movedTo, event => {
        if (this.isTearingDown) { return; }
        const file = event.fileName.substring(event.fileName.lastIndexOf('/') + 1);
        if (file === 'reload.json') {
          this.checkReload();
        } else if (file === 'preferences.json') {
          this.noticePrefs = null;
          this.wakeNotice();
        }
      });
      watcher.start();
      this.configWatcher = watcher;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Configuration observer unavailable, using periodic checks');
    }
  }

  private checkReload(): void {
    try { this.applyPendingConfig(); } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Failed to write reload response');
    }
  }

  private applyPendingConfig(): void {
    if (!this.activePayload) { return; }
    const request = storageService.readReload(false);
    if (!request || request.session !== this.session || request.token === this.lastRequest) { return; }
    this.lastRequest = request.token;
    request.result = 'failed';
    try {
      const profiles = storageService.loadProfiles();
      const selected = profiles.find((item) => item.id === request.profileId);
      if (selected && Date.now() - request.token < 15000) {
        const payload = JSON.parse(JSON.stringify(this.activePayload)) as CoreStartPayload;
        const overrides = this.runtimeOverrides(selected.presetDns);
        payload.choicesJson = selected.choicesJson ?? '[]';
        payload.configPath = selected.filePath;
        payload.systemDns = overrides.appendSystemDns ? this.physicalDns(clashNative.refreshPhysicalNetwork()) : [];
        payload.overrideJson = JSON.stringify(overrides);
        payload.metaJson = JSON.stringify(storageService.loadMetaSettings());
        payload.mode = storageService.loadPreferences().selectedMode;
        const error = clashNative.reloadConfig(JSON.stringify(payload));
        if (error.length === 0) {
          this.activePayload = payload;
          this.useSystemDns = overrides.appendSystemDns;
          this.activeProfileName = selected.name;
          this.wakeNotice();
          const state = storageService.loadVpnState();
          state.activeProfileId = selected.id;
          state.activeProfileName = selected.name;
          storageService.saveVpnState(state);
          request.result = 'ok';
          hilog.info(DOMAIN, TAG, 'Live configuration applied');
        }
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'Live configuration failed');
    }
    storageService.writeReload(request, true);
  }

  // Session totals are cumulative. The foreground projects unsaved deltas.
  private sampleTraffic(flush: boolean): TrafficResult | null {
    if (!this.session) { return null; }
    try {
      const value = clashNative.queryTraffic();
      const now = Date.now();
      const total = value.upTotal + value.downTotal;
      if (total !== this.previousTotal || value.upNow > 0 || value.downNow > 0) {
        this.lastActivity = now;
      }
      this.previousTotal = total;
      if (this.savedTotal !== total && (flush || now < this.lastSave || now - this.lastSave >= 20000)) {
        storageService.addTraffic(storageService.traffic(), this.session, value.upTotal, value.downTotal, true);
        this.savedTotal = total;
        this.lastSave = now;
      }
      return value;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Unable to sample traffic totals');
      return null;
    }
  }

  private wakeNotice(): void {
    if (this.isTearingDown || this.noticeTimer < 0) { return; }
    clearTimeout(this.noticeTimer);
    this.noticeTimer = setTimeout(() => this.runNotice(false), 100);
  }

  private async runNotice(force: boolean): Promise<void> {
    this.noticeTimer = -1;
    if (this.isTearingDown) { return; }
    try {
      await this.tickNotice(force);
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Notice tick failed');
    } finally {
      if (!this.isTearingDown) {
        const delay = this.noticePrefs === null ? 2000 : this.noticeDelay;
        this.noticeTimer = setTimeout(() => this.runNotice(false), delay);
      }
    }
  }

  private async startNoticeLoop(): Promise<void> {
    this.stopNoticeLoop();
    await notificationService.cancelAll();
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
    this.lastNoticeTitle = '';
    this.lastNoticeText = '';
    await this.runNotice(true);
  }

  private stopNoticeLoop(): void {
    if (this.noticeTimer >= 0) {
      clearTimeout(this.noticeTimer);
      this.noticeTimer = -1;
    }
  }

  private async tickNotice(force: boolean): Promise<void> {
    if (this.isTearingDown || this.noticeTickInFlight) {
      return;
    }
    this.noticeTickInFlight = true;
    try {
      const now = Date.now();
      if (!this.noticePrefs || now < this.prefsReadAt || now - this.prefsReadAt >= (this.configWatcher ? 30000 : 2000)) {
        this.noticePrefs = storageService.loadPreferences();
        this.prefsReadAt = now;
      }
      const prefs = this.noticePrefs;
      const traffic = this.sampleTraffic(false);
      const busy = now - this.lastActivity < 6000;
      this.noticeDelay = prefs.powerSaving && (!prefs.showTrafficInNotice || !busy) ? 6000 : 2000;
      if (prefs.powerSaving && this.noticeDelay === 2000) {
        try { if (!power.isActive()) { this.noticeDelay = 6000; } } catch (err) {}
      }
      if (!prefs.showTrafficInNotice) {
        if (force || this.lastNoticeTitle.length > 0) { await notificationService.cancelAll(); }
        this.lastNoticeTitle = '';
        this.lastNoticeText = '';
        return;
      }
      const lang = resolveLocaleCode(prefs.languageMode, this.context.config.language ?? 'zh-Hans');
      if (lang !== this.noticeLocale) {
        localeService.init(this.context);
        this.disconnectLabel = localeService.getStrings(lang).extra['disconnect'];
        this.noticeLocale = lang;
        force = true;
      }
      const title = prefs.noticeTitle || 'Clash Via';
      let text = this.activeProfileName.length > 0 ? this.activeProfileName : 'VPN';
      if (traffic) {
        text = `${text} · ↓ ${formatSpeed(traffic.downNow)} · ↑ ${formatSpeed(traffic.upNow)}`;
      } else {
        text = `${text} · ↓ 0 B/s · ↑ 0 B/s`;
      }

      let missingNotice = false;
      if (force || now < this.noticeCheckedAt || now - this.noticeCheckedAt >= 12000) {
        const activeState = await notificationService.cleanupStrayAndCheck(VPN_NOTIFICATION_ID);
        this.noticeCheckedAt = now;
        missingNotice = activeState.queried && !activeState.keepAlive;
      }
      if (this.isTearingDown || !this.noticePrefs) { return; }
      const contentChanged = title !== this.lastNoticeTitle || text !== this.lastNoticeText;
      if (force || missingNotice || contentChanged) {
        const published = await notificationService.publishVpnNotice(title, text, this.agentObj ?? undefined, true, this.disconnectLabel);
        if (this.isTearingDown || (!this.noticePrefs && !storageService.loadPreferences().showTrafficInNotice)) {
          await notificationService.cancel(VPN_NOTIFICATION_ID);
          return;
        }
        if (published) {
          this.lastNoticeTitle = title;
          this.lastNoticeText = text;
        }
      }
    } finally {
      this.noticeTickInFlight = false;
    }
  }

  private buildVpnConfig(netCfg: NetworkSettings): vpnExtension.VpnConfig {
    const addresses: Array<connection.LinkAddress> = [
      {
        address: { address: TUN_GATEWAY_V4, family: 1 },
        prefixLength: TUN_PREFIX_V4
      }
    ];
    const dnsAddresses: Array<string> = [TUN_DNS_V4];
    const routes: Array<connection.RouteInfo> = [];

    if (netCfg.allowIpv6) {
      addresses.push({
        address: { address: TUN_GATEWAY_V6, family: 2 },
        prefixLength: TUN_PREFIX_V6
      });
      dnsAddresses.push(TUN_DNS_V6);
    }

    if (netCfg.bypassPrivateNetwork) {
      for (let i = 0; i < BYPASS_PRIVATE_ROUTES_V4.length; i++) {
        const pair = BYPASS_PRIVATE_ROUTES_V4[i];
        routes.push({
          interface: 'vpn-tun',
          destination: {
            address: { address: pair[0], family: 1 },
            prefixLength: pair[1]
          },
          gateway: { address: TUN_GATEWAY_V4, family: 1 },
          hasGateway: false,
          isDefaultRoute: false
        });
      }
      routes.push({
        interface: 'vpn-tun',
        destination: {
          address: { address: TUN_DNS_V4, family: 1 },
          prefixLength: 32
        },
        gateway: { address: TUN_GATEWAY_V4, family: 1 },
        hasGateway: false,
        isDefaultRoute: false
      });

      if (netCfg.allowIpv6) {
        for (let i = 0; i < BYPASS_PRIVATE_ROUTES_V6.length; i++) {
          const pair6 = BYPASS_PRIVATE_ROUTES_V6[i];
          routes.push({
            interface: 'vpn-tun',
            destination: {
              address: { address: pair6[0], family: 2 },
              prefixLength: pair6[1]
            },
            gateway: { address: TUN_GATEWAY_V6, family: 2 },
            hasGateway: false,
            isDefaultRoute: false
          });
        }
        routes.push({
          interface: 'vpn-tun',
          destination: {
            address: { address: TUN_DNS_V6, family: 2 },
            prefixLength: 128
          },
          gateway: { address: TUN_GATEWAY_V6, family: 2 },
          hasGateway: false,
          isDefaultRoute: false
        });
      }
    } else {
      routes.push({
        interface: 'vpn-tun',
        destination: {
          address: { address: '0.0.0.0', family: 1 },
          prefixLength: 0
        },
        gateway: { address: TUN_GATEWAY_V4, family: 1 },
        hasGateway: false,
        isDefaultRoute: true
      });
      if (netCfg.allowIpv6) {
        routes.push({
          interface: 'vpn-tun',
          destination: {
            address: { address: '::', family: 2 },
            prefixLength: 0
          },
          gateway: { address: TUN_GATEWAY_V6, family: 2 },
          hasGateway: false,
          isDefaultRoute: true
        });
      }
    }

    const cfg: vpnExtension.VpnConfig = {
      addresses: addresses,
      routes: routes,
      dnsAddresses: dnsAddresses,
      mtu: TUN_MTU,
      isIPv4Accepted: true,
      isIPv6Accepted: netCfg.allowIpv6,
      isInternal: false,
      isBlocking: false
    };

    if (netCfg.accessControlMode === 'acceptSelected') {
      const allowed: Array<string> = [];
      for (let i = 0; i < netCfg.accessControlPackages.length; i++) {
        const pkg = netCfg.accessControlPackages[i].trim();
        if (pkg.length > 0 && pkg !== APP_BUNDLE_NAME) {
          allowed.push(pkg);
        }
      }
      if (allowed.length > 0) {
        cfg.trustedApplications = allowed;
      } else {
        cfg.blockedApplications = [APP_BUNDLE_NAME];
      }
    } else if (netCfg.accessControlMode === 'denySelected') {
      const blocked: Array<string> = [APP_BUNDLE_NAME];
      for (let i = 0; i < netCfg.accessControlPackages.length; i++) {
        const pkg = netCfg.accessControlPackages[i].trim();
        if (pkg.length > 0 && blocked.indexOf(pkg) < 0) {
          blocked.push(pkg);
        }
      }
      cfg.blockedApplications = blocked;
    } else {
      cfg.blockedApplications = [APP_BUNDLE_NAME];
    }

    return cfg;
  }

  private scheduleNetworkRefresh(): void {
    if (this.isTearingDown) { return; }
    clearTimeout(this.networkTimer);
    this.networkTimer = setTimeout(() => {
      if (this.isTearingDown) { return; }
      this.networkTimer = -1;
      this.lastNetCheck = Date.now();
      const next = clashNative.refreshPhysicalNetwork();
      if (next <= 0) {
        this.offline = true;
        this.networkTimer = setTimeout(() => this.scheduleNetworkRefresh(), 2400);
        return;
      }
      let recovered = false;
      try {
        const handle = connection.getAllNetsSync().find((item: connection.NetHandle) => item.netId === next);
        const caps = handle ? connection.getNetCapabilitiesSync(handle).networkCap : undefined;
        if (caps) {
          const valid = caps.indexOf(connection.NetCap.NET_CAPABILITY_VALIDATED) >= 0;
          recovered = this.validated === false && valid;
          this.validated = valid;
        }
      } catch (err) {
        this.validated = undefined;
      }
      if (this.useSystemDns && this.activePayload) {
        const servers = this.physicalDns(next);
        if (servers.join(',') !== this.activePayload.systemDns.join(',')) {
          const updated = JSON.parse(JSON.stringify(this.activePayload)) as CoreStartPayload;
          updated.systemDns = servers;
          updated.mode = storageService.loadPreferences().selectedMode;
          if (clashNative.reloadConfig(JSON.stringify(updated)).length === 0) {
            this.activePayload = updated;
          }
        }
      }
      if (this.offline || recovered || this.physicalId !== next) {
        this.physicalId = next;
        this.offline = false;
        clashNative.networkChanged();
        hilog.info(DOMAIN, TAG, 'Physical network restored, connections reset');
      }
    }, 550);
  }

  private registerNetworkObserver(): void {
    this.physicalId = clashNative.refreshPhysicalNetwork();
    this.offline = this.physicalId <= 0;
    try {
      const nc = connection.createNetConnection({
        netCapabilities: { bearerTypes: [], networkCap: [connection.NetCap.NET_CAPABILITY_INTERNET, connection.NetCap.NET_CAPABILITY_NOT_VPN] }
      });
      nc.on('netAvailable', () => this.scheduleNetworkRefresh());
      nc.on('netLost', (net: connection.NetHandle) => {
        if (net.netId === this.physicalId) { this.offline = true; }
        this.scheduleNetworkRefresh();
      });
      nc.on('netCapabilitiesChange', () => this.scheduleNetworkRefresh());
      nc.on('netConnectionPropertiesChange', () => this.scheduleNetworkRefresh());
      nc.register((err) => {
        if (err) { hilog.warn(DOMAIN, TAG, 'Physical network observer unavailable, using periodic checks'); }
      });
      this.netConn = nc;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'registerNetworkObserver failed: %{public}s', JSON.stringify(err));
    }
  }

  private teardown(): void {
    if (this.isTearingDown) {
      return;
    }
    this.isTearingDown = true;
    clearInterval(this.maintenanceTimer);
    clearTimeout(this.networkTimer);
    if (this.configWatcher) {
      try { this.configWatcher.stop(); } catch (err) {}
      this.configWatcher = null;
    }
    this.sampleTraffic(true);
    this.stopNoticeLoop();
    notificationService.cancel(VPN_NOTIFICATION_ID).catch(() => {});

    try {
      clashNative.stopCore();
    } catch (e) {
      // ignore
    }

    if (this.vpnConn !== null) {
      this.vpnConn.destroy().catch(() => {});
      this.vpnConn = null;
    }

    if (this.netConn !== null) {
      try {
        this.netConn.unregister(() => {});
      } catch (e) {
        // ignore
      }
      this.netConn = null;
    }

    const prev = storageService.loadVpnState();
    storageService.saveVpnState({
      running: false,
      controllerHost: prev.controllerHost,
      controllerPort: prev.controllerPort,
      secret: '',
      startedAt: 0,
      activeProfileId: prev.activeProfileId,
      activeProfileName: prev.activeProfileName,
      mode: prev.mode,
      error: '',
      desiredRunning: prev.desiredRunning === true
    });
  }
}
