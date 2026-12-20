import { BackupPanel } from './BackupPanel';
import { GlassSurface, GlassMenu, MenuAnchor } from './Glass';
﻿import {
  AccessControlMode,
  APP_VERSION_NAME,
  AppLocaleStrings,
  AppPreferences,
  CLASH_WIKI_URL,
  CMFA_GITHUB_URL,
  DEFAULT_TRANSPARENCY,
  FONT_SCALE_STEPS,
  formatBytes,
  GeoFileStatus,
  LanguageMode,
  LanguageOption,
  LIGHT_PALETTE,
  MetaFeatureSettings,
  MIHOMO_CORE_VERSION,
  MIHOMO_GITHUB_URL,
  NetworkSettings,
  OverrideSettings,
  ThemeMode,
  ThemePalette,
  TunStackMode,
  ZH_STRINGS
} from '../model/Types';
import clashNative from 'libclash_napi.so';
import { clashApiService } from '../services/ClashApiService';
import { AppCatalogItem, AppCategory, detectInstalledApps, inferAppVisual } from '../model/AppCatalog';
import {
  getBilingualLanguageLabel,
  getShortLanguageLabel,
  SUPPORTED_LANGUAGES
} from '../services/LocaleService';
import { copyToClipboard, openExternalUrl, showToast } from '../utils/FileHelper';

const APP_CATEGORY_LIST: AppCategory[] = [
  'installed',
  'selected',
  'custom',
  'browser',
  'social',
  'media',
  'office',
  'life',
  'all'
];

@Component
struct SettingSwitchRow {
  @Prop icon: Resource | null = null;
  @Prop title: string = '';
  @Prop desc: string = '';
  @Prop isOn: boolean = false;
  @Prop isEnabled: boolean = true;
  @Prop fontScale: number = 1.0;
  @Prop palette: ThemePalette = LIGHT_PALETTE;
  onToggle: (val: boolean) => void = () => {};

  @State private isHovered: boolean = false;

  build() {
    Row({ space: 12 }) {
      if (this.icon !== null) {
        Image(this.icon).width(28).height(28)
      }
      Column({ space: 3 }) {
        Text(this.title)
          .fontSize(Math.round(15 * this.fontScale))
          .fontWeight(FontWeight.Medium)
          .fontColor(this.isEnabled ? this.palette.textPrimary : this.palette.textMuted)
        if (this.desc.length > 0) {
          Text(this.desc)
            .fontSize(Math.round(12 * this.fontScale))
            .fontColor(this.palette.textMuted)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: this.isOn })
        .selectedColor(this.palette.accent)
        .switchStyle({
          unselectedColor: this.palette.isDark ? '#596A80' : '#95A4B8',
          pointColor: '#FFFFFF'
        })
        .enabled(this.isEnabled)
        .opacity(this.isEnabled ? 1.0 : 0.45)
        .onChange((val: boolean) => {
          this.onToggle(val);
        })
    }
    .width('100%')
    .constraintSize({ minHeight: 56 })
    .padding({ left: this.icon !== null ? 14 : 16, right: 16, top: 10, bottom: 10 })
    .onTouch((ev: TouchEvent) => { this.isHovered = ev.type === TouchType.Down; })
    .backgroundColor(this.isEnabled && this.isHovered ? this.palette.bgHover : Color.Transparent)
    .borderRadius(15).hoverEffect(HoverEffect.None)
    .onHover((isHover: boolean) => {
      this.isHovered = this.isEnabled ? isHover : false;
    })
  }
}

@Component
struct SettingValueRow {
  @Prop title: string = '';
  @Prop value: string = '';
  @Prop isEnabled: boolean = true;
  @Prop fontScale: number = 1.0;
  @Prop palette: ThemePalette = LIGHT_PALETTE;
  onTap: () => void = () => {};

  @State private isPressed: boolean = false;
  @State private isHovered: boolean = false;
  private touchStartX: number = 0;
  private touchStartY: number = 0;

  private handleTouch(event: TouchEvent): void {
    if (!this.isEnabled) {
      this.isPressed = false;
      return;
    }
    if (event.type === TouchType.Down) {
      if (event.touches.length > 0) {
        this.touchStartX = event.touches[0].windowX;
        this.touchStartY = event.touches[0].windowY;
      }
      this.isPressed = true;
    } else if (event.type === TouchType.Move) {
      if (this.isPressed && event.touches.length > 0) {
        const dx = Math.abs(event.touches[0].windowX - this.touchStartX);
        const dy = Math.abs(event.touches[0].windowY - this.touchStartY);
        if (dx > 10 || dy > 10) {
          this.isPressed = false;
        }
      }
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.isPressed = false;
    }
  }

  build() {
    Row({ space: 12 }) {
      Text(this.title)
        .fontSize(Math.round(15 * this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor(this.isEnabled ? this.palette.textPrimary : this.palette.textMuted)
        .layoutWeight(1)

      Text(this.value)
        .fontSize(Math.round(13.5 * this.fontScale))
        .fontColor(this.isEnabled ? this.palette.accent : this.palette.textMuted)
        .maxLines(2)
        .textAlign(TextAlign.End)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: '42%' })

      Text('›')
        .fontSize(19)
        .fontColor(this.palette.textMuted)
    }
    .width('100%')
    .constraintSize({ minHeight: 52 })
    .padding({ left: 16, right: 16, top: 10, bottom: 10 })
    .backgroundColor(
      !this.isEnabled
        ? Color.Transparent
        : (this.isPressed ? this.palette.bgPressed : (this.isHovered ? this.palette.bgHover : Color.Transparent))
    )
    .enabled(this.isEnabled)
    .borderRadius(15).hoverEffect(HoverEffect.None)
    .onHover((isHover: boolean) => {
      this.isHovered = this.isEnabled ? isHover : false;
    })
    .onTouch((ev: TouchEvent) => {
      this.handleTouch(ev);
    })
    .onClick(() => {
      if (this.isEnabled) {
        this.onTap();
      }
    })
  }
}

@Component
export struct SettingsView {
  @Consume sharedMenu: MenuAnchor;
  @Link subPage: string;

  @Prop isBusy: boolean = false;
  @Prop isRunning: boolean = false;
  @Prop coreVersion: string = MIHOMO_CORE_VERSION;
  @Prop isCheckingUpdate: boolean = false;
  @Prop latestVersionFound: string = '';
  @Prop prefs: AppPreferences;
  @Prop netSettings: NetworkSettings;
  @Prop overrideSettings: OverrideSettings;
  @Prop metaSettings: MetaFeatureSettings;
  @Prop geoStatuses: GeoFileStatus[] = [];
  @Prop fontScale: number = 1.0;
  @Prop resolvedLocale: string = 'zh-Hans';
  @Prop palette: ThemePalette;
  @Prop strings: AppLocaleStrings = ZH_STRINGS;

  onUpdatePrefs: (next: AppPreferences) => void = () => {};
  onUpdateNetwork: (next: NetworkSettings) => void = () => {};
  onUpdateOverride: (next: OverrideSettings) => void = () => {};
  onResetOverride: () => void = () => {};
  onUpdateMeta: (next: MetaFeatureSettings) => void = () => {};
  onResetMeta: () => void = () => {};
  onImportGeoFile: (fileName: string) => void = () => {};
  onRestoring: (active: boolean) => void = () => {};
  onRestored: () => void = () => {};
  onCheckUpdate: () => void = () => {};
  onViewAgreement: () => void = () => {};

  @State private newBundleInput: string = '';
  @State private appCatalog: AppCatalogItem[] = [];
  @State private appSearchQuery: string = '';
  @State private appCategory: AppCategory = 'installed';
  @State private langSearchQuery: string = '';
  @State private showResetModal: boolean = false;
  @State private showResetMetaModal: boolean = false;
  @State private editDialogField: string = '';
  @State private editDialogTitle: string = '';
  @State private editDialogValue: string = '';
  @State private editDialogNumeric: boolean = false;
  @State private selectDialogField: string = '';
  @State private selectDialogTitle: string = '';
  @State private selectDialogCurrent: string = '';
  @State private selectDialogOptions: Array<[string, string]> = [];
  @State private pressedKey: string = '';
  @State private hoveredKey: string = '';

  private touchStartX: number = 0;
  private touchStartY: number = 0;
  private hoverStack: string[] = [];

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

  @State private localAddresses: string[] = [];
  @State private sharedPort: number = -1;
  @State private sharedMixed: boolean = false;
  @State private sharedAuth: boolean = false;
  private sharedCheckTimer: number = -1;
  private checkingShare: boolean = false;

  aboutToAppear(): void {
    this.appCatalog = detectInstalledApps();
  }

  aboutToDisappear(): void {
    this.stopSharingInfo();
  }

  private startSharingInfo(): void {
    this.stopSharingInfo();
    this.sharedPort = -1;
    this.refreshSharingInfo();
    this.sharedCheckTimer = setInterval(() => this.refreshSharingInfo(), 4000);
  }

  private stopSharingInfo(): void {
    clearInterval(this.sharedCheckTimer);
    this.sharedCheckTimer = -1;
  }

  private async refreshSharingInfo(): Promise<void> {
    if (this.checkingShare || this.subPage !== '' || this.overrideSettings.allowLan !== 'true') { return; }
    this.checkingShare = true;
    try {
      if (!this.isRunning || this.isBusy) {
        this.sharedPort = -1;
        return;
      }
      const info = await clashApiService.fetchSharedListener();
      const addresses = clashNative.lanAddresses();
      const list = addresses ? addresses.split(',') : [];
      const bind = info.bind;
      this.localAddresses = bind && bind !== '*' && bind !== '0.0.0.0' && bind !== '::' ?
        list.filter((entry: string) => entry.split('|')[0] === bind) : list;
      this.sharedMixed = info.mixed;
      this.sharedAuth = info.auth;
      this.sharedPort = info.port;
    } catch (err) {
      this.sharedPort = -1;
    } finally { this.checkingShare = false; }
  }

  private sharingHint(): string {
    if (!this.isRunning) { return this.strings.extra['start']; }
    if (this.sharedPort === 0) {
      return this.strings.extra['listener'];
    }
    if (this.sharedPort < 0) { return this.strings.extra['checking']; }
    if (this.localAddresses.length === 0) {
      return this.strings.extra['address'];
    }
    return this.strings.extra['manual'] + ' ' + this.sharedPort;
  }

  private sharingRow(entry: string): string {
    const parts = entry.split('|');
    const prefix = parts[1] ? (this.strings.extra['client']) + '  ' + parts[1] + '  →  ' : '';
    return prefix + (this.strings.extra['host']) + '  ' + parts[0];
  }

  @Builder
  buildSharingInfo() {
    Column({ space: 6 }) {
      if (this.isRunning && this.sharedPort > 0) {
        Text((this.sharedMixed ? 'HTTP / SOCKS5' : 'HTTP') + `  ·  ${this.sharedPort}`)
          .fontSize(this.sz(13)).fontWeight(600).fontColor(this.palette.accent)
        ForEach(this.localAddresses, (entry: string) => {
          Text(this.sharingRow(entry)).fontSize(this.sz(13)).fontColor(this.palette.textPrimary)
        }, (entry: string) => entry + this.resolvedLocale)
        if (this.sharedAuth) {
          Text(this.strings.extra['auth'])
            .fontSize(this.sz(12)).fontColor(this.palette.textSecondary)
        }
      }
      Text(this.sharingHint()).fontSize(this.sz(12)).lineHeight(this.sz(18)).fontColor(this.palette.textSecondary)
    }
    .alignItems(HorizontalAlign.Start).width('93%').padding(12).borderRadius(12)
    .backgroundColor(this.palette.isDark ? '#50112238' : '#62FFFFFF')
    .margin({ bottom: 12 })
    .onAppear(() => this.startSharingInfo())
    .onDisAppear(() => this.stopSharingInfo())
  }

  private sz(base: number): number {
    return Math.round(base * this.fontScale);
  }

  private openSub(page: string): void {
    this.clearHover();
    if (page === 'access_control') {
      this.appCatalog = detectInstalledApps();
    }
    this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
      this.subPage = page;
    });
  }

  private isBundleSelected(bundleName: string): boolean {
    return this.netSettings.accessControlPackages.indexOf(bundleName) >= 0;
  }

  private toggleBundleSelection(bundleName: string): void {
    const next = this.netSettings.clone();
    const idx = next.accessControlPackages.indexOf(bundleName);
    if (idx >= 0) {
      next.accessControlPackages.splice(idx, 1);
    } else {
      next.accessControlPackages.push(bundleName);
    }
    this.onUpdateNetwork(next);
  }

  private addCustomBundle(pkgRaw: string): void {
    const pkg = pkgRaw.trim();
    if (pkg.length === 0) {
      return;
    }
    const next = this.netSettings.clone();
    let inCatalog = false;
    for (let i = 0; i < this.appCatalog.length; i++) {
      if (this.appCatalog[i].bundleName === pkg) {
        inCatalog = true;
        break;
      }
    }
    if (!inCatalog && next.customPackages.indexOf(pkg) < 0) {
      next.customPackages.push(pkg);
    }
    if (next.accessControlPackages.indexOf(pkg) < 0) {
      next.accessControlPackages.push(pkg);
    }
    this.onUpdateNetwork(next);
    this.newBundleInput = '';
  }

  private removeCustomBundle(pkg: string): void {
    const next = this.netSettings.clone();
    const cIdx = next.customPackages.indexOf(pkg);
    if (cIdx >= 0) {
      next.customPackages.splice(cIdx, 1);
    }
    const aIdx = next.accessControlPackages.indexOf(pkg);
    if (aIdx >= 0) {
      next.accessControlPackages.splice(aIdx, 1);
    }
    this.onUpdateNetwork(next);
  }

  private getAllCustomBundles(): string[] {
    const catalogBundles: Record<string, boolean> = {};
    for (let i = 0; i < this.appCatalog.length; i++) {
      catalogBundles[this.appCatalog[i].bundleName] = true;
    }
    const out: string[] = [];
    for (let i = 0; i < this.netSettings.customPackages.length; i++) {
      const pkg = this.netSettings.customPackages[i];
      if (!catalogBundles[pkg] && out.indexOf(pkg) < 0) {
        out.push(pkg);
      }
    }
    for (let i = 0; i < this.netSettings.accessControlPackages.length; i++) {
      const pkg = this.netSettings.accessControlPackages[i];
      if (!catalogBundles[pkg] && out.indexOf(pkg) < 0) {
        out.push(pkg);
      }
    }
    return out;
  }

  private getCustomBundles(): string[] {
    const allCustom = this.getAllCustomBundles();
    const q = this.appSearchQuery.trim().toLowerCase();
    const out: string[] = [];
    for (let i = 0; i < allCustom.length; i++) {
      const pkg = allCustom[i];
      if (this.appCategory === 'selected' && !this.isBundleSelected(pkg)) {
        continue;
      }
      if (q.length === 0 || pkg.toLowerCase().indexOf(q) >= 0) {
        out.push(pkg);
      }
    }
    return out;
  }

  private getFilteredCatalog(): AppCatalogItem[] {
    const q = this.appSearchQuery.trim().toLowerCase();
    const list: AppCatalogItem[] = [];
    for (let i = 0; i < this.appCatalog.length; i++) {
      const item = this.appCatalog[i];
      const selected = this.isBundleSelected(item.bundleName);
      if (this.appCategory === 'selected') {
        if (!selected) {
          continue;
        }
      } else if (this.appCategory === 'installed') {
        if (item.installed !== true && !selected) {
          continue;
        }
      } else if (this.appCategory !== 'all') {
        if (item.category !== this.appCategory || (item.installed !== true && !selected)) {
          continue;
        }
      }
      if (q.length > 0) {
        const matchName = item.name.toLowerCase().indexOf(q) >= 0 || item.enName.toLowerCase().indexOf(q) >= 0;
        const matchPkg = item.bundleName.toLowerCase().indexOf(q) >= 0;
        if (!matchName && !matchPkg) {
          continue;
        }
      }
      list.push(item);
    }
    list.sort((a: AppCatalogItem, b: AppCatalogItem): number => {
      const sa = this.isBundleSelected(a.bundleName) ? 0 : 1;
      const sb = this.isBundleSelected(b.bundleName) ? 0 : 1;
      if (sa !== sb) {
        return sa - sb;
      }
      const ia = a.installed === true ? 0 : 1;
      const ib = b.installed === true ? 0 : 1;
      if (ia !== ib) {
        return ia - ib;
      }
      return 0;
    });
    return list;
  }

  private goBack(): void {
    if (this.subPage === 'access_control') {
      this.openSub('network');
    } else if (this.subPage === 'language') {
      this.openSub('app');
    } else if (this.subPage.length > 0) {
      this.openSub('');
    }
  }

  private getHeaderTitle(): string {
    if (this.subPage === 'app') { return this.strings.extra['appearance']; }
    if (this.subPage === 'language') { return this.strings.language; }
    if (this.subPage === 'network') { return this.strings.settingsNetwork; }
    if (this.subPage === 'access_control') { return this.strings.accessControlPackages; }
    if (this.subPage === 'override') { return this.strings.settingsOverride; }
    if (this.subPage === 'meta') { return this.strings.settingsMeta; }
    if (this.subPage === 'geo') { return this.strings.settingsGeo; }
    if (this.subPage === 'help') { return this.strings.settingsHelp; }
    return this.strings.settingsTitle;
  }

  private getCategoryTabLabel(cat: AppCategory): string {
    if (cat === 'installed') { return this.strings.tabInstalled; }
    if (cat === 'selected') { return `${this.strings.tabSelected} (${this.netSettings.accessControlPackages.length})`; }
    if (cat === 'custom') { return `${this.strings.tabCustom} (${this.getAllCustomBundles().length})`; }
    if (cat === 'browser') { return this.strings.tabBrowsers; }
    if (cat === 'social') { return this.strings.tabSocial; }
    if (cat === 'media') { return this.strings.tabMedia; }
    if (cat === 'office') { return this.strings.tabOffice; }
    if (cat === 'life') { return this.strings.tabLife; }
    return this.strings.tabCatalog;
  }

  private getThemeLabel(): string {
    if (this.prefs.themeMode === 'light') { return this.strings.themeLight; }
    if (this.prefs.themeMode === 'dark') { return this.strings.themeDark; }
    return this.strings.themeSystem;
  }

  private getLangLabel(): string {
    return getShortLanguageLabel(this.prefs.languageMode, this.resolvedLocale, this.strings.langSystem);
  }

  private getFilteredLanguages(): LanguageOption[] {
    const q = this.langSearchQuery.trim().toLowerCase();
    if (q.length === 0) {
      return SUPPORTED_LANGUAGES;
    }
    const list: LanguageOption[] = [];
    for (let i = 0; i < SUPPORTED_LANGUAGES.length; i++) {
      const opt = SUPPORTED_LANGUAGES[i];
      const bi = getBilingualLanguageLabel(opt, this.resolvedLocale, this.strings.langSystem).toLowerCase();
      if (
        opt.code.toLowerCase().indexOf(q) >= 0 ||
        opt.nativeName.toLowerCase().indexOf(q) >= 0 ||
        opt.zhFallbackName.toLowerCase().indexOf(q) >= 0 ||
        opt.enFallbackName.toLowerCase().indexOf(q) >= 0 ||
        bi.indexOf(q) >= 0
      ) {
        list.push(opt);
      }
    }
    return list;
  }

  private getStackLabel(): string {
    if (this.netSettings.stackMode === 'mips') { return 'Mips'; }
    if (this.netSettings.stackMode === 'gvisor') { return 'gVisor'; }
    if (this.netSettings.stackMode === 'mixed') { return 'Mixed'; }
    return 'System';
  }

  private getAccessModeLabel(): string {
    if (this.netSettings.accessControlMode === 'acceptSelected') {
      return this.strings.accessAcceptSelected;
    }
    if (this.netSettings.accessControlMode === 'denySelected') {
      return this.strings.accessDenySelected;
    }
    return this.strings.accessAcceptAll;
  }

  private getTriStateLabel(val: string): string {
    if (val === 'true') { return this.strings.enabled; }
    if (val === 'false') { return this.strings.disabled; }
    return this.strings.dontModify;
  }

  private cycleTriState(val: string): string {
    if (val === 'default') { return 'true'; }
    if (val === 'true') { return 'false'; }
    return 'default';
  }

  private formatPortLabel(port: number): string {
    if (port < 0) { return this.strings.dontModify; }
    if (port === 0) { return this.strings.disabled; }
    return `${port}`;
  }

  private getFontStepIndex(): number {
    let best = 2;
    let bestDiff = 99;
    for (let i = 0; i < FONT_SCALE_STEPS.length; i++) {
      const diff = Math.abs(this.prefs.fontScale - FONT_SCALE_STEPS[i]);
      if (diff < bestDiff) {
        bestDiff = diff;
        best = i;
      }
    }
    return best;
  }

  private openTriStatePicker(field: string, title: string, current: string): void {
    this.selectDialogField = field;
    this.selectDialogTitle = title;
    this.selectDialogCurrent = current;
    this.selectDialogOptions = [
      ['default', this.strings.dontModify],
      ['true', this.strings.enabled],
      ['false', this.strings.disabled]
    ];
  }

  private optionLabel(value: string): string {
    switch (value) {
      case 'default': return this.strings.dontModify;
      case 'off': return this.strings.disabled;
      case 'info': return this.strings.extra['optInfo'];
      case 'warning': return this.strings.extra['optWarning'];
      case 'error': return this.strings.extra['optError'];
      case 'debug': return this.strings.extra['optDebug'];
      case 'silent': return this.strings.extra['optSilent'];
      case 'normal': return this.strings.extra['optNormal'];
      case 'blacklist': return this.strings.extra['optBlacklist'];
      case 'whitelist': return this.strings.extra['optWhitelist'];
      case 'strict': return this.strings.extra['optStrict'];
      case 'always': return this.strings.extra['optAlways'];
      case 'fake-ip': return this.strings.extra['optFakeIp'] + ' (fake-ip)';
      case 'redir-host': return this.strings.extra['optRedirHost'] + ' (redir-host)';
      default: return value;
    }
  }

  private openEnumPicker(field: string, title: string, current: string, values: string[]): void {
    this.selectDialogField = field;
    this.selectDialogTitle = title;
    this.selectDialogCurrent = current;
    this.selectDialogOptions = values.map((value: string): [string, string] => [value, this.optionLabel(value)]);
  }

  private notifyRestartIfNeeded(): void {
    if (this.isRunning) {
      showToast(this.getUIContext(), this.strings.applyRestartTip);
    }
  }

  private commitOptionSelection(val: string): void {
    const f = this.selectDialogField;
    this.selectDialogField = '';

    if (
      f === 'ov_ipv6' || f === 'ov_logLevel' ||
      f === 'ov_dnsEnable' || f === 'ov_dnsPreferH3' || f === 'ov_dnsIpv6' ||
      f === 'ov_dnsUseHosts' || f === 'ov_dnsEnhancedMode' || f === 'ov_fakeIpFilterMode' ||
      f === 'ov_dnsFallbackGeoip'
    ) {
      const next = this.overrideSettings.clone();
      if (f === 'ov_ipv6') { next.ipv6 = val; }
      else if (f === 'ov_logLevel') { next.logLevel = val; }
      else if (f === 'ov_dnsEnable') { next.dnsEnable = val; }
      else if (f === 'ov_dnsPreferH3') { next.dnsPreferH3 = val; }
      else if (f === 'ov_dnsIpv6') { next.dnsIpv6 = val; }
      else if (f === 'ov_dnsUseHosts') { next.dnsUseHosts = val; }
      else if (f === 'ov_dnsEnhancedMode') { next.dnsEnhancedMode = val; }
      else if (f === 'ov_fakeIpFilterMode') { next.fakeIpFilterMode = val; }
      else if (f === 'ov_dnsFallbackGeoip') { next.dnsFallbackGeoip = val; }
      this.onUpdateOverride(next);
      this.notifyRestartIfNeeded();
      return;
    }

    if (
      f === 'meta_unifiedDelay' || f === 'meta_geodataMode' || f === 'meta_tcpConcurrent' ||
      f === 'meta_findProcessMode' || f === 'meta_snifferEnable' ||
      f === 'meta_snifferHttpOverrideDest' || f === 'meta_snifferTlsOverrideDest' ||
      f === 'meta_snifferQuicOverrideDest' || f === 'meta_snifferForceDnsMapping' ||
      f === 'meta_snifferParsePureIp' || f === 'meta_snifferOverrideDest'
    ) {
      const next = this.metaSettings.clone();
      if (f === 'meta_unifiedDelay') { next.unifiedDelay = val; }
      else if (f === 'meta_geodataMode') { next.geodataMode = val; }
      else if (f === 'meta_tcpConcurrent') { next.tcpConcurrent = val; }
      else if (f === 'meta_findProcessMode') { next.findProcessMode = val; }
      else if (f === 'meta_snifferEnable') { next.snifferEnable = val; }
      else if (f === 'meta_snifferHttpOverrideDest') { next.snifferHttpOverrideDest = val; }
      else if (f === 'meta_snifferTlsOverrideDest') { next.snifferTlsOverrideDest = val; }
      else if (f === 'meta_snifferQuicOverrideDest') { next.snifferQuicOverrideDest = val; }
      else if (f === 'meta_snifferForceDnsMapping') { next.snifferForceDnsMapping = val; }
      else if (f === 'meta_snifferParsePureIp') { next.snifferParsePureIp = val; }
      else if (f === 'meta_snifferOverrideDest') { next.snifferOverrideDest = val; }
      this.onUpdateMeta(next);
      this.notifyRestartIfNeeded();
    }
  }

  private openFieldEditor(field: string, title: string, value: string, numeric: boolean): void {
    this.editDialogField = field;
    this.editDialogTitle = title;
    this.editDialogValue = value;
    this.editDialogNumeric = numeric;
  }

  private commitFieldEditor(): void {
    const f = this.editDialogField;
    const raw = this.editDialogValue.trim();
    this.editDialogField = '';

    if (
      f === 'httpPort' || f === 'socksPort' || f === 'mixedPort' ||
      f === 'redirectPort' || f === 'tproxyPort' || f === 'controllerPort'
    ) {
      const next = this.overrideSettings.clone();
      let val = -1;
      if (raw.length > 0) {
        const parsed = parseInt(raw, 10);
        if (Number.isFinite(parsed) && parsed >= 0 && parsed <= 65535) {
          val = parsed;
        }
      }
      if (f === 'httpPort') { next.httpPort = val; }
      else if (f === 'socksPort') { next.socksPort = val; }
      else if (f === 'mixedPort') { next.mixedPort = val; }
      else if (f === 'redirectPort') { next.redirectPort = val; }
      else if (f === 'tproxyPort') { next.tproxyPort = val; }
      else if (f === 'controllerPort' && val > 1024) { next.controllerPort = val; }
      this.onUpdateOverride(next);
      this.notifyRestartIfNeeded();
      return;
    }

    if (
      f === 'authentication' || f === 'bindAddress' || f === 'hosts' ||
      f === 'dnsListen' || f === 'dnsNameserver' || f === 'dnsFallback' ||
      f === 'dnsDefaultNameserver' || f === 'fakeIpFilter' ||
      f === 'dnsFallbackGeoipCode' || f === 'dnsFallbackDomain' || f === 'dnsFallbackIpcidr'
    ) {
      const next = this.overrideSettings.clone();
      if (f === 'authentication') { next.authentication = raw; }
      else if (f === 'bindAddress') { next.bindAddress = raw; }
      else if (f === 'hosts') { next.hosts = raw; }
      else if (f === 'dnsListen') { next.dnsListen = raw; }
      else if (f === 'dnsNameserver') { next.dnsNameserver = raw; }
      else if (f === 'dnsFallback') { next.dnsFallback = raw; }
      else if (f === 'dnsDefaultNameserver') { next.dnsDefaultNameserver = raw; }
      else if (f === 'fakeIpFilter') { next.fakeIpFilter = raw; }
      else if (f === 'dnsFallbackGeoipCode') { next.dnsFallbackGeoipCode = raw; }
      else if (f === 'dnsFallbackDomain') { next.dnsFallbackDomain = raw; }
      else if (f === 'dnsFallbackIpcidr') { next.dnsFallbackIpcidr = raw; }
      this.onUpdateOverride(next);
      this.notifyRestartIfNeeded();
      return;
    }

    if (
      f === 'snifferHttpPorts' || f === 'snifferTlsPorts' || f === 'snifferQuicPorts' ||
      f === 'snifferForceDomain' || f === 'snifferSkipDomain' ||
      f === 'snifferSkipSrcAddress' || f === 'snifferSkipDstAddress'
    ) {
      const next = this.metaSettings.clone();
      if (f === 'snifferHttpPorts') { next.snifferHttpPorts = raw; }
      else if (f === 'snifferTlsPorts') { next.snifferTlsPorts = raw; }
      else if (f === 'snifferQuicPorts') { next.snifferQuicPorts = raw; }
      else if (f === 'snifferForceDomain') { next.snifferForceDomain = raw; }
      else if (f === 'snifferSkipDomain') { next.snifferSkipDomain = raw; }
      else if (f === 'snifferSkipSrcAddress') { next.snifferSkipSrcAddress = raw; }
      else if (f === 'snifferSkipDstAddress') { next.snifferSkipDstAddress = raw; }
      this.onUpdateMeta(next);
      this.notifyRestartIfNeeded();
    }
  }

  @Builder
  buildNavRow(key: string, icon: ResourceStr, title: string, summary: string, action: () => void, showDot: boolean = false) {
    Row({ space: 12 }) {
      if (typeof icon === 'string') {
        Text(icon).fontSize(this.sz(17)).width(28).textAlign(TextAlign.Center)
      } else {
        Image(icon).width(28).height(28)
      }
      Column({ space: 2 }) {
        Text(title)
          .fontSize(this.sz(15))
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.textPrimary)
        if (summary.length > 0) {
          Text(summary)
            .fontSize(this.sz(12))
            .fontColor(this.palette.textMuted)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (showDot) {
        Column()
          .width(8)
          .height(8)
          .borderRadius(4)
          .backgroundColor(this.palette.danger)
      }

      Text('›')
        .fontSize(20)
        .fontColor(this.palette.textMuted)
    }
    .width('100%')
    .constraintSize({ minHeight: 56 })
    .padding({ left: 14, right: 14, top: 10, bottom: 10 })
    .backgroundColor(this.resolveBg(key, Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
    .borderRadius(15).hoverEffect(HoverEffect.None)
    .onHover((isHover: boolean) => {
      this.handleHover(key, isHover);
    })
    .onTouch((ev: TouchEvent) => {
      this.handleTouch(key, ev);
    })
    .onClick(() => {
      action();
    })
  }

  @Builder
  buildThemeMenu() {
    Column({ space: 2 }) {
      ForEach(['system', 'light', 'dark'], (m: string) => {
        Row() {
          Text(m === 'system' ? this.strings.themeSystem : (m === 'light' ? this.strings.themeLight : this.strings.themeDark))
            .fontSize(this.sz(14))
            .fontColor(this.palette.textPrimary)
            .layoutWeight(1)
          if (this.prefs.themeMode === m) {
            Text('✓').fontSize(this.sz(14)).fontWeight(FontWeight.Bold).fontColor(this.palette.accent)
          }
        }
        .width('100%')
        .height(40)
        .padding({ left: 12, right: 12 })
        .borderRadius(10)
        .backgroundColor(
          this.resolveBg(
            `menu_theme_${m}`,
            this.prefs.themeMode === m ? this.palette.bgChipActive : Color.Transparent,
            this.prefs.themeMode === m ? this.palette.bgChipActiveHover : this.palette.bgHover,
            this.palette.bgPressed
          )
        )
        .borderRadius(15).hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          this.handleHover(`menu_theme_${m}`, isHover);
        })
        .onTouch((ev: TouchEvent) => {
          this.handleTouch(`menu_theme_${m}`, ev);
        })
        .onClick(() => {
          this.sharedMenu = new MenuAnchor();
          this.clearHover();
          const next = this.prefs.clone();
          next.themeMode = m as ThemeMode;
          this.onUpdatePrefs(next);
        })
      }, (m: string) => m)
    }
    .width('100%')
    .padding(7)
    .backgroundColor(Color.Transparent)
    .borderRadius(14)
  }

  @Builder
  buildStackMenu() {
    Column({ space: 2 }) {
      ForEach(['mips', 'gvisor', 'mixed', 'system'], (s: string) => {
        Row() {
          Text(s === 'mips' ? 'Mips' : (s === 'gvisor' ? 'gVisor' : (s === 'mixed' ? 'Mixed' : 'System')))
            .fontSize(this.sz(14))
            .fontColor(this.palette.textPrimary)
            .layoutWeight(1)
          if (this.netSettings.stackMode === s) {
            Text('✓').fontSize(this.sz(14)).fontWeight(FontWeight.Bold).fontColor(this.palette.accent)
          }
        }
        .width('100%')
        .height(40)
        .padding({ left: 12, right: 12 })
        .borderRadius(10)
        .backgroundColor(
          this.resolveBg(
            `menu_stack_${s}`,
            this.netSettings.stackMode === s ? this.palette.bgChipActive : Color.Transparent,
            this.netSettings.stackMode === s ? this.palette.bgChipActiveHover : this.palette.bgHover,
            this.palette.bgPressed
          )
        )
        .borderRadius(15).hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          this.handleHover(`menu_stack_${s}`, isHover);
        })
        .onTouch((ev: TouchEvent) => {
          this.handleTouch(`menu_stack_${s}`, ev);
        })
        .onClick(() => {
          this.sharedMenu = new MenuAnchor();
          this.clearHover();
          const next = this.netSettings.clone();
          next.stackMode = s as TunStackMode;
          this.onUpdateNetwork(next);
        })
      }, (s: string) => s)
    }
    .width('100%')
    .padding(7)
    .backgroundColor(Color.Transparent)
    .borderRadius(14)
  }

  @Builder
  buildAccessModeMenu() {
    Column({ space: 2 }) {
      ForEach(['acceptAll', 'acceptSelected', 'denySelected'], (m: string) => {
        Row() {
          Text(m === 'acceptAll' ? this.strings.accessAcceptAll : (m === 'acceptSelected' ? this.strings.accessAcceptSelected : this.strings.accessDenySelected))
            .fontSize(this.sz(14))
            .fontColor(this.palette.textPrimary)
            .layoutWeight(1)
          if (this.netSettings.accessControlMode === m) {
            Text('✓').fontSize(this.sz(14)).fontWeight(FontWeight.Bold).fontColor(this.palette.accent)
          }
        }
        .width('100%')
        .height(40)
        .padding({ left: 12, right: 12 })
        .borderRadius(10)
        .backgroundColor(
          this.resolveBg(
            `menu_access_${m}`,
            this.netSettings.accessControlMode === m ? this.palette.bgChipActive : Color.Transparent,
            this.netSettings.accessControlMode === m ? this.palette.bgChipActiveHover : this.palette.bgHover,
            this.palette.bgPressed
          )
        )
        .borderRadius(15).hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          this.handleHover(`menu_access_${m}`, isHover);
        })
        .onTouch((ev: TouchEvent) => {
          this.handleTouch(`menu_access_${m}`, ev);
        })
        .onClick(() => {
          this.sharedMenu = new MenuAnchor();
          this.clearHover();
          const next = this.netSettings.clone();
          next.accessControlMode = m as AccessControlMode;
          this.onUpdateNetwork(next);
        })
      }, (m: string) => m)
    }
    .width('100%')
    .padding(7)
    .backgroundColor(Color.Transparent)
    .borderRadius(14)
  }

  @Builder
  buildMainSettings() {
    Column({ space: 18 }) {
      Column({ space: 7 }) {
        Text(this.strings.extra['general'])
          .fontSize(this.sz(12)).fontWeight(600).fontColor(this.palette.textSecondary).margin({ left: 12 })
        Column() {
          this.buildNavRow('nav_app', $r('app.media.ic_settings_app'), this.strings.extra['appearance'], `${this.getThemeLabel()} · ${this.getLangLabel()}`, () => {
            this.openSub('app');
          })
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 54, right: 14 })
          SettingSwitchRow({
            icon: $r('app.media.ic_settings_notice'),
            title: this.strings.showTrafficNotice,
            desc: this.strings.showTrafficNoticeDesc,
            isOn: this.prefs.showTrafficInNotice,
            isEnabled: true,
            fontScale: this.fontScale,
            palette: this.palette,
            onToggle: (v: boolean) => {
              const next = this.prefs.clone();
              next.showTrafficInNotice = v;
              this.onUpdatePrefs(next);
            }
          })
        }
        .width('100%')
        .borderRadius(21)
        .attributeModifier(new GlassSurface(this.palette))
        .clip(true)
      }.width('100%').alignItems(HorizontalAlign.Start)
      Column({ space: 7 }) {
        Text(this.strings.extra['sharing'])
          .fontSize(this.sz(12)).fontWeight(600).fontColor(this.palette.textSecondary).margin({ left: 12 })
        Column() {
          this.buildNavRow('nav_network', $r('app.media.ic_settings_network'), this.strings.settingsNetwork, `${this.getStackLabel()} · ${this.getAccessModeLabel()}`, () => {
            this.openSub('network');
          })
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 54, right: 14 })
          SettingSwitchRow({
            icon: $r('app.media.ic_settings_recovery'),
            title: this.strings.autoRestart,
            desc: this.strings.autoRestartDesc,
            isOn: this.prefs.autoRestart,
            isEnabled: true,
            fontScale: this.fontScale,
            palette: this.palette,
            onToggle: (v: boolean) => {
              const next = this.prefs.clone();
              next.autoRestart = v;
              this.onUpdatePrefs(next);
            }
          })
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 54, right: 14 })
          SettingSwitchRow({
            icon: $r('app.media.ic_settings_share'),
            title: this.strings.extra['lan'],
            desc: this.strings.extra['trust'],
            isOn: this.overrideSettings.allowLan === 'true',
            isEnabled: !this.isBusy,
            fontScale: this.fontScale,
            palette: this.palette,
            onToggle: (on: boolean) => {
              const next = this.overrideSettings.clone();
              next.allowLan = on ? 'true' : 'false';
              if (on && next.mixedPort <= 0) { next.mixedPort = 7890; }
              this.onUpdateOverride(next);
            }
          })
          if (this.overrideSettings.allowLan === 'true') {
            this.buildSharingInfo()
          }
        }
        .width('100%')
        .borderRadius(21)
        .attributeModifier(new GlassSurface(this.palette))
        .clip(true)
      }.width('100%').alignItems(HorizontalAlign.Start)
      Column({ space: 7 }) {
        Text(this.strings.extra['rules'])
          .fontSize(this.sz(12)).fontWeight(600).fontColor(this.palette.textSecondary).margin({ left: 12 })
        Column() {
          this.buildNavRow('nav_override', $r('app.media.ic_settings_override'), this.strings.settingsOverride, `${this.strings.mixedPort} · ${this.formatPortLabel(this.overrideSettings.mixedPort)}`, () => {
            this.openSub('override');
          })
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 54, right: 14 })
          this.buildNavRow('nav_meta', $r('app.media.ic_settings_meta'), this.strings.settingsMeta, [this.strings.snifferEnable, this.strings.tcpConcurrent, this.strings.unifiedDelay].join(' · '), () => {
            this.openSub('meta');
          })
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 54, right: 14 })
          this.buildNavRow('nav_geo', $r('app.media.ic_settings_geo'), this.strings.settingsGeo, 'GeoIP / GeoSite / ASN', () => {
            this.openSub('geo');
          })
        }
        .width('100%')
        .borderRadius(21)
        .attributeModifier(new GlassSurface(this.palette))
        .clip(true)
      }.width('100%').alignItems(HorizontalAlign.Start)
      Column({ space: 7 }) {
        Text(this.strings.extra['about'])
          .fontSize(this.sz(12)).fontWeight(600).fontColor(this.palette.textSecondary).margin({ left: 12 })
        Column() {
          this.buildNavRow(
            'nav_help',
            $r('app.media.ic_settings_help'),
            this.strings.settingsHelp,
            this.latestVersionFound.length > 0
              ? `${this.coreVersion} · v${APP_VERSION_NAME} (${this.strings.newVersionFoundLabel} v${this.latestVersionFound})`
              : `${this.coreVersion} · v${APP_VERSION_NAME}`,
            () => {
              this.openSub('help');
            },
            this.latestVersionFound.length > 0
          )
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 54, right: 14 })
          this.buildNavRow('feedback', $r('app.media.ic_settings_feedback'), this.strings.extra['feedback'],
            'xyxkgjx@foxmail.com', () => {
              copyToClipboard('xyxkgjx@foxmail.com', this.getUIContext(),
                this.strings.extra['copied']);
            })
        }
        .width('100%')
        .borderRadius(21)
        .attributeModifier(new GlassSurface(this.palette))
        .clip(true)
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  buildAppSubPage() {
    Column({ space: 14 }) {
      Column() {
        Row({ space: 12 }) {
          Text(this.strings.appearance).fontSize(this.sz(15)).fontWeight(FontWeight.Medium).fontColor(this.palette.textPrimary).layoutWeight(1)
          Text(this.getThemeLabel()).fontSize(this.sz(13.5)).fontColor(this.palette.accent)
          Text('▾').fontSize(14).fontColor(this.palette.textMuted)
        }
        .width('100%').constraintSize({ minHeight: 54 }).padding({ left: 16, right: 16 })
        .backgroundColor(this.resolveBg('row_theme', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
        .borderRadius(15).hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          this.handleHover('row_theme', isHover);
        })
        .onTouch((ev: TouchEvent) => {
          this.handleTouch('row_theme', ev);
        })
        .onMouse((ev: MouseEvent) => {
          if (ev.button === MouseButton.Right && ev.action === MouseAction.Press) {
            ev.stopPropagation();
            this.sharedMenu = MenuAnchor.at('theme', ev.windowX, ev.windowY);
          }
        })
        .gesture(LongPressGesture({ duration: 480 }).onAction((ev: GestureEvent) => {
          const finger = ev.fingerList[0];
          if (finger) {
            this.sharedMenu = MenuAnchor.at('theme', finger.globalX, finger.globalY);
          }
        }))
        .onClick((event: ClickEvent) => {
          this.clearHover();
          this.sharedMenu = new MenuAnchor('theme', event);
        })

        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })

        SettingValueRow({
          title: this.strings.language,
          value: this.getLangLabel(),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.langSearchQuery = '';
            this.openSub('language');
          }
        })
      }
      .width('100%')
      .borderRadius(18)
      .clip(true)
      .attributeModifier(new GlassSurface(this.palette))

      Column({ space: 10 }) {
        Row() {
          Text(this.strings.fontSize).fontSize(this.sz(15)).fontWeight(FontWeight.Medium).fontColor(this.palette.textPrimary)
          Blank()
          Text(`${Math.round(this.prefs.fontScale * 100)}%`)
            .fontSize(this.sz(13.5))
            .fontWeight(600)
            .fontColor(this.palette.accent)
        }
        .width('100%')

        Slider({
          value: this.getFontStepIndex(),
          min: 0,
          max: FONT_SCALE_STEPS.length - 1,
          step: 1,
          style: SliderStyle.OutSet
        })
          .selectedColor(this.palette.accent)
          .trackColor(this.palette.bgInput)
          .showSteps(true)
          .onChange((val: number) => {
            const idx = Math.max(0, Math.min(FONT_SCALE_STEPS.length - 1, Math.round(val)));
            const next = this.prefs.clone();
            next.fontScale = FONT_SCALE_STEPS[idx];
            this.onUpdatePrefs(next);
          })
      }
      .width('100%')
      .padding(16)
      .borderRadius(18)
      .attributeModifier(new GlassSurface(this.palette))

      Column() {
        SettingSwitchRow({
          title: this.strings.extra['gradient'],
          desc: this.strings.extra['soft'],
          isOn: this.prefs.colorfulBackground,
          fontScale: this.fontScale,
          palette: this.palette,
          onToggle: (v: boolean) => {
            const next = this.prefs.clone();
            next.colorfulBackground = v;
            this.onUpdatePrefs(next);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingSwitchRow({
          title: this.strings.extra['glass'],
          desc: this.strings.extra['shine'],
          isOn: this.prefs.liquidGlass,
          fontScale: this.fontScale,
          palette: this.palette,
          onToggle: (v: boolean) => {
            const next = this.prefs.clone();
            next.liquidGlass = v;
            this.onUpdatePrefs(next);
          }
        })
        if (this.prefs.liquidGlass) {
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
          Column({ space: 8 }) {
            Row() {
              Text(this.strings.extra['alpha'])
                .fontSize(this.sz(15)).fontColor(this.palette.textPrimary)
              Blank()
              Text(`${this.prefs.transparency}%`).fontSize(this.sz(14)).fontWeight(600).fontColor(this.palette.accent)
              Button(this.strings.extra['reset'], { type: ButtonType.Capsule })
                .fontSize(this.sz(12)).fontColor(this.palette.accent).fontWeight(500)
                .height(32).padding({ left: 12, right: 12 }).margin({ left: 12 })
                .backgroundColor(this.palette.bgChipActive)
                .enabled(this.prefs.transparency !== DEFAULT_TRANSPARENCY)
                .onClick(() => {
                  const next = this.prefs.clone();
                  next.transparency = DEFAULT_TRANSPARENCY;
                  this.onUpdatePrefs(next);
                })
            }.width('100%')
            Slider({ value: this.prefs.transparency, min: 0, max: 100, step: 5 })
              .selectedColor(this.palette.accent).trackColor(this.palette.divider)
              .onChange((value: number) => {
                if (value === this.prefs.transparency) { return; }
                const next = this.prefs.clone();
                next.transparency = value;
                this.onUpdatePrefs(next);
              })
            Text(this.strings.extra['contrast'])
              .fontSize(this.sz(12)).fontColor(this.palette.textSecondary)
          }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
        }
      }
      .width('100%')
      .borderRadius(18)
      .attributeModifier(new GlassSurface(this.palette))
    }
  }

  @Builder
  buildLanguageSubPage() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Text('🔍')
          .fontSize(this.sz(14))
        TextInput({
          placeholder: this.strings.searchLanguagePlaceholder,
          text: this.langSearchQuery
        })
          .layoutWeight(1)
          .height(38)
          .fontSize(this.sz(14))
          .fontColor(this.palette.textPrimary)
          .backgroundColor('transparent')
          .onChange((val: string) => {
            this.langSearchQuery = val;
          })
        if (this.langSearchQuery.length > 0) {
          Text('✕')
            .fontSize(this.sz(13))
            .fontColor(this.palette.textMuted)
            .padding(6)
            .borderRadius(8)
            .backgroundColor(this.resolveBg('lang_clear', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
            .borderRadius(15).hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              this.handleHover('lang_clear', isHover);
            })
            .onTouch((ev: TouchEvent) => {
              this.handleTouch('lang_clear', ev);
            })
            .onClick(() => {
              this.langSearchQuery = '';
            })
        }
      }
      .width('100%')
      .height(42)
      .padding({ left: 12, right: 10 })
      .backgroundColor(this.palette.bgCard)
      .borderRadius(12)
      .border({ width: 1, color: this.palette.border })

      Column() {
        ForEach(this.getFilteredLanguages(), (opt: LanguageOption, idx: number) => {
          if (idx > 0) {
            Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
          }
          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text(getBilingualLanguageLabel(opt, this.resolvedLocale, this.strings.langSystem))
                .fontSize(this.sz(14.5))
                .fontWeight(this.prefs.languageMode === opt.code ? 600 : FontWeight.Normal)
                .fontColor(this.prefs.languageMode === opt.code ? this.palette.accent : this.palette.textPrimary)
              if (opt.code !== 'system') {
                Text(opt.code)
                  .fontSize(this.sz(11))
                  .fontColor(this.palette.textMuted)
              }
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            if (this.prefs.languageMode === opt.code) {
              Text('✓')
                .fontSize(this.sz(15))
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.accent)
            }
          }
          .width('100%')
          .constraintSize({ minHeight: 50 })
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
          .backgroundColor(
            this.resolveBg(
              `lang_${opt.code}`,
              this.prefs.languageMode === opt.code ? this.palette.bgChipActive : Color.Transparent,
              this.prefs.languageMode === opt.code ? this.palette.bgChipActiveHover : this.palette.bgHover,
              this.palette.bgPressed
            )
          )
          .borderRadius(15).hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            this.handleHover(`lang_${opt.code}`, isHover);
          })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch(`lang_${opt.code}`, ev);
          })
          .onClick(() => {
            this.clearHover();
            const next = this.prefs.clone();
            next.languageMode = opt.code as LanguageMode;
            this.onUpdatePrefs(next);
          })
        }, (opt: LanguageOption) => `${opt.code}_${this.prefs.languageMode === opt.code}_${this.resolvedLocale}`)
      }
      .width('100%')
      .backgroundColor(this.palette.bgCard)
      .borderRadius(16)
      .clip(true)
      .border({ width: 1, color: this.palette.border })
    }
  }

  @Builder
  buildNetworkSubPage() {
    Column({ space: 14 }) {
      if (this.isRunning) {
        Row({ space: 10 }) {
          Text('⚠').fontSize(this.sz(16)).fontColor(this.palette.warning)
          Text(this.strings.optionsUnavailableRunning)
            .fontSize(this.sz(13))
            .fontColor(this.palette.warning)
            .layoutWeight(1)
        }
        .width('100%')
        .padding(14)
        .borderRadius(14)
        .backgroundColor(this.palette.bgWarningSoft)
      }

      Column() {
        SettingSwitchRow({
          title: this.strings.routeSystemTraffic,
          desc: this.strings.routeSystemTrafficDesc,
          isOn: this.netSettings.routeSystemTraffic,
          isEnabled: !this.isRunning,
          fontScale: this.fontScale,
          palette: this.palette,
          onToggle: (v: boolean) => {
            const next = this.netSettings.clone();
            next.routeSystemTraffic = v;
            this.onUpdateNetwork(next);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingSwitchRow({
          title: this.strings.bypassPrivateNet,
          desc: this.strings.bypassPrivateNetDesc,
          isOn: this.netSettings.bypassPrivateNetwork,
          isEnabled: !this.isRunning,
          fontScale: this.fontScale,
          palette: this.palette,
          onToggle: (v: boolean) => {
            const next = this.netSettings.clone();
            next.bypassPrivateNetwork = v;
            this.onUpdateNetwork(next);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingSwitchRow({
          title: this.strings.dnsHijack,
          desc: this.strings.dnsHijackDesc,
          isOn: this.netSettings.dnsHijacking,
          isEnabled: !this.isRunning,
          fontScale: this.fontScale,
          palette: this.palette,
          onToggle: (v: boolean) => {
            const next = this.netSettings.clone();
            next.dnsHijacking = v;
            this.onUpdateNetwork(next);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingSwitchRow({
          title: this.strings.allowBypass,
          desc: this.strings.allowBypassDesc,
          isOn: this.netSettings.allowBypass,
          isEnabled: !this.isRunning,
          fontScale: this.fontScale,
          palette: this.palette,
          onToggle: (v: boolean) => {
            const next = this.netSettings.clone();
            next.allowBypass = v;
            this.onUpdateNetwork(next);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingSwitchRow({
          title: this.strings.allowIpv6,
          desc: this.strings.allowIpv6Desc,
          isOn: this.netSettings.allowIpv6,
          isEnabled: !this.isRunning,
          fontScale: this.fontScale,
          palette: this.palette,
          onToggle: (v: boolean) => {
            const next = this.netSettings.clone();
            next.allowIpv6 = v;
            this.onUpdateNetwork(next);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingSwitchRow({
          title: this.strings.systemProxy,
          desc: this.strings.systemProxyDesc,
          isOn: this.netSettings.systemProxy,
          isEnabled: !this.isRunning,
          fontScale: this.fontScale,
          palette: this.palette,
          onToggle: (v: boolean) => {
            const next = this.netSettings.clone();
            next.systemProxy = v;
            this.onUpdateNetwork(next);
          }
        })
      }
      .width('100%')
      .borderRadius(18)
      .attributeModifier(new GlassSurface(this.palette))

      Column() {
        Row({ space: 12 }) {
          Text(this.strings.stackMode)
            .fontSize(this.sz(15))
            .fontWeight(FontWeight.Medium)
            .fontColor(!this.isRunning ? this.palette.textPrimary : this.palette.textMuted)
            .layoutWeight(1)
          Text(this.getStackLabel()).fontSize(this.sz(13.5)).fontColor(!this.isRunning ? this.palette.accent : this.palette.textMuted)
          Text('▾').fontSize(14).fontColor(this.palette.textMuted)
        }
        .width('100%').constraintSize({ minHeight: 54 }).padding({ left: 16, right: 16 })
        .backgroundColor(this.resolveBg('row_stack', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
        .enabled(!this.isRunning)
        .borderRadius(15).hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          if (!this.isRunning) {
            this.handleHover('row_stack', isHover);
          }
        })
        .onTouch((ev: TouchEvent) => {
          if (!this.isRunning) {
            this.handleTouch('row_stack', ev);
          }
        })
        .onMouse((ev: MouseEvent) => {
          if (ev.button === MouseButton.Right && ev.action === MouseAction.Press) {
            ev.stopPropagation();
            this.sharedMenu = MenuAnchor.at('stack', ev.windowX, ev.windowY);
          }
        })
        .gesture(LongPressGesture({ duration: 480 }).onAction((ev: GestureEvent) => {
          const finger = ev.fingerList[0];
          if (finger) {
            this.sharedMenu = MenuAnchor.at('stack', finger.globalX, finger.globalY);
          }
        }))
        .onClick((event: ClickEvent) => {
          this.clearHover();
          this.sharedMenu = new MenuAnchor('stack', event);
        })

        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })

        Row({ space: 12 }) {
          Text(this.strings.accessControlMode)
            .fontSize(this.sz(15))
            .fontWeight(FontWeight.Medium)
            .fontColor(!this.isRunning ? this.palette.textPrimary : this.palette.textMuted)
            .layoutWeight(1)
          Text(this.getAccessModeLabel()).fontSize(this.sz(13.5)).fontColor(!this.isRunning ? this.palette.accent : this.palette.textMuted)
          Text('▾').fontSize(14).fontColor(this.palette.textMuted)
        }
        .width('100%').constraintSize({ minHeight: 54 }).padding({ left: 16, right: 16 })
        .backgroundColor(this.resolveBg('row_access_mode', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
        .enabled(!this.isRunning)
        .borderRadius(15).hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          if (!this.isRunning) {
            this.handleHover('row_access_mode', isHover);
          }
        })
        .onTouch((ev: TouchEvent) => {
          if (!this.isRunning) {
            this.handleTouch('row_access_mode', ev);
          }
        })
        .onMouse((ev: MouseEvent) => {
          if (ev.button === MouseButton.Right && ev.action === MouseAction.Press) {
            ev.stopPropagation();
            this.sharedMenu = MenuAnchor.at('access', ev.windowX, ev.windowY);
          }
        })
        .gesture(LongPressGesture({ duration: 480 }).onAction((ev: GestureEvent) => {
          const finger = ev.fingerList[0];
          if (finger) {
            this.sharedMenu = MenuAnchor.at('access', finger.globalX, finger.globalY);
          }
        }))
        .onClick((event: ClickEvent) => {
          this.clearHover();
          this.sharedMenu = new MenuAnchor('access', event);
        })

        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })

        SettingValueRow({
          title: this.strings.accessControlPackages,
          value: `${this.netSettings.accessControlPackages.length}`,
          isEnabled: !this.isRunning,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openSub('access_control');
          }
        })
      }
      .width('100%')
      .borderRadius(18)
      .clip(true)
      .attributeModifier(new GlassSurface(this.palette))
    }
  }

  @Builder
  buildAccessControlSubPage() {
    Column({ space: 12 }) {
      Text(this.strings.accessControlPackagesDesc)
        .fontSize(this.sz(13))
        .fontColor(this.palette.textMuted)
        .alignSelf(ItemAlign.Start)

      Row({ space: 8 }) {
        Text('🔍')
          .fontSize(this.sz(14))
        TextInput({
          placeholder: this.strings.searchAppPlaceholder,
          text: this.appSearchQuery
        })
          .layoutWeight(1)
          .height(38)
          .fontSize(this.sz(14))
          .fontColor(this.palette.textPrimary)
          .backgroundColor('transparent')
          .onChange((val: string) => {
            this.appSearchQuery = val;
          })
        if (this.appSearchQuery.length > 0) {
          Text('✕')
            .fontSize(this.sz(13))
            .fontColor(this.palette.textMuted)
            .padding(6)
            .borderRadius(8)
            .backgroundColor(this.resolveBg('app_clear', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
            .borderRadius(15).hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              this.handleHover('app_clear', isHover);
            })
            .onTouch((ev: TouchEvent) => {
              this.handleTouch('app_clear', ev);
            })
            .onClick(() => {
              this.appSearchQuery = '';
            })
        }
      }
      .width('100%')
      .height(42)
      .padding({ left: 12, right: 10 })
      .backgroundColor(this.palette.bgCard)
      .borderRadius(12)
      .border({ width: 1, color: this.palette.border })

      Row({ space: 8 }) {
        TextInput({ placeholder: this.strings.addBundlePlaceholder, text: this.newBundleInput })
          .layoutWeight(1)
          .height(42)
          .fontSize(this.sz(14))
          .fontColor(this.palette.textPrimary)
          .backgroundColor(this.palette.bgCard)
          .borderRadius(12)
          .border({ width: 1, color: this.palette.border })
          .padding({ left: 12, right: 12 })
          .onChange((val: string) => {
            this.newBundleInput = val;
          })

        Button(this.strings.addText)
          .height(42)
          .fontSize(this.sz(13.5))
          .fontColor('#FFFFFF')
          .backgroundColor(this.resolveBg('app_add', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed))
          .borderRadius(12)
          .stateEffect(false)
          .borderRadius(15).hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            this.handleHover('app_add', isHover);
          })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('app_add', ev);
          })
          .onClick(() => {
            this.addCustomBundle(this.newBundleInput);
          })
      }
      .width('100%')

      Scroll() {
        Row({ space: 8 }) {
          ForEach(APP_CATEGORY_LIST, (cat: AppCategory) => {
            Text(this.getCategoryTabLabel(cat))
              .fontSize(this.sz(12.5))
              .fontWeight(this.appCategory === cat ? 600 : FontWeight.Normal)
              .fontColor(this.appCategory === cat ? '#FFFFFF' : this.palette.textSecondary)
              .padding({ left: 12, right: 12, top: 7, bottom: 7 })
              .borderRadius(14)
              .backgroundColor(
                this.resolveBg(
                  `cat_${cat}`,
                  this.appCategory === cat ? this.palette.accent : this.palette.bgCard,
                  this.appCategory === cat ? this.palette.bgAccentHover : this.palette.bgHover,
                  this.appCategory === cat ? this.palette.bgAccentPressed : this.palette.bgPressed
                )
              )
              .border({
                width: 1,
                color: this.appCategory === cat
                  ? this.palette.accent
                  : (this.hoveredKey === `cat_${cat}` ? this.palette.borderHover : this.palette.border)
              })
              .borderRadius(15).hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                this.handleHover(`cat_${cat}`, isHover);
              })
              .onTouch((ev: TouchEvent) => {
                this.handleTouch(`cat_${cat}`, ev);
              })
              .onClick(() => {
                this.clearHover();
                this.appCategory = cat;
              })
          }, (cat: AppCategory) => `${cat}_${this.netSettings.accessControlPackages.length}_${this.netSettings.customPackages.length}_${this.resolvedLocale}`)
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')

      if (this.getCustomBundles().length > 0 && (this.appCategory === 'custom' || this.appCategory === 'all' || this.appCategory === 'selected' || this.appCategory === 'installed')) {
        Column() {
          ForEach(this.getCustomBundles(), (pkg: string, idx: number) => {
            if (idx > 0) {
              Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 14, right: 14 })
            }
            Row({ space: 10 }) {
              Row() {
                Image(inferAppVisual(pkg).icon)
                  .width(20)
                  .height(20)
                  .fillColor('#FFFFFF')
              }
              .width(36)
              .height(36)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(inferAppVisual(pkg).color)
              .borderRadius(10)

              Column({ space: 2 }) {
                Text(this.strings.customAppLabel)
                  .fontSize(this.sz(14))
                  .fontWeight(600)
                  .fontColor(this.palette.textPrimary)
                Text(pkg)
                  .fontSize(this.sz(11.5))
                  .fontColor(this.palette.textMuted)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text('✕')
                .width(28)
                .height(28)
                .textAlign(TextAlign.Center)
                .fontSize(this.sz(12))
                .fontColor(this.palette.textMuted)
                .borderRadius(8)
                .backgroundColor(
                  this.resolveBg(`custom_del_${pkg}`, Color.Transparent, this.palette.bgHover, this.palette.bgPressed)
                )
                .borderRadius(15).hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover(`custom_del_${pkg}`, isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  ev.stopPropagation();
                  this.handleTouch(`custom_del_${pkg}`, ev);
                })
                .onClick(() => {
                  this.clearHover();
                  this.removeCustomBundle(pkg);
                })

              Text(this.isBundleSelected(pkg) ? '✓' : '')
                .width(26)
                .height(26)
                .textAlign(TextAlign.Center)
                .fontSize(this.sz(13.5))
                .fontWeight(FontWeight.Bold)
                .fontColor(this.isBundleSelected(pkg) ? '#FFFFFF' : 'transparent')
                .backgroundColor(this.isBundleSelected(pkg) ? this.palette.accent : this.palette.bgElevated)
                .border({
                  width: 1,
                  color: this.isBundleSelected(pkg) ? this.palette.accent : this.palette.border
                })
                .borderRadius(8)
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .backgroundColor(
              this.resolveBg(`custom_row_${pkg}`, Color.Transparent, this.palette.bgHover, this.palette.bgPressed)
            )
            .borderRadius(15).hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              this.handleHover(`custom_row_${pkg}`, isHover);
            })
            .onTouch((ev: TouchEvent) => {
              this.handleTouch(`custom_row_${pkg}`, ev);
            })
            .onClick(() => {
              this.clearHover();
              this.toggleBundleSelection(pkg);
            })
          }, (pkg: string) => `${pkg}_${this.isBundleSelected(pkg)}`)
        }
        .width('100%')
        .backgroundColor(this.palette.bgCard)
        .borderRadius(16)
        .clip(true)
        .border({ width: 1, color: this.palette.border })
      } else if (this.appCategory === 'custom') {
        Column() {
          Text(this.strings.emptyCustomAppsHint)
            .fontSize(this.sz(13))
            .fontColor(this.palette.textMuted)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 28, bottom: 28 })
        .backgroundColor(this.palette.bgCard)
        .borderRadius(16)
        .border({ width: 1, color: this.palette.border })
      }

      if (this.appCategory !== 'custom') {
        Column() {
          ForEach(this.getFilteredCatalog(), (item: AppCatalogItem, idx: number) => {
            if (idx > 0) {
              Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 58, right: 14 })
            }
            Row({ space: 12 }) {
              if (item.brandIcon !== undefined) {
                Image(item.brandIcon)
                  .width(36)
                  .height(36)
                  .borderRadius(9)
                  .clip(true)
                  .objectFit(ImageFit.Cover)
                  .border({ width: 0.5, color: this.palette.border })
              } else {
                Row() {
                  Image(inferAppVisual(item.bundleName, item.category).icon)
                    .width(20)
                    .height(20)
                    .fillColor('#FFFFFF')
                }
                .width(36)
                .height(36)
                .justifyContent(FlexAlign.Center)
                .backgroundColor(inferAppVisual(item.bundleName, item.category).color)
                .borderRadius(10)
              }

              Column({ space: 3 }) {
                Row({ space: 6 }) {
                  Text(this.resolvedLocale.indexOf('zh') === 0 ? item.name : item.enName)
                    .fontSize(this.sz(14.5))
                    .fontWeight(600)
                    .fontColor(this.palette.textPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  if (item.isAndroidContainer === true && item.probed !== true) {
                    Text(this.strings.containerTag)
                      .fontSize(this.sz(10.5))
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.accent)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .borderRadius(6)
                      .backgroundColor(this.palette.bgChipActive)
                  } else if (item.installed === true) {
                    Text(this.strings.installedTag)
                      .fontSize(this.sz(10.5))
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.success)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .borderRadius(6)
                      .backgroundColor(this.palette.bgSuccessSoft)
                  }
                }
                Text(item.bundleName)
                  .fontSize(this.sz(11.5))
                  .fontColor(this.palette.textMuted)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text(this.isBundleSelected(item.bundleName) ? '✓' : '')
                .width(26)
                .height(26)
                .textAlign(TextAlign.Center)
                .fontSize(this.sz(13.5))
                .fontWeight(FontWeight.Bold)
                .fontColor(this.isBundleSelected(item.bundleName) ? '#FFFFFF' : 'transparent')
                .backgroundColor(this.isBundleSelected(item.bundleName) ? this.palette.accent : this.palette.bgElevated)
                .border({
                  width: 1,
                  color: this.isBundleSelected(item.bundleName) ? this.palette.accent : this.palette.border
                })
                .borderRadius(8)
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .backgroundColor(
              this.resolveBg(`app_row_${item.bundleName}`, Color.Transparent, this.palette.bgHover, this.palette.bgPressed)
            )
            .borderRadius(15).hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              this.handleHover(`app_row_${item.bundleName}`, isHover);
            })
            .onTouch((ev: TouchEvent) => {
              this.handleTouch(`app_row_${item.bundleName}`, ev);
            })
            .onClick(() => {
              this.clearHover();
              this.toggleBundleSelection(item.bundleName);
            })
          }, (item: AppCatalogItem) => `${item.bundleName}_${this.isBundleSelected(item.bundleName)}_${item.installed === true}`)
        }
        .width('100%')
        .backgroundColor(this.palette.bgCard)
        .borderRadius(16)
        .clip(true)
        .border({ width: 1, color: this.palette.border })
      }

      Text(this.strings.accessControlNote)
        .fontSize(this.sz(11.5))
        .fontColor(this.palette.textMuted)
        .padding({ top: 4 })
    }
  }

  @Builder
  buildOverrideSubPage() {
    Column({ space: 14 }) {
      Text(this.strings.overrideGeneralSection)
        .fontSize(this.sz(12.5))
        .fontColor(this.palette.textMuted)
        .alignSelf(ItemAlign.Start)
        .padding({ left: 8 })

      Column() {
        SettingValueRow({
          title: this.strings.mixedPort,
          value: this.formatPortLabel(this.overrideSettings.mixedPort),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('mixedPort', this.strings.mixedPort, this.overrideSettings.mixedPort >= 0 ? `${this.overrideSettings.mixedPort}` : '', true);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.httpPort,
          value: this.formatPortLabel(this.overrideSettings.httpPort),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('httpPort', this.strings.httpPort, this.overrideSettings.httpPort >= 0 ? `${this.overrideSettings.httpPort}` : '', true);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.socksPort,
          value: this.formatPortLabel(this.overrideSettings.socksPort),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('socksPort', this.strings.socksPort, this.overrideSettings.socksPort >= 0 ? `${this.overrideSettings.socksPort}` : '', true);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.redirectPort,
          value: this.formatPortLabel(this.overrideSettings.redirectPort),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('redirectPort', this.strings.redirectPort, this.overrideSettings.redirectPort >= 0 ? `${this.overrideSettings.redirectPort}` : '', true);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.tproxyPort,
          value: this.formatPortLabel(this.overrideSettings.tproxyPort),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('tproxyPort', this.strings.tproxyPort, this.overrideSettings.tproxyPort >= 0 ? `${this.overrideSettings.tproxyPort}` : '', true);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.controllerPort,
          value: `${this.overrideSettings.controllerPort}`,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('controllerPort', this.strings.controllerPort, `${this.overrideSettings.controllerPort}`, true);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.authenticationLabel,
          value: this.overrideSettings.authentication.length > 0 ? this.overrideSettings.authentication : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('authentication', this.strings.authenticationLabel, this.overrideSettings.authentication, false);
          }
        })
      }
      .width('100%')
      .borderRadius(18)
      .clip(true)
      .attributeModifier(new GlassSurface(this.palette))

      Column() {
        SettingValueRow({
          title: this.strings.ipv6Label,
          value: this.getTriStateLabel(this.overrideSettings.ipv6),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('ov_ipv6', this.strings.ipv6Label, this.overrideSettings.ipv6);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.bindAddress,
          value: this.overrideSettings.bindAddress.length > 0 ? this.overrideSettings.bindAddress : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('bindAddress', this.strings.bindAddress, this.overrideSettings.bindAddress, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.logLevel,
          value: this.optionLabel(this.overrideSettings.logLevel),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openEnumPicker('ov_logLevel', this.strings.logLevel, this.overrideSettings.logLevel, ['default', 'info', 'warning', 'error', 'debug', 'silent']);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.hostsLabel,
          value: this.overrideSettings.hosts.length > 0 ? this.overrideSettings.hosts : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('hosts', this.strings.hostsLabel, this.overrideSettings.hosts, false);
          }
        })
      }
      .width('100%')
      .borderRadius(18)
      .clip(true)
      .attributeModifier(new GlassSurface(this.palette))

      Text(this.strings.dnsOverrideSection)
        .fontSize(this.sz(12.5))
        .fontColor(this.palette.textMuted)
        .alignSelf(ItemAlign.Start)
        .padding({ left: 8 })

      Column() {
        SettingValueRow({
          title: this.strings.dnsEnable,
          value: this.getTriStateLabel(this.overrideSettings.dnsEnable),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('ov_dnsEnable', this.strings.dnsEnable, this.overrideSettings.dnsEnable);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsPreferH3,
          value: this.getTriStateLabel(this.overrideSettings.dnsPreferH3),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('ov_dnsPreferH3', this.strings.dnsPreferH3, this.overrideSettings.dnsPreferH3);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsListen,
          value: this.overrideSettings.dnsListen.length > 0 ? this.overrideSettings.dnsListen : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('dnsListen', this.strings.dnsListen, this.overrideSettings.dnsListen, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingSwitchRow({
          title: this.strings.appendSystemDns,
          desc: '',
          isOn: this.overrideSettings.appendSystemDns,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onToggle: (v: boolean) => {
            const next = this.overrideSettings.clone();
            next.appendSystemDns = v;
            this.onUpdateOverride(next);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsIpv6Label,
          value: this.getTriStateLabel(this.overrideSettings.dnsIpv6),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('ov_dnsIpv6', this.strings.dnsIpv6Label, this.overrideSettings.dnsIpv6);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsUseHosts,
          value: this.getTriStateLabel(this.overrideSettings.dnsUseHosts),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('ov_dnsUseHosts', this.strings.dnsUseHosts, this.overrideSettings.dnsUseHosts);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsEnhancedMode,
          value: this.optionLabel(this.overrideSettings.dnsEnhancedMode),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openEnumPicker('ov_dnsEnhancedMode', this.strings.dnsEnhancedMode, this.overrideSettings.dnsEnhancedMode, ['default', 'fake-ip', 'redir-host', 'normal']);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.nameserverList,
          value: this.overrideSettings.dnsNameserver.length > 0 ? this.overrideSettings.dnsNameserver : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('dnsNameserver', this.strings.nameserverList, this.overrideSettings.dnsNameserver, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.fallbackList,
          value: this.overrideSettings.dnsFallback.length > 0 ? this.overrideSettings.dnsFallback : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('dnsFallback', this.strings.fallbackList, this.overrideSettings.dnsFallback, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsDefaultNameserver,
          value: this.overrideSettings.dnsDefaultNameserver.length > 0 ? this.overrideSettings.dnsDefaultNameserver : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('dnsDefaultNameserver', this.strings.dnsDefaultNameserver, this.overrideSettings.dnsDefaultNameserver, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.fakeIpFilter,
          value: this.overrideSettings.fakeIpFilter.length > 0 ? this.overrideSettings.fakeIpFilter : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('fakeIpFilter', this.strings.fakeIpFilter, this.overrideSettings.fakeIpFilter, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.fakeIpFilterMode,
          value: this.optionLabel(this.overrideSettings.fakeIpFilterMode),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openEnumPicker('ov_fakeIpFilterMode', this.strings.fakeIpFilterMode, this.overrideSettings.fakeIpFilterMode, ['default', 'blacklist', 'whitelist']);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsFallbackGeoip,
          value: this.getTriStateLabel(this.overrideSettings.dnsFallbackGeoip),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('ov_dnsFallbackGeoip', this.strings.dnsFallbackGeoip, this.overrideSettings.dnsFallbackGeoip);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsFallbackGeoipCode,
          value: this.overrideSettings.dnsFallbackGeoipCode.length > 0 ? this.overrideSettings.dnsFallbackGeoipCode : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('dnsFallbackGeoipCode', this.strings.dnsFallbackGeoipCode, this.overrideSettings.dnsFallbackGeoipCode, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsFallbackDomain,
          value: this.overrideSettings.dnsFallbackDomain.length > 0 ? this.overrideSettings.dnsFallbackDomain : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('dnsFallbackDomain', this.strings.dnsFallbackDomain, this.overrideSettings.dnsFallbackDomain, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsFallbackIpcidr,
          value: this.overrideSettings.dnsFallbackIpcidr.length > 0 ? this.overrideSettings.dnsFallbackIpcidr : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('dnsFallbackIpcidr', this.strings.dnsFallbackIpcidr, this.overrideSettings.dnsFallbackIpcidr, false);
          }
        })
      }
      .width('100%')
      .borderRadius(18)
      .clip(true)
      .attributeModifier(new GlassSurface(this.palette))

      Button(this.strings.resetOverride)
        .labelStyle({ maxLines: 2, minFontSize: 10, maxFontSize: this.sz(14) })
        .width('100%')
        .height(46)
        .fontSize(this.sz(14.5))
        .fontColor(this.palette.danger)
        .backgroundColor(
          this.resolveBg(
            'btn_reset_ov',
            this.palette.bgDangerSoft,
            this.palette.bgDangerSoftHover,
            this.palette.bgDangerSoftPressed
          )
        )
        .borderRadius(14)
        .stateEffect(false)
        .borderRadius(15).hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          this.handleHover('btn_reset_ov', isHover);
        })
        .onTouch((ev: TouchEvent) => {
          this.handleTouch('btn_reset_ov', ev);
        })
        .onClick(() => {
          this.showResetModal = true;
        })
    }
  }

  @Builder
  buildMetaSubPage() {
    Column({ space: 14 }) {
      Text(this.strings.metaCoreSection)
        .fontSize(this.sz(12.5))
        .fontColor(this.palette.textMuted)
        .alignSelf(ItemAlign.Start)
        .padding({ left: 8 })

      Column() {
        SettingValueRow({
          title: this.strings.unifiedDelay,
          value: this.getTriStateLabel(this.metaSettings.unifiedDelay),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('meta_unifiedDelay', this.strings.unifiedDelay, this.metaSettings.unifiedDelay);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.geodataMode,
          value: this.getTriStateLabel(this.metaSettings.geodataMode),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('meta_geodataMode', this.strings.geodataMode, this.metaSettings.geodataMode);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.tcpConcurrent,
          value: this.getTriStateLabel(this.metaSettings.tcpConcurrent),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('meta_tcpConcurrent', this.strings.tcpConcurrent, this.metaSettings.tcpConcurrent);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.findProcessMode,
          value: this.optionLabel(this.metaSettings.findProcessMode),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openEnumPicker('meta_findProcessMode', this.strings.findProcessMode, this.metaSettings.findProcessMode, ['default', 'off', 'strict', 'always']);
          }
        })
      }
      .width('100%')
      .borderRadius(18)
      .clip(true)
      .attributeModifier(new GlassSurface(this.palette))

      Text(this.strings.snifferSection)
        .fontSize(this.sz(12.5))
        .fontColor(this.palette.textMuted)
        .alignSelf(ItemAlign.Start)
        .padding({ left: 8 })

      Column() {
        SettingValueRow({
          title: this.strings.snifferEnable,
          value: this.getTriStateLabel(this.metaSettings.snifferEnable),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('meta_snifferEnable', this.strings.snifferEnable, this.metaSettings.snifferEnable);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.snifferHttpPorts,
          value: this.metaSettings.snifferHttpPorts.length > 0 ? this.metaSettings.snifferHttpPorts : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('snifferHttpPorts', this.strings.snifferHttpPorts, this.metaSettings.snifferHttpPorts, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.snifferHttpOverrideDest,
          value: this.getTriStateLabel(this.metaSettings.snifferHttpOverrideDest),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('meta_snifferHttpOverrideDest', this.strings.snifferHttpOverrideDest, this.metaSettings.snifferHttpOverrideDest);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.snifferTlsPorts,
          value: this.metaSettings.snifferTlsPorts.length > 0 ? this.metaSettings.snifferTlsPorts : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('snifferTlsPorts', this.strings.snifferTlsPorts, this.metaSettings.snifferTlsPorts, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.snifferTlsOverrideDest,
          value: this.getTriStateLabel(this.metaSettings.snifferTlsOverrideDest),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('meta_snifferTlsOverrideDest', this.strings.snifferTlsOverrideDest, this.metaSettings.snifferTlsOverrideDest);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.snifferQuicPorts,
          value: this.metaSettings.snifferQuicPorts.length > 0 ? this.metaSettings.snifferQuicPorts : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('snifferQuicPorts', this.strings.snifferQuicPorts, this.metaSettings.snifferQuicPorts, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.snifferQuicOverrideDest,
          value: this.getTriStateLabel(this.metaSettings.snifferQuicOverrideDest),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('meta_snifferQuicOverrideDest', this.strings.snifferQuicOverrideDest, this.metaSettings.snifferQuicOverrideDest);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.forceDnsMapping,
          value: this.getTriStateLabel(this.metaSettings.snifferForceDnsMapping),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('meta_snifferForceDnsMapping', this.strings.forceDnsMapping, this.metaSettings.snifferForceDnsMapping);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.parsePureIp,
          value: this.getTriStateLabel(this.metaSettings.snifferParsePureIp),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('meta_snifferParsePureIp', this.strings.parsePureIp, this.metaSettings.snifferParsePureIp);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.overrideDest,
          value: this.getTriStateLabel(this.metaSettings.snifferOverrideDest),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openTriStatePicker('meta_snifferOverrideDest', this.strings.overrideDest, this.metaSettings.snifferOverrideDest);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.forceDomain,
          value: this.metaSettings.snifferForceDomain.length > 0 ? this.metaSettings.snifferForceDomain : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('snifferForceDomain', this.strings.forceDomain, this.metaSettings.snifferForceDomain, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.skipDomain,
          value: this.metaSettings.snifferSkipDomain.length > 0 ? this.metaSettings.snifferSkipDomain : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('snifferSkipDomain', this.strings.skipDomain, this.metaSettings.snifferSkipDomain, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.skipSrcAddress,
          value: this.metaSettings.snifferSkipSrcAddress.length > 0 ? this.metaSettings.snifferSkipSrcAddress : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('snifferSkipSrcAddress', this.strings.skipSrcAddress, this.metaSettings.snifferSkipSrcAddress, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.skipDstAddress,
          value: this.metaSettings.snifferSkipDstAddress.length > 0 ? this.metaSettings.snifferSkipDstAddress : this.strings.dontModify,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('snifferSkipDstAddress', this.strings.skipDstAddress, this.metaSettings.snifferSkipDstAddress, false);
          }
        })
      }
      .width('100%')
      .borderRadius(18)
      .clip(true)
      .attributeModifier(new GlassSurface(this.palette))

      Text(this.strings.geoFilesTitle)
        .fontSize(this.sz(12.5))
        .fontColor(this.palette.textMuted)
        .alignSelf(ItemAlign.Start)
        .padding({ left: 8 })

      Column() {
        ForEach(this.geoStatuses, (st: GeoFileStatus, idx: number) => {
          if (idx > 0) {
            Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
          }
          Row({ space: 12 }) {
            Column({ space: 3 }) {
              Text(st.label)
                .fontSize(this.sz(15))
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.textPrimary)
              Text(st.exists ? `${st.fileName} · ${formatBytes(st.sizeBytes)}` : st.fileName)
                .fontSize(this.sz(12))
                .fontColor(st.exists ? this.palette.success : this.palette.danger)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Button(this.strings.importGeoFile)
              .constraintSize({ maxWidth: '44%', minHeight: 36 })
              .labelStyle({ maxLines: 2, minFontSize: 10, maxFontSize: this.sz(12.5) })
              .fontSize(this.sz(12.5))
              .fontColor(this.palette.accent)
              .backgroundColor(
                this.resolveBg(
                  `meta_geo_${st.fileName}`,
                  this.palette.bgChipActive,
                  this.palette.bgChipActiveHover,
                  this.palette.bgPressed
                )
              )
              .borderRadius(10)
              .stateEffect(false)
              .borderRadius(15).hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                this.handleHover(`meta_geo_${st.fileName}`, isHover);
              })
              .onTouch((ev: TouchEvent) => {
                this.handleTouch(`meta_geo_${st.fileName}`, ev);
              })
              .onClick(() => {
                this.onImportGeoFile(st.fileName);
              })
          }
          .width('100%')
          .padding({ left: 16, right: 14, top: 12, bottom: 12 })
        }, (st: GeoFileStatus) => `meta_${st.fileName}_${st.sizeBytes}`)
      }
      .width('100%')
      .borderRadius(18)
      .attributeModifier(new GlassSurface(this.palette))

      Button(this.strings.resetMeta)
        .labelStyle({ maxLines: 2, minFontSize: 10, maxFontSize: this.sz(14) })
        .width('100%')
        .height(46)
        .fontSize(this.sz(14.5))
        .fontColor(this.palette.danger)
        .backgroundColor(
          this.resolveBg(
            'btn_reset_meta',
            this.palette.bgDangerSoft,
            this.palette.bgDangerSoftHover,
            this.palette.bgDangerSoftPressed
          )
        )
        .borderRadius(14)
        .stateEffect(false)
        .borderRadius(15).hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          this.handleHover('btn_reset_meta', isHover);
        })
        .onTouch((ev: TouchEvent) => {
          this.handleTouch('btn_reset_meta', ev);
        })
        .onClick(() => {
          this.showResetMetaModal = true;
        })
    }
  }

  @Builder
  buildGeoSubPage() {
    Column({ space: 14 }) {
      Text(this.strings.geoFilesDesc)
        .fontSize(this.sz(13))
        .fontColor(this.palette.textMuted)
        .alignSelf(ItemAlign.Start)

      Column() {
        ForEach(this.geoStatuses, (st: GeoFileStatus, idx: number) => {
          if (idx > 0) {
            Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
          }
          Row({ space: 12 }) {
            Column({ space: 3 }) {
              Text(st.label)
                .fontSize(this.sz(15))
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.textPrimary)
              Text(st.exists ? `${st.fileName} · ${formatBytes(st.sizeBytes)}` : st.fileName)
                .fontSize(this.sz(12))
                .fontColor(st.exists ? this.palette.success : this.palette.danger)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Button(this.strings.importGeoFile)
              .constraintSize({ maxWidth: '44%', minHeight: 36 })
              .labelStyle({ maxLines: 2, minFontSize: 10, maxFontSize: this.sz(12.5) })
              .fontSize(this.sz(12.5))
              .fontColor(this.palette.accent)
              .backgroundColor(
                this.resolveBg(
                  `geo_${st.fileName}`,
                  this.palette.bgChipActive,
                  this.palette.bgChipActiveHover,
                  this.palette.bgPressed
                )
              )
              .borderRadius(10)
              .stateEffect(false)
              .borderRadius(15).hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                this.handleHover(`geo_${st.fileName}`, isHover);
              })
              .onTouch((ev: TouchEvent) => {
                this.handleTouch(`geo_${st.fileName}`, ev);
              })
              .onClick(() => {
                this.onImportGeoFile(st.fileName);
              })
          }
          .width('100%')
          .padding({ left: 16, right: 14, top: 12, bottom: 12 })
        }, (st: GeoFileStatus) => `${st.fileName}_${st.sizeBytes}`)
      }
      .width('100%')
      .borderRadius(18)
      .attributeModifier(new GlassSurface(this.palette))
    }
  }

  @Builder
  buildHelpSubPage() {
    Column({ space: 14 }) {
      BackupPanel({ strings: this.strings, palette: this.palette, running: this.isRunning || this.isBusy,
        onRestoring: (active: boolean) => this.onRestoring(active),
        onRestored: () => this.onRestored() })
      Column() {
        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Row({ space: 6 }) {
              Text(this.strings.clientVersionLabel)
                .fontSize(this.sz(15))
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.textPrimary)
              if (this.latestVersionFound.length > 0) {
                Column()
                  .width(8)
                  .height(8)
                  .borderRadius(4)
                  .backgroundColor(this.palette.danger)
              }
            }
            Text(
              this.isCheckingUpdate
                ? this.strings.checkingUpdate
                : (this.latestVersionFound.length > 0
                    ? `${this.strings.newVersionFoundLabel}: v${this.latestVersionFound}`
                    : this.strings.clickToCheckUpdate)
            )
              .fontSize(this.sz(12))
              .fontColor(this.latestVersionFound.length > 0 ? this.palette.accent : this.palette.textMuted)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          if (this.isCheckingUpdate) {
            LoadingProgress().width(18).height(18).color(this.palette.accent)
          } else {
            Text(`v${APP_VERSION_NAME} (HarmonyOS NEXT)`).fontSize(this.sz(13.5)).fontColor(this.palette.textMuted)
              .constraintSize({ maxWidth: '45%' }).textAlign(TextAlign.End)
            Text('›').fontSize(19).fontColor(this.palette.textMuted)
          }
        }
        .width('100%')
        .constraintSize({ minHeight: 56 })
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .backgroundColor(this.resolveBg('help_check_update', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
        .enabled(!this.isCheckingUpdate)
        .borderRadius(15).hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          if (!this.isCheckingUpdate) {
            this.handleHover('help_check_update', isHover);
          }
        })
        .onTouch((ev: TouchEvent) => {
          if (!this.isCheckingUpdate) {
            this.handleTouch('help_check_update', ev);
          }
        })
        .onClick(() => {
          this.onCheckUpdate();
        })

        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })

        Row() {
          Text(this.strings.coreVersionLabel).fontSize(this.sz(15)).fontColor(this.palette.textPrimary).layoutWeight(1)
          Text(this.coreVersion).fontSize(this.sz(13.5)).fontColor(this.palette.accent)
            .constraintSize({ maxWidth: '50%' }).textAlign(TextAlign.End)
        }
        .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })

        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })

        SettingSwitchRow({
          title: this.strings.extra['beta'],
          isOn: this.prefs.receiveBeta, palette: this.palette, fontScale: this.fontScale,
          onToggle: (value: boolean) => {
            const next = this.prefs.clone();
            next.receiveBeta = value;
            this.onUpdatePrefs(next);
          }
        })
        SettingSwitchRow({
          title: this.strings.autoCheckUpdateTitle,
          desc: this.strings.autoCheckUpdateSub,
          isOn: this.prefs.autoCheckUpdate,
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onToggle: (val: boolean) => {
            const next = this.prefs.clone();
            next.autoCheckUpdate = val;
            this.onUpdatePrefs(next);
          }
        })
      }
      .width('100%')
      .borderRadius(18)
      .clip(true)
      .attributeModifier(new GlassSurface(this.palette))

      Column() {
        this.buildNavRow('link_wiki', '📖', 'Mihomo · ' + this.strings.extra['wikiLink'], CLASH_WIKI_URL, () => {
          openExternalUrl(CLASH_WIKI_URL, this.getUIContext());
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 54, right: 14 })
        this.buildNavRow('link_mihomo', '⚙', 'MetaCubeX / mihomo (v1.19.35 · GPL-3.0)', MIHOMO_GITHUB_URL, () => {
          openExternalUrl(MIHOMO_GITHUB_URL, this.getUIContext());
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 54, right: 14 })
        this.buildNavRow('link_cmfa', '📱', 'ClashMetaForAndroid (v2.11.38 GeoDB · GPL-3.0)', CMFA_GITHUB_URL, () => {
          openExternalUrl(CMFA_GITHUB_URL, this.getUIContext());
        })
      }
      .width('100%')
      .borderRadius(18)
      .clip(true)
      .attributeModifier(new GlassSurface(this.palette))

      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Text(this.strings.disclaimerTitle)
            .fontSize(this.sz(14.5))
            .fontWeight(600)
            .fontColor(this.palette.textPrimary)
            .layoutWeight(1)
          Text('›').fontSize(this.sz(18)).fontColor(this.palette.textMuted)
        }.width('100%')
        Text(this.strings.disclaimerBody)
          .fontSize(this.sz(13))
          .lineHeight(this.sz(19))
          .fontColor(this.palette.textSecondary)
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding(16)
      .borderRadius(18)
      .attributeModifier(new GlassSurface(this.palette, 'card',
        this.resolveBg('agreement', this.palette.bgCard, this.palette.bgHover, this.palette.bgPressed)))
      .hoverEffect(HoverEffect.None)
      .onHover((hover: boolean) => this.handleHover('agreement', hover))
      .onTouch((ev: TouchEvent) => this.handleTouch('agreement', ev))
      .onClick(() => {
        this.clearHover();
        this.onViewAgreement();
      })
    }
  }

  @Builder
  buildFieldEditorModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.palette.bgOverlay)
        .onClick(() => {
          this.editDialogField = '';
          this.clearHover();
        })

      Column() {
        Scroll() {
          Column({ space: 14 }) {
            Text(this.editDialogTitle)
              .fontSize(this.sz(16.5))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
              .alignSelf(ItemAlign.Start)

            TextInput({ text: this.editDialogValue })
              .height(42)
              .type(this.editDialogNumeric ? InputType.Number : InputType.Normal)
              .fontSize(this.sz(14))
              .fontColor(this.palette.textPrimary)
              .backgroundColor(this.palette.bgInput)
              .borderRadius(12)
              .padding({ left: 12, right: 12 })
              .onChange((v: string) => {
                this.editDialogValue = v;
              })

            Row({ space: 10 }) {
              Button(this.strings.cancel)
                .layoutWeight(1)
                .height(40)
                .fontColor(this.palette.textSecondary)
                .backgroundColor(this.resolveBg('edit_cancel', this.palette.bgInput, this.palette.bgHover, this.palette.bgPressed))
                .borderRadius(12)
                .stateEffect(false)
                .borderRadius(15).hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover('edit_cancel', isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch('edit_cancel', ev);
                })
                .onClick(() => {
                  this.editDialogField = '';
                  this.clearHover();
                })
              Button(this.strings.confirm)
                .layoutWeight(1)
                .height(40)
                .fontColor('#FFFFFF')
                .backgroundColor(this.resolveBg('edit_confirm', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed))
                .borderRadius(12)
                .stateEffect(false)
                .borderRadius(15).hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover('edit_confirm', isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch('edit_confirm', ev);
                })
                .onClick(() => {
                  this.clearHover();
                  this.commitFieldEditor();
                })
            }
            .width('100%')
          }
          .width('100%')
        }
        .width('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Auto)
      }
      .width('86%')
      .constraintSize({ maxWidth: 380, maxHeight: '88%' })
      .padding(20)
      .borderRadius(20)
      .attributeModifier(new GlassSurface(this.palette, 'menu', this.palette.bgFloating))
      .border({ width: 1, color: this.palette.border })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildResetConfirmModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.palette.bgOverlay)
        .onClick(() => {
          this.showResetModal = false;
          this.clearHover();
        })

      Column() {
        Scroll() {
          Column({ space: 14 }) {
            Text(this.strings.resetOverride)
              .fontSize(this.sz(17))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
            Text(this.strings.resetOverrideConfirm)
              .fontSize(this.sz(14))
              .fontColor(this.palette.textSecondary)
            Row({ space: 10 }) {
              Button(this.strings.cancel)
                .layoutWeight(1)
                .height(40)
                .fontColor(this.palette.textSecondary)
                .backgroundColor(
                  this.resolveBg('reset_ov_cancel', this.palette.bgInput, this.palette.bgHover, this.palette.bgPressed)
                )
                .borderRadius(12)
                .stateEffect(false)
                .borderRadius(15).hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover('reset_ov_cancel', isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch('reset_ov_cancel', ev);
                })
                .onClick(() => {
                  this.showResetModal = false;
                  this.clearHover();
                })
              Button(this.strings.confirm)
                .layoutWeight(1)
                .height(40)
                .fontColor('#FFFFFF')
                .backgroundColor(
                  this.resolveBg('reset_ov_confirm', this.palette.danger, this.palette.bgDangerHover, this.palette.bgDangerPressed)
                )
                .borderRadius(12)
                .stateEffect(false)
                .borderRadius(15).hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover('reset_ov_confirm', isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch('reset_ov_confirm', ev);
                })
                .onClick(() => {
                  this.showResetModal = false;
                  this.clearHover();
                  this.onResetOverride();
                  showToast(this.getUIContext(), this.strings.applyRestartTip);
                })
            }
            .width('100%')
          }
          .width('100%')
        }
        .width('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Auto)
      }
      .width('86%')
      .constraintSize({ maxWidth: 360, maxHeight: '88%' })
      .padding(20)
      .borderRadius(20)
      .attributeModifier(new GlassSurface(this.palette, 'menu', this.palette.bgFloating))
      .border({ width: 1, color: this.palette.border })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildOptionPickerModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.palette.bgOverlay)
        .onClick(() => {
          this.selectDialogField = '';
          this.clearHover();
        })

      Column() {
        Scroll() {
          Column({ space: 8 }) {
            Text(this.selectDialogTitle)
              .fontSize(this.sz(16.5))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
              .alignSelf(ItemAlign.Start)
              .padding({ bottom: 4 })

            ForEach(this.selectDialogOptions, (opt: [string, string]) => {
              Row({ space: 10 }) {
                Text(opt[1])
                  .fontSize(this.sz(14.5))
                  .fontWeight(this.selectDialogCurrent === opt[0] ? 600 : FontWeight.Normal)
                  .fontColor(this.selectDialogCurrent === opt[0] ? this.palette.accent : this.palette.textPrimary)
                  .layoutWeight(1)
                if (this.selectDialogCurrent === opt[0]) {
                  Text('✓')
                    .fontSize(this.sz(15))
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.palette.accent)
                }
              }
              .width('100%')
              .constraintSize({ minHeight: 44 })
              .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              .backgroundColor(
                this.resolveBg(
                  `opt_${opt[0]}`,
                  this.selectDialogCurrent === opt[0] ? this.palette.bgChipActive : this.palette.bgInput,
                  this.selectDialogCurrent === opt[0] ? this.palette.bgChipActiveHover : this.palette.bgHover,
                  this.palette.bgPressed
                )
              )
              .borderRadius(15).hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                this.handleHover(`opt_${opt[0]}`, isHover);
              })
              .onTouch((ev: TouchEvent) => {
                this.handleTouch(`opt_${opt[0]}`, ev);
              })
              .onClick(() => {
                this.clearHover();
                this.commitOptionSelection(opt[0]);
              })
            }, (opt: [string, string]) => `${opt[0]}_${opt[1]}`)

            Button(this.strings.cancel)
              .width('100%')
              .height(40)
              .margin({ top: 4 })
              .fontColor(this.palette.textSecondary)
              .backgroundColor(this.resolveBg('opt_cancel', this.palette.bgInput, this.palette.bgHover, this.palette.bgPressed))
              .borderRadius(12)
              .stateEffect(false)
              .borderRadius(15).hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                this.handleHover('opt_cancel', isHover);
              })
              .onTouch((ev: TouchEvent) => {
                this.handleTouch('opt_cancel', ev);
              })
              .onClick(() => {
                this.selectDialogField = '';
                this.clearHover();
              })
          }
          .width('100%')
        }
        .width('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Auto)
      }
      .width('86%')
      .constraintSize({ maxWidth: 380, maxHeight: '88%' })
      .padding(20)
      .borderRadius(20)
      .attributeModifier(new GlassSurface(this.palette, 'menu', this.palette.bgFloating))
      .border({ width: 1, color: this.palette.border })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildResetMetaConfirmModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.palette.bgOverlay)
        .onClick(() => {
          this.showResetMetaModal = false;
          this.clearHover();
        })

      Column() {
        Scroll() {
          Column({ space: 14 }) {
            Text(this.strings.resetMeta)
              .fontSize(this.sz(17))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
            Text(this.strings.resetMetaConfirm)
              .fontSize(this.sz(14))
              .fontColor(this.palette.textSecondary)
            Row({ space: 10 }) {
              Button(this.strings.cancel)
                .layoutWeight(1)
                .height(40)
                .fontColor(this.palette.textSecondary)
                .backgroundColor(
                  this.resolveBg('reset_meta_cancel', this.palette.bgInput, this.palette.bgHover, this.palette.bgPressed)
                )
                .borderRadius(12)
                .stateEffect(false)
                .borderRadius(15).hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover('reset_meta_cancel', isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch('reset_meta_cancel', ev);
                })
                .onClick(() => {
                  this.showResetMetaModal = false;
                  this.clearHover();
                })
              Button(this.strings.confirm)
                .layoutWeight(1)
                .height(40)
                .fontColor('#FFFFFF')
                .backgroundColor(
                  this.resolveBg('reset_meta_confirm', this.palette.danger, this.palette.bgDangerHover, this.palette.bgDangerPressed)
                )
                .borderRadius(12)
                .stateEffect(false)
                .borderRadius(15).hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover('reset_meta_confirm', isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch('reset_meta_confirm', ev);
                })
                .onClick(() => {
                  this.showResetMetaModal = false;
                  this.clearHover();
                  this.onResetMeta();
                  this.notifyRestartIfNeeded();
                })
            }
            .width('100%')
          }
          .width('100%')
        }
        .width('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Auto)
      }
      .width('86%')
      .constraintSize({ maxWidth: 360, maxHeight: '88%' })
      .padding(20)
      .borderRadius(20)
      .attributeModifier(new GlassSurface(this.palette, 'menu', this.palette.bgFloating))
      .border({ width: 1, color: this.palette.border })
    }
    .width('100%')
    .height('100%')
  }

  build() {
    Stack() {
      Column() {
        Row({ space: 8 }) {
          if (this.subPage.length > 0) {
            Text('←')
              .fontSize(this.sz(20))
              .fontColor(this.palette.textPrimary)
              .padding({ left: 6, right: 10, top: 6, bottom: 6 })
              .borderRadius(10)
              .backgroundColor(this.resolveBg('nav_back', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
              .borderRadius(15).hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                this.handleHover('nav_back', isHover);
              })
              .onTouch((ev: TouchEvent) => {
                this.handleTouch('nav_back', ev);
              })
              .onClick(() => {
                this.clearHover();
                this.goBack();
              })
          }
          Text(this.getHeaderTitle())
            .fontSize(this.sz(20))
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.textPrimary)
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 10 })

        Scroll() {
          Column() {
            if (this.subPage === '') {
              this.buildMainSettings()
            } else if (this.subPage === 'app') {
              this.buildAppSubPage()
            } else if (this.subPage === 'language') {
              this.buildLanguageSubPage()
            } else if (this.subPage === 'network') {
              this.buildNetworkSubPage()
            } else if (this.subPage === 'access_control') {
              this.buildAccessControlSubPage()
            } else if (this.subPage === 'override') {
              this.buildOverrideSubPage()
            } else if (this.subPage === 'meta') {
              this.buildMetaSubPage()
            } else if (this.subPage === 'geo') {
              this.buildGeoSubPage()
            } else if (this.subPage === 'help') {
              this.buildHelpSubPage()
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 4, bottom: 32 })
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: 820 })

      if (this.editDialogField.length > 0) {
        this.buildFieldEditorModal()
      }
      if (this.selectDialogField.length > 0) {
        this.buildOptionPickerModal()
      }
      if (this.showResetModal) {
        this.buildResetConfirmModal()
      }
      if (this.showResetMetaModal) {
        this.buildResetMetaConfirmModal()
      }
      if (this.sharedMenu.key === 'theme') {
        GlassMenu({ palette: this.palette, menuWidth: 188 }) {
          this.buildThemeMenu()
        }
      }
      if (this.sharedMenu.key === 'stack') {
        GlassMenu({ palette: this.palette, menuWidth: 174 }) {
          this.buildStackMenu()
        }
      }
      if (this.sharedMenu.key === 'access') {
        GlassMenu({ palette: this.palette, menuWidth: 222 }) {
          this.buildAccessModeMenu()
        }
      }
    }
    .width('100%')
    .height('100%')
  }
}
