import { formBindingData, formProvider } from '@kit.FormKit';
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  AccessControlMode,
  AppPreferences,
  BackgroundMode,
  CustomAppRecord,
  DEFAULT_BACKGROUND_DARK_COLOR,
  DEFAULT_BACKGROUND_LIGHT_COLOR,
  DEFAULT_CONTROLLER_PORT,
  DEFAULT_TEST_URL,
  LanguageMode,
  MetaFeatureSettings,
  NetworkSettings,
  OverrideSettings,
  ProfileItem,
  ProxySortMode,
  RuntimeVpnState,
  ThemeMode,
  TunStackMode,
  TunnelMode
} from '../model/Types';
import { normalizeStoredLanguageMode } from './LocaleService';

const DOMAIN = 0x0000;
const TAG = 'ClashStorage';

function parseBackgroundMode(raw: string | undefined, fallback: BackgroundMode): BackgroundMode {
  if (raw === 'gradient' || raw === 'default' || raw === 'color' || raw === 'image') {
    return raw as BackgroundMode;
  }
  return fallback;
}

function parseBackgroundColor(raw: string | undefined, fallback: string): string {
  if (raw === undefined) { return fallback; }
  const color = raw.trim().toUpperCase();
  return /^#[0-9A-F]{6}$/.test(color) ? color : fallback;
}

interface SerializedPreferences {
  themeMode?: string;
  colorfulBackground?: boolean;
  backgroundLightMode?: string;
  backgroundDarkMode?: string;
  backgroundLightColor?: string;
  backgroundDarkColor?: string;
  backgroundLightImage?: string;
  backgroundDarkImage?: string;
  liquidGlass?: boolean;
  transparency?: number;
  languageMode?: string;
  fontScale?: number;
  autoRestart?: boolean;
  showTrafficInNotice?: boolean;
  powerSaving?: boolean;
  proxyColumns?: number;
  proxySort?: string;
  testUrl?: string;
  selectedMode?: string;
  railCollapsed?: boolean;
  logsPaused?: boolean;
  noticeTitle?: string;
  receiveBeta?: boolean;
  autoCheckUpdate?: boolean;
}

interface SerializedNetwork {
  routeSystemTraffic?: boolean;
  bypassPrivateNetwork?: boolean;
  dnsHijacking?: boolean;
  allowBypass?: boolean;
  allowIpv6?: boolean;
  systemProxy?: boolean;
  stackMode?: string;
  accessControlMode?: string;
  accessControlPackages?: string[];
  customPackages?: string[];
  customAppRecords?: CustomAppRecord[];
}

interface SerializedOverride {
  httpPort?: number;
  socksPort?: number;
  mixedPort?: number;
  redirectPort?: number;
  tproxyPort?: number;
  authentication?: string;
  allowLan?: string;
  ipv6?: string;
  bindAddress?: string;
  logLevel?: string;
  controllerPort?: number;
  hosts?: string;
  dnsEnable?: string;
  dnsPreferH3?: string;
  dnsListen?: string;
  dnsIpv6?: string;
  dnsUseHosts?: string;
  dnsEnhancedMode?: string;
  oneClickDns?: boolean;
  dnsProxyNameserver?: string;
  appendSystemDns?: boolean;
  dnsNameserver?: string;
  dnsFallback?: string;
  dnsDefaultNameserver?: string;
  fakeIpFilter?: string;
  fakeIpFilterMode?: string;
  dnsFallbackGeoip?: string;
  dnsFallbackGeoipCode?: string;
  dnsFallbackDomain?: string;
  dnsFallbackIpcidr?: string;
}

interface SerializedMeta {
  delayDefaultsV3?: boolean;
  unifiedDelay?: string;
  geodataMode?: string;
  tcpConcurrent?: string;
  findProcessMode?: string;
  snifferEnable?: string;
  snifferHttpPorts?: string;
  snifferHttpOverrideDest?: string;
  snifferTlsPorts?: string;
  snifferTlsOverrideDest?: string;
  snifferQuicPorts?: string;
  snifferQuicOverrideDest?: string;
  snifferForceDnsMapping?: string;
  snifferParsePureIp?: string;
  snifferOverrideDest?: string;
  snifferForceDomain?: string;
  snifferSkipDomain?: string;
  snifferSkipSrcAddress?: string;
  snifferSkipDstAddress?: string;
  geoIpUrl?: string;
  mmdbUrl?: string;
  geoSiteUrl?: string;
}

interface SerializedProfile {
  id?: string;
  name?: string;
  type?: string;
  url?: string;
  filePath?: string;
  updatedAt?: number;
  updateIntervalMin?: number;
  upload?: number;
  download?: number;
  total?: number;
  expire?: number;
  choicesJson?: string;
  presetDns?: boolean;
  active?: boolean;
}

interface SerializedVpnState {
  running?: boolean;
  controllerHost?: string;
  controllerPort?: number;
  secret?: string;
  startedAt?: number;
  activeProfileId?: string;
  activeProfileName?: string;
  mode?: string;
  error?: string;
  desiredRunning?: boolean;
}

export interface TrafficLedger {
  session: number;
  up: number;
  down: number;
  todayUp: number;
  todayDown: number;
  date: string;
  lastUp: number;
  lastDown: number;
}

export interface ReloadRequest {
  token: number;
  session: number;
  profileId: string;
  result: string;
}

export class StorageService {
  private filesDir: string = '';

  init(context: common.Context): void {
    this.filesDir = context.filesDir;
    this.ensureDirs();
  }

  private ensureDirs(): void {
    if (this.filesDir.length === 0) {
      return;
    }
    const dirs: string[] = [
      `${this.filesDir}/config`,
      `${this.filesDir}/profiles`,
      `${this.filesDir}/clash`
    ];
    for (let i = 0; i < dirs.length; i++) {
      try {
        if (!fs.accessSync(dirs[i])) {
          fs.mkdirSync(dirs[i], true);
        }
      } catch (e) {
        try {
          fs.mkdirSync(dirs[i], true);
        } catch (err) {
          hilog.warn(DOMAIN, TAG, 'mkdir %{public}s err: %{public}s', dirs[i], JSON.stringify(err));
        }
      }
    }
  }

  getProfilesDir(): string {
    return `${this.filesDir}/profiles`;
  }

  getClashHomeDir(): string {
    return `${this.filesDir}/clash`;
  }

  private readTextFile(path: string): string {
    try {
      if (!fs.accessSync(path)) {
        return '';
      }
      return fs.readTextSync(path);
    } catch (e) {
      return '';
    }
  }

  private writeTextFile(path: string, content: string): void {
    try {
      this.ensureDirs();
      const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.READ_WRITE);
      try {
        fs.writeSync(file.fd, content);
      } finally {
        fs.closeSync(file);
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'writeTextFile %{public}s failed: %{public}s', path, JSON.stringify(err));
    }
  }

  private replaceJson(name: string, value: Object): void {
    const path = `${this.filesDir}/config/${name}.json`;
    const temp = path + '.tmp';
    try {
      const file = fs.openSync(temp, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.WRITE_ONLY);
      try {
        fs.writeSync(file.fd, JSON.stringify(value));
      } finally {
        fs.closeSync(file);
      }
      fs.renameSync(temp, path);
    } catch (err) {
      throw new Error('Unable to persist ' + name);
    }
  }

  readReload(reply: boolean): ReloadRequest | null {
    const name = reply ? 'reload_reply' : 'reload';
    const raw = this.readTextFile(`${this.filesDir}/config/${name}.json`);
    if (!raw) { return null; }
    try { return JSON.parse(raw) as ReloadRequest; } catch (e) { return null; }
  }

  writeReload(request: ReloadRequest, reply: boolean): void {
    this.replaceJson(reply ? 'reload_reply' : 'reload', request);
  }

  traffic(): TrafficLedger {
    const today = new Date().toDateString();
    const raw = this.readTextFile(`${this.filesDir}/config/traffic.json`);
    if (raw) {
      try {
        const data = JSON.parse(raw) as TrafficLedger;
        if (data.date !== today) {
          data.todayUp = 0;
          data.todayDown = 0;
          data.date = today;
        }
        return data;
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'Invalid traffic data');
      }
    }
    return { session: 0, date: today, up: 0, down: 0, todayUp: 0, todayDown: 0, lastUp: 0, lastDown: 0 };
  }

  // The VPN extension is the sole writer. Project live totals in the UI without double counting.
  addTraffic(data: TrafficLedger, session: number, up: number, down: number, save: boolean): TrafficLedger {
    const du = session === data.session ? Math.max(0, up - data.lastUp) : up;
    const dd = session === data.session ? Math.max(0, down - data.lastDown) : down;
    data.todayUp += du;
    data.todayDown += dd;
    data.up += du;
    data.down += dd;
    data.session = session;
    data.lastUp = up;
    data.lastDown = down;
    if (save && (du > 0 || dd > 0)) { this.replaceJson('traffic', data); }
    return data;
  }

  loadPreferences(): AppPreferences {
    const out = new AppPreferences();
    const raw = this.readTextFile(`${this.filesDir}/config/preferences.json`);
    if (raw.length === 0) {
      return out;
    }
    try {
      const p = JSON.parse(raw) as SerializedPreferences;
      if (typeof p.colorfulBackground === 'boolean') { out.colorfulBackground = p.colorfulBackground; }
      const legacyMode: BackgroundMode = p.colorfulBackground === false ? 'default' : 'gradient';
      out.backgroundLightMode = parseBackgroundMode(p.backgroundLightMode, legacyMode);
      out.backgroundDarkMode = parseBackgroundMode(p.backgroundDarkMode, legacyMode);
      out.backgroundLightColor = parseBackgroundColor(p.backgroundLightColor, DEFAULT_BACKGROUND_LIGHT_COLOR);
      out.backgroundDarkColor = parseBackgroundColor(p.backgroundDarkColor, DEFAULT_BACKGROUND_DARK_COLOR);
      const lightImage = (p.backgroundLightImage ?? '').trim();
      const darkImage = (p.backgroundDarkImage ?? '').trim();
      const backgroundDir = `${this.filesDir}/backgrounds/`;
      out.backgroundLightImage = lightImage.startsWith(backgroundDir) && fs.accessSync(lightImage) ? lightImage : '';
      out.backgroundDarkImage = darkImage.startsWith(backgroundDir) && fs.accessSync(darkImage) ? darkImage : '';
      if (out.backgroundLightMode === 'image' && out.backgroundLightImage.length === 0) {
        out.backgroundLightMode = 'gradient';
      }
      if (out.backgroundDarkMode === 'image' && out.backgroundDarkImage.length === 0) {
        out.backgroundDarkMode = 'gradient';
      }
      if (typeof p.transparency === 'number' && Number.isFinite(p.transparency)) {
        out.transparency = Math.max(0, Math.min(100, Math.round(p.transparency)));
      }
      if (typeof p.liquidGlass === 'boolean') { out.liquidGlass = p.liquidGlass; }
      if (p.themeMode === 'system' || p.themeMode === 'light' || p.themeMode === 'dark') {
        out.themeMode = p.themeMode as ThemeMode;
      }
      if (p.languageMode !== undefined) {
        out.languageMode = normalizeStoredLanguageMode(p.languageMode);
      }
      if (p.fontScale !== undefined && p.fontScale >= 0.8 && p.fontScale <= 1.4) {
        out.fontScale = p.fontScale;
      }
      if (p.autoRestart !== undefined) {
        out.autoRestart = p.autoRestart === true;
      }
      out.powerSaving = p.powerSaving !== false;
      if (p.showTrafficInNotice !== undefined) {
        out.showTrafficInNotice = p.showTrafficInNotice === true;
      }
      if (p.proxyColumns !== undefined && p.proxyColumns >= 0 && p.proxyColumns <= 4) {
        out.proxyColumns = Math.floor(p.proxyColumns);
      }
      if (p.proxySort === 'default' || p.proxySort === 'title' || p.proxySort === 'delay') {
        out.proxySort = p.proxySort as ProxySortMode;
      }
      if (p.testUrl !== undefined && p.testUrl.length > 0) {
        out.testUrl = p.testUrl;
      } else {
        out.testUrl = DEFAULT_TEST_URL;
      }
      if (p.selectedMode === 'rule' || p.selectedMode === 'global' || p.selectedMode === 'direct') {
        out.selectedMode = p.selectedMode as TunnelMode;
      }
      if (p.railCollapsed !== undefined) {
        out.railCollapsed = p.railCollapsed === true;
      }
      if (p.logsPaused !== undefined) {
        out.logsPaused = p.logsPaused === true;
      }
      if (p.noticeTitle !== undefined && p.noticeTitle.length > 0) {
        out.noticeTitle = p.noticeTitle;
      }
      out.receiveBeta = p.receiveBeta === true;
      if (p.autoCheckUpdate !== undefined) {
        out.autoCheckUpdate = p.autoCheckUpdate === true;
      }
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'parse preferences failed');
    }
    return out;
  }

  savePreferences(pref: AppPreferences): void {
    const data: SerializedPreferences = {
      themeMode: pref.themeMode,
      colorfulBackground: pref.backgroundLightMode === 'gradient' || pref.backgroundDarkMode === 'gradient',
      backgroundLightMode: pref.backgroundLightMode,
      backgroundDarkMode: pref.backgroundDarkMode,
      backgroundLightColor: pref.backgroundLightColor,
      backgroundDarkColor: pref.backgroundDarkColor,
      backgroundLightImage: pref.backgroundLightImage,
      backgroundDarkImage: pref.backgroundDarkImage,
      liquidGlass: pref.liquidGlass,
      transparency: pref.transparency,
      languageMode: pref.languageMode,
      fontScale: pref.fontScale,
      autoRestart: pref.autoRestart,
      powerSaving: pref.powerSaving,
      showTrafficInNotice: pref.showTrafficInNotice,
      proxyColumns: pref.proxyColumns,
      proxySort: pref.proxySort,
      testUrl: pref.testUrl,
      selectedMode: pref.selectedMode,
      railCollapsed: pref.railCollapsed,
      logsPaused: pref.logsPaused,
      noticeTitle: pref.noticeTitle,
      receiveBeta: pref.receiveBeta,
      autoCheckUpdate: pref.autoCheckUpdate
    };
    this.writeTextFile(`${this.filesDir}/config/preferences.json`, JSON.stringify(data));
  }

  loadNetworkSettings(): NetworkSettings {
    const out = new NetworkSettings();
    const raw = this.readTextFile(`${this.filesDir}/config/network.json`);
    if (raw.length === 0) {
      return out;
    }
    try {
      const p = JSON.parse(raw) as SerializedNetwork;
      if (p.routeSystemTraffic !== undefined) {
        out.routeSystemTraffic = p.routeSystemTraffic === true;
      }
      if (p.bypassPrivateNetwork !== undefined) {
        out.bypassPrivateNetwork = p.bypassPrivateNetwork === true;
      }
      if (p.dnsHijacking !== undefined) {
        out.dnsHijacking = p.dnsHijacking === true;
      }
      if (p.allowBypass !== undefined) {
        out.allowBypass = p.allowBypass === true;
      }
      if (p.allowIpv6 !== undefined) {
        out.allowIpv6 = p.allowIpv6 === true;
      }
      if (p.systemProxy !== undefined) {
        out.systemProxy = p.systemProxy === true;
      }
      if (p.stackMode === 'mips' || p.stackMode === 'system' || p.stackMode === 'gvisor' || p.stackMode === 'mixed') {
        out.stackMode = p.stackMode as TunStackMode;
      }
      if (
        p.accessControlMode === 'acceptAll' ||
        p.accessControlMode === 'acceptSelected' ||
        p.accessControlMode === 'denySelected'
      ) {
        out.accessControlMode = p.accessControlMode as AccessControlMode;
      }
      if (Array.isArray(p.accessControlPackages)) {
        const pkgs: string[] = [];
        for (let i = 0; i < p.accessControlPackages.length; i++) {
          const s = p.accessControlPackages[i];
          if (typeof s === 'string' && s.trim().length > 0) {
            pkgs.push(s.trim());
          }
        }
        out.accessControlPackages = pkgs;
      }
      if (Array.isArray(p.customPackages)) {
        const cp: string[] = [];
        for (let i = 0; i < p.customPackages.length; i++) {
          const s = p.customPackages[i];
          if (typeof s === 'string' && s.trim().length > 0 && cp.indexOf(s.trim()) < 0) {
            cp.push(s.trim());
          }
        }
        out.customPackages = cp;
      }
      if (Array.isArray(p.customAppRecords)) {
        const records: CustomAppRecord[] = [];
        for (let i = 0; i < p.customAppRecords.length && records.length < 1000; i++) {
          const item = p.customAppRecords[i];
          if (!item || typeof item.bundleName !== 'string' || typeof item.name !== 'string' ||
              typeof item.developer !== 'string') { continue; }
          const bundle = item.bundleName.trim();
          if (!/^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$/.test(bundle)) { continue; }
          let iconUrl = typeof item.iconUrl === 'string' ? item.iconUrl.trim() : '';
          if (!(iconUrl.startsWith('https://') || iconUrl.startsWith('http://')) || iconUrl.length > 500) {
            iconUrl = '';
          }
          records.push({ bundleName: bundle, name: item.name.trim().slice(0, 100),
            developer: item.developer.trim().slice(0, 100), iconUrl: iconUrl });
        }
        out.customAppRecords = records;
      }
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'parse network failed');
    }
    return out;
  }

  saveNetworkSettings(net: NetworkSettings): void {
    const data: SerializedNetwork = {
      routeSystemTraffic: net.routeSystemTraffic,
      bypassPrivateNetwork: net.bypassPrivateNetwork,
      dnsHijacking: net.dnsHijacking,
      allowBypass: net.allowBypass,
      allowIpv6: net.allowIpv6,
      systemProxy: net.systemProxy,
      stackMode: net.stackMode,
      accessControlMode: net.accessControlMode,
      accessControlPackages: net.accessControlPackages,
      customPackages: net.customPackages,
      customAppRecords: net.customAppRecords
    };
    this.writeTextFile(`${this.filesDir}/config/network.json`, JSON.stringify(data));
  }

  loadOverrideSettings(): OverrideSettings {
    const out = new OverrideSettings();
    const raw = this.readTextFile(`${this.filesDir}/config/override.json`);
    if (raw.length === 0) {
      return out;
    }
    try {
      const p = JSON.parse(raw) as SerializedOverride;
      if (p.httpPort !== undefined) { out.httpPort = p.httpPort; }
      if (p.socksPort !== undefined) { out.socksPort = p.socksPort; }
      if (p.mixedPort !== undefined) { out.mixedPort = p.mixedPort; }
      if (p.redirectPort !== undefined) { out.redirectPort = p.redirectPort; }
      if (p.tproxyPort !== undefined) { out.tproxyPort = p.tproxyPort; }
      if (p.authentication !== undefined) { out.authentication = p.authentication; }
      if (p.allowLan !== undefined) { out.allowLan = p.allowLan === 'true' ? 'true' : 'false'; }
      if (p.ipv6 !== undefined) { out.ipv6 = p.ipv6; }
      if (p.bindAddress !== undefined) { out.bindAddress = p.bindAddress; }
      if (p.logLevel !== undefined) { out.logLevel = p.logLevel; }
      if (p.controllerPort !== undefined && p.controllerPort > 1024 && p.controllerPort < 65535) {
        out.controllerPort = p.controllerPort;
      }
      if (p.hosts !== undefined) { out.hosts = p.hosts; }
      if (p.dnsEnable !== undefined) { out.dnsEnable = p.dnsEnable; }
      if (p.dnsPreferH3 !== undefined) { out.dnsPreferH3 = p.dnsPreferH3; }
      if (p.dnsListen !== undefined) { out.dnsListen = p.dnsListen; }
      if (p.dnsIpv6 !== undefined) { out.dnsIpv6 = p.dnsIpv6; }
      if (p.dnsUseHosts !== undefined) { out.dnsUseHosts = p.dnsUseHosts; }
      if (p.dnsEnhancedMode !== undefined) { out.dnsEnhancedMode = p.dnsEnhancedMode; }
      // Older versions saved an inert, default-on flag. Require opt-in before sending queries to LAN DNS.
      out.appendSystemDns = p.oneClickDns !== undefined && p.appendSystemDns === true;
      out.oneClickDns = p.oneClickDns === true;
      if (typeof p.dnsProxyNameserver === 'string') { out.dnsProxyNameserver = p.dnsProxyNameserver; }
      if (p.dnsNameserver !== undefined) { out.dnsNameserver = p.dnsNameserver; }
      if (p.dnsFallback !== undefined) { out.dnsFallback = p.dnsFallback; }
      if (p.dnsDefaultNameserver !== undefined) { out.dnsDefaultNameserver = p.dnsDefaultNameserver; }
      if (p.fakeIpFilter !== undefined) { out.fakeIpFilter = p.fakeIpFilter; }
      if (p.fakeIpFilterMode !== undefined) { out.fakeIpFilterMode = p.fakeIpFilterMode; }
      if (p.dnsFallbackGeoip !== undefined) { out.dnsFallbackGeoip = p.dnsFallbackGeoip; }
      if (p.dnsFallbackGeoipCode !== undefined) { out.dnsFallbackGeoipCode = p.dnsFallbackGeoipCode; }
      if (p.dnsFallbackDomain !== undefined) { out.dnsFallbackDomain = p.dnsFallbackDomain; }
      if (p.dnsFallbackIpcidr !== undefined) { out.dnsFallbackIpcidr = p.dnsFallbackIpcidr; }
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'parse override failed');
    }
    return out;
  }

  saveOverrideSettings(ov: OverrideSettings): void {
    const data: SerializedOverride = {
      httpPort: ov.httpPort,
      socksPort: ov.socksPort,
      mixedPort: ov.mixedPort,
      redirectPort: ov.redirectPort,
      tproxyPort: ov.tproxyPort,
      authentication: ov.authentication,
      allowLan: ov.allowLan,
      ipv6: ov.ipv6,
      bindAddress: ov.bindAddress,
      logLevel: ov.logLevel,
      controllerPort: ov.controllerPort,
      hosts: ov.hosts,
      dnsEnable: ov.dnsEnable,
      dnsPreferH3: ov.dnsPreferH3,
      dnsListen: ov.dnsListen,
      dnsIpv6: ov.dnsIpv6,
      dnsUseHosts: ov.dnsUseHosts,
      dnsEnhancedMode: ov.dnsEnhancedMode,
      oneClickDns: false, // Legacy flag. The active preset now belongs to the profile.
      dnsProxyNameserver: ov.dnsProxyNameserver,
      appendSystemDns: ov.appendSystemDns,
      dnsNameserver: ov.dnsNameserver,
      dnsFallback: ov.dnsFallback,
      dnsDefaultNameserver: ov.dnsDefaultNameserver,
      fakeIpFilter: ov.fakeIpFilter,
      fakeIpFilterMode: ov.fakeIpFilterMode,
      dnsFallbackGeoip: ov.dnsFallbackGeoip,
      dnsFallbackGeoipCode: ov.dnsFallbackGeoipCode,
      dnsFallbackDomain: ov.dnsFallbackDomain,
      dnsFallbackIpcidr: ov.dnsFallbackIpcidr
    };
    this.writeTextFile(`${this.filesDir}/config/override.json`, JSON.stringify(data));
  }

  loadMetaSettings(): MetaFeatureSettings {
    const out = new MetaFeatureSettings();
    const raw = this.readTextFile(`${this.filesDir}/config/meta.json`);
    if (raw.length === 0) {
      return out;
    }
    try {
      const p = JSON.parse(raw) as SerializedMeta;
      // Older installed settings and backups may have explicitly disabled unified delay.
      // Only choices made since this migration override the new enabled default.
      if (p.delayDefaultsV3 === true &&
        (p.unifiedDelay === 'true' || p.unifiedDelay === 'false' || p.unifiedDelay === 'default')) {
        out.unifiedDelay = p.unifiedDelay;
      }
      if (p.geodataMode !== undefined) { out.geodataMode = p.geodataMode; }
      if (p.tcpConcurrent !== undefined) { out.tcpConcurrent = p.tcpConcurrent; }
      if (p.findProcessMode !== undefined) { out.findProcessMode = p.findProcessMode; }
      if (p.snifferEnable !== undefined) { out.snifferEnable = p.snifferEnable; }
      if (p.snifferHttpPorts !== undefined) { out.snifferHttpPorts = p.snifferHttpPorts; }
      if (p.snifferHttpOverrideDest !== undefined) { out.snifferHttpOverrideDest = p.snifferHttpOverrideDest; }
      if (p.snifferTlsPorts !== undefined) { out.snifferTlsPorts = p.snifferTlsPorts; }
      if (p.snifferTlsOverrideDest !== undefined) { out.snifferTlsOverrideDest = p.snifferTlsOverrideDest; }
      if (p.snifferQuicPorts !== undefined) { out.snifferQuicPorts = p.snifferQuicPorts; }
      if (p.snifferQuicOverrideDest !== undefined) { out.snifferQuicOverrideDest = p.snifferQuicOverrideDest; }
      if (p.snifferForceDnsMapping !== undefined) { out.snifferForceDnsMapping = p.snifferForceDnsMapping; }
      if (p.snifferParsePureIp !== undefined) { out.snifferParsePureIp = p.snifferParsePureIp; }
      if (p.snifferOverrideDest !== undefined) { out.snifferOverrideDest = p.snifferOverrideDest; }
      if (p.snifferForceDomain !== undefined) { out.snifferForceDomain = p.snifferForceDomain; }
      if (p.snifferSkipDomain !== undefined) { out.snifferSkipDomain = p.snifferSkipDomain; }
      if (p.snifferSkipSrcAddress !== undefined) { out.snifferSkipSrcAddress = p.snifferSkipSrcAddress; }
      if (p.snifferSkipDstAddress !== undefined) { out.snifferSkipDstAddress = p.snifferSkipDstAddress; }
      if (p.geoIpUrl !== undefined) { out.geoIpUrl = p.geoIpUrl; }
      if (p.mmdbUrl !== undefined) { out.mmdbUrl = p.mmdbUrl; }
      if (p.geoSiteUrl !== undefined) { out.geoSiteUrl = p.geoSiteUrl; }
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'parse meta failed');
    }
    return out;
  }

  saveMetaSettings(meta: MetaFeatureSettings): void {
    const data: SerializedMeta = {
      delayDefaultsV3: true,
      unifiedDelay: meta.unifiedDelay,
      geodataMode: meta.geodataMode,
      tcpConcurrent: meta.tcpConcurrent,
      findProcessMode: meta.findProcessMode,
      snifferEnable: meta.snifferEnable,
      snifferHttpPorts: meta.snifferHttpPorts,
      snifferHttpOverrideDest: meta.snifferHttpOverrideDest,
      snifferTlsPorts: meta.snifferTlsPorts,
      snifferTlsOverrideDest: meta.snifferTlsOverrideDest,
      snifferQuicPorts: meta.snifferQuicPorts,
      snifferQuicOverrideDest: meta.snifferQuicOverrideDest,
      snifferForceDnsMapping: meta.snifferForceDnsMapping,
      snifferParsePureIp: meta.snifferParsePureIp,
      snifferOverrideDest: meta.snifferOverrideDest,
      snifferForceDomain: meta.snifferForceDomain,
      snifferSkipDomain: meta.snifferSkipDomain,
      snifferSkipSrcAddress: meta.snifferSkipSrcAddress,
      snifferSkipDstAddress: meta.snifferSkipDstAddress,
      geoIpUrl: meta.geoIpUrl,
      mmdbUrl: meta.mmdbUrl,
      geoSiteUrl: meta.geoSiteUrl
    };
    this.writeTextFile(`${this.filesDir}/config/meta.json`, JSON.stringify(data));
  }

  loadProfiles(): ProfileItem[] {
    const raw = this.readTextFile(`${this.filesDir}/config/profiles.json`);
    if (raw.length === 0) {
      return [];
    }
    try {
      const arr = JSON.parse(raw) as SerializedProfile[];
      if (!Array.isArray(arr)) {
        return [];
      }
      const list: ProfileItem[] = [];
      for (let i = 0; i < arr.length; i++) {
        const it = arr[i];
        if (!it.id || !it.name || !it.filePath) {
          continue;
        }
        list.push({
          id: it.id,
          name: it.name,
          type: it.type === 'file' ? 'file' : 'url',
          url: it.url ?? '',
          filePath: it.filePath,
          updatedAt: it.updatedAt ?? Date.now(),
          updateIntervalMin: it.updateIntervalMin ?? 0,
          upload: it.upload ?? 0,
          download: it.download ?? 0,
          total: it.total ?? 0,
          expire: it.expire ?? 0,
          choicesJson: typeof it.choicesJson === 'string' ? it.choicesJson : '[]',
          // Migrate a legacy global preset only to the previously active profile.
          presetDns: typeof it.presetDns === 'boolean' ? it.presetDns :
            (it.active === true && this.loadOverrideSettings().oneClickDns),
          active: it.active === true
        });
      }
      return list;
    } catch (e) {
      return [];
    }
  }

  saveProfiles(profiles: ProfileItem[]): void {
    this.writeTextFile(`${this.filesDir}/config/profiles.json`, JSON.stringify(profiles));
    this.refreshForms();
  }

  getActiveProfile(profiles: ProfileItem[]): ProfileItem | null {
    for (let i = 0; i < profiles.length; i++) {
      if (profiles[i].active) {
        return profiles[i];
      }
    }
    return null;
  }

  readProfileYaml(filePath: string): string {
    return this.readTextFile(filePath);
  }

  writeProfileYaml(filePath: string, content: string): void {
    this.writeTextFile(filePath, content);
  }

  deleteProfileYaml(filePath: string): void {
    try {
      if (fs.accessSync(filePath)) {
        fs.unlinkSync(filePath);
      }
    } catch (e) {
      // ignore
    }
  }

  loadVpnState(): RuntimeVpnState {
    const empty: RuntimeVpnState = {
      running: false,
      controllerHost: '127.0.0.1',
      controllerPort: DEFAULT_CONTROLLER_PORT,
      secret: '',
      startedAt: 0,
      activeProfileId: '',
      activeProfileName: '',
      mode: 'rule',
      error: '',
      desiredRunning: false
    };
    const raw = this.readTextFile(`${this.filesDir}/config/vpn_state.json`);
    if (raw.length === 0) {
      return empty;
    }
    try {
      const p = JSON.parse(raw) as SerializedVpnState;
      const modeVal: TunnelMode =
        p.mode === 'global' ? 'global' : (p.mode === 'direct' ? 'direct' : 'rule');
      return {
        running: p.running === true,
        controllerHost: p.controllerHost ?? '127.0.0.1',
        controllerPort: p.controllerPort ?? DEFAULT_CONTROLLER_PORT,
        secret: p.secret ?? '',
        startedAt: p.startedAt ?? 0,
        activeProfileId: p.activeProfileId ?? '',
        activeProfileName: p.activeProfileName ?? '',
        mode: modeVal,
        error: p.error ?? '',
        desiredRunning: p.desiredRunning === true
      };
    } catch (e) {
      return empty;
    }
  }

  // Bump only the corresponding document revision when its content changes.
  private readonly agreementRevision: string = 'notice-1/terms-1';

  hasAgreement(): boolean {
    return this.readTextFile(`${this.filesDir}/config/agreement.txt`) === this.agreementRevision;
  }

  acceptAgreement(): boolean {
    this.writeTextFile(`${this.filesDir}/config/agreement.txt`, this.agreementRevision);
    return this.hasAgreement();
  }

  private formIds(name: string = 'forms'): string[] {
    try { return JSON.parse(this.readTextFile(`${this.filesDir}/config/${name}.json`)) as string[]; }
    catch (err) { return []; }
  }

  trackForm(id: string, add: boolean, name?: string): void {
    if (!id) { return; }
    const ids = this.formIds().filter((item: string) => item !== id);
    if (add) { ids.push(id); }
    this.replaceJson('forms', ids);
    if (name !== undefined || !add) {
      const compact = this.formIds('compact_forms').filter((item: string) => item !== id);
      if (add && name !== 'Panel') { compact.push(id); }
      this.replaceJson('compact_forms', compact);
    }
  }

  formData(id: string, state: RuntimeVpnState = this.loadVpnState()): formBindingData.FormBindingData {
    // Keep profile names out of the lock-screen and narrow cards.
    if (this.formIds('compact_forms').includes(id)) {
      return formBindingData.createFormBindingData({ online: state.running });
    }
    const profiles = this.loadProfiles();
    const active = state.running ? profiles.find((p: ProfileItem) => p.id === state.activeProfileId) :
      this.getActiveProfile(profiles);
    const name = active?.name ?? (state.running ? state.activeProfileName : '');
    return formBindingData.createFormBindingData({ online: state.running, profile: name });
  }

  refreshForms(): void {
    const state = this.loadVpnState();
    this.formIds().forEach((id: string) => {
      formProvider.updateForm(id, this.formData(id, state)).catch(() => {});
    });
  }

  saveVpnState(state: RuntimeVpnState): void {
    const prev = this.loadVpnState();
    this.writeTextFile(`${this.filesDir}/config/vpn_state.json`, JSON.stringify(state));
    if (prev.running !== state.running || prev.activeProfileId !== state.activeProfileId ||
        prev.activeProfileName !== state.activeProfileName) {
      this.refreshForms();
    }
  }
}

export const storageService = new StorageService();
