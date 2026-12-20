import { SlidingSelection } from './SlidingSelection';
import { GlassSurface } from './Glass';
﻿import {
  AppLocaleStrings,
  formatBytes,
  formatDuration,
  formatExpireDate,
  formatSpeed,
  ProfileItem,
  ProxyGroup,
  ThemePalette,
  TrafficSnapshot,
  TunnelMode,
  ZH_STRINGS
} from '../model/Types';

import { TrafficLedger } from '../services/StorageService';

@Component
export struct DashboardView {
  @Prop ledger: TrafficLedger;
  @Prop isRunning: boolean = false;
  @Prop isBusy: boolean = false;
  @Prop currentMode: TunnelMode = 'rule';
  @Prop snapshot: TrafficSnapshot;
  @Prop activeProfile: ProfileItem | null = null;
  @Prop primaryGroup: ProxyGroup | null = null;
  @Prop primaryNodeDelay: number = 0;
  @Prop testingPrimaryDelay: boolean = false;
  @Prop downHistory: number[] = [];
  @Prop upHistory: number[] = [];
  @Prop @Watch('onHistoryTick') historyTick: number = 0;
  @Prop isWideScreen: boolean = false;
  @Prop fontScale: number = 1.0;
  @Prop palette: ThemePalette;
  @Prop strings: AppLocaleStrings = ZH_STRINGS;
  @Prop isUpdatingProfile: boolean = false;

  onToggleVpn: () => void = () => {};
  onSwitchMode: (mode: TunnelMode) => void = () => {};
  onJumpProxies: () => void = () => {};
  onJumpProfiles: () => void = () => {};
  onJumpLogs: () => void = () => {};
  onJumpNetworkSettings: () => void = () => {};
  onTestAllLatency: () => void = () => {};
  onRefreshActiveProfile: () => void = () => {};

  @State private modePreview: string = '';
  private readonly modes: TunnelMode[] = ['rule', 'global', 'direct'];

  @State private pressedKey: string = '';
  @State private hoveredKey: string = '';
  private touchStartX: number = 0;
  private touchStartY: number = 0;
  private hoverStack: string[] = [];
  private canvasSettings: RenderingContextSettings = new RenderingContextSettings(true);
  private canvasCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.canvasSettings);
  private canvasWidth: number = 0;
  private canvasHeight: number = 0;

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

  private sz(base: number): number {
    return Math.round(base * this.fontScale);
  }

  private getTelemetryTileHeight(): number {
    return Math.round(58 * Math.max(1.0, this.fontScale));
  }

  private getInfoCardHeight(): number {
    return Math.round(134 * Math.max(1.0, this.fontScale));
  }

  private getQuickActionHeight(): number {
    return Math.round(74 * Math.max(1.0, this.fontScale));
  }

  onHistoryTick(): void {
    this.redrawChart();
  }

  private redrawChart(): void {
    const w = this.canvasWidth;
    const h = this.canvasHeight;
    if (w <= 4 || h <= 4) {
      return;
    }
    const ctx = this.canvasCtx;
    ctx.clearRect(0, 0, w, h);

    ctx.strokeStyle = this.palette.isDark ? 'rgba(255,255,255,0.06)' : 'rgba(15,23,42,0.06)';
    ctx.lineWidth = 1;
    for (let g = 1; g <= 3; g++) {
      const y = (h * g) / 4;
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.lineTo(w, y);
      ctx.stroke();
    }

    const len = this.downHistory.length;
    if (len < 2) {
      return;
    }

    let maxVal = 1024;
    for (let i = 0; i < len; i++) {
      if (this.downHistory[i] > maxVal) {
        maxVal = this.downHistory[i];
      }
      if (i < this.upHistory.length && this.upHistory[i] > maxVal) {
        maxVal = this.upHistory[i];
      }
    }
    maxVal *= 1.15;

    this.drawSeries(ctx, this.upHistory, w, h, maxVal, '#10B981', 'rgba(16, 185, 129, 0.16)');
    this.drawSeries(ctx, this.downHistory, w, h, maxVal, '#3B82F6', 'rgba(59, 130, 246, 0.24)');
  }

  private drawSeries(
    ctx: CanvasRenderingContext2D,
    values: number[],
    w: number,
    h: number,
    maxVal: number,
    strokeColor: string,
    fillColor: string
  ): void {
    const n = values.length;
    if (n < 2) {
      return;
    }
    const stepX = w / Math.max(1, n - 1);
    const padBottom = 4;
    const usableH = h - 10;

    ctx.beginPath();
    for (let i = 0; i < n; i++) {
      const x = i * stepX;
      const ratio = Math.max(0, Math.min(1, values[i] / maxVal));
      const y = h - padBottom - ratio * usableH;
      if (i === 0) {
        ctx.moveTo(x, y);
      } else {
        ctx.lineTo(x, y);
      }
    }
    ctx.strokeStyle = strokeColor;
    ctx.lineWidth = 2;
    ctx.stroke();

    ctx.lineTo((n - 1) * stepX, h);
    ctx.lineTo(0, h);
    ctx.closePath();
    ctx.fillStyle = fillColor;
    ctx.fill();
  }

  private getDelayColor(delay: number): string {
    if (delay <= 0) {
      return this.palette.textMuted;
    }
    if (delay < 150) {
      return this.palette.success;
    }
    if (delay < 400) {
      return this.palette.warning;
    }
    return this.palette.danger;
  }

  private getDelaySoftBg(delay: number): string {
    if (delay <= 0) {
      return this.palette.bgChip;
    }
    if (delay < 150) {
      return this.palette.bgSuccessSoft;
    }
    if (delay < 400) {
      return this.palette.bgWarningSoft;
    }
    return this.palette.bgDangerSoft;
  }

  private getActiveProfileUsageText(): string {
    if (this.activeProfile === null) {
      return '';
    }
    return `${formatBytes(this.activeProfile.upload + this.activeProfile.download)} / ${formatBytes(this.activeProfile.total)}`;
  }

  private getActiveProfilePercent(): number {
    if (this.activeProfile === null || this.activeProfile.total <= 0) {
      return 0;
    }
    return Math.min(100, Math.round(((this.activeProfile.upload + this.activeProfile.download) / this.activeProfile.total) * 100));
  }

  private getActiveProfileUsedBytes(): number {
    if (this.activeProfile === null) {
      return 0;
    }
    return Math.min(this.activeProfile.total, this.activeProfile.upload + this.activeProfile.download);
  }

  private getActiveProfileExpireText(): string {
    if (this.activeProfile === null) {
      return '';
    }
    return `${this.strings.expiresAt}${formatExpireDate(this.activeProfile.expire, this.strings)}`;
  }

  @Builder
  buildHeroCard() {
    Column({ space: 16 }) {
      Row() {
        Row({ space: 8 }) {
          Column()
            .width(10)
            .height(10)
            .borderRadius(5)
            .backgroundColor(this.isRunning ? '#34D399' : '#94A3B8')
          Text(this.isBusy ? (this.isRunning ? this.strings.statusStopping : this.strings.statusStarting) : (this.isRunning ? this.strings.statusRunning : this.strings.statusStopped))
            .fontSize(this.sz(14))
            .fontWeight(600)
            .fontColor('#FFFFFF')
        }
        .padding({ left: 12, right: 14, top: 6, bottom: 6 })
        .borderRadius(20)
        .backgroundColor('rgba(255, 255, 255, 0.16)')

        Blank()

        if (this.isRunning && this.snapshot.uptimeSec >= 0) {
          Text(`${this.strings.uptimeLabel} ${formatDuration(this.snapshot.uptimeSec)}`)
            .fontSize(this.sz(12.5))
            .fontColor('rgba(255, 255, 255, 0.85)')
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .borderRadius(14)
            .backgroundColor('rgba(0, 0, 0, 0.18)')
        } else {
          Text(this.snapshot.coreVersion)
            .fontSize(this.sz(12))
            .fontColor('rgba(255, 255, 255, 0.72)')
        }
      }
      .width('100%')

      Row({ space: 14 }) {
        Column({ space: 6 }) {
          Text(this.activeProfile !== null ? this.activeProfile.name : this.strings.noActiveProfile)
            .fontSize(this.sz(22))
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Text(
            this.isRunning
              ? `${formatBytes(this.snapshot.upTotal + this.snapshot.downTotal)} ${this.strings.forwarded}`
              : (this.activeProfile !== null ? this.strings.tapToStart : this.strings.pleaseSelectProfile)
          )
            .fontSize(this.sz(13.5))
            .fontColor('rgba(255, 255, 255, 0.82)')
            .maxLines(2)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button({ type: ButtonType.Capsule }) {
          Row({ space: 8 }) {
            if (this.isBusy) {
              LoadingProgress().width(18).height(18).color(this.isRunning ? '#EF4444' : '#1D4ED8')
            } else {
              Text(this.isRunning ? '■' : '▶')
                .fontSize(this.sz(13))
                .fontColor(this.isRunning ? '#DC2626' : '#1D4ED8')
            }
            Text(this.isRunning ? this.strings.tapToStop : this.strings.tapToStart)
              .fontSize(this.sz(14.5))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.isRunning ? '#DC2626' : '#1D4ED8')
          }
          .padding({ left: 20, right: 20, top: 11, bottom: 11 })
        }
        .attributeModifier(new GlassSurface(this.palette, 'button',
          this.resolveBg('hero_vpn', this.palette.liquid ? '#E5FFFFFF' : '#FFFFFF', '#F1F5F9', '#E2E8F0')))
        .stateEffect(false)
        .enabled(!this.isBusy)
        .hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          if (!this.isBusy) {
            this.handleHover('hero_vpn', isHover);
          }
        })
        .onTouch((ev: TouchEvent) => {
          if (!this.isBusy) {
            this.handleTouch('hero_vpn', ev);
          }
        })
        .onClick(() => {
          this.onToggleVpn();
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Column() {
        SlidingSelection({
          selected: this.modes.indexOf(this.currentMode), count: this.modes.length,
          gap: 6, itemHeight: 34, radius: 10, fill: this.palette.liquid ? '#E6FFFFFF' : '#FFFFFF',
          indicatorStroke: '#ACFFFFFF',
          onPreview: (index: number) => { this.modePreview = index < 0 ? '' : this.modes[index]; },
          onSelect: (index: number) => this.onSwitchMode(this.modes[index])
        }) {
          Row({ space: 6 }) {
            ForEach(this.modes, (mode: TunnelMode) => {
              Row() {
                Text(mode === 'rule' ? this.strings.modeRule :
                  (mode === 'global' ? this.strings.modeGlobal : this.strings.modeDirect))
                  .fontSize(this.sz(13))
                  .fontWeight((this.modePreview || this.currentMode) === mode ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor((this.modePreview || this.currentMode) === mode ? '#0F172A' : '#E6FFFFFF')
              }
              .layoutWeight(1)
              .height(34)
              .justifyContent(FlexAlign.Center)
              .borderRadius(10)
              .backgroundColor(this.modePreview.length > 0 || this.currentMode === mode ? Color.Transparent :
                this.resolveBg('mode_' + mode, Color.Transparent, '#24FFFFFF', '#38FFFFFF'))
              .hoverEffect(HoverEffect.None)
              .onHover((hover: boolean) => this.handleHover('mode_' + mode, hover))
              .onTouch((event: TouchEvent) => this.handleTouch('mode_' + mode, event))
              .onClick(() => this.onSwitchMode(mode))
            }, (mode: TunnelMode) => mode)
          }
          .width('100%')
        }
      }
      .width('100%')
      .padding(4)
      .borderRadius(13)
      .backgroundColor('rgba(0, 0, 0, 0.20)')
    }
    .width('100%')
    .padding(20)
    .borderRadius(22)
    .linearGradient({
      angle: 135,
      colors: this.isRunning
        ? [[this.palette.heroStart, 0.0], [this.palette.heroEnd, 1.0]]
        : [[this.palette.heroIdleStart, 0.0], [this.palette.heroIdleEnd, 1.0]]
    })
  }

  @Builder
  trafficTile(title: string, today: boolean) {
    Column({ space: 4 }) {
      Text(title).fontSize(this.sz(12)).fontColor(this.palette.textSecondary)
      Text(formatBytes(today ? this.ledger.todayUp + this.ledger.todayDown : this.ledger.up + this.ledger.down)).fontSize(this.sz(19)).fontWeight(600).fontColor(this.palette.textPrimary)
      Flex({ wrap: FlexWrap.Wrap }) {
        Text(`↓ ${formatBytes(today ? this.ledger.todayDown : this.ledger.down)}   `).fontSize(this.sz(12)).fontColor(this.palette.accent)
        Text(`↑ ${formatBytes(today ? this.ledger.todayUp : this.ledger.up)}`).fontSize(this.sz(12)).fontColor(this.palette.isDark ? '#55D8BA' : '#087C69')
      }
    }.layoutWeight(1).alignItems(HorizontalAlign.Start).padding(12).borderRadius(14)
    .backgroundColor(this.palette.isDark ? '#402D4662' : '#167DAFFF')
  }

  @Builder
  buildTelemetryCard() {
    Column({ space: 14 }) {
      Row() {
        Text(this.strings.trafficChartTitle)
          .fontSize(this.sz(15))
          .fontWeight(600)
          .fontColor(this.palette.textPrimary)
        Blank()
        Row({ space: 12 }) {
          Row({ space: 5 }) {
            Column().width(8).height(8).borderRadius(4).backgroundColor('#3B82F6')
            Text(`↓ ${formatSpeed(this.snapshot.downNow)}`)
              .fontSize(this.sz(12))
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.textSecondary)
          }
          Row({ space: 5 }) {
            Column().width(8).height(8).borderRadius(4).backgroundColor('#10B981')
            Text(`↑ ${formatSpeed(this.snapshot.upNow)}`)
              .fontSize(this.sz(12))
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.textSecondary)
          }
        }
      }
      .width('100%')

      Canvas(this.canvasCtx)
        .width('100%')
        .height(92)
        .onReady(() => {
          this.canvasWidth = this.canvasCtx.width;
          this.canvasHeight = this.canvasCtx.height;
          this.redrawChart();
        })
        .onAreaChange((_oldVal: Area, newVal: Area) => {
          this.canvasWidth = Number(newVal.width);
          this.canvasHeight = Number(newVal.height);
          this.redrawChart();
        })

      Row({ space: 10 }) {
        this.trafficTile(this.strings.extra['today'], true)
        this.trafficTile(this.strings.totalTraffic, false)
      }.width('100%')

      Row({ space: 10 }) {
        Column({ space: 3 }) {
          Text(this.strings.extra['session'])
            .fontSize(this.sz(11.5))
            .fontColor(this.palette.textMuted)
          Text(`↓ ${formatBytes(this.snapshot.downTotal)} · ↑ ${formatBytes(this.snapshot.upTotal)}`)
            .fontSize(this.sz(13))
            .fontWeight(600)
            .fontColor(this.palette.textPrimary)
            .maxLines(1)
        }
        .alignItems(HorizontalAlign.Start)
        .justifyContent(FlexAlign.Center)
        .layoutWeight(1)
        .height(this.getTelemetryTileHeight())
        .padding({ left: 10, right: 10 })
        .borderRadius(12)
        .backgroundColor(this.palette.bgElevated)

        Column({ space: 3 }) {
          Text(this.strings.activeConnections)
            .fontSize(this.sz(11.5))
            .fontColor(this.palette.textMuted)
          Text(`${this.snapshot.connections}`)
            .fontSize(this.sz(13))
            .fontWeight(600)
            .fontColor(this.palette.textPrimary)
        }
        .alignItems(HorizontalAlign.Start)
        .justifyContent(FlexAlign.Center)
        .height(this.getTelemetryTileHeight())
        .padding({ left: 14, right: 14 })
        .borderRadius(12)
        .backgroundColor(this.palette.bgElevated)

        Column({ space: 3 }) {
          Text(this.strings.memoryUsage)
            .fontSize(this.sz(11.5))
            .fontColor(this.palette.textMuted)
          Text(formatBytes(this.snapshot.memory))
            .fontSize(this.sz(13))
            .fontWeight(600)
            .fontColor(this.palette.textPrimary)
        }
        .alignItems(HorizontalAlign.Start)
        .justifyContent(FlexAlign.Center)
        .height(this.getTelemetryTileHeight())
        .padding({ left: 14, right: 14 })
        .borderRadius(12)
        .backgroundColor(this.palette.bgElevated)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .borderRadius(18)
    .attributeModifier(new GlassSurface(this.palette))
  }

  @Builder
  buildCurrentNodeCard() {
    Column({ space: 12 }) {
      Row() {
        Text(this.strings.currentNodeTitle)
          .fontSize(this.sz(14.5))
          .fontWeight(600)
          .fontColor(this.palette.textPrimary)
        Blank()
        Text(`${this.strings.jumpToProxies} ›`)
          .fontSize(this.sz(13))
          .fontColor(this.palette.accent)
          .fontWeight(FontWeight.Medium)
      }
      .width('100%')
      .height(Math.round(24 * Math.max(1.0, this.fontScale)))
      .alignItems(VerticalAlign.Center)

      if (this.isRunning && this.currentMode === 'direct') {
        Row({ space: 10 }) {
          Column({ space: 4 }) {
            Text(this.strings.modeDirect)
              .fontSize(this.sz(12))
              .fontColor(this.palette.textMuted)
            Text(this.strings.directModeDesc)
              .fontSize(this.sz(15))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Text('DIRECT')
            .fontSize(this.sz(12))
            .fontWeight(600)
            .fontColor(this.palette.success)
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .borderRadius(10)
            .backgroundColor(this.palette.bgSuccessSoft)
        }
        .width('100%')
      } else if (this.isRunning && this.primaryGroup !== null) {
        Row({ space: 10 }) {
          Column({ space: 4 }) {
            Row({ space: 6 }) {
              Text(this.primaryGroup.name)
                .fontSize(this.sz(12))
                .fontColor(this.palette.textMuted)
              Text(this.currentMode === 'global' ? this.strings.modeGlobal : this.strings.modeRule)
                .fontSize(this.sz(10.5))
                .fontColor(this.palette.accent)
                .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                .borderRadius(6)
                .backgroundColor(this.palette.bgChipActive)
            }
            Text(this.primaryGroup.now.length > 0 ? this.primaryGroup.now : '-')
              .fontSize(this.sz(16))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          if (this.testingPrimaryDelay) {
            Row() {
              LoadingProgress().width(16).height(16).color(this.palette.accent)
                .accessibilityText(this.strings.testingDelay)
            }
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .borderRadius(10)
            .backgroundColor(this.palette.bgChipActive)
          } else {
            Text(this.primaryNodeDelay > 0 ? `${this.primaryNodeDelay} ms` : '--')
              .fontSize(this.sz(12.5))
              .fontWeight(600)
              .fontColor(this.getDelayColor(this.primaryNodeDelay))
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .borderRadius(10)
              .backgroundColor(this.getDelaySoftBg(this.primaryNodeDelay))
          }
        }
        .width('100%')
      } else if (this.isRunning) {
        Text(this.strings.loadingGroupsHint)
          .fontSize(this.sz(13))
          .fontColor(this.palette.textMuted)
      } else {
        Row({ space: 10 }) {
          Text(this.currentMode === 'global' ? this.strings.modeGlobal : (this.currentMode === 'direct' ? this.strings.modeDirect : this.strings.modeRule))
            .fontSize(this.sz(12))
            .fontWeight(600)
            .fontColor(this.palette.accent)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .borderRadius(8)
            .backgroundColor(this.palette.bgChipActive)
          Text(this.strings.startVpnToManageProxies)
            .fontSize(this.sz(13))
            .fontColor(this.palette.textMuted)
            .layoutWeight(1)
            .maxLines(2)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
    }
    .width('100%')
    .height(this.getInfoCardHeight())
    .justifyContent(FlexAlign.SpaceBetween)
    .padding(16)
    .borderRadius(18)
    .attributeModifier(new GlassSurface(this.palette, 'button', this.resolveBg('dash_current_node', this.palette.bgCard, this.palette.bgHover, this.palette.bgPressed)))
    .hoverEffect(HoverEffect.None)
    .onHover((isHover: boolean) => {
      this.handleHover('dash_current_node', isHover);
    })
    .onTouch((ev: TouchEvent) => {
      this.handleTouch('dash_current_node', ev);
    })
    .onClick(() => {
      this.onJumpProxies();
    })
  }

  @Builder
  buildSubscriptionCard() {
    Column({ space: 12 }) {
      Row() {
        Text(this.strings.subscriptionTitle)
          .fontSize(this.sz(14.5))
          .fontWeight(600)
          .fontColor(this.palette.textPrimary)
        Blank()
        if (this.activeProfile !== null && this.activeProfile.type === 'url') {
          if (this.isUpdatingProfile) {
            LoadingProgress().width(18).height(18).color(this.palette.accent)
          } else {
            Text('↻')
              .fontSize(this.sz(17))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.accent)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(8)
              .backgroundColor(this.resolveBg('dash_sub_refresh', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
              .hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                this.handleHover('dash_sub_refresh', isHover);
              })
              .onTouch((ev: TouchEvent) => {
                this.handleTouch('dash_sub_refresh', ev);
              })
              .onClick(() => {
                this.onRefreshActiveProfile();
              })
          }
        }
      }
      .width('100%')
      .height(Math.round(24 * Math.max(1.0, this.fontScale)))
      .alignItems(VerticalAlign.Center)

      if (this.activeProfile !== null) {
        if (this.activeProfile.total > 0) {
          Column({ space: 8 }) {
            Row() {
              Text(this.getActiveProfileUsageText())
                .fontSize(this.sz(13.5))
                .fontWeight(600)
                .fontColor(this.palette.textPrimary)
              Blank()
              Text(`${this.getActiveProfilePercent()}%`)
                .fontSize(this.sz(12.5))
                .fontColor(this.palette.accent)
                .fontWeight(600)
            }
            .width('100%')

            Progress({
              value: this.getActiveProfileUsedBytes(),
              total: this.activeProfile.total,
              type: ProgressType.Linear
            })
              .width('100%')
              .height(6)
              .color(this.palette.accent)
              .backgroundColor(this.palette.bgInput)

            Text(this.getActiveProfileExpireText())
              .fontSize(this.sz(12))
              .fontColor(this.palette.textMuted)
          }
          .width('100%')
        } else {
          Column({ space: 4 }) {
            Text(this.activeProfile.name)
              .fontSize(this.sz(14))
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.textPrimary)
            Text(this.activeProfile.type === 'url' ? this.strings.urlTag : this.strings.localFileTag)
              .fontSize(this.sz(12))
              .fontColor(this.palette.textMuted)
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
        }
      } else {
        Text(this.strings.pleaseSelectProfile)
          .fontSize(this.sz(13))
          .fontColor(this.palette.textMuted)
          .borderRadius(8)
          .padding({ left: 6, right: 6, top: 4, bottom: 4 })
          .backgroundColor(this.resolveBg('dash_sub_empty', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            this.handleHover('dash_sub_empty', isHover);
          })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('dash_sub_empty', ev);
          })
          .onClick(() => {
            this.onJumpProfiles();
          })
      }
    }
    .width('100%')
    .height(this.getInfoCardHeight())
    .justifyContent(FlexAlign.SpaceBetween)
    .padding(16)
    .borderRadius(18)
    .attributeModifier(new GlassSurface(this.palette))
  }

  @Builder
  buildQuickActionBtn(icon: string, label: string, key: string, action: () => void) {
    Column({ space: 6 }) {
      Text(icon)
        .fontSize(this.sz(19))
        .fontColor(this.palette.accent)
        .height(Math.round(24 * Math.max(1.0, this.fontScale)))
        .textAlign(TextAlign.Center)
      Text(label)
        .fontSize(this.sz(12.5))
        .fontWeight(FontWeight.Medium)
        .fontColor(this.palette.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .layoutWeight(1)
    .height(this.getQuickActionHeight())
    .scale({ x: this.palette.liquid && this.pressedKey === key ? 0.96 : 1,
      y: this.palette.liquid && this.pressedKey === key ? 0.94 : 1 })
    .animation({ duration: 180, curve: Curve.EaseOut })
    .justifyContent(FlexAlign.Center)
    .padding({ left: 6, right: 6 })
    .borderRadius(16)
    .attributeModifier(new GlassSurface(this.palette, 'button', this.resolveBg(key, this.palette.bgCard, this.palette.bgHover, this.palette.bgPressed)))
    .hoverEffect(HoverEffect.None)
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

  build() {
    Scroll() {
      Column({ space: 14 }) {
        this.buildHeroCard()
        this.buildTelemetryCard()

        if (this.isWideScreen) {
          Row({ space: 14 }) {
            Column() {
              this.buildCurrentNodeCard()
            }.layoutWeight(1)
            Column() {
              this.buildSubscriptionCard()
            }.layoutWeight(1)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
        } else {
          this.buildCurrentNodeCard()
          this.buildSubscriptionCard()
        }

        Row({ space: 10 }) {
          this.buildQuickActionBtn('⚡', this.strings.testAllLatency, 'qa_ping', () => {
            this.onTestAllLatency();
          })
          this.buildQuickActionBtn('↻', this.strings.updateActiveProfile, 'qa_sub', () => {
            this.onRefreshActiveProfile();
          })
          this.buildQuickActionBtn('📋', this.strings.viewLogs, 'qa_logs', () => {
            this.onJumpLogs();
          })
          this.buildQuickActionBtn('🛡', this.strings.networkSettings, 'qa_net', () => {
            this.onJumpNetworkSettings();
          })
        }
        .width('100%')
      }
      .width('100%')
      .constraintSize({ maxWidth: 960 })
      .padding({ left: 16, right: 16, top: 14, bottom: 28 })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }
}
