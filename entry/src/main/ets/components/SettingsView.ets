import { BackupPanel } from './BackupPanel';
import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { SearchField, GlassSurface, GlassMenu, MenuAnchor, settle, layerTransition, NativeControl } from './Glass';
import { SlidingSelection } from './SlidingSelection';
﻿import {
  AccessControlMode,
  APP_VERSION_NAME,
  AppLocaleStrings,
  AppPreferences,
  BackgroundMode,
  CustomAppRecord,
  DEFAULT_BACKGROUND_DARK_COLOR,
  DEFAULT_BACKGROUND_LIGHT_COLOR,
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
import {
  backgroundImageUri,
  BackgroundCropSelection,
  BackgroundImageInfo,
  deleteBackgroundImage,
  inspectBackgroundImage,
  normalizeBackgroundColor,
  saveBackgroundImage
} from '../services/BackgroundService';
import { searchStoreApps, StoreSearchItem } from '../services/AppStoreSearchService';
import { AppCatalogItem, AppCategory, detectInstalledApps, inferAppVisual } from '../model/AppCatalog';
import {
  getBilingualLanguageLabel,
  getShortLanguageLabel,
  SUPPORTED_LANGUAGES
} from '../services/LocaleService';
import { copyToClipboard, openExternalUrl, showToast } from '../utils/FileHelper';

const BACKGROUND_MODES: BackgroundMode[] = ['gradient', 'default', 'color', 'image'];
const BACKGROUND_LIGHT_SWATCHES: string[] = ['#E7EBF2', '#F7F8FA', '#E8F1FF', '#F1EAFE', '#E7F6EE', '#FFF1E2'];
const BACKGROUND_DARK_SWATCHES: string[] = ['#080C13', '#111827', '#142033', '#1C1830', '#0D2428', '#2A1C17'];

const CROP_HIT_MARGIN: number = 16;
const CROP_MIN_SIZE: number = 0.1;

interface CropPreviewRect {
  x: number;
  y: number;
  width: number;
  height: number;
}

// Keep the middle half available for moving even when the frame is very small.
function cropEdge(point: number, length: number): number {
  const inset = Math.min(CROP_HIT_MARGIN, length / 4);
  if (point <= inset) { return -1; }
  if (point >= length - inset) { return 1; }
  return 0;
}

class CropDrag {
  private origin: BackgroundCropSelection;
  private imageWidth: number;
  private imageHeight: number;
  private edgeX: number;
  private edgeY: number;

  constructor(origin: BackgroundCropSelection, imageWidth: number, imageHeight: number, x: number, y: number) {
    this.origin = origin;
    this.imageWidth = imageWidth;
    this.imageHeight = imageHeight;
    this.edgeX = cropEdge(x, origin.width * imageWidth);
    this.edgeY = cropEdge(y, origin.height * imageHeight);
  }

  // Pan offsets are cumulative. Always anchor the opposite edges to the initial selection.
  selection(offsetX: number, offsetY: number): BackgroundCropSelection {
    const dx = offsetX / this.imageWidth;
    const dy = offsetY / this.imageHeight;
    const start = this.origin;
    let x = start.x;
    let y = start.y;
    let width = start.width;
    let height = start.height;
    if (this.edgeX === 0 && this.edgeY === 0) {
      x = Math.max(0, Math.min(1 - width, x + dx));
      y = Math.max(0, Math.min(1 - height, y + dy));
    } else {
      if (this.edgeX < 0) {
        const right = x + width;
        x = Math.max(0, Math.min(right - CROP_MIN_SIZE, x + dx));
        width = right - x;
      } else if (this.edgeX > 0) {
        width = Math.max(CROP_MIN_SIZE, Math.min(1 - x, width + dx));
      }
      if (this.edgeY < 0) {
        const bottom = y + height;
        y = Math.max(0, Math.min(bottom - CROP_MIN_SIZE, y + dy));
        height = bottom - y;
      } else if (this.edgeY > 0) {
        height = Math.max(CROP_MIN_SIZE, Math.min(1 - y, height + dy));
      }
    }
    return { x: x, y: y, width: width, height: height };
  }
}

interface HsvColorValue {
  h: number;
  s: number;
  v: number;
}

function hexToHsv(hex: string): HsvColorValue {
  const r = parseInt(hex.slice(1, 3), 16) / 255;
  const g = parseInt(hex.slice(3, 5), 16) / 255;
  const b = parseInt(hex.slice(5, 7), 16) / 255;
  const max = Math.max(r, Math.max(g, b));
  const min = Math.min(r, Math.min(g, b));
  const delta = max - min;
  let hue = 0;
  if (delta > 0) {
    if (max === r) {
      hue = 60 * (((g - b) / delta) % 6);
    } else if (max === g) {
      hue = 60 * ((b - r) / delta + 2);
    } else {
      hue = 60 * ((r - g) / delta + 4);
    }
  }
  if (hue < 0) { hue += 360; }
  return {
    h: Math.round(hue),
    s: Math.round((max <= 0 ? 0 : delta / max) * 100),
    v: Math.round(max * 100)
  };
}

function hsvToHex(h: number, sPercent: number, vPercent: number): string {
  const hue = ((h % 360) + 360) % 360;
  const saturation = Math.max(0, Math.min(100, sPercent)) / 100;
  const value = Math.max(0, Math.min(100, vPercent)) / 100;
  const chroma = value * saturation;
  const x = chroma * (1 - Math.abs(((hue / 60) % 2) - 1));
  const match = value - chroma;
  let red = 0;
  let green = 0;
  let blue = 0;
  if (hue < 60) { red = chroma; green = x; }
  else if (hue < 120) { red = x; green = chroma; }
  else if (hue < 180) { green = chroma; blue = x; }
  else if (hue < 240) { green = x; blue = chroma; }
  else if (hue < 300) { red = x; blue = chroma; }
  else { red = chroma; blue = x; }
  const hexPart = (channel: number): string => {
    const numberValue = Math.round((channel + match) * 255);
    const encoded = numberValue.toString(16).toUpperCase();
    return encoded.length < 2 ? `0${encoded}` : encoded;
  };
  return `#${hexPart(red)}${hexPart(green)}${hexPart(blue)}`;
}

const APP_CATEGORY_LIST: AppCategory[] = [
  'installed',
  'selected',
  'custom',
  'store',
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
  @Prop helpText: string = '';
  @State private showHelp: boolean = false;
  @Prop isOn: boolean = false;
  @Prop isEnabled: boolean = true;
  @Prop fontScale: number = 1.0;
  @Prop palette: ThemePalette = LIGHT_PALETTE;
  onToggle: (val: boolean) => void = () => {};

  @State private isHovered: boolean = false;

  build() {
    Row({ space: 12 }) {
      if (this.icon !== null) {
        Image(this.icon).width(32).height(32)
      }
      Column({ space: 3 }) {
        Row({ space: 4 }) {
          Text(this.title)
            .fontSize(Math.round(16 * this.fontScale))
            .fontWeight(FontWeight.Medium)
            .fontColor(this.isEnabled ? this.palette.textPrimary : this.palette.textMuted)
            .flexShrink(1)
          if (this.helpText.length > 0) {
            Text('ⓘ').fontSize(19).fontColor(this.palette.textSecondary)
              .width(32).height(32).textAlign(TextAlign.Center)
              .accessibilityText(this.helpText)
              .onClick(() => { this.showHelp = !this.showHelp; })
              .bindPopup(this.showHelp, {
                message: this.helpText,
                placement: Placement.Top,
                onStateChange: (state) => { this.showHelp = state.isVisible; }
              })
          }
        }
        if (this.desc.length > 0) {
          Text(this.desc)
            .fontSize(Math.round(12 * this.fontScale))
            .fontColor(this.palette.textMuted)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: this.isOn })
        .attributeModifier(new NativeControl(this.palette.liquid))
        .selectedColor(this.palette.accent)
        .enabled(this.isEnabled)
        .opacity(this.isEnabled ? 1.0 : 0.45)
        .onChange((val: boolean) => {
          this.onToggle(val);
        })
    }
    .width('100%')
    .constraintSize({ minHeight: 60 })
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
  @Prop helpText: string = '';
  @Prop dropdown: boolean = false;
  onMenu: (x: number, y: number) => void = () => {};
  @Prop detail: string = '';
  @State private showInfo: boolean = false;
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
      Column({ space: 2 }) {
        Row({ space: 4 }) {
          Text(this.title)
            .fontSize(Math.round(16 * this.fontScale))
            .fontWeight(FontWeight.Medium)
            .fontColor(this.isEnabled ? this.palette.textPrimary : this.palette.textMuted)
            .flexShrink(1)
          if (this.helpText.length > 0) {
            Text('ⓘ').fontSize(19).fontColor(this.palette.textSecondary)
              .width(32).height(32).textAlign(TextAlign.Center)
              .accessibilityText(this.helpText)
              .onClick(() => { this.showInfo = !this.showInfo; })
              .bindPopup(this.showInfo, {
                message: this.helpText, placement: Placement.Top,
                onStateChange: (state) => { this.showInfo = state.isVisible; }
              })
          }
        }
        if (this.detail.length > 0) {
          Text(this.detail).fontSize(12 * this.fontScale).fontColor(this.palette.textMuted)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)

      Text(this.value)
        .fontSize(Math.round(13.5 * this.fontScale))
        .fontColor(this.isEnabled ? this.palette.accent : this.palette.textMuted)
        .maxLines(2)
        .textAlign(TextAlign.End)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: '42%' })

      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(this.dropdown ? $r('sys.symbol.chevron_down') : $r('sys.symbol.chevron_right'))
          .fontSize(14)
          .fontColor([this.palette.textMuted])
      }
      .width(16)
      .height(20)
      .flexShrink(0)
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
    .onMouse((ev: MouseEvent) => {
      if (this.dropdown && this.isEnabled && ev.button === MouseButton.Right && ev.action === MouseAction.Press) {
        ev.stopPropagation();
        this.onMenu(ev.windowX, ev.windowY);
      }
    })
    .gesture(LongPressGesture({ duration: 480 }).onAction((ev: GestureEvent) => {
      const finger = ev.fingerList[0];
      if (this.dropdown && this.isEnabled && finger) {
        this.onMenu(finger.globalX, finger.globalY);
      }
    }))
    .onClick((event: ClickEvent) => {
      if (this.isEnabled && !this.showInfo) {
        if (this.dropdown) {
          this.onMenu(event.windowX, event.windowY);
          return;
        }
        this.onTap();
      }
    })
  }
}

@Component
export struct SettingsView {
  @Consume dockInset: number;
  @Consume dialogOwner: string;
  @Consume @Watch('onDialogBack') dialogBack: number;

  private syncDialog(): void {
    if (this.editDialogField.length > 0 ||
      this.showDnsConfirm || this.showResetModal ||
      this.showResetMetaModal ||
      this.showBgCrop ||
      this.showAddAppModal) {
      this.dialogOwner = 'settings';
    } else if (this.dialogOwner === 'settings') {
      this.dialogOwner = '';
    }
  }

  private onDialogBack(): void {
    if (this.dialogOwner === 'settings') { this.dismissDialog(); }
  }

  private dismissDialog(): void {
    if (this.bgCropBusy) { return; }
    if (this.showAddAppModal) { this.closeAddAppModal(); }
    if (this.showBgCrop) { this.showBgCrop = false; this.bgCropUri = ''; }
    this.cancelDnsConfirm();
    this.showResetModal = false;
    this.showResetMetaModal = false;
    this.editDialogField = '';
    this.clearHover();
  }

  @Consume sharedMenu: MenuAnchor;
  @Link subPage: string;

  @Prop @Watch('checkUnifiedDelay') isBusy: boolean = false;
  @Prop @Watch('checkUnifiedDelay') isRunning: boolean = false;
  @Prop dnsProfileName: string = '';
  @Prop dnsProfilePath: string = '';
  @State private pendingDnsPath: string = '';
  @State @Watch('syncDialog') private showDnsConfirm: boolean = false;
  @State private liveDelay: string = '';
  private delayCheckId: number = 0;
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
  @State private storeSearchQuery: string = '';
  @State private storeSearchResults: StoreSearchItem[] = [];
  @State private storeSearching: boolean = false;
  @State private storeSearchMessage: string = '';
  private storeSearchSeq: number = 0;
  @State private backgroundTarget: string = 'light';
  @State private backgroundTargetPreview: string = '';
  @State private backgroundColorDraft: string = '';
  @State private bgPickerHue: number = 210;
  @State private bgPickerSaturation: number = 18;
  @State private bgPickerValue: number = 92;
  @State private bgPickerWidth: number = 0;
  @State @Watch('syncDialog') private showAddAppModal: boolean = false;
  @State @Watch('syncDialog') private showBgCrop: boolean = false;
  @State private bgCropUri: string = '';
  @State private bgCropBusy: boolean = false;
  @State private bgCropSourceWidth: number = 1;
  @State private bgCropSourceHeight: number = 1;
  @State private bgCropViewWidth: number = 0;
  @State private bgCropX: number = 0.08;
  @State private bgCropY: number = 0.08;
  @State private bgCropWidth: number = 0.84;
  @State private bgCropHeight: number = 0.84;
  private cropDrag: CropDrag | undefined = undefined;
  @State private appCatalog: AppCatalogItem[] = [];
  @State private appSearchQuery: string = '';
  @State private appCategory: AppCategory = 'installed';
  @State private langSearchQuery: string = '';
  @State @Watch('syncDialog') private showResetModal: boolean = false;
  @State @Watch('syncDialog') private showResetMetaModal: boolean = false;
  @State @Watch('syncDialog') private editDialogField: string = '';
  @State private editDialogTitle: string = '';
  @State private editDialogValue: string = '';
  @State private editDialogNumeric: boolean = false;
  @State private optionCurrent: string = '';
  @State private optionValues: string[] = [];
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

  private checkUnifiedDelay(): void {
    const id = ++this.delayCheckId;
    this.liveDelay = '';
    if (!this.isRunning || this.isBusy) { return; }
    clashApiService.fetchUnifiedDelay().then((value: string) => {
      if (id === this.delayCheckId) { this.liveDelay = value; }
    }).catch(() => {});
  }

  aboutToAppear(): void {
    this.checkUnifiedDelay();
    this.appCatalog = detectInstalledApps();
  }

  aboutToDisappear(): void {
    this.delayCheckId++;
    if (this.dialogOwner === 'settings') { this.dialogOwner = ''; }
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
    .alignItems(HorizontalAlign.Start).width('93%').padding(14).borderRadius(18)
    .backgroundColor(this.palette.isDark ? '#50112238' : '#62FFFFFF')
    .margin({ bottom: 12 })
    .onAppear(() => this.startSharingInfo())
    .onDisAppear(() => this.stopSharingInfo())
  }

  private sz(base: number): number {
    return Math.round(base * this.fontScale);
  }

  private backgroundSummary(): string {
    const light = this.getBackgroundModeLabel(this.prefs.backgroundLightMode);
    const dark = this.getBackgroundModeLabel(this.prefs.backgroundDarkMode);
    return `${this.strings.extra['bgLight']} · ${light}  /  ${this.strings.extra['bgDark']} · ${dark}`;
  }

  private getBackgroundModeLabel(mode: string): string {
    if (mode === 'gradient') { return this.strings.extra['bgGradient']; }
    if (mode === 'default') { return this.strings.extra['bgDefault']; }
    if (mode === 'color') { return this.strings.extra['bgColor']; }
    return this.strings.extra['bgImage'];
  }

  private getBackgroundModeIcon(mode: string): string {
    if (mode === 'gradient') { return '◈'; }
    if (mode === 'default') { return '□'; }
    if (mode === 'color') { return '●'; }
    return '▧';
  }

  private currentBackgroundMode(): BackgroundMode {
    return this.backgroundTarget === 'dark' ? this.prefs.backgroundDarkMode : this.prefs.backgroundLightMode;
  }

  private currentBackgroundColor(): string {
    return this.backgroundTarget === 'dark' ? this.prefs.backgroundDarkColor : this.prefs.backgroundLightColor;
  }

  private currentBackgroundImage(): string {
    return this.backgroundTarget === 'dark' ? this.prefs.backgroundDarkImage : this.prefs.backgroundLightImage;
  }

  private activeBackgroundTarget(): string {
    return this.backgroundTargetPreview.length > 0 ? this.backgroundTargetPreview : this.backgroundTarget;
  }

  private syncBackgroundPicker(raw: string): void {
    const fallback = this.backgroundTarget === 'dark' ? DEFAULT_BACKGROUND_DARK_COLOR : DEFAULT_BACKGROUND_LIGHT_COLOR;
    const color = normalizeBackgroundColor(raw, fallback);
    const hsv = hexToHsv(color);
    this.bgPickerHue = hsv.h;
    this.bgPickerSaturation = hsv.s;
    this.bgPickerValue = hsv.v;
  }

  private selectBackgroundTarget(target: string): void {
    this.backgroundTarget = target === 'dark' ? 'dark' : 'light';
    this.backgroundTargetPreview = '';
    this.backgroundColorDraft = this.currentBackgroundColor();
    this.syncBackgroundPicker(this.backgroundColorDraft);
  }

  private updateBackgroundPicker(apply: boolean): void {
    const color = hsvToHex(this.bgPickerHue, this.bgPickerSaturation, this.bgPickerValue);
    this.backgroundColorDraft = color;
    if (apply) { this.applyBackgroundColor(color); }
  }

  private handleColorPickerTouch(event: TouchEvent): void {
    const points = event.touches.length > 0 ? event.touches : event.changedTouches;
    if (points.length === 0 || this.bgPickerWidth <= 0) { return; }
    const touch = points[0];
    const width = Math.max(1, this.bgPickerWidth);
    const height = 148;
    const x = Math.max(0, Math.min(width, touch.x));
    const y = Math.max(0, Math.min(height, touch.y));
    this.bgPickerSaturation = Math.round((x / width) * 100);
    this.bgPickerValue = Math.round((1 - y / height) * 100);
    this.updateBackgroundPicker(event.type === TouchType.Up);
  }

  private setBackgroundMode(mode: BackgroundMode): void {
    if (mode === 'image' && this.currentBackgroundImage().length === 0) {
      this.pickBackgroundImage();
      return;
    }
    const next = this.prefs.clone();
    if (this.backgroundTarget === 'dark') {
      next.backgroundDarkMode = mode;
    } else {
      next.backgroundLightMode = mode;
    }
    this.onUpdatePrefs(next);
    this.backgroundColorDraft = this.currentBackgroundColor();
    this.syncBackgroundPicker(this.backgroundColorDraft);
  }

  private applyBackgroundColor(raw: string): void {
    const fallback = this.currentBackgroundColor();
    const color = normalizeBackgroundColor(raw, '');
    if (color.length === 0) {
      showToast(this.getUIContext(), this.strings.extra['bgInvalidColor']);
      return;
    }
    const next = this.prefs.clone();
    if (this.backgroundTarget === 'dark') {
      next.backgroundDarkMode = 'color';
      next.backgroundDarkColor = color;
    } else {
      next.backgroundLightMode = 'color';
      next.backgroundLightColor = color;
    }
    this.backgroundColorDraft = color.length > 0 ? color : fallback;
    this.syncBackgroundPicker(this.backgroundColorDraft);
    this.onUpdatePrefs(next);
  }

  private async pickBackgroundImage(): Promise<void> {
    try {
      const options = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const selected = await new photoAccessHelper.PhotoViewPicker().select(options);
      if (!selected.photoUris || selected.photoUris.length === 0) { return; }
      const uri = selected.photoUris[0];
      const info: BackgroundImageInfo = await inspectBackgroundImage(uri);
      this.bgCropUri = uri;
      this.bgCropSourceWidth = info.width;
      this.bgCropSourceHeight = info.height;
      this.bgCropX = 0.08;
      this.bgCropY = 0.08;
      this.bgCropWidth = 0.84;
      this.bgCropHeight = 0.84;
      this.showBgCrop = true;
    } catch (err) {
      showToast(this.getUIContext(), this.strings.extra['bgPickFailed']);
    }
  }

  private cropStageHeight(): number {
    return Math.max(180, this.bgCropViewWidth * 0.62);
  }

  private cropImageRect(): CropPreviewRect {
    const viewWidth = this.bgCropViewWidth;
    const viewHeight = this.cropStageHeight();
    if (viewWidth <= 0 || this.bgCropSourceWidth <= 0 || this.bgCropSourceHeight <= 0) {
      return { x: 0, y: 0, width: 0, height: 0 };
    }
    const scale = Math.min(viewWidth / this.bgCropSourceWidth, viewHeight / this.bgCropSourceHeight);
    const width = this.bgCropSourceWidth * scale;
    const height = this.bgCropSourceHeight * scale;
    return { x: (viewWidth - width) / 2, y: (viewHeight - height) / 2, width: width, height: height };
  }

  private cropFrameLeft(): number {
    const rect = this.cropImageRect();
    return rect.x + this.bgCropX * rect.width;
  }

  private cropFrameTop(): number {
    const rect = this.cropImageRect();
    return rect.y + this.bgCropY * rect.height;
  }

  private cropFrameWidth(): number {
    return this.bgCropWidth * this.cropImageRect().width;
  }

  private cropFrameHeight(): number {
    return this.bgCropHeight * this.cropImageRect().height;
  }

  private startCropDrag(event: GestureEvent): void {
    this.cropDrag = undefined;
    const finger = event.fingerList[0];
    const rect = this.cropImageRect();
    if (this.bgCropBusy || !finger || rect.width <= 0 || rect.height <= 0) { return; }
    this.cropDrag = new CropDrag({
      x: this.bgCropX, y: this.bgCropY, width: this.bgCropWidth, height: this.bgCropHeight
    }, rect.width, rect.height, finger.localX - event.offsetX, finger.localY - event.offsetY);
    this.updateCropDrag(event);
  }

  private updateCropDrag(event: GestureEvent): void {
    if (this.bgCropBusy || !this.cropDrag) { return; }
    const next = this.cropDrag.selection(event.offsetX, event.offsetY);
    this.bgCropX = next.x;
    this.bgCropY = next.y;
    this.bgCropWidth = next.width;
    this.bgCropHeight = next.height;
  }

  private changeCropWidth(percent: number): void {
    this.bgCropWidth = Math.max(CROP_MIN_SIZE, Math.min(1, percent / 100));
    this.bgCropX = Math.min(this.bgCropX, 1 - this.bgCropWidth);
  }

  private changeCropHeight(percent: number): void {
    this.bgCropHeight = Math.max(CROP_MIN_SIZE, Math.min(1, percent / 100));
    this.bgCropY = Math.min(this.bgCropY, 1 - this.bgCropHeight);
  }

  private async confirmBackgroundCrop(): Promise<void> {
    if (this.bgCropBusy || this.bgCropUri.length === 0) { return; }
    this.bgCropBusy = true;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const target = this.backgroundTarget === 'dark' ? 'dark' : 'light';
      const crop: BackgroundCropSelection = {
        x: this.bgCropX, y: this.bgCropY, width: this.bgCropWidth, height: this.bgCropHeight
      };
      const saved = await saveBackgroundImage(context, this.bgCropUri, crop, target);
      const next = this.prefs.clone();
      let old = '';
      if (target === 'dark') {
        old = next.backgroundDarkImage;
        next.backgroundDarkImage = saved;
        next.backgroundDarkMode = 'image';
      } else {
        old = next.backgroundLightImage;
        next.backgroundLightImage = saved;
        next.backgroundLightMode = 'image';
      }
      this.onUpdatePrefs(next);
      if (old.length > 0 && old !== saved) { deleteBackgroundImage(context, old); }
      this.showBgCrop = false;
      this.bgCropUri = '';
      showToast(this.getUIContext(), this.strings.extra['bgSaved']);
    } catch (err) {
      showToast(this.getUIContext(), this.strings.extra['bgSaveFailed']);
    } finally {
      this.bgCropBusy = false;
    }
  }

  private removeCurrentBackgroundImage(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const next = this.prefs.clone();
    let old = '';
    if (this.backgroundTarget === 'dark') {
      old = next.backgroundDarkImage;
      next.backgroundDarkImage = '';
      if (next.backgroundDarkMode === 'image') { next.backgroundDarkMode = 'gradient'; }
    } else {
      old = next.backgroundLightImage;
      next.backgroundLightImage = '';
      if (next.backgroundLightMode === 'image') { next.backgroundLightMode = 'gradient'; }
    }
    this.onUpdatePrefs(next);
    if (old.length > 0) { deleteBackgroundImage(context, old); }
  }

  private onStoreQueryChange(value: string): void {
    this.storeSearchQuery = value;
    if (this.storeSearching || this.storeSearchResults.length > 0 || this.storeSearchMessage.length > 0) {
      this.storeSearchSeq++;
      this.storeSearching = false;
      this.storeSearchResults = [];
      this.storeSearchMessage = '';
    }
  }

  private async runStoreSearch(): Promise<void> {
    const query = this.storeSearchQuery.trim();
    const seq = ++this.storeSearchSeq;
    if (query.length === 0) {
      this.storeSearchResults = [];
      this.storeSearchMessage = '';
      this.storeSearching = false;
      return;
    }
    this.storeSearching = true;
    this.storeSearchMessage = '';
    try {
      const items = await searchStoreApps(query);
      if (seq !== this.storeSearchSeq) { return; }
      this.storeSearchResults = items;
      this.storeSearchMessage = items.length === 0 ? this.strings.extra['storeEmpty'] : '';
    } catch (err) {
      if (seq !== this.storeSearchSeq) { return; }
      this.storeSearchResults = [];
      this.storeSearchMessage = this.strings.extra['storeFailed'];
    } finally {
      if (seq === this.storeSearchSeq) { this.storeSearching = false; }
    }
  }

  private addStoreApp(item: StoreSearchItem): void {
    if (this.isBundleSelected(item.bundleName)) { return; }
    const next = this.netSettings.clone();
    let inCatalog = false;
    for (let i = 0; i < this.appCatalog.length; i++) {
      if (this.appCatalog[i].bundleName === item.bundleName) {
        inCatalog = true;
        break;
      }
    }
    if (!inCatalog && next.customPackages.indexOf(item.bundleName) < 0) {
      next.customPackages.push(item.bundleName);
    }
    let found = false;
    for (let i = 0; i < next.customAppRecords.length; i++) {
      if (next.customAppRecords[i].bundleName === item.bundleName) {
        next.customAppRecords[i] = {
          bundleName: item.bundleName,
          name: item.name,
          developer: item.developer,
          iconUrl: item.iconUrl
        };
        found = true;
        break;
      }
    }
    if (!found) {
      const record: CustomAppRecord = {
        bundleName: item.bundleName,
        name: item.name,
        developer: item.developer,
        iconUrl: item.iconUrl
      };
      next.customAppRecords.push(record);
    }
    if (next.accessControlPackages.indexOf(item.bundleName) < 0) {
      next.accessControlPackages.push(item.bundleName);
    }
    this.onUpdateNetwork(next);
    // Keep the next tap and the row label in sync before the parent renders again.
    this.netSettings = next;
    this.appCategory = 'store';
  }

  private customAppLabel(pkg: string): string {
    for (let i = 0; i < this.netSettings.customAppRecords.length; i++) {
      const item = this.netSettings.customAppRecords[i];
      if (item.bundleName === pkg && item.name.length > 0) { return item.name; }
    }
    return this.strings.customAppLabel;
  }

  private customAppDeveloper(pkg: string): string {
    for (let i = 0; i < this.netSettings.customAppRecords.length; i++) {
      const item = this.netSettings.customAppRecords[i];
      if (item.bundleName === pkg && item.developer.length > 0) { return item.developer; }
    }
    return pkg;
  }

  private customAppIcon(pkg: string): string {
    for (let i = 0; i < this.netSettings.customAppRecords.length; i++) {
      const item = this.netSettings.customAppRecords[i];
      const iconUrl = item.iconUrl ?? '';
      if (item.bundleName === pkg && iconUrl.length > 0) { return iconUrl; }
    }
    return '';
  }

  private openSub(page: string): void {
    this.clearHover();
    if (page === 'access_control') {
      this.appCatalog = detectInstalledApps();
    }
    if (page === 'background') {
      this.backgroundTarget = this.palette.isDark ? 'dark' : 'light';
      this.backgroundTargetPreview = '';
      this.backgroundColorDraft = this.currentBackgroundColor();
      this.syncBackgroundPicker(this.backgroundColorDraft);
    }
    this.getUIContext().animateTo({ duration: 310, curve: settle() }, () => {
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

  private addCustomBundle(pkgRaw: string): boolean {
    const pkg = pkgRaw.trim();
    if (pkg.length === 0) {
      return false;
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
    return true;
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
    for (let i = next.customAppRecords.length - 1; i >= 0; i--) {
      if (next.customAppRecords[i].bundleName === pkg) { next.customAppRecords.splice(i, 1); }
    }
    this.onUpdateNetwork(next);
  }

  private isCatalogBundle(pkg: string): boolean {
    for (let i = 0; i < this.appCatalog.length; i++) {
      if (this.appCatalog[i].bundleName === pkg) { return true; }
    }
    return false;
  }

  private isStoreBundle(pkg: string): boolean {
    return this.customAppIcon(pkg).length > 0;
  }

  private getAllCustomBundles(): string[] {
    const out: string[] = [];
    for (let i = 0; i < this.netSettings.customPackages.length; i++) {
      const pkg = this.netSettings.customPackages[i];
      if (!this.isCatalogBundle(pkg) && !this.isStoreBundle(pkg) && out.indexOf(pkg) < 0) {
        out.push(pkg);
      }
    }
    for (let i = 0; i < this.netSettings.accessControlPackages.length; i++) {
      const pkg = this.netSettings.accessControlPackages[i];
      if (!this.isCatalogBundle(pkg) && !this.isStoreBundle(pkg) && out.indexOf(pkg) < 0) {
        out.push(pkg);
      }
    }
    return out;
  }

  private getStoreBundles(): string[] {
    const q = this.appSearchQuery.trim().toLowerCase();
    const out: string[] = [];
    for (let i = 0; i < this.netSettings.customAppRecords.length; i++) {
      const item = this.netSettings.customAppRecords[i];
      if ((item.iconUrl ?? '').length === 0 || out.indexOf(item.bundleName) >= 0) { continue; }
      const nameMatch = item.name.toLowerCase().indexOf(q) >= 0 ||
        item.developer.toLowerCase().indexOf(q) >= 0;
      const pkgMatch = item.bundleName.toLowerCase().indexOf(q) >= 0;
      if (q.length === 0 || nameMatch || pkgMatch) { out.push(item.bundleName); }
    }
    return out;
  }

  private getCustomBundles(): string[] {
    if (this.appCategory === 'store') { return this.getStoreBundles(); }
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
    if (this.appCategory === 'all' || this.appCategory === 'selected' || this.appCategory === 'installed') {
      const stores = this.getStoreBundles();
      for (let i = 0; i < stores.length; i++) {
        const pkg = stores[i];
        if (this.isCatalogBundle(pkg) || out.indexOf(pkg) >= 0) { continue; }
        if (this.appCategory === 'selected' && !this.isBundleSelected(pkg)) { continue; }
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
    } else if (this.subPage === 'language' || this.subPage === 'background') {
      this.openSub('app');
    } else if (this.subPage.length > 0) {
      this.openSub('');
    }
  }

  private getHeaderTitle(): string {
    if (this.subPage === 'app') { return this.strings.extra['appearance']; }
    if (this.subPage === 'background') { return this.strings.extra['bgPage']; }
    if (this.subPage === 'language') { return this.strings.language; }
    if (this.subPage === 'network') { return this.strings.settingsNetwork; }
    if (this.subPage === 'access_control') { return this.strings.accessControlPackages; }
    if (this.subPage === 'override') { return this.strings.settingsOverride; }
    if (this.subPage === 'meta') { return this.strings.settingsMeta; }
    if (this.subPage === 'geo') { return this.strings.settingsGeo; }
    if (this.subPage === 'notice') { return this.strings.extra['backgroundNotice']; }
    if (this.subPage === 'help') { return this.strings.settingsHelp; }
    return this.strings.settingsTitle;
  }

  private getCategoryTabLabel(cat: AppCategory): string {
    if (cat === 'installed') { return this.strings.tabInstalled; }
    if (cat === 'selected') { return `${this.strings.tabSelected} (${this.netSettings.accessControlPackages.length})`; }
    if (cat === 'custom') { return `${this.strings.tabCustom} (${this.getAllCustomBundles().length})`; }
    if (cat === 'store') { return `${this.strings.extra['tabStore']} (${this.getStoreBundles().length})`; }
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

  private optionLabel(value: string): string {
    switch (value) {
      case 'true': return this.strings.enabled;
      case 'false': return this.strings.disabled;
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

  private openOptionMenu(x: number, y: number, field: string, current: string,
    values: string[] = ['default', 'true', 'false']): void {
    this.clearHover();
    this.optionCurrent = current;
    this.optionValues = values;
    this.sharedMenu = MenuAnchor.at('option:' + field, x, y);
  }

  @Builder
  buildOptionMenu() {
    ForEach(this.optionValues, (value: string) => {
      MenuItem({ content: this.optionLabel(value) })
        .selected(this.optionCurrent === value)
        .selectIcon(true)
        .contentFontColor(this.optionCurrent === value ? this.palette.accent : this.palette.textPrimary)
        .onClick(() => {
          const key = this.sharedMenu.key;
          this.sharedMenu = new MenuAnchor();
          this.clearHover();
          if (key.startsWith('option:') && value !== this.optionCurrent) {
            this.commitOptionSelection(key.substring(7), value);
          }
        })
    }, (value: string) => value)
  }

  private notifyRestartIfNeeded(): void {
    if (this.isRunning) {
      showToast(this.getUIContext(), this.strings.applyRestartTip);
    }
  }

  private commitOptionSelection(f: string, val: string): void {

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

    if (f === 'dnsProxyNameserver') {
      const next = this.overrideSettings.clone();
      next.dnsProxyNameserver = raw.replace(/，/g, ',');
      this.onUpdateOverride(next);
      return;
    }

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
        Image(icon).width(32).height(32)
      }
      Column({ space: 2 }) {
        Text(title)
          .fontSize(this.sz(16))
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

      SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([this.palette.textMuted])
    }
    .width('100%')
    .constraintSize({ minHeight: 60 })
    .padding({ left: 14, right: 14, top: 10, bottom: 10 })
    .scale({ x: this.pressedKey === key ? 0.985 : 1, y: this.pressedKey === key ? 0.985 : 1 })
    .animation({ duration: 270, curve: settle() })
    .backgroundColor(this.resolveBg(key, Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
    .borderRadius(18).hoverEffect(HoverEffect.None)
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
    ForEach(['system', 'light', 'dark'], (m: string) => {
      MenuItem({ content: m === 'system' ? this.strings.themeSystem : (m === 'light' ? this.strings.themeLight : this.strings.themeDark) })
        .selected(this.prefs.themeMode === m)
        .selectIcon(true)
        .contentFontColor(this.prefs.themeMode === m ? this.palette.accent : this.palette.textPrimary)
        .onClick(() => {
          this.sharedMenu = new MenuAnchor();
          this.clearHover();
          const next = this.prefs.clone();
          next.themeMode = m as ThemeMode;
          this.onUpdatePrefs(next);
        })
    }, (m: string) => m)
  }

  @Builder
  buildStackMenu() {
    ForEach(['mips', 'gvisor', 'mixed', 'system'], (s: string) => {
      MenuItem({ content: s === 'mips' ? 'Mips' : (s === 'gvisor' ? 'gVisor' : (s === 'mixed' ? 'Mixed' : 'System')) })
        .selected(this.netSettings.stackMode === s)
        .selectIcon(true)
        .contentFontColor(this.netSettings.stackMode === s ? this.palette.accent : this.palette.textPrimary)
        .onClick(() => {
          this.sharedMenu = new MenuAnchor();
          this.clearHover();
          const next = this.netSettings.clone();
          next.stackMode = s as TunStackMode;
          this.onUpdateNetwork(next);
        })
    }, (s: string) => s)
  }

  @Builder
  buildAccessModeMenu() {
    ForEach(['acceptAll', 'acceptSelected', 'denySelected'], (m: string) => {
      MenuItem({ content: m === 'acceptAll' ? this.strings.accessAcceptAll : (m === 'acceptSelected' ? this.strings.accessAcceptSelected : this.strings.accessDenySelected) })
        .selected(this.netSettings.accessControlMode === m)
        .selectIcon(true)
        .contentFontColor(this.netSettings.accessControlMode === m ? this.palette.accent : this.palette.textPrimary)
        .onClick(() => {
          if (this.isRunning || this.isBusy) { return; }
          this.sharedMenu = new MenuAnchor();
          this.clearHover();
          const next = this.netSettings.clone();
          next.accessControlMode = m as AccessControlMode;
          this.onUpdateNetwork(next);
        })
    }, (m: string) => m)
  }

  private cancelDnsConfirm(): void {
    this.pendingDnsPath = '';
    this.showDnsConfirm = false;
  }

  private applyPresetDns(enabled: boolean): void {
    const next = this.overrideSettings.clone();
    next.oneClickDns = enabled;
    this.onUpdateOverride(next);
  }

  private async requestPresetDns(enabled: boolean): Promise<void> {
    if (this.isBusy || !this.dnsProfilePath || this.pendingDnsPath) { return; }
    if (!enabled) { this.applyPresetDns(false); return; }
    const path = this.dnsProfilePath;
    this.pendingDnsPath = path;
    try {
      const result = await clashNative.previewAsync(JSON.stringify({ configPath: path, inspectDNS: true }));
      if (this.pendingDnsPath !== path) { return; }
      if (this.isBusy || path !== this.dnsProfilePath || this.subPage !== 'override') {
        this.cancelDnsConfirm();
        return;
      }
      if (result === 'custom') {
        this.showDnsConfirm = true;
      } else {
        this.cancelDnsConfirm();
        if (result === 'none') { this.applyPresetDns(true); }
      }
    } catch (err) {
      this.cancelDnsConfirm();
      showToast(this.getUIContext(), this.strings.extra['applyError']);
    }
  }

  @Builder
  presetDnsSwitch() {
    SettingSwitchRow({
      title: this.strings.extra['oneClickDns'],
      desc: this.dnsProfileName || this.strings.noActiveProfile,
      helpText: this.strings.extra['oneClickDnsHint'],
      isOn: this.overrideSettings.oneClickDns || this.pendingDnsPath.length > 0,
      isEnabled: !this.isBusy && !this.pendingDnsPath && this.dnsProfilePath.length > 0,
      fontScale: this.fontScale,
      palette: this.palette,
      onToggle: (v: boolean) => {
        this.requestPresetDns(v);
      }
    })
  }

  private settingsTransition(offset: number): TransitionEffect {
    return TransitionEffect.translate({ x: offset }).combine(TransitionEffect.opacity(0))
      .animation({ duration: 300, curve: settle() });
  }

  @Builder
  buildNoticeSubPage() {
    Column() {
      SettingSwitchRow({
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
      Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
      SettingSwitchRow({
        title: this.strings.extra['powerSaving'],
        helpText: this.strings.extra['powerHint'],
        isOn: this.prefs.powerSaving,
        isEnabled: true,
        fontScale: this.fontScale,
        palette: this.palette,
        onToggle: (v: boolean) => {
          const next = this.prefs.clone();
          next.powerSaving = v;
          this.onUpdatePrefs(next);
        }
      })
    }
    .width('100%')
    .borderRadius(18)
    .attributeModifier(new GlassSurface(this.palette))
    .clip(true)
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
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 58, right: 14 })
          this.buildNavRow('nav_notice', $r('app.media.ic_settings_notice'), this.strings.extra['backgroundNotice'],
            this.strings.extra['powerSaving'] + ' · ' + (this.prefs.powerSaving ? this.strings.enabled : this.strings.disabled),
            () => { this.openSub('notice'); })
        }
        .width('100%')
        .borderRadius(24)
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
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 58, right: 14 })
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
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 58, right: 14 })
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
        .borderRadius(24)
        .attributeModifier(new GlassSurface(this.palette))
        .clip(true)
      }.width('100%').alignItems(HorizontalAlign.Start)
      Column({ space: 7 }) {
        Text(this.strings.extra['rules'])
          .fontSize(this.sz(12)).fontWeight(600).fontColor(this.palette.textSecondary).margin({ left: 12 })
        Column() {
          this.buildNavRow('nav_override', $r('app.media.ic_settings_override'), this.strings.settingsOverride,
            this.strings.extra['oneClickDns'] + ' · ' + (this.dnsProfileName ?
              (this.overrideSettings.oneClickDns ? this.strings.enabled : this.strings.disabled) : this.strings.noActiveProfile), () => {
            this.openSub('override');
          })
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 58, right: 14 })
          this.buildNavRow('nav_meta', $r('app.media.ic_settings_meta'), this.strings.settingsMeta, this.strings.unifiedDelay + ' · ' +
            this.getTriStateLabel(this.liveDelay || this.metaSettings.unifiedDelay), () => {
            this.openSub('meta');
          })
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 58, right: 14 })
          this.buildNavRow('nav_geo', $r('app.media.ic_settings_geo'), this.strings.settingsGeo, 'GeoIP / GeoSite / ASN', () => {
            this.openSub('geo');
          })
        }
        .width('100%')
        .borderRadius(24)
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
          Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 58, right: 14 })
          this.buildNavRow('feedback', $r('app.media.ic_settings_feedback'), this.strings.extra['feedback'],
            'xyxkgjx@foxmail.com', () => {
              copyToClipboard('xyxkgjx@foxmail.com', this.getUIContext(),
                this.strings.extra['copied']);
            })
        }
        .width('100%')
        .borderRadius(24)
        .attributeModifier(new GlassSurface(this.palette))
        .clip(true)
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
    .transition(this.settingsTransition(-20))
  }

  @Builder
  buildAppSubPage() {
    Column({ space: 14 }) {
      Column() {
        Row({ space: 12 }) {
          Text(this.strings.appearance).fontSize(this.sz(15)).fontWeight(FontWeight.Medium).fontColor(this.palette.textPrimary).layoutWeight(1)
          Text(this.getThemeLabel()).fontSize(this.sz(13.5)).fontColor(this.palette.accent)
          SymbolGlyph($r('sys.symbol.chevron_down')).fontSize(13).fontColor([this.palette.textMuted])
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
          .attributeModifier(new NativeControl(this.palette.liquid))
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
      .borderRadius(24)
      .attributeModifier(new GlassSurface(this.palette))

      Column() {
        SettingValueRow({
          title: this.strings.extra['bgPage'],
          value: this.backgroundSummary(),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.backgroundTarget = this.palette.isDark ? 'dark' : 'light';
            this.backgroundTargetPreview = '';
            this.backgroundColorDraft = this.currentBackgroundColor();
            this.syncBackgroundPicker(this.backgroundColorDraft);
            this.openSub('background');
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
              .attributeModifier(new NativeControl(this.palette.liquid))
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
      .borderRadius(24)
      .attributeModifier(new GlassSurface(this.palette))
    }
    .transition(this.settingsTransition(28))
  }

  @Builder
  buildBackgroundTargetButton(target: string, label: string) {
    Text(label)
      .layoutWeight(1)
      .height(42)
      .textAlign(TextAlign.Center)
      .fontSize(this.sz(14))
      .fontWeight(this.backgroundTarget === target ? 600 : 400)
      .fontColor(this.backgroundTarget === target ? '#FFFFFF' : this.palette.textSecondary)
      .backgroundColor(this.backgroundTarget === target ? this.palette.accent : Color.Transparent)
      .borderRadius(13)
      .onClick(() => { this.selectBackgroundTarget(target); })
  }

  @Builder
  buildBackgroundModeCard(mode: BackgroundMode) {
    Column({ space: 7 }) {
      Text(this.getBackgroundModeIcon(mode))
        .fontSize(this.sz(23))
        .fontColor(this.currentBackgroundMode() === mode ? this.palette.accent : this.palette.textSecondary)
      Text(this.getBackgroundModeLabel(mode))
        .fontSize(this.sz(13.5)).textAlign(TextAlign.Center)
        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontWeight(this.currentBackgroundMode() === mode ? 600 : 400)
        .fontColor(this.currentBackgroundMode() === mode ? this.palette.accent : this.palette.textPrimary)
    }
    .layoutWeight(1)
    .constraintSize({ minHeight: 84 })
    .padding({ left: 6, right: 6, top: 10, bottom: 10 })
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.currentBackgroundMode() === mode ? this.palette.bgChipActive : this.palette.bgCard)
    .border({
      width: this.currentBackgroundMode() === mode ? 1.5 : 1,
      color: this.currentBackgroundMode() === mode ? this.palette.accent : this.palette.border
    })
    .borderRadius(16)
    .onClick(() => { this.setBackgroundMode(mode); })
  }

  @Builder
  buildBackgroundSubPage() {
    Column({ space: 14 }) {
      Text(this.strings.extra['bgPageDesc'])
        .width('100%')
        .fontSize(this.sz(13))
        .lineHeight(this.sz(20))
        .fontColor(this.palette.textSecondary)

      Column() {
        SlidingSelection({
          selected: this.backgroundTarget === 'dark' ? 1 : 0,
          count: 2,
          gap: 4,
          itemHeight: 42,
          radius: 13,
          fill: this.palette.accent,
          indicatorStroke: this.palette.isDark ? '#66FFFFFF' : '#40FFFFFF',
          onPreview: (index: number) => {
            this.backgroundTargetPreview = index < 0 ? '' : (index === 0 ? 'light' : 'dark');
          },
          onSelect: (index: number) => {
            this.selectBackgroundTarget(index === 1 ? 'dark' : 'light');
          }
        }) {
          Row({ space: 4 }) {
            Row() {
              Text(this.strings.extra['bgLight'])
                .fontSize(this.sz(14))
                .fontWeight(this.activeBackgroundTarget() === 'light' ? 600 : 400)
                .fontColor(this.activeBackgroundTarget() === 'light' ? '#FFFFFF' : this.palette.textSecondary)
            }
            .layoutWeight(1)
            .height(42)
            .justifyContent(FlexAlign.Center)
            .onClick(() => { this.selectBackgroundTarget('light'); })

            Row() {
              Text(this.strings.extra['bgDark'])
                .fontSize(this.sz(14))
                .fontWeight(this.activeBackgroundTarget() === 'dark' ? 600 : 400)
                .fontColor(this.activeBackgroundTarget() === 'dark' ? '#FFFFFF' : this.palette.textSecondary)
            }
            .layoutWeight(1)
            .height(42)
            .justifyContent(FlexAlign.Center)
            .onClick(() => { this.selectBackgroundTarget('dark'); })
          }
          .width('100%')
        }
      }
      .width('100%')
      .padding(4)
      .borderRadius(17)
      .backgroundColor(this.palette.bgInput)

      Column({ space: 10 }) {
        Row({ space: 10 }) {
          this.buildBackgroundModeCard('gradient')
          this.buildBackgroundModeCard('default')
        }.width('100%')
        Row({ space: 10 }) {
          this.buildBackgroundModeCard('color')
          this.buildBackgroundModeCard('image')
        }.width('100%')
      }
      .width('100%')
      .padding(12)
      .borderRadius(24)
      .attributeModifier(new GlassSurface(this.palette))

      if (this.currentBackgroundMode() === 'color') {
        Column({ space: 10 }) {
          Row() {
            Text(this.strings.extra['bgCustomColor'])
              .fontSize(this.sz(15)).fontWeight(600).fontColor(this.palette.textPrimary)
            Blank()
            Text(this.backgroundColorDraft)
              .fontSize(this.sz(12.5)).fontColor(this.palette.textSecondary)
          }.width('100%')
          Stack({ alignContent: Alignment.TopStart }) {
            Column()
              .width('100%')
              .height(148)
              .backgroundColor(hsvToHex(this.bgPickerHue, 100, 100))
            Column()
              .width('100%')
              .height(148)
              .linearGradient({ angle: 90, colors: [['#FFFFFFFF', 0], ['#00FFFFFF', 1]] })
            Column()
              .width('100%')
              .height(148)
              .linearGradient({ angle: 180, colors: [['#00000000', 0], ['#FF000000', 1]] })
            if (this.bgPickerWidth > 0) {
              Row()
                .width(22)
                .height(22)
                .borderRadius(11)
                .backgroundColor(hsvToHex(this.bgPickerHue, this.bgPickerSaturation, this.bgPickerValue))
                .border({ width: 3, color: '#FFFFFFFF' })
                .shadow({ radius: 5, color: '#55000000', offsetX: 0, offsetY: 1 })
                .position({
                  x: Math.max(0, Math.min(this.bgPickerWidth - 22, this.bgPickerWidth * this.bgPickerSaturation / 100 - 11)),
                  y: Math.max(0, Math.min(126, 148 * (1 - this.bgPickerValue / 100) - 11))
                })
                .hitTestBehavior(HitTestMode.None)
            }
          }
          .width('100%')
          .height(148)
          .borderRadius(14)
          .clip(true)
          .border({ width: 1, color: this.palette.border })
          .onAreaChange((_oldVal: Area, newVal: Area) => {
            this.bgPickerWidth = Number(newVal.width);
          })
          .onTouch((event: TouchEvent) => { this.handleColorPickerTouch(event); })

          Column({ space: 2 }) {
            Row() {
              Text('H')
                .fontSize(this.sz(12.5))
                .fontColor(this.palette.textSecondary)
              Blank()
              Text(`${Math.round(this.bgPickerHue)}°`)
                .fontSize(this.sz(12))
                .fontColor(this.palette.textSecondary)
            }
            .width('100%')
            Slider({
              value: this.bgPickerHue,
              min: 0,
              max: 360,
              step: 1,
              style: SliderStyle.OutSet
            })
              .attributeModifier(new NativeControl(this.palette.liquid))
              .selectedColor(hsvToHex(this.bgPickerHue, 82, 92))
              .trackColor(this.palette.bgInput)
              .blockColor('#FFFFFFFF')
              .onChange((value: number, mode: SliderChangeMode) => {
                this.bgPickerHue = Math.round(value) % 360;
                this.updateBackgroundPicker(mode === SliderChangeMode.End || mode === SliderChangeMode.Click);
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            ForEach(
              this.backgroundTarget === 'dark' ? BACKGROUND_DARK_SWATCHES : BACKGROUND_LIGHT_SWATCHES,
              (color: string) => {
                Row()
                  .layoutWeight(1)
                  .height(32)
                  .backgroundColor(color)
                  .borderRadius(10)
                  .border({
                    width: this.currentBackgroundColor() === color ? 2 : 1,
                    color: this.currentBackgroundColor() === color ? this.palette.accent : this.palette.border
                  })
                  .onClick(() => {
                    this.backgroundColorDraft = color;
                    this.applyBackgroundColor(color);
                  })
              },
              (color: string) => color + this.backgroundTarget
            )
          }.width('100%')
          Row({ space: 8 }) {
            TextInput({ text: this.backgroundColorDraft, placeholder: '#RRGGBB' })
              .layoutWeight(1)
              .height(42)
              .maxLength(7)
              .fontSize(this.sz(14))
              .fontColor(this.palette.textPrimary)
              .backgroundColor(this.palette.bgInput)
              .borderRadius(12)
              .onChange((value: string) => { this.backgroundColorDraft = value; })
              .onSubmit(() => { this.applyBackgroundColor(this.backgroundColorDraft); })
            Button(this.strings.extra['bgApply'], { type: ButtonType.Capsule })
              .height(42)
              .fontSize(this.sz(13.5))
              .fontColor('#FFFFFF')
              .backgroundColor(this.palette.accent)
              .onClick(() => { this.applyBackgroundColor(this.backgroundColorDraft); })
          }.width('100%')
        }
        .width('100%').padding(16).borderRadius(24)
        .attributeModifier(new GlassSurface(this.palette))
      }

      Column({ space: 10 }) {
        Text(this.strings.extra['bgImageTitle'])
          .width('100%').fontSize(this.sz(15)).fontWeight(600).fontColor(this.palette.textPrimary)
        Text(this.strings.extra['bgImageDesc'])
          .width('100%').fontSize(this.sz(12.5)).lineHeight(this.sz(18)).fontColor(this.palette.textSecondary)
        if (this.currentBackgroundImage().length > 0) {
          Image(backgroundImageUri(this.currentBackgroundImage()))
            .width('100%').height(150).objectFit(ImageFit.Cover).borderRadius(14).clip(true)
            .border({ width: 1, color: this.palette.border })
        }
        Row({ space: 10 }) {
          Button(this.currentBackgroundImage().length > 0 ? this.strings.extra['bgReplace'] : this.strings.extra['bgChoose'],
            { type: ButtonType.Capsule })
            .layoutWeight(1).height(42).fontSize(this.sz(13.5))
            .fontColor(this.palette.accent).backgroundColor(this.palette.bgChipActive)
            .onClick(() => { this.pickBackgroundImage(); })
          if (this.currentBackgroundImage().length > 0) {
            Button(this.strings.extra['bgDelete'], { type: ButtonType.Capsule })
              .layoutWeight(1).height(42).fontSize(this.sz(13.5))
              .fontColor(this.palette.danger).backgroundColor(this.palette.bgInput)
              .onClick(() => { this.removeCurrentBackgroundImage(); })
          }
        }.width('100%')
      }
      .width('100%').padding(16).borderRadius(24)
      .attributeModifier(new GlassSurface(this.palette))
    }
    .width('100%').alignItems(HorizontalAlign.Start)
    .transition(this.settingsTransition(28))
  }

  @Builder
  buildCropGrip(x: number, y: number, width: number, height: number) {
    Row()
      .width(width).height(height)
      .position({ x: this.cropFrameLeft() + x * this.cropFrameWidth() - width / 2,
        y: this.cropFrameTop() + y * this.cropFrameHeight() - height / 2 })
      .backgroundColor('#FFFFFF').borderRadius(5)
      .border({ width: 1, color: '#66070B12' })
      .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  buildBackgroundCropModal() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor(Color.Transparent).hitTestBehavior(HitTestMode.Block)
      Scroll() {
        Column({ space: 12 }) {
          Row() {
            Text(this.strings.extra['bgCropTitle'])
              .fontSize(this.sz(18)).fontWeight(700).fontColor(this.palette.textPrimary).layoutWeight(1)
            SymbolGlyph($r('sys.symbol.xmark')).fontSize(14).fontColor([this.palette.textMuted]).padding(8)
              .enabled(!this.bgCropBusy)
              .onClick(() => {
                if (!this.bgCropBusy) { this.showBgCrop = false; this.bgCropUri = ''; }
              })
          }.width('100%')
          Text(this.strings.extra['bgCropHint'])
            .width('100%').fontSize(this.sz(12.5)).lineHeight(this.sz(18)).fontColor(this.palette.textSecondary)

          Stack({ alignContent: Alignment.TopStart }) {
            Image(backgroundImageUri(this.bgCropUri))
              .width('100%').height('100%').objectFit(ImageFit.Contain).draggable(false)
            if (this.bgCropViewWidth > 0) {
              Row().width('100%').height(Math.max(0, this.cropFrameTop()))
                .position({ x: 0, y: 0 }).backgroundColor('#99070B12').hitTestBehavior(HitTestMode.None)
              Row().width('100%').height(Math.max(0, this.cropStageHeight() - this.cropFrameTop() - this.cropFrameHeight()))
                .position({ x: 0, y: this.cropFrameTop() + this.cropFrameHeight() })
                .backgroundColor('#99070B12').hitTestBehavior(HitTestMode.None)
              Row().width(Math.max(0, this.cropFrameLeft())).height(this.cropFrameHeight())
                .position({ x: 0, y: this.cropFrameTop() }).backgroundColor('#99070B12').hitTestBehavior(HitTestMode.None)
              Row().width(Math.max(0, this.bgCropViewWidth - this.cropFrameLeft() - this.cropFrameWidth()))
                .height(this.cropFrameHeight()).position({ x: this.cropFrameLeft() + this.cropFrameWidth(), y: this.cropFrameTop() })
                .backgroundColor('#99070B12').hitTestBehavior(HitTestMode.None)
              Column()
                .width(this.cropFrameWidth()).height(this.cropFrameHeight())
                .position({ x: this.cropFrameLeft(), y: this.cropFrameTop() })
                .border({ width: 2, color: '#FFFFFF' })
                .borderRadius(3)
                .backgroundColor('#12000000')
                .responseRegion({ x: -CROP_HIT_MARGIN, y: -CROP_HIT_MARGIN,
                  width: this.cropFrameWidth() + 2 * CROP_HIT_MARGIN,
                  height: this.cropFrameHeight() + 2 * CROP_HIT_MARGIN })
                .priorityGesture(PanGesture({ direction: PanDirection.All, distance: 3 })
                  .onActionStart((ev: GestureEvent) => { this.startCropDrag(ev); })
                  .onActionUpdate((ev: GestureEvent) => { this.updateCropDrag(ev); })
                  .onActionEnd(() => { this.cropDrag = undefined; })
                  .onActionCancel(() => { this.cropDrag = undefined; }))
              this.buildCropGrip(0, 0, 10, 10)
              this.buildCropGrip(1, 0, 10, 10)
              this.buildCropGrip(0, 1, 10, 10)
              this.buildCropGrip(1, 1, 10, 10)
              if (this.cropFrameWidth() >= 50) {
                this.buildCropGrip(0.5, 0, 22, 6)
                this.buildCropGrip(0.5, 1, 22, 6)
              }
              if (this.cropFrameHeight() >= 50) {
                this.buildCropGrip(0, 0.5, 6, 22)
                this.buildCropGrip(1, 0.5, 6, 22)
              }
            }
          }
          .width('100%').height(this.cropStageHeight())
          .backgroundColor('#111722').borderRadius(14).clip(true)
          .onAreaChange((_oldVal: Area, newVal: Area) => {
            const width = Number(newVal.width);
            if (width > 0 && Math.abs(width - this.bgCropViewWidth) > 0.5) {
              this.cropDrag = undefined;
              this.bgCropViewWidth = width;
            }
          })

          Column({ space: 2 }) {
            Row() {
              Text(this.strings.extra['bgCropX']).fontSize(this.sz(12.5)).fontColor(this.palette.textSecondary)
              Blank()
              Text(`${Math.round(this.bgCropX * 100)}%`).fontSize(this.sz(12)).fontColor(this.palette.accent)
            }.width('100%')
            Slider({ value: Math.round(this.bgCropX * 100), min: 0, max: Math.max(1, Math.round((1 - this.bgCropWidth) * 100)), step: 1 })
              .attributeModifier(new NativeControl(this.palette.liquid))
              .enabled(this.bgCropWidth < 1)
              .selectedColor(this.palette.accent).trackColor(this.palette.bgInput)
              .onChange((value: number) => { this.bgCropX = Math.max(0, Math.min(1 - this.bgCropWidth, value / 100)); })
            Row() {
              Text(this.strings.extra['bgCropY']).fontSize(this.sz(12.5)).fontColor(this.palette.textSecondary)
              Blank()
              Text(`${Math.round(this.bgCropY * 100)}%`).fontSize(this.sz(12)).fontColor(this.palette.accent)
            }.width('100%')
            Slider({ value: Math.round(this.bgCropY * 100), min: 0, max: Math.max(1, Math.round((1 - this.bgCropHeight) * 100)), step: 1 })
              .attributeModifier(new NativeControl(this.palette.liquid))
              .enabled(this.bgCropHeight < 1)
              .selectedColor(this.palette.accent).trackColor(this.palette.bgInput)
              .onChange((value: number) => { this.bgCropY = Math.max(0, Math.min(1 - this.bgCropHeight, value / 100)); })
            Row() {
              Text(this.strings.extra['bgCropW']).fontSize(this.sz(12.5)).fontColor(this.palette.textSecondary)
              Blank()
              Text(`${Math.round(this.bgCropWidth * 100)}%`).fontSize(this.sz(12)).fontColor(this.palette.accent)
            }.width('100%')
            Slider({ value: Math.round(this.bgCropWidth * 100), min: CROP_MIN_SIZE * 100, max: 100, step: 1 })
              .attributeModifier(new NativeControl(this.palette.liquid))
              .selectedColor(this.palette.accent).trackColor(this.palette.bgInput)
              .onChange((value: number) => { this.changeCropWidth(value); })
            Row() {
              Text(this.strings.extra['bgCropH']).fontSize(this.sz(12.5)).fontColor(this.palette.textSecondary)
              Blank()
              Text(`${Math.round(this.bgCropHeight * 100)}%`).fontSize(this.sz(12)).fontColor(this.palette.accent)
            }.width('100%')
            Slider({ value: Math.round(this.bgCropHeight * 100), min: CROP_MIN_SIZE * 100, max: 100, step: 1 })
              .attributeModifier(new NativeControl(this.palette.liquid))
              .selectedColor(this.palette.accent).trackColor(this.palette.bgInput)
              .onChange((value: number) => { this.changeCropHeight(value); })
          }.width('100%')

          Row({ space: 10 }) {
            Button(this.strings.cancel, { type: ButtonType.Capsule }).layoutWeight(1).height(44)
              .fontSize(this.sz(14)).fontColor(this.palette.textPrimary).backgroundColor(this.palette.bgInput)
              .enabled(!this.bgCropBusy)
              .onClick(() => { this.showBgCrop = false; this.bgCropUri = ''; })
            Button(this.bgCropBusy ? '…' : this.strings.extra['bgCropConfirm'], { type: ButtonType.Capsule })
              .layoutWeight(1).height(44).fontSize(this.sz(14)).fontColor('#FFFFFF').backgroundColor(this.palette.accent)
              .enabled(!this.bgCropBusy)
              .onClick(() => { this.confirmBackgroundCrop(); })
          }.width('100%').margin({ top: 4, bottom: 4 })
        }
        .width('92%').constraintSize({ maxWidth: 620 }).padding(22)
        .attributeModifier(new GlassSurface(this.palette, 'dialog'))
        .transition(layerTransition())
        .margin({ top: 22, bottom: 22 })
      }
      .width('100%').constraintSize({ maxHeight: '100%' })
    }
    .width('100%').height('100%')
  }

  @Builder
  buildLanguageSubPage() {
    Column({ space: 12 }) {
      SearchField({
        palette: this.palette, hint: this.strings.searchLanguagePlaceholder,
        value: this.langSearchQuery, textSize: this.sz(14),
        onEdit: (value: string) => { this.langSearchQuery = value; }
      })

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
              SymbolGlyph($r('sys.symbol.checkmark')).fontSize(14).fontColor([this.palette.accent])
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
    .transition(this.settingsTransition(28))
  }

  @Builder
  buildNetworkSubPage() {
    Column({ space: 14 }) {
      if (this.isRunning) {
        Row({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.exclamationmark_triangle')).fontSize(16).fontColor([this.palette.warning])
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
      .borderRadius(24)
      .attributeModifier(new GlassSurface(this.palette))

      Column() {
        Row({ space: 12 }) {
          Text(this.strings.stackMode)
            .fontSize(this.sz(15))
            .fontWeight(FontWeight.Medium)
            .fontColor(!this.isRunning ? this.palette.textPrimary : this.palette.textMuted)
            .layoutWeight(1)
          Text(this.getStackLabel()).fontSize(this.sz(13.5)).fontColor(!this.isRunning ? this.palette.accent : this.palette.textMuted)
          SymbolGlyph($r('sys.symbol.chevron_down')).fontSize(13).fontColor([this.palette.textMuted])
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
            .fontColor(!this.isRunning && !this.isBusy ? this.palette.textPrimary : this.palette.textMuted)
            .layoutWeight(1)
          Text(this.getAccessModeLabel()).fontSize(this.sz(13.5)).fontColor(!this.isRunning && !this.isBusy ? this.palette.accent : this.palette.textMuted)
          SymbolGlyph($r('sys.symbol.chevron_down')).fontSize(13).fontColor([this.palette.textMuted])
        }
        .width('100%').constraintSize({ minHeight: 54 }).padding({ left: 16, right: 16 })
        .backgroundColor(this.resolveBg('row_access_mode', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
        .enabled(!this.isRunning && !this.isBusy)
        .borderRadius(15).hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          if (!this.isRunning && !this.isBusy) {
            this.handleHover('row_access_mode', isHover);
          }
        })
        .onTouch((ev: TouchEvent) => {
          if (!this.isRunning && !this.isBusy) {
            this.handleTouch('row_access_mode', ev);
          }
        })
        .onMouse((ev: MouseEvent) => {
          if (this.isRunning || this.isBusy) { return; }
          if (ev.button === MouseButton.Right && ev.action === MouseAction.Press) {
            ev.stopPropagation();
            this.sharedMenu = MenuAnchor.at('access', ev.windowX, ev.windowY);
          }
        })
        .gesture(LongPressGesture({ duration: 480 }).onAction((ev: GestureEvent) => {
          if (this.isRunning || this.isBusy) { return; }
          const finger = ev.fingerList[0];
          if (finger) {
            this.sharedMenu = MenuAnchor.at('access', finger.globalX, finger.globalY);
          }
        }))
        .onClick((event: ClickEvent) => {
          if (this.isRunning || this.isBusy) { return; }
          this.clearHover();
          this.sharedMenu = new MenuAnchor('access', event);
        })

        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })

        SettingValueRow({
          title: this.strings.accessControlPackages,
          value: `${this.netSettings.accessControlPackages.length}`,
          isEnabled: !this.isBusy,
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
    .transition(this.settingsTransition(28))
  }

  private openAddAppModal(): void {
    this.newBundleInput = '';
    this.onStoreQueryChange('');
    this.storeSearchResults = [];
    this.storeSearchMessage = '';
    this.showAddAppModal = true;
  }

  private closeAddAppModal(): void {
    this.showAddAppModal = false;
    this.newBundleInput = '';
    this.onStoreQueryChange('');
    this.clearHover();
  }

  @State private addSpace: number = 600;

  private addCompact(): boolean {
    return this.addSpace < 440 * Math.max(1, this.fontScale);
  }

  private hasStoreRows(): boolean {
    return !this.storeSearching && this.storeSearchResults.length > 0;
  }

  @Builder
  buildBundleEntry() {
    Row({ space: 8 }) {
      SearchField({
        palette: this.palette, hint: this.strings.addBundlePlaceholder, search: false, fieldHeight: this.addCompact() ? 36 : 44,
        value: this.newBundleInput, textSize: this.sz(14),
        onEdit: (value: string) => { this.newBundleInput = value; },
        onCommit: () => {
          if (this.addCustomBundle(this.newBundleInput)) {
            this.showAddAppModal = false;
            this.appCategory = 'selected';
          }
        }
      }).layoutWeight(1)
      Button(this.strings.addText)
        .height(this.addCompact() ? 36 : 44)
        .fontSize(this.sz(13.5))
        .fontColor('#FFFFFF')
        .backgroundColor(this.resolveBg('modal_app_add', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed))
        .borderRadius(22)
        .hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          this.handleHover('modal_app_add', isHover);
        })
        .onTouch((ev: TouchEvent) => {
          this.handleTouch('modal_app_add', ev);
        })
        .onClick(() => {
          if (this.addCustomBundle(this.newBundleInput)) {
            this.clearHover();
            this.showAddAppModal = false;
            this.appCategory = 'selected';
          }
        })
    }
    .width('100%')
  }

  @Builder
  buildStoreEntry() {
    Row({ space: 8 }) {
      SearchField({
        palette: this.palette, hint: this.strings.extra['storeSearchPlaceholder'],
        fieldHeight: this.addCompact() ? 36 : 44, value: this.storeSearchQuery, textSize: this.sz(14),
        onEdit: (value: string) => { this.onStoreQueryChange(value); },
        onCommit: () => { this.runStoreSearch(); }
      }).layoutWeight(1)

      Button(this.storeSearching ? this.strings.extra['storeSearching'] : this.strings.extra['storeSearchButton'])
        .height(this.addCompact() ? 36 : 44)
        .fontSize(this.sz(13.5))
        .fontColor('#FFFFFF')
        .backgroundColor(this.resolveBg('store_search', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed))
        .borderRadius(22)
        .enabled(!this.storeSearching && this.storeSearchQuery.trim().length > 0)
        .opacity(this.storeSearching || this.storeSearchQuery.trim().length === 0 ? 0.55 : 1.0)
        .hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          this.handleHover('store_search', isHover);
        })
        .onTouch((ev: TouchEvent) => {
          this.handleTouch('store_search', ev);
        })
        .onClick(() => {
          this.runStoreSearch();
        })
    }
    .width('100%')
  }

  @Builder
  buildStoreRow(item: StoreSearchItem) {
    Row({ space: 10 }) {
      Stack() {
        Row() {
          Image(inferAppVisual(item.bundleName).icon)
            .width(20)
            .height(20)
            .fillColor('#FFFFFF')
        }
        .width(38)
        .height(38)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(inferAppVisual(item.bundleName).color)
        .borderRadius(10)
        if (item.iconUrl.length > 0) {
          Image(item.iconUrl)
            .width(38)
            .height(38)
            .borderRadius(10)
            .clip(true)
            .objectFit(ImageFit.Cover)
            .draggable(false)
        }
      }
      .width(38)
      .height(38)

      Column({ space: 2 }) {
        Text(item.name)
          .fontSize(this.sz(14))
          .fontWeight(600)
          .fontColor(this.palette.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (item.developer.length > 0) {
          Text(item.developer)
            .fontSize(this.sz(11.5))
            .fontColor(this.palette.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        Text(item.bundleName)
          .fontSize(this.sz(11))
          .fontColor(this.palette.textMuted)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Button(this.isBundleSelected(item.bundleName)
        ? this.strings.extra['storeAdded'] : this.strings.extra['storeAdd'])
        .height(32)
        .fontSize(this.sz(12.5))
        .constraintSize({ maxWidth: '40%' })
        .labelStyle({ maxLines: 2, minFontSize: 10, maxFontSize: this.sz(12.5) })
        .fontColor(this.isBundleSelected(item.bundleName) ? this.palette.success : '#FFFFFF')
        .backgroundColor(this.isBundleSelected(item.bundleName) ? this.palette.bgSuccessSoft : this.palette.accent)
        .borderRadius(10)
        .enabled(!this.isBundleSelected(item.bundleName))
        .onClick(() => {
          this.addStoreApp(item);
        })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 9, bottom: 9 })
  }

  @Builder
  buildAddAppModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column().width('100%').height('100%').backgroundColor(Color.Transparent)
        .onClick(() => { this.closeAddAppModal(); })

      Column({ space: this.addCompact() ? 6 : 12 }) {
        Row({ space: 8 }) {
          if (this.addSpace < 260) {
            Column() { this.buildStoreEntry() }.layoutWeight(1)
          } else {
            Text(this.strings.extra['addApp'])
              .fontSize(this.sz(18)).fontWeight(600).fontColor(this.palette.textPrimary)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
          }
          SymbolGlyph($r('sys.symbol.xmark')).fontSize(14).fontColor([this.palette.textSecondary])
            .padding(9).borderRadius(16).backgroundColor(this.palette.bgInput)
            .onClick(() => { this.closeAddAppModal(); })
        }.width('100%')

        if (this.addSpace >= 260 || !this.hasStoreRows()) {
          this.buildBundleEntry()
        }
        if (!this.addCompact()) {
          Divider().color(this.palette.divider).strokeWidth(0.5)
          Column({ space: 4 }) {
            Text(this.strings.extra['storeSearchTitle'])
              .fontSize(this.sz(15)).fontWeight(600).fontColor(this.palette.textPrimary)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.strings.extra['storeSearchHint'])
              .fontSize(this.sz(12)).lineHeight(this.sz(17)).fontColor(this.palette.textSecondary)
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          }.width('100%').alignItems(HorizontalAlign.Start)
        }
        if (this.addSpace >= 260) {
          this.buildStoreEntry()
        }
        if (this.storeSearching) {
          Row({ space: 8 }) {
            LoadingProgress()
              .width(18)
              .height(18)
              .color(this.palette.accent)
            Text(this.strings.extra['storeSearching'])
              .fontSize(this.sz(12.5))
              .fontColor(this.palette.textSecondary)
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .padding({ top: 4, bottom: 6 })
        } else if (this.storeSearchMessage.length > 0) {
          Text(this.storeSearchMessage)
            .width('100%')
            .fontSize(this.sz(12.5))
            .fontColor(this.palette.textMuted)
            .textAlign(TextAlign.Center)
            .padding({ top: 4, bottom: 6 })
        }
        if (this.hasStoreRows()) {
          List() {
            ForEach(this.storeSearchResults, (item: StoreSearchItem) => {
              ListItem() { this.buildStoreRow(item) }
            }, (item: StoreSearchItem) => item.bundleName)
          }
          .width('100%').layoutWeight(1)
          .divider({ strokeWidth: 0.5, color: this.palette.divider, startMargin: 60, endMargin: 12 })
          .backgroundColor(this.palette.bgInput)
          .borderRadius(18).clip(true)
          .scrollBar(BarState.Auto)
        }
      }
      .width('92%')
      .height(this.hasStoreRows() ? Math.min(this.addSpace * 0.94,
        (this.addCompact() ? 180 : 320) + Math.min(5, this.storeSearchResults.length) * 74 * Math.max(1, this.fontScale)) : 'auto')
      .constraintSize({ maxWidth: 560, maxHeight: '94%' })
      .padding(this.addCompact() ? 12 : 20)
      .attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())
    }
    .width('100%').height('100%')
    .onAreaChange((_: Area, area: Area) => { this.addSpace = Number(area.height); })
  }

  @Builder
  buildAccessControlSubPage() {
    Column({ space: 12 }) {
      Text(this.strings.accessControlPackagesDesc)
        .fontSize(this.sz(13))
        .fontColor(this.palette.textMuted)
        .alignSelf(ItemAlign.Start)

      SearchField({
        palette: this.palette, hint: this.strings.searchAppPlaceholder,
        value: this.appSearchQuery, textSize: this.sz(14),
        onEdit: (value: string) => { this.appSearchQuery = value; }
      })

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

      if (this.getCustomBundles().length > 0 && (this.appCategory === 'custom' || this.appCategory === 'store' || this.appCategory === 'all' || this.appCategory === 'selected' || this.appCategory === 'installed')) {
        Column() {
          ForEach(this.getCustomBundles(), (pkg: string, idx: number) => {
            if (idx > 0) {
              Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 14, right: 14 })
            }
            Row({ space: 10 }) {
              Stack() {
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
                if (this.customAppIcon(pkg).length > 0) {
                  Image(this.customAppIcon(pkg))
                    .width(36)
                    .height(36)
                    .borderRadius(10)
                    .clip(true)
                    .objectFit(ImageFit.Cover)
                    .draggable(false)
                    .border({ width: 0.5, color: this.palette.border })
                }
              }
              .width(36)
              .height(36)

              Column({ space: 2 }) {
                Text(this.customAppLabel(pkg))
                  .fontSize(this.sz(14))
                  .fontWeight(600)
                  .fontColor(this.palette.textPrimary)
                Text(this.customAppDeveloper(pkg))
                  .fontSize(this.sz(11.5))
                  .fontColor(this.palette.textMuted)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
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
        .borderRadius(22)
        .clip(true)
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
        .borderRadius(22)
      } else if (this.appCategory === 'store') {
        Column() {
          Text(this.strings.extra['storeEmpty'])
            .fontSize(this.sz(13))
            .fontColor(this.palette.textMuted)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 28, bottom: 28 })
        .backgroundColor(this.palette.bgCard)
        .borderRadius(22)
      }

      if (this.appCategory !== 'custom' && this.appCategory !== 'store') {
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
        .borderRadius(22)
        .clip(true)
      }

      Text(this.strings.accessControlNote)
        .fontSize(this.sz(11.5))
        .fontColor(this.palette.textMuted)
        .padding({ top: 4 })
    }
    .transition(this.settingsTransition(28))
  }

  @Builder
  buildOverrideSubPage() {
    Column({ space: 14 }) {
      Column() {
        this.presetDnsSwitch()
      }
      .width('100%')
      .borderRadius(18)
      .clip(true)
      .attributeModifier(new GlassSurface(this.palette))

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
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'ov_ipv6', this.overrideSettings.ipv6);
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
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'ov_logLevel', this.overrideSettings.logLevel, ['default', 'info', 'warning', 'error', 'debug', 'silent']);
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
          title: this.strings.extra['dnsProxyNameserver'],
          value: this.overrideSettings.dnsProxyNameserver ||
            (this.overrideSettings.oneClickDns ? this.strings.extra['nodeDnsAuto'] : this.strings.dontModify),
          isEnabled: !this.isBusy,
          fontScale: this.fontScale,
          palette: this.palette,
          onTap: () => {
            this.openFieldEditor('dnsProxyNameserver', this.strings.extra['dnsProxyNameserver'],
              this.overrideSettings.dnsProxyNameserver, false);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsEnable,
          value: this.getTriStateLabel(this.overrideSettings.dnsEnable),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'ov_dnsEnable', this.overrideSettings.dnsEnable);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsPreferH3,
          value: this.getTriStateLabel(this.overrideSettings.dnsPreferH3),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'ov_dnsPreferH3', this.overrideSettings.dnsPreferH3);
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
          desc: this.strings.extra['systemDnsHint'],
          isOn: this.overrideSettings.appendSystemDns,
          isEnabled: !this.isBusy,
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
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'ov_dnsIpv6', this.overrideSettings.dnsIpv6);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsUseHosts,
          value: this.getTriStateLabel(this.overrideSettings.dnsUseHosts),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'ov_dnsUseHosts', this.overrideSettings.dnsUseHosts);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsEnhancedMode,
          value: this.optionLabel(this.overrideSettings.dnsEnhancedMode),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'ov_dnsEnhancedMode', this.overrideSettings.dnsEnhancedMode, ['default', 'fake-ip', 'redir-host', 'normal']);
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
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'ov_fakeIpFilterMode', this.overrideSettings.fakeIpFilterMode, ['default', 'blacklist', 'whitelist']);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.dnsFallbackGeoip,
          value: this.getTriStateLabel(this.overrideSettings.dnsFallbackGeoip),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'ov_dnsFallbackGeoip', this.overrideSettings.dnsFallbackGeoip);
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
    .transition(this.settingsTransition(28))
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
          helpText: this.strings.extra['unifiedDelayHint'],
          value: this.getTriStateLabel(this.metaSettings.unifiedDelay),
          isEnabled: !this.isBusy,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_unifiedDelay', this.metaSettings.unifiedDelay);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.geodataMode,
          value: this.getTriStateLabel(this.metaSettings.geodataMode),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_geodataMode', this.metaSettings.geodataMode);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.tcpConcurrent,
          value: this.getTriStateLabel(this.metaSettings.tcpConcurrent),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_tcpConcurrent', this.metaSettings.tcpConcurrent);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.findProcessMode,
          value: this.optionLabel(this.metaSettings.findProcessMode),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_findProcessMode', this.metaSettings.findProcessMode, ['default', 'off', 'strict', 'always']);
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
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_snifferEnable', this.metaSettings.snifferEnable);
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
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_snifferHttpOverrideDest', this.metaSettings.snifferHttpOverrideDest);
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
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_snifferTlsOverrideDest', this.metaSettings.snifferTlsOverrideDest);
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
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_snifferQuicOverrideDest', this.metaSettings.snifferQuicOverrideDest);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.forceDnsMapping,
          value: this.getTriStateLabel(this.metaSettings.snifferForceDnsMapping),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_snifferForceDnsMapping', this.metaSettings.snifferForceDnsMapping);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.parsePureIp,
          value: this.getTriStateLabel(this.metaSettings.snifferParsePureIp),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_snifferParsePureIp', this.metaSettings.snifferParsePureIp);
          }
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 16, right: 16 })
        SettingValueRow({
          title: this.strings.overrideDest,
          value: this.getTriStateLabel(this.metaSettings.snifferOverrideDest),
          isEnabled: true,
          fontScale: this.fontScale,
          palette: this.palette,
          dropdown: true,
          onMenu: (x: number, y: number) => {
            this.openOptionMenu(x, y, 'meta_snifferOverrideDest', this.metaSettings.snifferOverrideDest);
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
      .borderRadius(24)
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
    .transition(this.settingsTransition(28))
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
      .borderRadius(24)
      .attributeModifier(new GlassSurface(this.palette))
    }
    .transition(this.settingsTransition(28))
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
            SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([this.palette.textMuted])
          }
        }
        .width('100%')
        .constraintSize({ minHeight: 60 })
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
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 58, right: 14 })
        this.buildNavRow('link_mihomo', '⚙', 'MetaCubeX / mihomo (v1.19.36 · GPL-3.0)', MIHOMO_GITHUB_URL, () => {
          openExternalUrl(MIHOMO_GITHUB_URL, this.getUIContext());
        })
        Divider().color(this.palette.divider).strokeWidth(0.5).margin({ left: 58, right: 14 })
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
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([this.palette.textMuted])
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
    .transition(this.settingsTransition(28))
  }

  @Builder
  buildFieldEditorModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.editDialogField = '';
          this.clearHover();
        })

      Column() {
        Scroll() {
          Column({ space: 20 }) {
            Text(this.editDialogTitle)
              .fontSize(this.sz(19))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
              .width('100%').textAlign(TextAlign.Center)

            TextInput({ text: this.editDialogValue })
              .height(48)
              .cancelButton({ style: CancelButtonStyle.INPUT })
              .enterKeyType(EnterKeyType.Done)
              .onSubmit(() => { this.commitFieldEditor(); })
              .type(this.editDialogNumeric ? InputType.Number : InputType.Normal)
              .fontSize(this.sz(16))
              .fontColor(this.palette.textPrimary)
              .backgroundColor(this.palette.bgInput)
              .borderRadius(24)
              .padding({ left: 18, right: 16 })
              .onChange((v: string) => {
                this.editDialogValue = v;
              })

            Row({ space: 12 }) {
              Button(this.strings.cancel)
                .layoutWeight(1)
                .height(44)
                .fontColor(this.palette.accent)
                .backgroundColor(this.resolveBg('edit_cancel', this.palette.bgInput, this.palette.bgHover, this.palette.bgPressed))
                .borderRadius(22).hoverEffect(HoverEffect.None)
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
                .height(44)
                .fontColor('#FFFFFF')
                .backgroundColor(this.resolveBg('edit_confirm', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed))
                .borderRadius(22).hoverEffect(HoverEffect.None)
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
      .padding({ top: 24, left: 20, right: 20, bottom: 18 })
      .attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildDnsConfirm() {
    Stack({ alignContent: Alignment.Center }) {
      Column().width('100%').height('100%').backgroundColor(Color.Transparent)
        .onClick(() => { this.cancelDnsConfirm(); })
      Column({ space: 16 }) {
        Text(this.strings.extra['dnsConfirmTitle'])
          .fontSize(this.sz(19)).fontWeight(FontWeight.Bold).fontColor(this.palette.textPrimary)
        Scroll() {
          Text(this.strings.extra['dnsConfirmBody'])
            .fontSize(this.sz(14)).fontColor(this.palette.textSecondary).lineHeight(this.sz(22))
        }.width('100%').flexShrink(1)
        Row({ space: 12 }) {
          Button(this.strings.extra['dnsKeepOff']).layoutWeight(1).height(48)
            .labelStyle({ maxLines: 2, minFontSize: 10, maxFontSize: this.sz(14) })
            .fontColor(this.palette.accent).backgroundColor(this.palette.bgInput).borderRadius(22)
            .onClick(() => { this.cancelDnsConfirm(); })
          Button(this.strings.extra['dnsEnableAnyway']).layoutWeight(1).height(48)
            .labelStyle({ maxLines: 2, minFontSize: 10, maxFontSize: this.sz(14) })
            .fontColor(Color.White).backgroundColor(this.palette.accent).borderRadius(22)
            .onClick(() => {
              const path = this.pendingDnsPath;
              this.cancelDnsConfirm();
              if (path && path === this.dnsProfilePath && !this.isBusy) { this.applyPresetDns(true); }
            })
        }.width('100%')
      }
      .width('86%').constraintSize({ maxWidth: 400, maxHeight: '88%' })
      .padding({ top: 24, left: 22, right: 22, bottom: 18 })
      .attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())
    }.width('100%').height('100%')
  }

  @Builder
  buildResetConfirmModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.showResetModal = false;
          this.clearHover();
        })

      Column() {
        Scroll() {
          Column({ space: 14 }) {
            Text(this.strings.resetOverride)
              .fontSize(this.sz(19))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
            Text(this.strings.resetOverrideConfirm)
              .fontSize(this.sz(14))
              .fontColor(this.palette.textSecondary)
              .textAlign(TextAlign.Center).lineHeight(this.sz(22)).margin({ bottom: 6 })
            Row({ space: 12 }) {
              Button(this.strings.cancel)
                .layoutWeight(1)
                .height(44)
                .fontColor(this.palette.accent)
                .backgroundColor(
                  this.resolveBg('reset_ov_cancel', this.palette.bgInput, this.palette.bgHover, this.palette.bgPressed)
                )
                .borderRadius(22).hoverEffect(HoverEffect.None)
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
                .height(44)
                .fontColor('#FFFFFF')
                .backgroundColor(
                  this.resolveBg('reset_ov_confirm', this.palette.danger, this.palette.bgDangerHover, this.palette.bgDangerPressed)
                )
                .borderRadius(22).hoverEffect(HoverEffect.None)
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
      .padding({ top: 24, left: 20, right: 20, bottom: 18 })
      .attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())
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
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.showResetMetaModal = false;
          this.clearHover();
        })

      Column() {
        Scroll() {
          Column({ space: 14 }) {
            Text(this.strings.resetMeta)
              .fontSize(this.sz(19))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
            Text(this.strings.resetMetaConfirm)
              .fontSize(this.sz(14))
              .fontColor(this.palette.textSecondary)
              .textAlign(TextAlign.Center).lineHeight(this.sz(22)).margin({ bottom: 6 })
            Row({ space: 12 }) {
              Button(this.strings.cancel)
                .layoutWeight(1)
                .height(44)
                .fontColor(this.palette.accent)
                .backgroundColor(
                  this.resolveBg('reset_meta_cancel', this.palette.bgInput, this.palette.bgHover, this.palette.bgPressed)
                )
                .borderRadius(22).hoverEffect(HoverEffect.None)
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
                .height(44)
                .fontColor('#FFFFFF')
                .backgroundColor(
                  this.resolveBg('reset_meta_confirm', this.palette.danger, this.palette.bgDangerHover, this.palette.bgDangerPressed)
                )
                .borderRadius(22).hoverEffect(HoverEffect.None)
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
      .padding({ top: 24, left: 20, right: 20, bottom: 18 })
      .attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildDialogs() {
    if (this.editDialogField.length > 0) {
      this.buildFieldEditorModal()
    } else if (this.showDnsConfirm) {
      this.buildDnsConfirm()
    } else if (this.showResetModal) {
      this.buildResetConfirmModal()
    } else if (this.showResetMetaModal) {
      this.buildResetMetaConfirmModal()
    } else if (this.showBgCrop) {
      this.buildBackgroundCropModal()
    } else if (this.showAddAppModal) {
      this.buildAddAppModal()
    }
  }

  build() {
    Stack() {
      Column() {
        Row({ space: 8 }) {
          if (this.subPage.length > 0) {
            SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(19).fontColor([this.palette.textPrimary])
              .padding(10)
              .borderRadius(22)
              .attributeModifier(new GlassSurface(this.palette, 'control', this.palette.bgCard))
              .hoverEffect(HoverEffect.None)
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
            .fontSize(this.sz(this.subPage.length > 0 ? 20 : 26)).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.textPrimary)
            .layoutWeight(1)
          if (this.subPage === 'access_control') {
            Button('＋ ' + this.strings.extra['addApp'], { type: ButtonType.Capsule })
              .height(38)
              .constraintSize({ maxWidth: '40%' })
              .padding({ left: 12, right: 12 })
              .labelStyle({ maxLines: 2, minFontSize: 10, maxFontSize: this.sz(13.5) })
              .fontWeight(600)
              .fontColor('#FFFFFF')
              .accessibilityText(this.strings.extra['addApp'])
              .backgroundColor(this.resolveBg('app_add_modal', this.palette.accent,
                this.palette.bgAccentHover, this.palette.bgAccentPressed))
              .hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => { this.handleHover('app_add_modal', isHover); })
              .onTouch((ev: TouchEvent) => { this.handleTouch('app_add_modal', ev); })
              .onClick(() => {
                this.clearHover();
                this.openAddAppModal();
              })
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 10 })

        Scroll() {
          Column() {
            if (this.subPage === '') {
              this.buildMainSettings()
            } else if (this.subPage === 'app') {
              this.buildAppSubPage()
            } else if (this.subPage === 'background') {
              this.buildBackgroundSubPage()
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
            } else if (this.subPage === 'notice') {
              this.buildNoticeSubPage()
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 4, bottom: 32 + this.dockInset })
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: 820 })
      .opacity(this.dialogOwner === 'settings' ? 0.64 : 1)
      .enabled(this.dialogOwner !== 'settings')

      if (this.sharedMenu.key.startsWith('option:')) {
        GlassMenu({ palette: this.palette, menuWidth: 196 }) {
          this.buildOptionMenu()
        }
      }
      if (this.sharedMenu.key === 'theme') {
        GlassMenu({ palette: this.palette, menuWidth: 196 }) {
          this.buildThemeMenu()
        }
      }
      if (this.sharedMenu.key === 'stack') {
        GlassMenu({ palette: this.palette, menuWidth: 196 }) {
          this.buildStackMenu()
        }
      }
      if (!this.isRunning && !this.isBusy && this.sharedMenu.key === 'access') {
        GlassMenu({ palette: this.palette, menuWidth: 222 }) {
          this.buildAccessModeMenu()
        }
      }
      this.buildDialogs()
    }
    .width('100%')
    .height('100%')
  }
}
