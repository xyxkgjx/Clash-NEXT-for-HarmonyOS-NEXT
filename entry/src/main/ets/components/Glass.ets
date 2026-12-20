import { ThemePalette } from '../model/Types';

export function surfaceTint(rgb: string, transparency: number): string {
  const alpha = Math.round(255 * (100 - Math.max(0, Math.min(100, transparency))) / 100);
  return '#' + alpha.toString(16).padStart(2, '0') + rgb;
}

// Keep the fill independent of platform material support. Only blur under
// floating layers that may have scrolling text immediately behind them.
export class GlassSurface implements AttributeModifier<CommonAttribute> {
  private palette: ThemePalette;
  private role: string;
  private tint: ResourceColor;

  constructor(palette: ThemePalette, role: string = 'card', tint?: ResourceColor) {
    this.palette = palette;
    this.role = role;
    this.tint = tint ?? palette.bgCard;
  }

  applyNormalAttribute(view: CommonAttribute): void {
    const dark = this.palette.isDark;
    const floating = this.role === 'menu' || this.role === 'sticky';
    view.backgroundColor(this.tint);
    if (floating) {
      view.backgroundEffect({ radius: this.palette.liquid ? 26 : 0, saturation: 1.16, color: Color.Transparent });
    }
    if (!this.palette.liquid) {
      view.linearGradient({ angle: 140, colors: [['#00FFFFFF', 0], ['#00FFFFFF', 1]] });
      view.border({ width: 1, color: this.palette.border });
      return;
    }
    view.linearGradient({ angle: 142, colors: [
      [dark ? '#22D4E8FF' : '#45FFFFFF', 0], ['#06FFFFFF', 0.36],
      ['#00FFFFFF', 0.72], [dark ? '#132F90FF' : '#2BFFFFFF', 1]
    ] });
    view.border({ width: 1, color: {
      top: dark ? '#60E7F4FF' : '#E8FFFFFF', left: dark ? '#32CEE7FF' : '#B8FFFFFF',
      right: dark ? '#21C6DFFF' : '#6FFFFFFF', bottom: dark ? '#36B4D3FC' : '#91FFFFFF'
    } });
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

// Draw menus in the page instead of inside an opaque system menu wrapper.
@Component
export struct GlassMenu {
  @Consume sharedMenu: MenuAnchor;
  @Prop palette: ThemePalette;
  @Prop menuWidth: number = 188;
  @State private widthVp: number = 0;
  @State private heightVp: number = 0;
  @State private xVp: number = 0;
  @State private yVp: number = 0;
  @State private revealed: boolean = false;
  @State private measuredHeight: number = 0;
  @BuilderParam content: () => void;

  private menuTop(): number {
    const top = this.sharedMenu.y - this.yVp;
    const bottom = this.heightVp - this.measuredHeight - 8;
    return Math.max(8, Math.min(bottom, top + 16 <= bottom ? top + 16 : top - this.measuredHeight - 16));
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column().width('100%').height('100%').backgroundColor('#050F2444')
        .onClick(() => { this.sharedMenu = new MenuAnchor(); })
      Scroll() {
        this.content()
      }
      .width(Math.min(this.menuWidth, Math.max(1, this.widthVp - 16)))
      .constraintSize({ maxHeight: Math.max(1, this.heightVp - 16) })
      .scrollBar(BarState.Auto).borderRadius(18).clip(true)
      .attributeModifier(new GlassSurface(this.palette, 'menu', this.palette.bgFloating))
      .opacity(this.revealed ? 1 : 0)
      .scale({ x: this.revealed ? 1 : 0.92, y: this.revealed ? 1 : 0.92,
        centerX: '88%', centerY: this.menuTop() < this.sharedMenu.y - this.yVp ? '100%' : '0%' })
      .position({
        x: Math.max(8, Math.min(this.widthVp - this.menuWidth - 8, this.sharedMenu.x - this.xVp - this.menuWidth + 20)),
        y: this.menuTop()
      })
      .onAreaChange((_before: Area, area: Area) => {
        this.measuredHeight = Number(area.height);
        if (!this.revealed && this.measuredHeight > 1 && this.widthVp > 1) {
          this.getUIContext().animateTo({ duration: 185, curve: Curve.EaseOut }, () => {
            this.revealed = true;
          });
        }
      })
    }
    .width('100%').height('100%')
    .onAreaChange((_before: Area, area: Area) => {
      this.widthVp = Number(area.width);
      this.heightVp = Number(area.height);
      this.xVp = Number(area.globalPosition.x);
      this.yVp = Number(area.globalPosition.y);
    })
  }
}
