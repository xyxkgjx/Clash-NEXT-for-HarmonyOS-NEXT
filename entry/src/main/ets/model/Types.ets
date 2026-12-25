export type ThemeMode = 'system' | 'light' | 'dark';
export type BackgroundMode = 'gradient' | 'default' | 'color' | 'image';
export interface CustomAppRecord {
  bundleName: string;
  name: string;
  developer: string;
  iconUrl?: string;
}
export type LanguageMode = string;

export interface LanguageOption {
  code: string;
  nativeName: string;
  zhFallbackName: string;
  enFallbackName: string;
}
export type TunnelMode = 'rule' | 'global' | 'direct';
export type TunStackMode = 'mips' | 'gvisor' | 'mixed' | 'system';
export type AccessControlMode = 'acceptAll' | 'acceptSelected' | 'denySelected';
export type NavTab = 'dashboard' | 'proxies' | 'profiles' | 'logs' | 'settings';
export type ProxySortMode = 'default' | 'title' | 'delay';
export type LogLevelFilter = 'all' | 'info' | 'warning' | 'error' | 'debug';

export const APP_BUNDLE_NAME: string = 'com.hmcm.clashmeta';
export const APP_VERSION_NAME: string = '1.1.2-beta.1';
export const MIHOMO_CORE_VERSION: string = 'mihomo v1.19.36 (d3dadabf)';
export const DEFAULT_TRANSPARENCY: number = 40;
export const DEFAULT_BACKGROUND_LIGHT_COLOR: string = '#E7EBF2';
export const DEFAULT_BACKGROUND_DARK_COLOR: string = '#080C13';
export const DEFAULT_CONTROLLER_PORT: number = 19090;
export const DEFAULT_TEST_URL: string = 'https://www.gstatic.com/generate_204';
export const FONT_SCALE_STEPS: number[] = [0.85, 0.92, 1.0, 1.08, 1.16, 1.25];

export const CLASH_WIKI_URL: string = 'https://wiki.metacubex.one/';
export const MIHOMO_GITHUB_URL: string = 'https://github.com/MetaCubeX/mihomo';
export const CMFA_GITHUB_URL: string = 'https://github.com/MetaCubeX/ClashMetaForAndroid';

export const BYPASS_PRIVATE_ROUTES_V4: Array<[string, number]> = [
  ['0.0.0.0', 32],
  ['1.0.0.0', 8],
  ['2.0.0.0', 7],
  ['4.0.0.0', 6],
  ['8.0.0.0', 7],
  ['11.0.0.0', 8],
  ['12.0.0.0', 6],
  ['16.0.0.0', 4],
  ['32.0.0.0', 3],
  ['64.0.0.0', 3],
  ['96.0.0.0', 4],
  ['112.0.0.0', 5],
  ['120.0.0.0', 6],
  ['124.0.0.0', 7],
  ['126.0.0.0', 8],
  ['128.0.0.0', 3],
  ['160.0.0.0', 5],
  ['168.0.0.0', 8],
  ['169.0.0.0', 9],
  ['169.128.0.0', 10],
  ['169.192.0.0', 11],
  ['169.224.0.0', 12],
  ['169.240.0.0', 13],
  ['169.248.0.0', 14],
  ['169.252.0.0', 15],
  ['169.255.0.0', 16],
  ['170.0.0.0', 7],
  ['172.0.0.0', 12],
  ['172.32.0.0', 11],
  ['172.64.0.0', 10],
  ['172.128.0.0', 9],
  ['173.0.0.0', 8],
  ['174.0.0.0', 7],
  ['176.0.0.0', 4],
  ['192.0.0.0', 9],
  ['192.128.0.0', 11],
  ['192.160.0.0', 13],
  ['192.169.0.0', 16],
  ['192.170.0.0', 15],
  ['192.172.0.0', 14],
  ['192.176.0.0', 12],
  ['192.192.0.0', 10],
  ['193.0.0.0', 8],
  ['194.0.0.0', 7],
  ['196.0.0.0', 6],
  ['200.0.0.0', 5],
  ['208.0.0.0', 4],
  ['240.0.0.0', 5],
  ['248.0.0.0', 6],
  ['252.0.0.0', 7],
  ['254.0.0.0', 8],
  ['255.0.0.0', 9],
  ['255.128.0.0', 10],
  ['255.192.0.0', 11],
  ['255.224.0.0', 12],
  ['255.240.0.0', 13],
  ['255.248.0.0', 14],
  ['255.252.0.0', 15],
  ['255.254.0.0', 16],
  ['255.255.0.0', 17],
  ['255.255.128.0', 18],
  ['255.255.192.0', 19],
  ['255.255.224.0', 20],
  ['255.255.240.0', 21],
  ['255.255.248.0', 22],
  ['255.255.252.0', 23],
  ['255.255.254.0', 24],
  ['255.255.255.0', 25],
  ['255.255.255.128', 26],
  ['255.255.255.192', 27],
  ['255.255.255.224', 28],
  ['255.255.255.240', 29],
  ['255.255.255.248', 30],
  ['255.255.255.252', 31],
  ['255.255.255.254', 32]
];

export const BYPASS_PRIVATE_ROUTES_V6: Array<[string, number]> = [
  ['::', 1],
  ['8000::', 2],
  ['c000::', 3],
  ['e000::', 4],
  ['f000::', 5],
  ['f800::', 6],
  ['fe00::', 9],
  ['fec0::', 10]
];

export interface ThemePalette {
  liquid: boolean;
  isDark: boolean;
  bgPage: string;
  bgRail: string;
  bgFloating: string;
  bgMenu: string;
  bgCard: string;
  bgElevated: string;
  bgInput: string;
  bgChip: string;
  bgChipHover: string;
  bgChipActive: string;
  bgChipActiveHover: string;
  bgHover: string;
  bgPressed: string;
  bgAccentHover: string;
  bgAccentPressed: string;
  bgDangerHover: string;
  bgDangerPressed: string;
  bgDangerSoftHover: string;
  bgDangerSoftPressed: string;
  bgOverlay: string;
  bgSuccessSoft: string;
  bgWarningSoft: string;
  bgDangerSoft: string;
  textPrimary: string;
  textSecondary: string;
  textMuted: string;
  textOnAccent: string;
  accent: string;
  accentSoft: string;
  success: string;
  warning: string;
  danger: string;
  border: string;
  borderHover: string;
  borderActive: string;
  divider: string;
  heroStart: string;
  heroEnd: string;
  heroIdleStart: string;
  heroIdleEnd: string;
}

export const LIGHT_PALETTE: ThemePalette = {
  liquid: true,
  bgFloating: '#DCFFFFFF',
  bgMenu: '#DAFFFFFF',
  isDark: false,
  bgPage: '#F1F3F5',
  bgRail: '#70FFFFFF',
  bgCard: '#94FFFFFF',
  bgElevated: '#8CFFFFFF',
  bgInput: '#EDEFF2',
  bgChip: '#ECEFF3',
  bgChipHover: '#E2E8F0',
  bgChipActive: '#7BAACEFF',
  bgChipActiveHover: '#DCE8FF',
  bgHover: '#F1F5F9',
  bgPressed: '#D5DCE8',
  bgAccentHover: '#1E54D4',
  bgAccentPressed: '#1456C8',
  bgDangerHover: '#C81E1E',
  bgDangerPressed: '#B91C1C',
  bgDangerSoftHover: '#FEE2E2',
  bgDangerSoftPressed: '#FECACA',
  bgOverlay: 'rgba(15, 23, 42, 0.35)',
  bgSuccessSoft: '#E6F9F0',
  bgWarningSoft: '#FEF3C7',
  bgDangerSoft: '#FEE2E2',
  textPrimary: '#18212D',
  textSecondary: '#485362',
  textMuted: '#616D7E',
  textOnAccent: '#FFFFFF',
  accent: '#0967D9',
  accentSoft: '#DBEAFE',
  success: '#00866D',
  warning: '#D97706',
  danger: '#DC2626',
  border: '#E2E8F0',
  borderHover: '#CBD5E1',
  borderActive: '#93C5FD',
  divider: '#18253145',
  heroStart: '#1456C8',
  heroEnd: '#007C90',
  heroIdleStart: '#324962',
  heroIdleEnd: '#1B304F'
};

export const DARK_PALETTE: ThemePalette = {
  liquid: true,
  bgFloating: '#DC19263A',
  bgMenu: '#DA171B22',
  isDark: true,
  bgPage: '#101216',
  bgRail: '#78132034',
  bgCard: '#A3213045',
  bgElevated: '#8631455D',
  bgInput: '#292D34',
  bgChip: '#282D35',
  bgChipHover: '#2B3342',
  bgChipActive: '#86426195',
  bgChipActiveHover: '#203B6B',
  bgHover: '#1F2633',
  bgPressed: '#343D4F',
  bgAccentHover: '#2F70E4',
  bgAccentPressed: '#0967D9',
  bgDangerHover: '#E03B3B',
  bgDangerPressed: '#DC2626',
  bgDangerSoftHover: '#38161A',
  bgDangerSoftPressed: '#4C1D22',
  bgOverlay: 'rgba(0, 0, 0, 0.65)',
  bgSuccessSoft: '#0F2E24',
  bgWarningSoft: '#33240C',
  bgDangerSoft: '#35171A',
  textPrimary: '#F0F6FC',
  textSecondary: '#9BA6B8',
  textMuted: '#A0B3CC',
  textOnAccent: '#FFFFFF',
  accent: '#4385EF',
  accentSoft: '#1E3A6E',
  success: '#34D399',
  warning: '#FBBF24',
  danger: '#F87171',
  border: '#262E3B',
  borderHover: '#384357',
  borderActive: '#4385EF',
  divider: '#22FFFFFF',
  heroStart: '#143E86',
  heroEnd: '#01625F',
  heroIdleStart: '#233345',
  heroIdleEnd: '#181F2F'
};

export interface ProfileItem {
  id: string;
  name: string;
  type: 'url' | 'file';
  url: string;
  filePath: string;
  updatedAt: number;
  updateIntervalMin: number;
  upload: number;
  download: number;
  total: number;
  expire: number;
  choicesJson?: string;
  presetDns: boolean;
  active: boolean;
}

export interface ProxyNode {
  name: string;
  type: string;
  delay: number; // Positive milliseconds, zero untested, -1 failed test.
  alive: boolean;
  udp: boolean;
}

export interface ProxyGroup {
  name: string;
  type: string;
  now: string;
  all: string[];
  hidden: boolean;
  icon: string;
}

export interface ProxyProviderItem {
  name: string;
  type: string;
  vehicleType: string;
  proxyCount: number;
  updatedAt: string;
  upload: number;
  download: number;
  total: number;
  expire: number;
}

export interface RuleProviderItem {
  name: string;
  behavior: string;
  vehicleType: string;
  ruleCount: number;
  updatedAt: string;
}

export interface LogEntry {
  seq: number;
  time: string;
  level: string;
  payload: string;
}

export interface ConnectionItem {
  id: string;
  host: string;
  network: string;
  type: string;
  rule: string;
  rulePayload: string;
  chains: string[];
  upload: number;
  download: number;
  start: string;
}

export interface TrafficSnapshot {
  running: boolean;
  upNow: number;
  downNow: number;
  upTotal: number;
  downTotal: number;
  connections: number;
  memory: number;
  mode: TunnelMode;
  uptimeSec: number;
  coreVersion: string;
}

export interface RuntimeVpnState {
  running: boolean;
  controllerHost: string;
  controllerPort: number;
  secret: string;
  startedAt: number;
  activeProfileId: string;
  activeProfileName: string;
  mode: TunnelMode;
  error: string;
  desiredRunning?: boolean;
}

export class AppPreferences {
  themeMode: ThemeMode = 'system';
  // Retained only to migrate v1.1.0 and older preferences.
  colorfulBackground: boolean = true;
  backgroundLightMode: BackgroundMode = 'gradient';
  backgroundDarkMode: BackgroundMode = 'gradient';
  backgroundLightColor: string = DEFAULT_BACKGROUND_LIGHT_COLOR;
  backgroundDarkColor: string = DEFAULT_BACKGROUND_DARK_COLOR;
  backgroundLightImage: string = '';
  backgroundDarkImage: string = '';
  liquidGlass: boolean = true;
  transparency: number = DEFAULT_TRANSPARENCY;
  languageMode: LanguageMode = 'system';
  fontScale: number = 1.0;
  autoRestart: boolean = false;
  showTrafficInNotice: boolean = true;
  powerSaving: boolean = true;
  proxyColumns: number = 0; // 0 = Auto Clash Verge adaptive grid
  proxySort: ProxySortMode = 'default';
  testUrl: string = DEFAULT_TEST_URL;
  selectedMode: TunnelMode = 'rule';
  railCollapsed: boolean = false;
  logsPaused: boolean = false;
  noticeTitle: string = 'Clash Via 已连接';
  receiveBeta: boolean = false;
  autoCheckUpdate: boolean = true;

  clone(): AppPreferences {
    const c = new AppPreferences();
    c.themeMode = this.themeMode;
    c.colorfulBackground = this.colorfulBackground;
    c.backgroundLightMode = this.backgroundLightMode;
    c.backgroundDarkMode = this.backgroundDarkMode;
    c.backgroundLightColor = this.backgroundLightColor;
    c.backgroundDarkColor = this.backgroundDarkColor;
    c.backgroundLightImage = this.backgroundLightImage;
    c.backgroundDarkImage = this.backgroundDarkImage;
    c.liquidGlass = this.liquidGlass;
    c.transparency = this.transparency;
    c.languageMode = this.languageMode;
    c.fontScale = this.fontScale;
    c.autoRestart = this.autoRestart;
    c.showTrafficInNotice = this.showTrafficInNotice;
    c.powerSaving = this.powerSaving;
    c.proxyColumns = this.proxyColumns;
    c.proxySort = this.proxySort;
    c.testUrl = this.testUrl;
    c.selectedMode = this.selectedMode;
    c.railCollapsed = this.railCollapsed;
    c.logsPaused = this.logsPaused;
    c.noticeTitle = this.noticeTitle;
    c.receiveBeta = this.receiveBeta;
    c.autoCheckUpdate = this.autoCheckUpdate;
    return c;
  }
}

export class NetworkSettings {
  routeSystemTraffic: boolean = true;
  bypassPrivateNetwork: boolean = false;
  dnsHijacking: boolean = true;
  allowBypass: boolean = true;
  allowIpv6: boolean = false;
  systemProxy: boolean = true;
  stackMode: TunStackMode = 'mips';
  accessControlMode: AccessControlMode = 'acceptAll';
  accessControlPackages: string[] = [];
  customPackages: string[] = [];
  customAppRecords: CustomAppRecord[] = [];

  clone(): NetworkSettings {
    const c = new NetworkSettings();
    c.routeSystemTraffic = this.routeSystemTraffic;
    c.bypassPrivateNetwork = this.bypassPrivateNetwork;
    c.dnsHijacking = this.dnsHijacking;
    c.allowBypass = this.allowBypass;
    c.allowIpv6 = this.allowIpv6;
    c.systemProxy = this.systemProxy;
    c.stackMode = this.stackMode;
    c.accessControlMode = this.accessControlMode;
    c.accessControlPackages = this.accessControlPackages.slice();
    c.customPackages = this.customPackages.slice();
    c.customAppRecords = this.customAppRecords.map((item: CustomAppRecord): CustomAppRecord => {
      return { bundleName: item.bundleName, name: item.name, developer: item.developer,
        iconUrl: item.iconUrl ?? '' };
    });
    return c;
  }
}

export class OverrideSettings {
  httpPort: number = -1; // -1 = don't modify, 0 = disabled, >0 = port
  socksPort: number = -1;
  mixedPort: number = 7890;
  redirectPort: number = -1;
  tproxyPort: number = -1;
  authentication: string = '';
  allowLan: string = 'false'; // 'default' | 'true' | 'false'
  ipv6: string = 'default';
  bindAddress: string = '';
  logLevel: string = 'default'; // 'default' | 'info' | 'warning' | 'error' | 'debug' | 'silent'
  controllerPort: number = DEFAULT_CONTROLLER_PORT;
  hosts: string = '';
  dnsEnable: string = 'default';
  dnsPreferH3: string = 'default';
  dnsListen: string = '';
  dnsIpv6: string = 'default';
  dnsUseHosts: string = 'default';
  dnsEnhancedMode: string = 'default'; // 'default' | 'fake-ip' | 'redir-host'
  oneClickDns: boolean = false;
  dnsProxyNameserver: string = '';
  appendSystemDns: boolean = false;
  dnsNameserver: string = '';
  dnsFallback: string = '';
  dnsDefaultNameserver: string = '';
  fakeIpFilter: string = '';
  fakeIpFilterMode: string = 'default'; // 'default' | 'blacklist' | 'whitelist'
  dnsFallbackGeoip: string = 'default';
  dnsFallbackGeoipCode: string = '';
  dnsFallbackDomain: string = '';
  dnsFallbackIpcidr: string = '';

  clone(): OverrideSettings {
    const c = new OverrideSettings();
    c.httpPort = this.httpPort;
    c.socksPort = this.socksPort;
    c.mixedPort = this.mixedPort;
    c.redirectPort = this.redirectPort;
    c.tproxyPort = this.tproxyPort;
    c.authentication = this.authentication;
    c.allowLan = this.allowLan;
    c.ipv6 = this.ipv6;
    c.bindAddress = this.bindAddress;
    c.logLevel = this.logLevel;
    c.controllerPort = this.controllerPort;
    c.hosts = this.hosts;
    c.dnsEnable = this.dnsEnable;
    c.dnsPreferH3 = this.dnsPreferH3;
    c.dnsListen = this.dnsListen;
    c.dnsIpv6 = this.dnsIpv6;
    c.dnsUseHosts = this.dnsUseHosts;
    c.dnsEnhancedMode = this.dnsEnhancedMode;
    c.oneClickDns = this.oneClickDns;
    c.dnsProxyNameserver = this.dnsProxyNameserver;
    c.appendSystemDns = this.appendSystemDns;
    c.dnsNameserver = this.dnsNameserver;
    c.dnsFallback = this.dnsFallback;
    c.dnsDefaultNameserver = this.dnsDefaultNameserver;
    c.fakeIpFilter = this.fakeIpFilter;
    c.fakeIpFilterMode = this.fakeIpFilterMode;
    c.dnsFallbackGeoip = this.dnsFallbackGeoip;
    c.dnsFallbackGeoipCode = this.dnsFallbackGeoipCode;
    c.dnsFallbackDomain = this.dnsFallbackDomain;
    c.dnsFallbackIpcidr = this.dnsFallbackIpcidr;
    return c;
  }
}

export class MetaFeatureSettings {
  delayDefaultsV3: boolean = true;
  unifiedDelay: string = 'true'; // 'default' | 'true' | 'false'
  geodataMode: string = 'default';
  tcpConcurrent: string = 'default';
  findProcessMode: string = 'default'; // 'default' | 'off' | 'strict' | 'always'
  snifferEnable: string = 'default';
  snifferHttpPorts: string = '';
  snifferHttpOverrideDest: string = 'default';
  snifferTlsPorts: string = '';
  snifferTlsOverrideDest: string = 'default';
  snifferQuicPorts: string = '';
  snifferQuicOverrideDest: string = 'default';
  snifferForceDnsMapping: string = 'default';
  snifferParsePureIp: string = 'default';
  snifferOverrideDest: string = 'default';
  snifferForceDomain: string = '';
  snifferSkipDomain: string = '';
  snifferSkipSrcAddress: string = '';
  snifferSkipDstAddress: string = '';
  geoIpUrl: string = '';
  mmdbUrl: string = '';
  geoSiteUrl: string = '';

  clone(): MetaFeatureSettings {
    const c = new MetaFeatureSettings();
    c.unifiedDelay = this.unifiedDelay;
    c.geodataMode = this.geodataMode;
    c.tcpConcurrent = this.tcpConcurrent;
    c.findProcessMode = this.findProcessMode;
    c.snifferEnable = this.snifferEnable;
    c.snifferHttpPorts = this.snifferHttpPorts;
    c.snifferHttpOverrideDest = this.snifferHttpOverrideDest;
    c.snifferTlsPorts = this.snifferTlsPorts;
    c.snifferTlsOverrideDest = this.snifferTlsOverrideDest;
    c.snifferQuicPorts = this.snifferQuicPorts;
    c.snifferQuicOverrideDest = this.snifferQuicOverrideDest;
    c.snifferForceDnsMapping = this.snifferForceDnsMapping;
    c.snifferParsePureIp = this.snifferParsePureIp;
    c.snifferOverrideDest = this.snifferOverrideDest;
    c.snifferForceDomain = this.snifferForceDomain;
    c.snifferSkipDomain = this.snifferSkipDomain;
    c.snifferSkipSrcAddress = this.snifferSkipSrcAddress;
    c.snifferSkipDstAddress = this.snifferSkipDstAddress;
    c.geoIpUrl = this.geoIpUrl;
    c.mmdbUrl = this.mmdbUrl;
    c.geoSiteUrl = this.geoSiteUrl;
    return c;
  }
}

export interface GeoFileStatus {
  fileName: string;
  label: string;
  exists: boolean;
  sizeBytes: number;
}

export interface AppLocaleStrings {
  extra: Record<string, string>;
  appName: string;
  navDashboard: string;
  navProxies: string;
  navProfiles: string;
  navLogs: string;
  navSettings: string;
  statusRunning: string;
  statusStopped: string;
  statusStarting: string;
  statusStopping: string;
  tapToStart: string;
  tapToStop: string;
  noActiveProfile: string;
  pleaseSelectProfile: string;
  forwarded: string;
  downloadSpeed: string;
  uploadSpeed: string;
  totalTraffic: string;
  activeConnections: string;
  memoryUsage: string;
  uptimeLabel: string;
  modeTitle: string;
  modeRule: string;
  modeGlobal: string;
  modeDirect: string;
  trafficChartTitle: string;
  currentNodeTitle: string;
  subscriptionTitle: string;
  quickActionsTitle: string;
  testAllLatency: string;
  updateActiveProfile: string;
  viewLogs: string;
  networkSettings: string;
  jumpToProxies: string;
  proxiesTabNodes: string;
  proxiesTabProviders: string;
  searchProxyPlaceholder: string;
  sortDefault: string;
  sortName: string;
  sortDelay: string;
  delayTestBtn: string;
  testingDelay: string;
  noProxyGroupsHint: string;
  startVpnToManageProxies: string;
  proxyProvidersTitle: string;
  ruleProvidersTitle: string;
  updateAll: string;
  noProviders: string;
  profilesTitle: string;
  newProfile: string;
  updateAllProfiles: string;
  emptyProfilesTitle: string;
  emptyProfilesDesc: string;
  importFromUrl: string;
  importFromFile: string;
  createManual: string;
  profileName: string;
  profileUrl: string;
  autoUpdateInterval: string;
  minutesUnit: string;
  editProfile: string;
  editYaml: string;
  validateYaml: string;
  copyUrl: string;
  duplicate: string;
  deleteText: string;
  cancel: string;
  confirm: string;
  save: string;
  saveAndValidate: string;
  profileActivated: string;
  profileUpdatedToast: string;
  profileUpdateFailedToast: string;
  profileDeletedToast: string;
  yamlValidToast: string;
  yamlInvalidToast: string;
  logsTabLogs: string;
  logsTabConnections: string;
  searchLogsPlaceholder: string;
  pauseLogs: string;
  resumeLogs: string;
  clearLogs: string;
  copyLogs: string;
  closeAllConnections: string;
  noLogsHint: string;
  noConnectionsHint: string;
  settingsTitle: string;
  settingsApp: string;
  settingsNetwork: string;
  settingsOverride: string;
  settingsMeta: string;
  settingsGeo: string;
  settingsHelp: string;
  settingsAbout: string;
  optionsUnavailableRunning: string;
  appearance: string;
  themeSystem: string;
  themeLight: string;
  themeDark: string;
  language: string;
  langSystem: string;
  langZh: string;
  langEn: string;
  fontSize: string;
  fontStandard: string;
  autoRestart: string;
  autoRestartDesc: string;
  showTrafficNotice: string;
  showTrafficNoticeDesc: string;
  routeSystemTraffic: string;
  routeSystemTrafficDesc: string;
  bypassPrivateNet: string;
  bypassPrivateNetDesc: string;
  dnsHijack: string;
  dnsHijackDesc: string;
  allowBypass: string;
  allowBypassDesc: string;
  allowIpv6: string;
  allowIpv6Desc: string;
  systemProxy: string;
  systemProxyDesc: string;
  stackMode: string;
  accessControlMode: string;
  accessAcceptAll: string;
  accessAcceptSelected: string;
  accessDenySelected: string;
  accessControlPackages: string;
  accessControlPackagesDesc: string;
  addBundlePlaceholder: string;
  addText: string;
  dontModify: string;
  enabled: string;
  disabled: string;
  resetOverride: string;
  resetOverrideConfirm: string;
  httpPort: string;
  socksPort: string;
  mixedPort: string;
  redirectPort: string;
  tproxyPort: string;
  allowLan: string;
  ipv6Label: string;
  bindAddress: string;
  logLevel: string;
  controllerPort: string;
  dnsOverrideSection: string;
  dnsEnable: string;
  dnsListen: string;
  dnsEnhancedMode: string;
  appendSystemDns: string;
  nameserverList: string;
  fallbackList: string;
  fakeIpFilter: string;
  unifiedDelay: string;
  geodataMode: string;
  tcpConcurrent: string;
  findProcessMode: string;
  snifferEnable: string;
  forceDnsMapping: string;
  parsePureIp: string;
  overrideDest: string;
  forceDomain: string;
  skipDomain: string;
  geoFilesTitle: string;
  geoFilesDesc: string;
  importGeoFile: string;
  importedGeoToast: string;
  coreVersionLabel: string;
  clientVersionLabel: string;
  disclaimerTitle: string;
  disclaimerBody: string;
  copiedToast: string;
  justNow: string;
  minutesAgo: string;
  hoursAgo: string;
  daysAgo: string;
  expiresAt: string;
  neverExpires: string;
  localFileTag: string;
  urlTag: string;
  applyRestartTip: string;
  noticeConnectedTitle: string;
  tapToStartVpn: string;
  directModeDesc: string;
  loadingGroupsHint: string;
  layoutAuto: string;
  searchLanguagePlaceholder: string;
  searchAppPlaceholder: string;
  tabInstalled: string;
  tabSelected: string;
  tabBrowsers: string;
  tabSocial: string;
  tabMedia: string;
  tabOffice: string;
  tabLife: string;
  tabCatalog: string;
  installedTag: string;
  containerTag: string;
  customAppLabel: string;
  addOtherAppTitle: string;
  accessControlNote: string;
  importingSubToast: string;
  switchedModePrefix: string;
  modeSwitchFailedToast: string;
  modePresetPrefix: string;
  overrideGeneralSection: string;
  authenticationLabel: string;
  hostsLabel: string;
  dnsPreferH3: string;
  dnsIpv6Label: string;
  dnsUseHosts: string;
  dnsDefaultNameserver: string;
  fakeIpFilterMode: string;
  dnsFallbackGeoip: string;
  dnsFallbackGeoipCode: string;
  dnsFallbackDomain: string;
  dnsFallbackIpcidr: string;
  metaCoreSection: string;
  snifferSection: string;
  snifferHttpPorts: string;
  snifferHttpOverrideDest: string;
  snifferTlsPorts: string;
  snifferTlsOverrideDest: string;
  snifferQuicPorts: string;
  snifferQuicOverrideDest: string;
  skipSrcAddress: string;
  skipDstAddress: string;
  resetMeta: string;
  resetMetaConfirm: string;
  noClipboardSubToast: string;
  importingClipboardToast: string;
  tabCustom: string;
  emptyCustomAppsHint: string;
  vpnStartFailTitle: string;
  vpnErrConflict: string;
  vpnErrDenied: string;
  vpnErrInvalidParam: string;
  vpnErrCoreConfig: string;
  vpnErrTimeout: string;
  vpnErrAppNetworkBlocked: string;
  vpnErrNoNetwork: string;
  vpnErrServiceUnavail: string;
  vpnErrUnknown: string;
  vpnErrDetailLabel: string;
  gotItBtn: string;
  autoCheckUpdateTitle: string;
  autoCheckUpdateSub: string;
  clickToCheckUpdate: string;
  checkingUpdate: string;
  newVersionFoundLabel: string;
  updateAvailableTitle: string;
  updateCurrentVersionLabel: string;
  updateLatestVersionLabel: string;
  updateReleaseNotesLabel: string;
  updateNoNotes: string;
  updateGoDownload: string;
  updateLater: string;
  updateAlreadyLatest: string;
  updateCheckFailed: string;
}

export const ZH_STRINGS: AppLocaleStrings = {
  extra: {},
  appName: 'Clash Via',
  navDashboard: '仪表盘',
  navProxies: '代理',
  navProfiles: '配置',
  navLogs: '日志',
  navSettings: '设置',
  statusRunning: '正在运行',
  statusStopped: '已停止',
  statusStarting: '正在启动...',
  statusStopping: '正在停止...',
  tapToStart: '启动代理',
  tapToStop: '停止代理',
  noActiveProfile: '未激活配置',
  pleaseSelectProfile: '请先在“配置”中导入或激活一个配置文件',
  forwarded: '已转发',
  downloadSpeed: '下载速率',
  uploadSpeed: '上传速率',
  totalTraffic: '累计流量',
  activeConnections: '活动连接',
  memoryUsage: '内核内存',
  uptimeLabel: '运行时长',
  modeTitle: '出站模式',
  modeRule: '规则',
  modeGlobal: '全局',
  modeDirect: '直连',
  trafficChartTitle: '实时流量趋势',
  currentNodeTitle: '当前策略与节点',
  subscriptionTitle: '订阅用量',
  quickActionsTitle: '快捷操作',
  testAllLatency: '测试全部延迟',
  updateActiveProfile: '更新订阅',
  viewLogs: '查看日志',
  networkSettings: '网络设置',
  jumpToProxies: '切换节点',
  proxiesTabNodes: '代理节点',
  proxiesTabProviders: '提供者',
  searchProxyPlaceholder: '搜索节点名称或协议...',
  sortDefault: '默认排序',
  sortName: '按名称',
  sortDelay: '按延迟',
  delayTestBtn: '测试延迟',
  testingDelay: '测试中...',
  noProxyGroupsHint: '暂无可显示的策略组',
  startVpnToManageProxies: '启动代理后即可测试延迟与切换节点',
  proxyProvidersTitle: '代理提供者 (Proxy Providers)',
  ruleProvidersTitle: '规则提供者 (Rule Providers)',
  updateAll: '全部更新',
  noProviders: '当前配置无外部提供者',
  profilesTitle: '配置文件',
  newProfile: '新建配置',
  updateAllProfiles: '全部更新',
  emptyProfilesTitle: '暂无配置文件',
  emptyProfilesDesc: '支持从机场订阅 URL、本地 YAML 文件或粘贴配置文本创建',
  importFromUrl: '从 URL 导入',
  importFromFile: '从本地文件导入',
  createManual: '手动编写 YAML',
  profileName: '配置名称',
  profileUrl: '订阅链接 (URL)',
  autoUpdateInterval: '自动更新间隔',
  minutesUnit: '分钟 (0 为关闭)',
  editProfile: '编辑参数',
  editYaml: '编辑 YAML',
  validateYaml: '校验语法',
  copyUrl: '复制链接',
  duplicate: '创建副本',
  deleteText: '删除',
  cancel: '取消',
  confirm: '确认',
  save: '保存',
  saveAndValidate: '保存并校验',
  profileActivated: '已切换激活配置',
  profileUpdatedToast: '配置更新成功',
  profileUpdateFailedToast: '配置更新失败：',
  profileDeletedToast: '已删除配置',
  yamlValidToast: '配置语法校验通过',
  yamlInvalidToast: '语法错误：',
  logsTabLogs: '实时日志',
  logsTabConnections: '活动连接',
  searchLogsPlaceholder: '按关键词过滤...',
  pauseLogs: '暂停',
  resumeLogs: '继续',
  clearLogs: '清空',
  copyLogs: '复制',
  closeAllConnections: '全部断开',
  noLogsHint: '暂无日志输出，启动核心后将实时显示',
  noConnectionsHint: '当前无活动网络连接',
  settingsTitle: '设置',
  settingsApp: '应用与外观',
  settingsNetwork: '网络与 VPN',
  settingsOverride: '配置覆写',
  settingsMeta: '内核特性',
  settingsGeo: 'Geo 数据库',
  settingsHelp: '帮助与文档',
  settingsAbout: '关于 Clash Via',
  optionsUnavailableRunning: '网络底层选项在 Clash Via 运行时不可修改，请先停止服务',
  appearance: '外观主题',
  themeSystem: '跟随系统',
  themeLight: '浅色模式',
  themeDark: '深色模式',
  language: '显示语言',
  langSystem: '跟随系统',
  langZh: '简体中文',
  langEn: 'English',
  fontSize: '字体缩放',
  fontStandard: '标准',
  autoRestart: '异常自动恢复',
  autoRestartDesc: '允许服务在网络切换或异常中断后尝试恢复',
  showTrafficNotice: '通知栏显示流量',
  showTrafficNoticeDesc: '在后台长时任务状态栏展示连接提示',
  routeSystemTraffic: '自动路由系统流量',
  routeSystemTrafficDesc: '通过鸿蒙 VpnExtension 创建 TUN 接管系统流量',
  bypassPrivateNet: '绕过私有网络',
  bypassPrivateNetDesc: '局域网及保留地址直连，不经过 TUN 虚拟网卡',
  dnsHijack: 'DNS 劫持',
  dnsHijackDesc: '拦截并由 mihomo DNS 模块处理所有 53 端口查询',
  allowBypass: '允许应用绕过',
  allowBypassDesc: '允许特定应用绕过系统 VPN 隧道',
  allowIpv6: '允许 IPv6',
  allowIpv6Desc: '为虚拟网卡启用 IPv6 地址与路由代理',
  systemProxy: '系统 HTTP 代理',
  systemProxyDesc: '在本地监听混合代理端口供应用直连使用',
  stackMode: 'TUN 网络栈',
  accessControlMode: '分应用代理模式',
  accessAcceptAll: '代理全部应用',
  accessAcceptSelected: '仅允许已选应用',
  accessDenySelected: '绕过已选应用',
  accessControlPackages: '分应用包名列表',
  accessControlPackagesDesc: '管理允许或绕过 VPN 的鸿蒙应用 BundleName',
  addBundlePlaceholder: '输入应用包名，如 com.tencent.mm',
  addText: '添加',
  dontModify: '不修改',
  enabled: '已启用',
  disabled: '已禁用',
  resetOverride: '重置所有覆写',
  resetOverrideConfirm: '确定将所有端口、DNS 与网络覆写参数恢复为默认状态吗？',
  httpPort: 'HTTP 端口',
  socksPort: 'SOCKS5 端口',
  mixedPort: 'Mixed 混合端口',
  redirectPort: 'Redirect 端口',
  tproxyPort: 'TProxy 端口',
  allowLan: '允许局域网连接',
  ipv6Label: '内核 IPv6 解析',
  bindAddress: '绑定地址',
  logLevel: '日志级别',
  controllerPort: '本地控制端口',
  dnsOverrideSection: 'DNS 覆写设置',
  dnsEnable: '强制启用 DNS',
  dnsListen: 'DNS 监听地址',
  dnsEnhancedMode: 'DNS 增强模式',
  appendSystemDns: '追加系统 DNS',
  nameserverList: 'Nameserver (逗号分隔)',
  fallbackList: 'Fallback (逗号分隔)',
  fakeIpFilter: 'Fake-IP 过滤域名',
  unifiedDelay: '统一延迟测试',
  geodataMode: 'Geodata 模式',
  tcpConcurrent: 'TCP 并发连接',
  findProcessMode: '查找进程模式',
  snifferEnable: '流量嗅探器 (Sniffer)',
  forceDnsMapping: '强制 DNS 映射',
  parsePureIp: '解析纯 IP 连接',
  overrideDest: '覆盖目标域名',
  forceDomain: '强制嗅探域名',
  skipDomain: '跳过嗅探域名',
  geoFilesTitle: '内置 Geo 数据库',
  geoFilesDesc: '管理本地 GeoIP、GeoSite 与 ASN 路由数据库，支持导入自定义文件替换',
  importGeoFile: '导入替换',
  importedGeoToast: '已成功导入数据库：',
  coreVersionLabel: 'mihomo 内核版本',
  clientVersionLabel: '客户端版本',
  disclaimerTitle: '开源与免责声明',
  disclaimerBody: 'Clash Via 基于 MetaCubeX/mihomo (v1.19.36, GPL-3.0) 与 sing-tun / gVisor (Apache-2.0) 构建，内置 ClashMetaForAndroid (v2.11.38) 同源 GeoDB，采用 HarmonyOS NEXT 原生 VpnExtensionAbility 与 ArkUI 界面实现，仅用于网络技术学习与合法合规使用。',
  copiedToast: '已复制到剪贴板',
  justNow: '刚刚',
  minutesAgo: '分钟前',
  hoursAgo: '小时前',
  daysAgo: '天前',
  expiresAt: '到期时间：',
  neverExpires: '长期有效',
  localFileTag: '本地文件',
  urlTag: 'URL 订阅',
  applyRestartTip: '设置已保存；若服务正在运行，重连后生效',
  noticeConnectedTitle: 'Clash Via 已连接',
  tapToStartVpn: '点击开启代理',
  directModeDesc: '全部流量直连，不经过代理策略',
  loadingGroupsHint: '正在加载策略组与节点...',
  layoutAuto: '自适应',
  searchLanguagePlaceholder: '搜索语言名称或代码...',
  searchAppPlaceholder: '搜索应用名称或包名...',
  tabInstalled: '已安装',
  tabSelected: '已选',
  tabBrowsers: '浏览器/容器',
  tabSocial: '社交',
  tabMedia: '影音',
  tabOffice: '办公/学习',
  tabLife: '生活/系统',
  tabCatalog: '全部目录',
  installedTag: '已安装',
  containerTag: '安卓容器',
  customAppLabel: '自定义包名',
  addOtherAppTitle: '手动添加其他软件包名',
  accessControlNote: '说明：HarmonyOS NEXT 隐私机制禁止普通应用遍历全量已安装列表，上方“已安装”通过系统链接探测识别；运行在卓易通内的安卓软件在鸿蒙 VPN 层统一归属「卓易通 (com.droi.tong)」管理，其他软件可在此手动补充包名。',
  importingSubToast: '正在导入订阅...',
  switchedModePrefix: '已切换至：',
  modeSwitchFailedToast: '内核切换模式失败',
  modePresetPrefix: '已设为（启动代理后生效）：',
  overrideGeneralSection: '常规覆写',
  authenticationLabel: '认证凭据 (user:pass)',
  hostsLabel: 'Hosts 映射 (domain=ip)',
  dnsPreferH3: 'H3 优先 (DoH3)',
  dnsIpv6Label: 'DNS IPv6 解析',
  dnsUseHosts: '使用 Hosts',
  dnsDefaultNameserver: 'Default Nameserver (逗号分隔)',
  fakeIpFilterMode: 'Fake-IP 过滤模式',
  dnsFallbackGeoip: 'GeoIP Fallback',
  dnsFallbackGeoipCode: 'GeoIP Fallback 区域代码',
  dnsFallbackDomain: '域名 Fallback (逗号分隔)',
  dnsFallbackIpcidr: 'IPCIDR Fallback (逗号分隔)',
  metaCoreSection: '内核特性',
  snifferSection: '流量嗅探设置 (Sniffer)',
  snifferHttpPorts: 'Sniff HTTP 端口 (逗号分隔)',
  snifferHttpOverrideDest: 'Sniff HTTP 覆盖目标',
  snifferTlsPorts: 'Sniff TLS 端口 (逗号分隔)',
  snifferTlsOverrideDest: 'Sniff TLS 覆盖目标',
  snifferQuicPorts: 'Sniff QUIC 端口 (逗号分隔)',
  snifferQuicOverrideDest: 'Sniff QUIC 覆盖目标',
  skipSrcAddress: '跳过源 IP 地址',
  skipDstAddress: '跳过目标 IP 地址',
  resetMeta: '重置内核特性',
  resetMetaConfirm: '确定将所有 内核特性与嗅探参数恢复为默认状态吗？',
  noClipboardSubToast: '剪贴板中未检测到订阅链接',
  importingClipboardToast: '正在从剪贴板导入...',
  tabCustom: '自定义',
  emptyCustomAppsHint: '暂无自定义包名，可在上方输入包名后点击添加',
  vpnStartFailTitle: '启动代理失败',
  vpnErrConflict: '检测到系统中已有其他 Clash 或 VPN 代理正在运行。鸿蒙系统同一时间仅允许开启一个 VPN 隧道，请先关闭其他代理软件后再重试。',
  vpnErrDenied: '未获得系统 VPN 连接授权，请在系统弹出的 VPN 授权确认框中点击“允许”后再试。',
  vpnErrInvalidParam: 'VPN 网络配置参数无效，请检查“设置 → 网络与 VPN”中的分应用包名或路由设置。',
  vpnErrCoreConfig: '配置文件校验或内核启动失败，请检查当前激活的配置文件是否存在语法错误或端口冲突。',
  vpnErrTimeout: 'VPN 后台服务启动超时，未收到内核就绪响应。请检查系统 VPN 授权状态及应用联网权限后重试。',
  vpnErrAppNetworkBlocked: '应用联网权限已被系统限制，无法与本地代理内核通信。请前往系统「设置 → 应用与服务 → Clash Via → 流量使用/联网权限」开启 WLAN 与移动数据后重试。',
  vpnErrNoNetwork: '当前设备未连接网络（WLAN 与移动数据均不可用），无法启动代理。请恢复网络连接后重试。',
  vpnErrServiceUnavail: '无法连接鸿蒙系统 VPN 服务（2200002），请稍后重试或重启应用。',
  vpnErrUnknown: 'VPN 服务启动失败，请查看下方错误详情后重试。',
  vpnErrDetailLabel: '错误详情',
  gotItBtn: '我知道了',
  autoCheckUpdateTitle: '自动检查更新',
  autoCheckUpdateSub: '启动应用时静默检查新版本并以红点提示',
  clickToCheckUpdate: '点击检查更新',
  checkingUpdate: '正在检查更新...',
  newVersionFoundLabel: '发现新版本',
  updateAvailableTitle: '发现新版本',
  updateCurrentVersionLabel: '当前版本',
  updateLatestVersionLabel: '最新版本',
  updateReleaseNotesLabel: '更新说明',
  updateNoNotes: '暂无详细更新日志，可前往发布页查看完整说明。',
  updateGoDownload: '前往 GitHub 下载',
  updateLater: '稍后再说',
  updateAlreadyLatest: '当前已是最新版本',
  updateCheckFailed: '检查更新失败，请检查网络连接'
};

export const EN_STRINGS: AppLocaleStrings = {
  extra: {},
  appName: 'Clash Via',
  navDashboard: 'Dashboard',
  navProxies: 'Proxies',
  navProfiles: 'Profiles',
  navLogs: 'Logs',
  navSettings: 'Settings',
  statusRunning: 'Running',
  statusStopped: 'Stopped',
  statusStarting: 'Starting...',
  statusStopping: 'Stopping...',
  tapToStart: 'Connect',
  tapToStop: 'Disconnect',
  noActiveProfile: 'No Active Profile',
  pleaseSelectProfile: 'Import or activate a profile in Profiles first',
  forwarded: 'Forwarded',
  downloadSpeed: 'Download',
  uploadSpeed: 'Upload',
  totalTraffic: 'Total',
  activeConnections: 'Connections',
  memoryUsage: 'Memory',
  uptimeLabel: 'Uptime',
  modeTitle: 'Outbound Mode',
  modeRule: 'Rule',
  modeGlobal: 'Global',
  modeDirect: 'Direct',
  trafficChartTitle: 'Live Throughput',
  currentNodeTitle: 'Active Proxy Group',
  subscriptionTitle: 'Subscription Quota',
  quickActionsTitle: 'Quick Actions',
  testAllLatency: 'Test All Delay',
  updateActiveProfile: 'Refresh Sub',
  viewLogs: 'View Logs',
  networkSettings: 'Network',
  jumpToProxies: 'Switch',
  proxiesTabNodes: 'Proxies',
  proxiesTabProviders: 'Providers',
  searchProxyPlaceholder: 'Search node name or protocol...',
  sortDefault: 'Default',
  sortName: 'Name',
  sortDelay: 'Latency',
  delayTestBtn: 'Test Delay',
  testingDelay: 'Testing...',
  noProxyGroupsHint: 'No proxy groups available',
  startVpnToManageProxies: 'Start Clash Via VPN to test latency and switch nodes',
  proxyProvidersTitle: 'Proxy Providers',
  ruleProvidersTitle: 'Rule Providers',
  updateAll: 'Update All',
  noProviders: 'No external providers in active profile',
  profilesTitle: 'Profiles',
  newProfile: 'New Profile',
  updateAllProfiles: 'Update All',
  emptyProfilesTitle: 'No Profiles Yet',
  emptyProfilesDesc: 'Import from subscription URL, local YAML file, or write YAML manually',
  importFromUrl: 'Import from URL',
  importFromFile: 'Import Local File',
  createManual: 'Write YAML',
  profileName: 'Profile Name',
  profileUrl: 'Subscription URL',
  autoUpdateInterval: 'Auto Update Interval',
  minutesUnit: 'min (0 = off)',
  editProfile: 'Edit Info',
  editYaml: 'Edit YAML',
  validateYaml: 'Validate',
  copyUrl: 'Copy URL',
  duplicate: 'Duplicate',
  deleteText: 'Delete',
  cancel: 'Cancel',
  confirm: 'Confirm',
  save: 'Save',
  saveAndValidate: 'Save & Validate',
  profileActivated: 'Profile activated',
  profileUpdatedToast: 'Profile updated',
  profileUpdateFailedToast: 'Update failed: ',
  profileDeletedToast: 'Profile deleted',
  yamlValidToast: 'YAML validation passed',
  yamlInvalidToast: 'Validation error: ',
  logsTabLogs: 'Live Logs',
  logsTabConnections: 'Connections',
  searchLogsPlaceholder: 'Filter by keyword...',
  pauseLogs: 'Pause',
  resumeLogs: 'Resume',
  clearLogs: 'Clear',
  copyLogs: 'Copy',
  closeAllConnections: 'Close All',
  noLogsHint: 'No logs yet. Start core to stream live logs',
  noConnectionsHint: 'No active connections',
  settingsTitle: 'Settings',
  settingsApp: 'Application',
  settingsNetwork: 'Network & VPN',
  settingsOverride: 'Override',
  settingsMeta: 'Core Features',
  settingsGeo: 'Geo Databases',
  settingsHelp: 'Help & Docs',
  settingsAbout: 'About Clash Via',
  optionsUnavailableRunning: 'Options are unavailable while Clash Via is running',
  appearance: 'Appearance',
  themeSystem: 'Follow System',
  themeLight: 'Light',
  themeDark: 'Dark',
  language: 'Language',
  langSystem: 'Follow System',
  langZh: '简体中文',
  langEn: 'English',
  fontSize: 'Font Scale',
  fontStandard: 'Standard',
  autoRestart: 'Auto Recovery',
  autoRestartDesc: 'Allow automatic tunnel recovery on network switch',
  showTrafficNotice: 'Background Traffic Notice',
  showTrafficNoticeDesc: 'Maintain live status notification while VPN runs',
  routeSystemTraffic: 'Route System Traffic',
  routeSystemTrafficDesc: 'Intercept system traffic via HarmonyOS VpnExtension',
  bypassPrivateNet: 'Bypass Private Network',
  bypassPrivateNetDesc: 'Bypass LAN & private IPv4/IPv6 ranges',
  dnsHijack: 'DNS Hijacking',
  dnsHijackDesc: 'Process all port-53 DNS queries inside mihomo',
  allowBypass: 'Allow Bypass',
  allowBypassDesc: 'Allow designated apps to bypass VPN tunnel',
  allowIpv6: 'Allow IPv6',
  allowIpv6Desc: 'Enable IPv6 addresses and routes on TUN interface',
  systemProxy: 'Local Mixed Proxy',
  systemProxyDesc: 'Expose local HTTP/SOCKS proxy port for direct clients',
  stackMode: 'TUN Stack Mode',
  accessControlMode: 'Access Control Mode',
  accessAcceptAll: 'Accept All Apps',
  accessAcceptSelected: 'Only Selected Apps',
  accessDenySelected: 'Bypass Selected Apps',
  accessControlPackages: 'Access Control Packages',
  accessControlPackagesDesc: 'Manage HarmonyOS bundle names for per-app routing',
  addBundlePlaceholder: 'Enter bundle name, e.g. com.tencent.mm',
  addText: 'Add',
  dontModify: 'Do Not Modify',
  enabled: 'Enabled',
  disabled: 'Disabled',
  resetOverride: 'Reset Overrides',
  resetOverrideConfirm: 'Reset all override ports, DNS, and routing options to defaults?',
  httpPort: 'HTTP Port',
  socksPort: 'SOCKS5 Port',
  mixedPort: 'Mixed Port',
  redirectPort: 'Redirect Port',
  tproxyPort: 'TProxy Port',
  allowLan: 'Allow LAN',
  ipv6Label: 'Core IPv6',
  bindAddress: 'Bind Address',
  logLevel: 'Log Level',
  controllerPort: 'Controller Port',
  dnsOverrideSection: 'DNS Overrides',
  dnsEnable: 'Force Enable DNS',
  dnsListen: 'DNS Listen',
  dnsEnhancedMode: 'Enhanced Mode',
  appendSystemDns: 'Append System DNS',
  nameserverList: 'Nameservers (comma separated)',
  fallbackList: 'Fallbacks (comma separated)',
  fakeIpFilter: 'Fake-IP Filter',
  unifiedDelay: 'Unified Delay',
  geodataMode: 'Geodata Mode',
  tcpConcurrent: 'TCP Concurrent',
  findProcessMode: 'Find Process Mode',
  snifferEnable: 'Traffic Sniffer',
  forceDnsMapping: 'Force DNS Mapping',
  parsePureIp: 'Parse Pure IP',
  overrideDest: 'Override Destination',
  forceDomain: 'Force Domain',
  skipDomain: 'Skip Domain',
  geoFilesTitle: 'Bundled Geo Databases',
  geoFilesDesc: 'Manage local GeoIP, GeoSite, and ASN routing databases, or import custom replacements',
  importGeoFile: 'Replace',
  importedGeoToast: 'Database imported: ',
  coreVersionLabel: 'mihomo Core',
  clientVersionLabel: 'Client Version',
  disclaimerTitle: 'Open Source & Disclaimer',
  disclaimerBody: 'Clash Via is built on MetaCubeX/mihomo (v1.19.36, GPL-3.0) and sing-tun / gVisor (Apache-2.0), bundling GeoDB aligned with ClashMetaForAndroid (v2.11.38). Native HarmonyOS NEXT VpnExtensionAbility & ArkUI client for research and legitimate use only.',
  copiedToast: 'Copied to clipboard',
  justNow: 'just now',
  minutesAgo: 'm ago',
  hoursAgo: 'h ago',
  daysAgo: 'd ago',
  expiresAt: 'Expires: ',
  neverExpires: 'No Expiry',
  localFileTag: 'File',
  urlTag: 'URL',
  applyRestartTip: 'Saved; reconnect VPN to apply runtime changes',
  noticeConnectedTitle: 'Clash Via Connected',
  tapToStartVpn: 'Tap to start VPN',
  directModeDesc: 'Direct Connection (No Proxy)',
  loadingGroupsHint: 'Loading proxy groups...',
  layoutAuto: 'Auto',
  searchLanguagePlaceholder: 'Search language name or code...',
  searchAppPlaceholder: 'Search app name or bundle ID...',
  tabInstalled: 'Installed',
  tabSelected: 'Selected',
  tabBrowsers: 'Browsers',
  tabSocial: 'Social',
  tabMedia: 'Media',
  tabOffice: 'Office',
  tabLife: 'Life/Sys',
  tabCatalog: 'Catalog',
  installedTag: 'Installed',
  containerTag: 'Container',
  customAppLabel: 'Custom App',
  addOtherAppTitle: 'Add Other App Bundle ID',
  accessControlNote: 'Note: HarmonyOS NEXT restricts normal apps from listing all installed packages. "Installed" rows above are detected via system scheme probing; Android apps running inside DroiTong share container bundle "com.droi.tong". Add other bundle IDs manually below.',
  importingSubToast: 'Importing subscription...',
  switchedModePrefix: 'Switched to ',
  modeSwitchFailedToast: 'Failed to switch mode on core',
  modePresetPrefix: 'Mode set (applies on connect): ',
  overrideGeneralSection: 'General Overrides',
  authenticationLabel: 'Authentication (user:pass)',
  hostsLabel: 'Hosts (domain=ip)',
  dnsPreferH3: 'Prefer H3 (DoH3)',
  dnsIpv6Label: 'DNS IPv6',
  dnsUseHosts: 'DNS Use Hosts',
  dnsDefaultNameserver: 'Default Nameserver (comma separated)',
  fakeIpFilterMode: 'Fake-IP Filter Mode',
  dnsFallbackGeoip: 'GeoIP Fallback',
  dnsFallbackGeoipCode: 'GeoIP Fallback Country Code',
  dnsFallbackDomain: 'Domain Fallback (comma separated)',
  dnsFallbackIpcidr: 'IPCIDR Fallback (comma separated)',
  metaCoreSection: 'Core Settings',
  snifferSection: 'Traffic Sniffer',
  snifferHttpPorts: 'Sniff HTTP Ports',
  snifferHttpOverrideDest: 'Sniff HTTP Override Dest',
  snifferTlsPorts: 'Sniff TLS Ports',
  snifferTlsOverrideDest: 'Sniff TLS Override Dest',
  snifferQuicPorts: 'Sniff QUIC Ports',
  snifferQuicOverrideDest: 'Sniff QUIC Override Dest',
  skipSrcAddress: 'Skip Source IP',
  skipDstAddress: 'Skip Dest IP',
  resetMeta: 'Reset Core Features',
  resetMetaConfirm: 'Reset all core features and sniffer options to defaults?',
  noClipboardSubToast: 'No subscription link found in clipboard',
  importingClipboardToast: 'Importing from clipboard...',
  tabCustom: 'Custom',
  emptyCustomAppsHint: 'No custom packages yet. Enter a bundle name above to add.',
  vpnStartFailTitle: 'Failed to Start VPN',
  vpnErrConflict: 'Another Clash or VPN service is already running. HarmonyOS allows only one active VPN tunnel at a time. Please disconnect the other VPN first and try again.',
  vpnErrDenied: 'System VPN authorization was denied. Please tap Allow on the system VPN prompt and try again.',
  vpnErrInvalidParam: 'Invalid VPN configuration parameters. Please check your Network & VPN settings.',
  vpnErrCoreConfig: 'Profile validation or mihomo core failed to start. Please inspect the active profile YAML or port conflicts.',
  vpnErrTimeout: 'VPN service startup timed out waiting for the core to become ready. Please check VPN authorization and app network permissions, then retry.',
  vpnErrAppNetworkBlocked: 'App network access is restricted by the system, preventing communication with the local proxy core. Please allow WLAN & cellular data for Clash Via in system settings and try again.',
  vpnErrNoNetwork: 'Device is offline (no active WLAN or cellular connection). Please reconnect to a network and try again.',
  vpnErrServiceUnavail: 'Unable to connect to the HarmonyOS VPN system service (2200002). Please retry or restart the app.',
  vpnErrUnknown: 'Failed to start VPN service. See technical details below.',
  vpnErrDetailLabel: 'Technical Details',
  gotItBtn: 'OK',
  autoCheckUpdateTitle: 'Auto Check Updates',
  autoCheckUpdateSub: 'Silently check for updates on startup with a red dot badge',
  clickToCheckUpdate: 'Click to check updates',
  checkingUpdate: 'Checking for updates...',
  newVersionFoundLabel: 'New version',
  updateAvailableTitle: 'New Version Available',
  updateCurrentVersionLabel: 'Current Version',
  updateLatestVersionLabel: 'Latest Version',
  updateReleaseNotesLabel: 'Release Notes',
  updateNoNotes: 'No release notes provided. Open Releases to see full details.',
  updateGoDownload: 'Open GitHub Releases',
  updateLater: 'Later',
  updateAlreadyLatest: 'Already on the latest version',
  updateCheckFailed: 'Update check failed. Please check your network.'
};

export function formatBytes(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes <= 0) {
    return '0 B';
  }
  const units: string[] = ['B', 'KiB', 'MiB', 'GiB', 'TiB'];
  let val = bytes;
  let idx = 0;
  while (val >= 1024 && idx < units.length - 1) {
    val /= 1024;
    idx++;
  }
  return `${val >= 100 ? val.toFixed(1) : val.toFixed(2)} ${units[idx]}`;
}

export function formatSpeed(bytesPerSec: number): string {
  return `${formatBytes(bytesPerSec)}/s`;
}

export function formatDuration(seconds: number): string {
  const s = Math.max(0, Math.floor(seconds));
  const hrs = Math.floor(s / 3600);
  const mins = Math.floor((s % 3600) / 60);
  const secs = s % 60;
  const pad = (n: number): string => n < 10 ? `0${n}` : `${n}`;
  return `${pad(hrs)}:${pad(mins)}:${pad(secs)}`;
}

export function formatRelativeTime(timestampMs: number, strings: AppLocaleStrings): string {
  if (timestampMs <= 0) {
    return strings.justNow;
  }
  const diffSec = Math.max(0, Math.floor((Date.now() - timestampMs) / 1000));
  if (diffSec < 60) {
    return strings.justNow;
  }
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) {
    return `${diffMin} ${strings.minutesAgo}`;
  }
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) {
    return `${diffHr} ${strings.hoursAgo}`;
  }
  const diffDay = Math.floor(diffHr / 24);
  return `${diffDay} ${strings.daysAgo}`;
}

export function formatExpireDate(expireSec: number, strings: AppLocaleStrings): string {
  if (expireSec <= 0) {
    return strings.neverExpires;
  }
  const d = new Date(expireSec * 1000);
  const pad = (n: number): string => n < 10 ? `0${n}` : `${n}`;
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
}
