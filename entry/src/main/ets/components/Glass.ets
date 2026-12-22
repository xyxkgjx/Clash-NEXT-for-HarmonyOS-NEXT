import { curves, uiMaterial } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { ThemePalette } from '../model/Types';

export function surfaceTint(rgb: string, transparency: number): string {
  const alpha = Math.round(255 * (100 - Math.max(0, Math.min(100, transparency))) / 100);
  return '#' + alpha.toString(16).padStart(2, '0') + rgb;
}

// Use one timing family for direct manipulation, page changes and floating layers.
export function settle(): ICurve {
  return curves.interpolatingSpring(0, 1, 340, 32);
}

export function layerTransition(): TransitionEffect {
  const enter = TransitionEffect.translate({ y: 14 }).combine(TransitionEffect.scale({ x: 0.96, y: 0.96 }))
    .combine(TransitionEffect.opacity(0)).animation({ duration: 320, curve: settle() });
  return TransitionEffect.asymmetric(enter, TransitionEffect.opacity(0).animation({ duration: 130, curve: Curve.EaseIn }));
}

function supportsLight(): boolean {
  if (deviceInfo.sdkApiVersion < 26) { return false; }
  try {
    return uiMaterial.isImmersiveMaterialSupported() &&
      uiMaterial.getMaterialInfo().state !== uiMaterial.MaterialState.DISABLE;
  } catch (_) {
    return false;
  }
}

// Only a few floating surfaces sample what is behind them. Scrolling cards use a flat tint.
export class GlassSurface implements AttributeModifier<CommonAttribute> {
  private palette: ThemePalette;
  private role: string;
  private tint: ResourceColor;

  constructor(palette: ThemePalette, role: string = 'card', tint?: ResourceColor) {
    this.palette = palette;
    this.role = role;
    this.tint = tint ?? palette.bgCard;
  }

  private applyLight(view: CommonAttribute): boolean {
    if (deviceInfo.sdkApiVersion < 26) { return false; }
    if (deviceInfo.apiAvailable('26.0.0')) {
      if (!this.palette.liquid || !supportsLight()) {
        view.systemMaterial(undefined);
        return false;
      }
      try {
        const rail = this.role === 'railLight';
        view.systemMaterial(new uiMaterial.ImmersiveMaterial({
          style: rail ? uiMaterial.ImmersiveStyle.THIN : uiMaterial.ImmersiveStyle.REGULAR,
          materialColor: rail ? undefined : this.tint,
          applyShadow: !rail,
          interactive: true,
          lightEffect: { color: '#AAFFFFFF' }
        }));
        return true;
      } catch (_) {
        view.systemMaterial(undefined);
        return false;
      }
    }
    return false;
  }

  applyNormalAttribute(view: CommonAttribute): void {
    const dark = this.palette.isDark;
    const control = this.role === 'control';
    if (this.role === 'railLight') {
      // The rail tint and content are separate siblings, independent of material support.
      if (!this.applyLight(view)) { view.backdropBlur(32); }
      return;
    }
    if (control && this.applyLight(view)) { return; }
    if (this.role === 'dialog') {
      // Keep the tint independent of the device material setting for readable text.
      view.backgroundBlurStyle(this.palette.liquid ? BlurStyle.COMPONENT_THICK : BlurStyle.NONE);
      view.backgroundColor(this.palette.liquid ? (dark ? '#EF25272C' : '#F2FAFBFE') :
        (dark ? '#292A2E' : '#FFFFFF'));
      view.borderRadius(32);
      view.border({ width: 0.6, color: dark ? '#29FFFFFF' : '#D9FFFFFF' });
      view.shadow({ radius: 36, offsetY: 12, color: dark ? '#52000000' : '#24202E48' });
      return;
    }
    view.backgroundColor(this.tint);
    if (control) {
      view.shadow({ radius: 22, offsetY: 6, color: dark ? '#33000000' : '#16304468' });
    }
    view.border({ width: this.palette.liquid ? 0.5 : 0, color: dark ? '#20FFFFFF' : '#8CFFFFFF' });
  }
}

export class DialogMask implements AttributeModifier<CommonAttribute> {
  private dark: boolean;

  constructor(dark: boolean) { this.dark = dark; }

  applyNormalAttribute(view: CommonAttribute): void {
    view.backgroundColor(this.dark ? '#50000000' : '#28121C30');
  }
}

@Component
export struct SearchField {
  @Prop palette: ThemePalette;
  @Prop hint: string;
  @Prop value: string;
  @Prop textSize: number = 14;
  @Prop fieldHeight: number = 44;
  @Prop search: boolean = true;
  @State private focused: boolean = false;
  onEdit: (value: string) => void = () => {};
  onCommit: () => void = () => {};

  build() {
    Row({ space: 8 }) {
      if (this.search) {
        SymbolGlyph($r('sys.symbol.magnifyingglass'))
          .fontSize(17).fontColor([this.palette.accent])
      }
      TextInput({ placeholder: this.hint, text: this.value })
        .layoutWeight(1).height('100%')
        .fontSize(this.textSize).fontColor(this.palette.textPrimary)
        .placeholderColor(this.palette.isDark ? '#BFCDDE' : '#596B81')
        .placeholderFont({ size: this.textSize })
        .backgroundColor(Color.Transparent)
        .padding({ left: 0, right: 2 })
        .cancelButton({ style: CancelButtonStyle.INPUT })
        .enterKeyType(this.search ? EnterKeyType.Search : EnterKeyType.Done)
        .onFocus(() => { this.focused = true; })
        .onBlur(() => { this.focused = false; })
        .onChange((value: string) => { this.onEdit(value); })
        .onSubmit(() => { this.onCommit(); })
    }
    .width('100%').height(this.fieldHeight)
    .padding({ left: 13, right: 8 })
    .borderRadius(13)
    .backgroundColor(this.palette.isDark ? '#222C3A' : '#FFFFFF')
    .border({ width: this.focused ? 1.6 : 1, color: this.focused ? this.palette.accent :
      (this.palette.isDark ? '#576D88' : '#A2B5CE') })
    .animation({ duration: 140, curve: Curve.EaseOut })
  }
}

export class NativeControl implements AttributeModifier<CommonAttribute> {
  private enabled: boolean;

  constructor(enabled: boolean) {
    this.enabled = enabled;
  }

  applyNormalAttribute(view: CommonAttribute): void {
    if (deviceInfo.sdkApiVersion < 26) { return; }
    if (deviceInfo.apiAvailable('26.0.0')) {
      if (!supportsLight()) { return; }
      view.systemMaterial(this.enabled ? new uiMaterial.ImmersiveMaterial({ interactive: true }) :
        uiMaterial.Material.empty);
    }
  }
}

export class MenuAnchor {
  key: string;
  x: number;
  y: number;

  static at(key: string, x: number, y: number): MenuAnchor {
    const anchor = new MenuAnchor(key);
    anchor.x = x;
    anchor.y = y;
    return anchor;
  }

  constructor(key: string = '', event?: ClickEvent) {
    this.key = key;
    this.x = event?.windowX ?? 0;
    this.y = event?.windowY ?? 0;
  }
}

// Bind to the pointer position so touch, right-click and long press share the system menu.
@Component
export struct GlassMenu {
  @Consume sharedMenu: MenuAnchor;
  @Prop palette: ThemePalette;
  @Prop menuWidth: number = 188;
  @BuilderParam content: () => void;
  @State private ready: boolean = false;
  @State private anchorX: number = 0;
  @State private anchorY: number = 0;
  private openedKey: string = '';

  private menuOptions(): MenuOptions {
    // Keep the menu in the app window so its blur can sample the page behind it.
    const options: MenuOptions = {
      placement: Placement.BottomRight,
      showInSubWindow: false,
      backgroundColor: Color.Transparent,
      backgroundBlurStyle: BlurStyle.NONE,
      onDisappear: () => {
        if (this.sharedMenu.key === this.openedKey) { this.sharedMenu = new MenuAnchor(); }
      }
    };
    if (deviceInfo.apiAvailable('26.0.0')) {
      // An implicit system material would override the explicit tint and blur.
      options.systemMaterial = uiMaterial.Material.empty;
    }
    return options;
  }

  @Builder
  buildItems() {
    Menu() {
      this.content()
    }
    .constraintSize({ minWidth: this.menuWidth, maxWidth: '92%' })
    .radius(22)
    .borderRadius(22)
    .backdropBlur(this.palette.liquid ? 40 : 0)
    .backgroundColor(this.palette.bgMenu)
    .border({ width: this.palette.liquid ? 0.65 : 0,
      color: this.palette.isDark ? '#38FFFFFF' : '#B3FFFFFF' })
    .clip(true)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.ready) {
        Row()
          .width(1).height(1)
          .position({ x: this.anchorX, y: this.anchorY })
          .bindMenu(true, this.buildItems, this.menuOptions())
      }
    }
    .width('100%').height('100%')
    .onAreaChange((_: Area, area: Area) => {
      if (this.ready || Number(area.width) <= 0) { return; }
      this.openedKey = this.sharedMenu.key;
      this.anchorX = Math.max(0, this.sharedMenu.x - Number(area.globalPosition.x));
      this.anchorY = Math.max(0, this.sharedMenu.y - Number(area.globalPosition.y));
      this.ready = true;
    })
  }
}
