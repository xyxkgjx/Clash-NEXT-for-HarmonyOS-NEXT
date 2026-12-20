import { common } from '@kit.AbilityKit';
import { i18n } from '@kit.LocalizationKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  AppLocaleStrings,
  EN_STRINGS,
  LanguageOption,
  ZH_STRINGS
} from '../model/Types';

const DOMAIN = 0x0000;
const TAG = 'ClashLocale';

export const SUPPORTED_LANGUAGES: LanguageOption[] = [
  { code: 'system', nativeName: 'Follow system', zhFallbackName: '跟随系统', enFallbackName: 'Follow system' },
  { code: 'zh-Hans', nativeName: '简体中文', zhFallbackName: '简体中文', enFallbackName: 'Simplified Chinese' },
  { code: 'zh-Hant', nativeName: '繁體中文', zhFallbackName: '繁体中文', enFallbackName: 'Traditional Chinese' },
  { code: 'zh-HK', nativeName: '繁體中文（香港）', zhFallbackName: '繁体中文（香港）', enFallbackName: 'Traditional Chinese (Hong Kong)' },
  { code: 'en', nativeName: 'English', zhFallbackName: '英语', enFallbackName: 'English' },
  { code: 'ja', nativeName: '日本語', zhFallbackName: '日语', enFallbackName: 'Japanese' },
  { code: 'ko', nativeName: '한국어', zhFallbackName: '韩语', enFallbackName: 'Korean' },
  { code: 'fr', nativeName: 'Français', zhFallbackName: '法语', enFallbackName: 'French' },
  { code: 'fr-CA', nativeName: 'Français (Canada)', zhFallbackName: '法语（加拿大）', enFallbackName: 'French (Canada)' },
  { code: 'de', nativeName: 'Deutsch', zhFallbackName: '德语', enFallbackName: 'German' },
  { code: 'es', nativeName: 'Español', zhFallbackName: '西班牙语', enFallbackName: 'Spanish' },
  { code: 'es-419', nativeName: 'Español (Latinoamérica)', zhFallbackName: '西班牙语（拉丁美洲）', enFallbackName: 'Spanish (Latin America)' },
  { code: 'es-US', nativeName: 'Español (Estados Unidos)', zhFallbackName: '西班牙语（美国）', enFallbackName: 'Spanish (United States)' },
  { code: 'ru', nativeName: 'Русский', zhFallbackName: '俄语', enFallbackName: 'Russian' },
  { code: 'pt-BR', nativeName: 'Português (Brasil)', zhFallbackName: '葡萄牙语（巴西）', enFallbackName: 'Portuguese (Brazil)' },
  { code: 'pt-PT', nativeName: 'Português (Portugal)', zhFallbackName: '葡萄牙语（葡萄牙）', enFallbackName: 'Portuguese (Portugal)' },
  { code: 'it', nativeName: 'Italiano', zhFallbackName: '意大利语', enFallbackName: 'Italian' },
  { code: 'ar', nativeName: 'العربية', zhFallbackName: '阿拉伯语', enFallbackName: 'Arabic' },
  { code: 'id', nativeName: 'Bahasa Indonesia', zhFallbackName: '印度尼西亚语', enFallbackName: 'Indonesian' },
  { code: 'vi', nativeName: 'Tiếng Việt', zhFallbackName: '越南语', enFallbackName: 'Vietnamese' },
  { code: 'th', nativeName: 'ไทย', zhFallbackName: '泰语', enFallbackName: 'Thai' },
  { code: 'tr', nativeName: 'Türkçe', zhFallbackName: '土耳其语', enFallbackName: 'Turkish' },
  { code: 'pl', nativeName: 'Polski', zhFallbackName: '波兰语', enFallbackName: 'Polish' },
  { code: 'nl', nativeName: 'Nederlands', zhFallbackName: '荷兰语', enFallbackName: 'Dutch' },
  { code: 'uk', nativeName: 'Українська', zhFallbackName: '乌克兰语', enFallbackName: 'Ukrainian' },
  { code: 'hi', nativeName: 'हिन्दी', zhFallbackName: '印地语', enFallbackName: 'Hindi' },
  { code: 'ms', nativeName: 'Bahasa Melayu', zhFallbackName: '马来语', enFallbackName: 'Malay' },
  { code: 'fil', nativeName: 'Filipino', zhFallbackName: '菲律宾语', enFallbackName: 'Filipino' },
  { code: 'am', nativeName: 'አማርኛ', zhFallbackName: '阿姆哈拉语', enFallbackName: 'Amharic' },
  { code: 'az', nativeName: 'Azərbaycan', zhFallbackName: '阿塞拜疆语', enFallbackName: 'Azerbaijani' },
  { code: 'be', nativeName: 'Беларуская', zhFallbackName: '白俄罗斯语', enFallbackName: 'Belarusian' },
  { code: 'bg', nativeName: 'Български', zhFallbackName: '保加利亚语', enFallbackName: 'Bulgarian' },
  { code: 'bn', nativeName: 'বাংলা', zhFallbackName: '孟加拉语', enFallbackName: 'Bengali' },
  { code: 'ca', nativeName: 'Català', zhFallbackName: '加泰罗尼亚语', enFallbackName: 'Catalan' },
  { code: 'cs', nativeName: 'Čeština', zhFallbackName: '捷克语', enFallbackName: 'Czech' },
  { code: 'da', nativeName: 'Dansk', zhFallbackName: '丹麦语', enFallbackName: 'Danish' },
  { code: 'el', nativeName: 'Ελληνικά', zhFallbackName: '希腊语', enFallbackName: 'Greek' },
  { code: 'et', nativeName: 'Eesti', zhFallbackName: '爱沙尼亚语', enFallbackName: 'Estonian' },
  { code: 'fa', nativeName: 'فارسی', zhFallbackName: '波斯语', enFallbackName: 'Persian' },
  { code: 'fi', nativeName: 'Suomi', zhFallbackName: '芬兰语', enFallbackName: 'Finnish' },
  { code: 'he', nativeName: 'עברית', zhFallbackName: '希伯来语', enFallbackName: 'Hebrew' },
  { code: 'hr', nativeName: 'Hrvatski', zhFallbackName: '克罗地亚语', enFallbackName: 'Croatian' },
  { code: 'hu', nativeName: 'Magyar', zhFallbackName: '匈牙利语', enFallbackName: 'Hungarian' },
  { code: 'hy', nativeName: 'Հայերեն', zhFallbackName: '亚美尼亚语', enFallbackName: 'Armenian' },
  { code: 'ka', nativeName: 'ქართული', zhFallbackName: '格鲁吉亚语', enFallbackName: 'Georgian' },
  { code: 'kk', nativeName: 'Қазақ тілі', zhFallbackName: '哈萨克语', enFallbackName: 'Kazakh' },
  { code: 'km', nativeName: 'ខ្មែរ', zhFallbackName: '高棉语', enFallbackName: 'Khmer' },
  { code: 'kn', nativeName: 'ಕನ್ನಡ', zhFallbackName: '卡纳达语', enFallbackName: 'Kannada' },
  { code: 'mk', nativeName: 'Македонски', zhFallbackName: '马其顿语', enFallbackName: 'Macedonian' },
  { code: 'mr', nativeName: 'मराठी', zhFallbackName: '马拉地语', enFallbackName: 'Marathi' },
  { code: 'my', nativeName: 'မြန်မာ', zhFallbackName: '缅甸语', enFallbackName: 'Burmese' },
  { code: 'nb', nativeName: 'Norsk bokmål', zhFallbackName: '书面挪威语', enFallbackName: 'Norwegian Bokmål' },
  { code: 'pa', nativeName: 'ਪੰਜਾਬੀ', zhFallbackName: '旁遮普语', enFallbackName: 'Punjabi' },
  { code: 'ro', nativeName: 'Română', zhFallbackName: '罗马尼亚语', enFallbackName: 'Romanian' },
  { code: 'sk', nativeName: 'Slovenčina', zhFallbackName: '斯洛伐克语', enFallbackName: 'Slovak' },
  { code: 'sl', nativeName: 'Slovenščina', zhFallbackName: '斯洛文尼亚语', enFallbackName: 'Slovenian' },
  { code: 'sr', nativeName: 'Српски', zhFallbackName: '塞尔维亚语', enFallbackName: 'Serbian' },
  { code: 'sv', nativeName: 'Svenska', zhFallbackName: '瑞典语', enFallbackName: 'Swedish' },
  { code: 'sw', nativeName: 'Kiswahili', zhFallbackName: '斯瓦希里语', enFallbackName: 'Swahili' },
  { code: 'ta', nativeName: 'தமிழ்', zhFallbackName: '泰米尔语', enFallbackName: 'Tamil' },
  { code: 'te', nativeName: 'తెలుగు', zhFallbackName: '泰卢固语', enFallbackName: 'Telugu' },
  { code: 'ur', nativeName: 'اردو', zhFallbackName: '乌尔都语', enFallbackName: 'Urdu' }
];

function findLanguageOption(code: string): LanguageOption | null {
  for (let i = 0; i < SUPPORTED_LANGUAGES.length; i++) {
    if (SUPPORTED_LANGUAGES[i].code === code) {
      return SUPPORTED_LANGUAGES[i];
    }
  }
  return null;
}

export function normalizeStoredLanguageMode(raw: string): string {
  if (raw === 'system') {
    return 'system';
  }
  if (raw === 'zh-CN') {
    return 'zh-Hans';
  }
  if (raw === 'zh-TW') {
    return 'zh-Hant';
  }
  if (raw === 'en-US' || raw === 'en-GB') {
    return 'en';
  }
  if (findLanguageOption(raw) !== null) {
    return raw;
  }
  return 'system';
}

export function resolveLocaleCode(languageMode: string, systemLanguage: string): string {
  const normalized = normalizeStoredLanguageMode(languageMode);
  if (normalized !== 'system') {
    return normalized;
  }
  const sys = systemLanguage.trim();
  const low = sys.toLowerCase();
  if (low.indexOf('zh') === 0) {
    if (low.indexOf('hk') >= 0 || low.indexOf('mo') >= 0) {
      return 'zh-HK';
    }
    if (low.indexOf('hant') >= 0 || low.indexOf('tw') >= 0) {
      return 'zh-Hant';
    }
    return 'zh-Hans';
  }
  if (low.indexOf('pt-br') === 0 || low.indexOf('pt_br') === 0) {
    return 'pt-BR';
  }
  if (low.indexOf('pt') === 0) {
    return 'pt-PT';
  }
  if (low.indexOf('fr-ca') === 0 || low.indexOf('fr_ca') === 0) {
    return 'fr-CA';
  }
  if (low.indexOf('es-419') === 0) {
    return 'es-419';
  }
  if (low.indexOf('es-us') === 0 || low.indexOf('es_us') === 0) {
    return 'es-US';
  }
  const exact = findLanguageOption(sys);
  if (exact !== null && exact.code !== 'system') {
    return exact.code;
  }
  const dashIdx = low.indexOf('-');
  const underIdx = low.indexOf('_');
  const sep = dashIdx > 0 ? dashIdx : underIdx;
  const base = sep > 0 ? low.substring(0, sep) : low;
  const baseOpt = findLanguageOption(base);
  if (baseOpt !== null && baseOpt.code !== 'system') {
    return baseOpt.code;
  }
  return 'en';
}

function getSafeDisplayLanguage(code: string, displayLocale: string): string {
  try {
    const val = i18n.System.getDisplayLanguage(code, displayLocale, true);
    return val ? val.trim() : '';
  } catch (e) {
    return '';
  }
}

function getSafeDisplayCountry(region: string, displayLocale: string): string {
  try {
    const val = i18n.System.getDisplayCountry(region, displayLocale, true);
    return val ? val.trim() : '';
  } catch (e) {
    return '';
  }
}

function buildLocalizedNameForOption(opt: LanguageOption, currentLocale: string): string {
  if (opt.code === 'zh-Hans' || opt.code === 'zh-Hant' || opt.code === 'zh-HK') {
    const fullDisplay = getSafeDisplayLanguage(opt.code, currentLocale);
    if (fullDisplay.length > 0 && fullDisplay !== opt.code && fullDisplay !== '中文' && fullDisplay !== 'Chinese') {
      if (opt.code === 'zh-HK' && fullDisplay.indexOf('香港') < 0 && fullDisplay.toLowerCase().indexOf('hong kong') < 0) {
        const hk = getSafeDisplayCountry('HK', currentLocale);
        if (hk.length > 0) {
          return `${fullDisplay} (${hk})`;
        }
      }
      return fullDisplay;
    }
    return currentLocale.indexOf('zh') === 0 ? opt.zhFallbackName : opt.enFallbackName;
  }

  let localized = getSafeDisplayLanguage(opt.code, currentLocale);
  const parts = opt.code.split('-');
  if (parts.length > 1) {
    const regionPart = parts[1];
    const baseName = getSafeDisplayLanguage(parts[0], currentLocale);
    const regionName = getSafeDisplayCountry(regionPart, currentLocale);
    if (
      localized.length === 0 ||
      localized === opt.code ||
      (regionName.length > 0 && localized.indexOf(regionName) < 0 && baseName.length > 0)
    ) {
      if (baseName.length > 0 && regionName.length > 0) {
        localized = currentLocale.indexOf('zh') === 0
          ? `${baseName}（${regionName}）`
          : `${baseName} (${regionName})`;
      }
    }
  }

  if (localized.length === 0 || localized === opt.code) {
    localized = currentLocale.indexOf('zh') === 0 ? opt.zhFallbackName : opt.enFallbackName;
  }
  return localized;
}

export function getBilingualLanguageLabel(
  opt: LanguageOption,
  currentLocale: string,
  systemLabel: string
): string {
  if (opt.code === 'system') {
    return systemLabel;
  }
  const localizedName = buildLocalizedNameForOption(opt, currentLocale);
  if (localizedName.trim().toLowerCase() === opt.nativeName.trim().toLowerCase()) {
    return opt.nativeName;
  }
  return `${localizedName} (${opt.nativeName})`;
}

export function getShortLanguageLabel(
  languageMode: string,
  currentLocale: string,
  systemLabel: string
): string {
  const normalized = normalizeStoredLanguageMode(languageMode);
  if (normalized === 'system') {
    return systemLabel;
  }
  const opt = findLanguageOption(normalized);
  if (opt === null) {
    return systemLabel;
  }
  return buildLocalizedNameForOption(opt, currentLocale);
}

function pick(raw: Record<string, string>, fallback: string, key: string): string {
  const v = raw[key];
  return (v !== undefined && v.length > 0) ? v : fallback;
}

export class LocaleService {
  private bundles: Record<string, Record<string, string>> = {};
  private extras: Record<string, Record<string, string>> = {};
  private loaded: boolean = false;

  init(context: common.Context): void {
    if (this.loaded) {
      return;
    }
    try {
      const bytes = context.resourceManager.getRawFileContentSync('i18n_strings.json');
      const decoder = util.TextDecoder.create('utf-8');
      const text = decoder.decodeToString(bytes);
      const parsed = JSON.parse(text) as Record<string, Record<string, string>>;
      this.bundles = parsed;
      const extra = context.resourceManager.getRawFileContentSync('extra_strings.json');
      this.extras = JSON.parse(util.TextDecoder.create('utf-8').decodeToString(extra)) as Record<string, Record<string, string>>;
      this.loaded = true;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load i18n_strings.json: %{public}s', JSON.stringify(err));
    }
  }

  getStrings(resolvedLocale: string): AppLocaleStrings {
    const fb: AppLocaleStrings = resolvedLocale.indexOf('zh') === 0 ? ZH_STRINGS : EN_STRINGS;
    let raw = this.bundles[resolvedLocale];
    if (raw === undefined) {
      const dash = resolvedLocale.indexOf('-');
      if (dash > 0) {
        raw = this.bundles[resolvedLocale.substring(0, dash)];
      }
    }
    if (raw === undefined) {
      raw = this.bundles['en'];
    }
    if (raw === undefined) {
      return fb;
    }

    return {
      extra: this.extras[resolvedLocale] ?? this.extras['en'] ?? {},
      appName: pick(raw, fb.appName, 'appName'),
      navDashboard: pick(raw, fb.navDashboard, 'navDashboard'),
      navProxies: pick(raw, fb.navProxies, 'navProxies'),
      navProfiles: pick(raw, fb.navProfiles, 'navProfiles'),
      navLogs: pick(raw, fb.navLogs, 'navLogs'),
      navSettings: pick(raw, fb.navSettings, 'navSettings'),
      statusRunning: pick(raw, fb.statusRunning, 'statusRunning'),
      statusStopped: pick(raw, fb.statusStopped, 'statusStopped'),
      statusStarting: pick(raw, fb.statusStarting, 'statusStarting'),
      statusStopping: pick(raw, fb.statusStopping, 'statusStopping'),
      tapToStart: pick(raw, fb.tapToStart, 'tapToStart'),
      tapToStop: pick(raw, fb.tapToStop, 'tapToStop'),
      noActiveProfile: pick(raw, fb.noActiveProfile, 'noActiveProfile'),
      pleaseSelectProfile: pick(raw, fb.pleaseSelectProfile, 'pleaseSelectProfile'),
      forwarded: pick(raw, fb.forwarded, 'forwarded'),
      downloadSpeed: pick(raw, fb.downloadSpeed, 'downloadSpeed'),
      uploadSpeed: pick(raw, fb.uploadSpeed, 'uploadSpeed'),
      totalTraffic: pick(raw, fb.totalTraffic, 'totalTraffic'),
      activeConnections: pick(raw, fb.activeConnections, 'activeConnections'),
      memoryUsage: pick(raw, fb.memoryUsage, 'memoryUsage'),
      uptimeLabel: pick(raw, fb.uptimeLabel, 'uptimeLabel'),
      modeTitle: pick(raw, fb.modeTitle, 'modeTitle'),
      modeRule: pick(raw, fb.modeRule, 'modeRule'),
      modeGlobal: pick(raw, fb.modeGlobal, 'modeGlobal'),
      modeDirect: pick(raw, fb.modeDirect, 'modeDirect'),
      trafficChartTitle: pick(raw, fb.trafficChartTitle, 'trafficChartTitle'),
      currentNodeTitle: pick(raw, fb.currentNodeTitle, 'currentNodeTitle'),
      subscriptionTitle: pick(raw, fb.subscriptionTitle, 'subscriptionTitle'),
      quickActionsTitle: pick(raw, fb.quickActionsTitle, 'quickActionsTitle'),
      testAllLatency: pick(raw, fb.testAllLatency, 'testAllLatency'),
      updateActiveProfile: pick(raw, fb.updateActiveProfile, 'updateActiveProfile'),
      viewLogs: pick(raw, fb.viewLogs, 'viewLogs'),
      networkSettings: pick(raw, fb.networkSettings, 'networkSettings'),
      jumpToProxies: pick(raw, fb.jumpToProxies, 'jumpToProxies'),
      proxiesTabNodes: pick(raw, fb.proxiesTabNodes, 'proxiesTabNodes'),
      proxiesTabProviders: pick(raw, fb.proxiesTabProviders, 'proxiesTabProviders'),
      searchProxyPlaceholder: pick(raw, fb.searchProxyPlaceholder, 'searchProxyPlaceholder'),
      sortDefault: pick(raw, fb.sortDefault, 'sortDefault'),
      sortName: pick(raw, fb.sortName, 'sortName'),
      sortDelay: pick(raw, fb.sortDelay, 'sortDelay'),
      delayTestBtn: pick(raw, fb.delayTestBtn, 'delayTestBtn'),
      testingDelay: pick(raw, fb.testingDelay, 'testingDelay'),
      noProxyGroupsHint: pick(raw, fb.noProxyGroupsHint, 'noProxyGroupsHint'),
      startVpnToManageProxies: pick(raw, fb.startVpnToManageProxies, 'startVpnToManageProxies'),
      proxyProvidersTitle: pick(raw, fb.proxyProvidersTitle, 'proxyProvidersTitle'),
      ruleProvidersTitle: pick(raw, fb.ruleProvidersTitle, 'ruleProvidersTitle'),
      updateAll: pick(raw, fb.updateAll, 'updateAll'),
      noProviders: pick(raw, fb.noProviders, 'noProviders'),
      profilesTitle: pick(raw, fb.profilesTitle, 'profilesTitle'),
      newProfile: pick(raw, fb.newProfile, 'newProfile'),
      updateAllProfiles: pick(raw, fb.updateAllProfiles, 'updateAllProfiles'),
      emptyProfilesTitle: pick(raw, fb.emptyProfilesTitle, 'emptyProfilesTitle'),
      emptyProfilesDesc: pick(raw, fb.emptyProfilesDesc, 'emptyProfilesDesc'),
      importFromUrl: pick(raw, fb.importFromUrl, 'importFromUrl'),
      importFromFile: pick(raw, fb.importFromFile, 'importFromFile'),
      createManual: pick(raw, fb.createManual, 'createManual'),
      profileName: pick(raw, fb.profileName, 'profileName'),
      profileUrl: pick(raw, fb.profileUrl, 'profileUrl'),
      autoUpdateInterval: pick(raw, fb.autoUpdateInterval, 'autoUpdateInterval'),
      minutesUnit: pick(raw, fb.minutesUnit, 'minutesUnit'),
      editProfile: pick(raw, fb.editProfile, 'editProfile'),
      editYaml: pick(raw, fb.editYaml, 'editYaml'),
      validateYaml: pick(raw, fb.validateYaml, 'validateYaml'),
      copyUrl: pick(raw, fb.copyUrl, 'copyUrl'),
      duplicate: pick(raw, fb.duplicate, 'duplicate'),
      deleteText: pick(raw, fb.deleteText, 'deleteText'),
      cancel: pick(raw, fb.cancel, 'cancel'),
      confirm: pick(raw, fb.confirm, 'confirm'),
      save: pick(raw, fb.save, 'save'),
      saveAndValidate: pick(raw, fb.saveAndValidate, 'saveAndValidate'),
      profileActivated: pick(raw, fb.profileActivated, 'profileActivated'),
      profileUpdatedToast: pick(raw, fb.profileUpdatedToast, 'profileUpdatedToast'),
      profileUpdateFailedToast: pick(raw, fb.profileUpdateFailedToast, 'profileUpdateFailedToast'),
      profileDeletedToast: pick(raw, fb.profileDeletedToast, 'profileDeletedToast'),
      yamlValidToast: pick(raw, fb.yamlValidToast, 'yamlValidToast'),
      yamlInvalidToast: pick(raw, fb.yamlInvalidToast, 'yamlInvalidToast'),
      logsTabLogs: pick(raw, fb.logsTabLogs, 'logsTabLogs'),
      logsTabConnections: pick(raw, fb.logsTabConnections, 'logsTabConnections'),
      searchLogsPlaceholder: pick(raw, fb.searchLogsPlaceholder, 'searchLogsPlaceholder'),
      pauseLogs: pick(raw, fb.pauseLogs, 'pauseLogs'),
      resumeLogs: pick(raw, fb.resumeLogs, 'resumeLogs'),
      clearLogs: pick(raw, fb.clearLogs, 'clearLogs'),
      copyLogs: pick(raw, fb.copyLogs, 'copyLogs'),
      closeAllConnections: pick(raw, fb.closeAllConnections, 'closeAllConnections'),
      noLogsHint: pick(raw, fb.noLogsHint, 'noLogsHint'),
      noConnectionsHint: pick(raw, fb.noConnectionsHint, 'noConnectionsHint'),
      settingsTitle: pick(raw, fb.settingsTitle, 'settingsTitle'),
      settingsApp: pick(raw, fb.settingsApp, 'settingsApp'),
      settingsNetwork: pick(raw, fb.settingsNetwork, 'settingsNetwork'),
      settingsOverride: pick(raw, fb.settingsOverride, 'settingsOverride'),
      settingsMeta: pick(raw, fb.settingsMeta, 'settingsMeta'),
      settingsGeo: pick(raw, fb.settingsGeo, 'settingsGeo'),
      settingsHelp: pick(raw, fb.settingsHelp, 'settingsHelp'),
      settingsAbout: pick(raw, fb.settingsAbout, 'settingsAbout'),
      optionsUnavailableRunning: pick(raw, fb.optionsUnavailableRunning, 'optionsUnavailableRunning'),
      appearance: pick(raw, fb.appearance, 'appearance'),
      themeSystem: pick(raw, fb.themeSystem, 'themeSystem'),
      themeLight: pick(raw, fb.themeLight, 'themeLight'),
      themeDark: pick(raw, fb.themeDark, 'themeDark'),
      language: pick(raw, fb.language, 'language'),
      langSystem: pick(raw, fb.langSystem, 'langSystem'),
      langZh: pick(raw, fb.langZh, 'langZh'),
      langEn: pick(raw, fb.langEn, 'langEn'),
      fontSize: pick(raw, fb.fontSize, 'fontSize'),
      fontStandard: pick(raw, fb.fontStandard, 'fontStandard'),
      autoRestart: pick(raw, fb.autoRestart, 'autoRestart'),
      autoRestartDesc: pick(raw, fb.autoRestartDesc, 'autoRestartDesc'),
      showTrafficNotice: pick(raw, fb.showTrafficNotice, 'showTrafficNotice'),
      showTrafficNoticeDesc: pick(raw, fb.showTrafficNoticeDesc, 'showTrafficNoticeDesc'),
      routeSystemTraffic: pick(raw, fb.routeSystemTraffic, 'routeSystemTraffic'),
      routeSystemTrafficDesc: pick(raw, fb.routeSystemTrafficDesc, 'routeSystemTrafficDesc'),
      bypassPrivateNet: pick(raw, fb.bypassPrivateNet, 'bypassPrivateNet'),
      bypassPrivateNetDesc: pick(raw, fb.bypassPrivateNetDesc, 'bypassPrivateNetDesc'),
      dnsHijack: pick(raw, fb.dnsHijack, 'dnsHijack'),
      dnsHijackDesc: pick(raw, fb.dnsHijackDesc, 'dnsHijackDesc'),
      allowBypass: pick(raw, fb.allowBypass, 'allowBypass'),
      allowBypassDesc: pick(raw, fb.allowBypassDesc, 'allowBypassDesc'),
      allowIpv6: pick(raw, fb.allowIpv6, 'allowIpv6'),
      allowIpv6Desc: pick(raw, fb.allowIpv6Desc, 'allowIpv6Desc'),
      systemProxy: pick(raw, fb.systemProxy, 'systemProxy'),
      systemProxyDesc: pick(raw, fb.systemProxyDesc, 'systemProxyDesc'),
      stackMode: pick(raw, fb.stackMode, 'stackMode'),
      accessControlMode: pick(raw, fb.accessControlMode, 'accessControlMode'),
      accessAcceptAll: pick(raw, fb.accessAcceptAll, 'accessAcceptAll'),
      accessAcceptSelected: pick(raw, fb.accessAcceptSelected, 'accessAcceptSelected'),
      accessDenySelected: pick(raw, fb.accessDenySelected, 'accessDenySelected'),
      accessControlPackages: pick(raw, fb.accessControlPackages, 'accessControlPackages'),
      accessControlPackagesDesc: pick(raw, fb.accessControlPackagesDesc, 'accessControlPackagesDesc'),
      addBundlePlaceholder: pick(raw, fb.addBundlePlaceholder, 'addBundlePlaceholder'),
      addText: pick(raw, fb.addText, 'addText'),
      dontModify: pick(raw, fb.dontModify, 'dontModify'),
      enabled: pick(raw, fb.enabled, 'enabled'),
      disabled: pick(raw, fb.disabled, 'disabled'),
      resetOverride: pick(raw, fb.resetOverride, 'resetOverride'),
      resetOverrideConfirm: pick(raw, fb.resetOverrideConfirm, 'resetOverrideConfirm'),
      httpPort: pick(raw, fb.httpPort, 'httpPort'),
      socksPort: pick(raw, fb.socksPort, 'socksPort'),
      mixedPort: pick(raw, fb.mixedPort, 'mixedPort'),
      redirectPort: pick(raw, fb.redirectPort, 'redirectPort'),
      tproxyPort: pick(raw, fb.tproxyPort, 'tproxyPort'),
      allowLan: pick(raw, fb.allowLan, 'allowLan'),
      ipv6Label: pick(raw, fb.ipv6Label, 'ipv6Label'),
      bindAddress: pick(raw, fb.bindAddress, 'bindAddress'),
      logLevel: pick(raw, fb.logLevel, 'logLevel'),
      controllerPort: pick(raw, fb.controllerPort, 'controllerPort'),
      dnsOverrideSection: pick(raw, fb.dnsOverrideSection, 'dnsOverrideSection'),
      dnsEnable: pick(raw, fb.dnsEnable, 'dnsEnable'),
      dnsListen: pick(raw, fb.dnsListen, 'dnsListen'),
      dnsEnhancedMode: pick(raw, fb.dnsEnhancedMode, 'dnsEnhancedMode'),
      appendSystemDns: pick(raw, fb.appendSystemDns, 'appendSystemDns'),
      nameserverList: pick(raw, fb.nameserverList, 'nameserverList'),
      fallbackList: pick(raw, fb.fallbackList, 'fallbackList'),
      fakeIpFilter: pick(raw, fb.fakeIpFilter, 'fakeIpFilter'),
      unifiedDelay: pick(raw, fb.unifiedDelay, 'unifiedDelay'),
      geodataMode: pick(raw, fb.geodataMode, 'geodataMode'),
      tcpConcurrent: pick(raw, fb.tcpConcurrent, 'tcpConcurrent'),
      findProcessMode: pick(raw, fb.findProcessMode, 'findProcessMode'),
      snifferEnable: pick(raw, fb.snifferEnable, 'snifferEnable'),
      forceDnsMapping: pick(raw, fb.forceDnsMapping, 'forceDnsMapping'),
      parsePureIp: pick(raw, fb.parsePureIp, 'parsePureIp'),
      overrideDest: pick(raw, fb.overrideDest, 'overrideDest'),
      forceDomain: pick(raw, fb.forceDomain, 'forceDomain'),
      skipDomain: pick(raw, fb.skipDomain, 'skipDomain'),
      geoFilesTitle: pick(raw, fb.geoFilesTitle, 'geoFilesTitle'),
      geoFilesDesc: pick(raw, fb.geoFilesDesc, 'geoFilesDesc'),
      importGeoFile: pick(raw, fb.importGeoFile, 'importGeoFile'),
      importedGeoToast: pick(raw, fb.importedGeoToast, 'importedGeoToast'),
      coreVersionLabel: pick(raw, fb.coreVersionLabel, 'coreVersionLabel'),
      clientVersionLabel: pick(raw, fb.clientVersionLabel, 'clientVersionLabel'),
      disclaimerTitle: pick(raw, fb.disclaimerTitle, 'disclaimerTitle'),
      disclaimerBody: pick(raw, fb.disclaimerBody, 'disclaimerBody'),
      copiedToast: pick(raw, fb.copiedToast, 'copiedToast'),
      justNow: pick(raw, fb.justNow, 'justNow'),
      minutesAgo: pick(raw, fb.minutesAgo, 'minutesAgo'),
      hoursAgo: pick(raw, fb.hoursAgo, 'hoursAgo'),
      daysAgo: pick(raw, fb.daysAgo, 'daysAgo'),
      expiresAt: pick(raw, fb.expiresAt, 'expiresAt'),
      neverExpires: pick(raw, fb.neverExpires, 'neverExpires'),
      localFileTag: pick(raw, fb.localFileTag, 'localFileTag'),
      urlTag: pick(raw, fb.urlTag, 'urlTag'),
      applyRestartTip: pick(raw, fb.applyRestartTip, 'applyRestartTip'),
      noticeConnectedTitle: pick(raw, fb.noticeConnectedTitle, 'noticeConnectedTitle'),
      tapToStartVpn: pick(raw, fb.tapToStartVpn, 'tapToStartVpn'),
      directModeDesc: pick(raw, fb.directModeDesc, 'directModeDesc'),
      loadingGroupsHint: pick(raw, fb.loadingGroupsHint, 'loadingGroupsHint'),
      layoutAuto: pick(raw, fb.layoutAuto, 'layoutAuto'),
      searchLanguagePlaceholder: pick(raw, fb.searchLanguagePlaceholder, 'searchLanguagePlaceholder'),
      searchAppPlaceholder: pick(raw, fb.searchAppPlaceholder, 'searchAppPlaceholder'),
      tabInstalled: pick(raw, fb.tabInstalled, 'tabInstalled'),
      tabSelected: pick(raw, fb.tabSelected, 'tabSelected'),
      tabBrowsers: pick(raw, fb.tabBrowsers, 'tabBrowsers'),
      tabSocial: pick(raw, fb.tabSocial, 'tabSocial'),
      tabMedia: pick(raw, fb.tabMedia, 'tabMedia'),
      tabOffice: pick(raw, fb.tabOffice, 'tabOffice'),
      tabLife: pick(raw, fb.tabLife, 'tabLife'),
      tabCatalog: pick(raw, fb.tabCatalog, 'tabCatalog'),
      installedTag: pick(raw, fb.installedTag, 'installedTag'),
      containerTag: pick(raw, fb.containerTag, 'containerTag'),
      customAppLabel: pick(raw, fb.customAppLabel, 'customAppLabel'),
      addOtherAppTitle: pick(raw, fb.addOtherAppTitle, 'addOtherAppTitle'),
      accessControlNote: pick(raw, fb.accessControlNote, 'accessControlNote'),
      importingSubToast: pick(raw, fb.importingSubToast, 'importingSubToast'),
      switchedModePrefix: pick(raw, fb.switchedModePrefix, 'switchedModePrefix'),
      modeSwitchFailedToast: pick(raw, fb.modeSwitchFailedToast, 'modeSwitchFailedToast'),
      modePresetPrefix: pick(raw, fb.modePresetPrefix, 'modePresetPrefix'),
      overrideGeneralSection: pick(raw, fb.overrideGeneralSection, 'overrideGeneralSection'),
      authenticationLabel: pick(raw, fb.authenticationLabel, 'authenticationLabel'),
      hostsLabel: pick(raw, fb.hostsLabel, 'hostsLabel'),
      dnsPreferH3: pick(raw, fb.dnsPreferH3, 'dnsPreferH3'),
      dnsIpv6Label: pick(raw, fb.dnsIpv6Label, 'dnsIpv6Label'),
      dnsUseHosts: pick(raw, fb.dnsUseHosts, 'dnsUseHosts'),
      dnsDefaultNameserver: pick(raw, fb.dnsDefaultNameserver, 'dnsDefaultNameserver'),
      fakeIpFilterMode: pick(raw, fb.fakeIpFilterMode, 'fakeIpFilterMode'),
      dnsFallbackGeoip: pick(raw, fb.dnsFallbackGeoip, 'dnsFallbackGeoip'),
      dnsFallbackGeoipCode: pick(raw, fb.dnsFallbackGeoipCode, 'dnsFallbackGeoipCode'),
      dnsFallbackDomain: pick(raw, fb.dnsFallbackDomain, 'dnsFallbackDomain'),
      dnsFallbackIpcidr: pick(raw, fb.dnsFallbackIpcidr, 'dnsFallbackIpcidr'),
      metaCoreSection: pick(raw, fb.metaCoreSection, 'metaCoreSection'),
      snifferSection: pick(raw, fb.snifferSection, 'snifferSection'),
      snifferHttpPorts: pick(raw, fb.snifferHttpPorts, 'snifferHttpPorts'),
      snifferHttpOverrideDest: pick(raw, fb.snifferHttpOverrideDest, 'snifferHttpOverrideDest'),
      snifferTlsPorts: pick(raw, fb.snifferTlsPorts, 'snifferTlsPorts'),
      snifferTlsOverrideDest: pick(raw, fb.snifferTlsOverrideDest, 'snifferTlsOverrideDest'),
      snifferQuicPorts: pick(raw, fb.snifferQuicPorts, 'snifferQuicPorts'),
      snifferQuicOverrideDest: pick(raw, fb.snifferQuicOverrideDest, 'snifferQuicOverrideDest'),
      skipSrcAddress: pick(raw, fb.skipSrcAddress, 'skipSrcAddress'),
      skipDstAddress: pick(raw, fb.skipDstAddress, 'skipDstAddress'),
      resetMeta: pick(raw, fb.resetMeta, 'resetMeta'),
      resetMetaConfirm: pick(raw, fb.resetMetaConfirm, 'resetMetaConfirm'),
      noClipboardSubToast: pick(raw, fb.noClipboardSubToast, 'noClipboardSubToast'),
      importingClipboardToast: pick(raw, fb.importingClipboardToast, 'importingClipboardToast'),
      tabCustom: pick(raw, fb.tabCustom, 'tabCustom'),
      emptyCustomAppsHint: pick(raw, fb.emptyCustomAppsHint, 'emptyCustomAppsHint'),
      vpnStartFailTitle: pick(raw, fb.vpnStartFailTitle, 'vpnStartFailTitle'),
      vpnErrConflict: pick(raw, fb.vpnErrConflict, 'vpnErrConflict'),
      vpnErrDenied: pick(raw, fb.vpnErrDenied, 'vpnErrDenied'),
      vpnErrInvalidParam: pick(raw, fb.vpnErrInvalidParam, 'vpnErrInvalidParam'),
      vpnErrCoreConfig: pick(raw, fb.vpnErrCoreConfig, 'vpnErrCoreConfig'),
      vpnErrTimeout: pick(raw, fb.vpnErrTimeout, 'vpnErrTimeout'),
      vpnErrAppNetworkBlocked: pick(raw, fb.vpnErrAppNetworkBlocked, 'vpnErrAppNetworkBlocked'),
      vpnErrNoNetwork: pick(raw, fb.vpnErrNoNetwork, 'vpnErrNoNetwork'),
      vpnErrServiceUnavail: pick(raw, fb.vpnErrServiceUnavail, 'vpnErrServiceUnavail'),
      vpnErrUnknown: pick(raw, fb.vpnErrUnknown, 'vpnErrUnknown'),
      vpnErrDetailLabel: pick(raw, fb.vpnErrDetailLabel, 'vpnErrDetailLabel'),
      gotItBtn: pick(raw, fb.gotItBtn, 'gotItBtn'),
      autoCheckUpdateTitle: pick(raw, fb.autoCheckUpdateTitle, 'autoCheckUpdateTitle'),
      autoCheckUpdateSub: pick(raw, fb.autoCheckUpdateSub, 'autoCheckUpdateSub'),
      clickToCheckUpdate: pick(raw, fb.clickToCheckUpdate, 'clickToCheckUpdate'),
      checkingUpdate: pick(raw, fb.checkingUpdate, 'checkingUpdate'),
      newVersionFoundLabel: pick(raw, fb.newVersionFoundLabel, 'newVersionFoundLabel'),
      updateAvailableTitle: pick(raw, fb.updateAvailableTitle, 'updateAvailableTitle'),
      updateCurrentVersionLabel: pick(raw, fb.updateCurrentVersionLabel, 'updateCurrentVersionLabel'),
      updateLatestVersionLabel: pick(raw, fb.updateLatestVersionLabel, 'updateLatestVersionLabel'),
      updateReleaseNotesLabel: pick(raw, fb.updateReleaseNotesLabel, 'updateReleaseNotesLabel'),
      updateNoNotes: pick(raw, fb.updateNoNotes, 'updateNoNotes'),
      updateGoDownload: pick(raw, fb.updateGoDownload, 'updateGoDownload'),
      updateLater: pick(raw, fb.updateLater, 'updateLater'),
      updateAlreadyLatest: pick(raw, fb.updateAlreadyLatest, 'updateAlreadyLatest'),
      updateCheckFailed: pick(raw, fb.updateCheckFailed, 'updateCheckFailed')
    };
  }
}

export const localeService = new LocaleService();
