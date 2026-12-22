import { SectionPicker } from './SlidingSelection';
import { SearchField } from './Glass';
﻿import {
  AppLocaleStrings,
  ConnectionItem,
  formatBytes,
  LogEntry,
  LogLevelFilter,
  ThemePalette,
  ZH_STRINGS
} from '../model/Types';
import { copyToClipboard } from '../utils/FileHelper';

@Component
export struct LogsView {
  @Consume dockInset: number;
  @Prop isRunning: boolean = false;
  @Prop logs: LogEntry[] = [];
  @Prop connections: ConnectionItem[] = [];
  @Prop logsPaused: boolean = false;
  @Prop fontScale: number = 1.0;
  @Prop palette: ThemePalette;
  @Prop strings: AppLocaleStrings = ZH_STRINGS;

  onTogglePause: () => void = () => {};
  onClearLogs: () => void = () => {};
  onCloseConnection: (id: string) => void = () => {};
  onCloseAllConnections: () => void = () => {};
  onRefreshConnections: () => void = () => {};

  @Link subTab: 'logs' | 'connections';
  @State private levelFilter: LogLevelFilter = 'all';
  @Link searchQuery: string;
  @State private pressedKey: string = '';
  @State private hoveredKey: string = '';
  @State private compactActions: boolean = true;
  @State private contentHeightVp: number = 0;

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

  private isCompactHeight(): boolean {
    return this.contentHeightVp > 0 && this.contentHeightVp < 340;
  }

  private sz(base: number): number {
    return Math.round(base * this.fontScale);
  }

  private getFilteredLogs(): LogEntry[] {
    const q = this.searchQuery.trim().toLowerCase();
    const out: LogEntry[] = [];
    for (let i = this.logs.length - 1; i >= 0; i--) {
      const it = this.logs[i];
      if (this.levelFilter !== 'all' && it.level.toLowerCase() !== this.levelFilter) {
        continue;
      }
      if (q.length > 0) {
        if (it.payload.toLowerCase().indexOf(q) < 0 && it.level.toLowerCase().indexOf(q) < 0) {
          continue;
        }
      }
      out.push(it);
    }
    return out;
  }

  private getFilteredConnections(): ConnectionItem[] {
    const q = this.searchQuery.trim().toLowerCase();
    if (q.length === 0) {
      return this.connections;
    }
    const out: ConnectionItem[] = [];
    for (let i = 0; i < this.connections.length; i++) {
      const c = this.connections[i];
      const chainText = c.chains.join(' ').toLowerCase();
      if (
        c.host.toLowerCase().indexOf(q) >= 0 ||
        c.rule.toLowerCase().indexOf(q) >= 0 ||
        chainText.indexOf(q) >= 0
      ) {
        out.push(c);
      }
    }
    return out;
  }

  private getLevelColor(level: string): string {
    const l = level.toLowerCase();
    if (l === 'error' || l === 'fatal') {
      return this.palette.danger;
    }
    if (l === 'warning' || l === 'warn') {
      return this.palette.warning;
    }
    if (l === 'debug') {
      return this.palette.textMuted;
    }
    return this.palette.accent;
  }

  private getLevelBg(level: string): string {
    const l = level.toLowerCase();
    if (l === 'error' || l === 'fatal') {
      return this.palette.bgDangerSoft;
    }
    if (l === 'warning' || l === 'warn') {
      return this.palette.bgWarningSoft;
    }
    if (l === 'debug') {
      return this.palette.bgElevated;
    }
    return this.palette.accentSoft;
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 10 }) {
        Row() {
          SectionPicker({
            first: this.strings.logsTabLogs, second: this.strings.logsTabConnections + ' (' + this.connections.length + ')',
            selected: this.subTab === 'logs' ? 0 : 1, fontSize: this.sz(13), palette: this.palette,
            onSelect: (index: number) => {
              this.subTab = index === 0 ? 'logs' : 'connections';
              if (index === 1) { this.onRefreshConnections(); }
            }
          }).width('100%').constraintSize({ maxWidth: 280 })
        }.layoutWeight(1)

        if (this.subTab === 'logs') {
          Button({ type: ButtonType.Normal }) {
            if (this.compactActions) {
              SymbolGlyph(this.logsPaused ? $r('sys.symbol.play') : $r('sys.symbol.pause')).fontSize(17).fontColor([this.logsPaused ? '#FFFFFF' : '#492F00'])
            } else {
              Text(this.logsPaused ? this.strings.resumeLogs : this.strings.pauseLogs).fontSize(this.sz(13)).fontWeight(600).fontColor(this.logsPaused ? '#FFFFFF' : '#492F00')
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }
            .height(38)
            .constraintSize({ minWidth: this.compactActions ? 38 : 64 })
            .padding({ left: this.compactActions ? 8 : 16, right: this.compactActions ? 8 : 16 })
            .accessibilityText(this.logsPaused ? this.strings.resumeLogs : this.strings.pauseLogs)
            .backgroundColor(
              this.resolveBg(
                'btn_pause',
                this.logsPaused ? '#118653' : '#FFD052',
                this.logsPaused ? '#0F784B' : '#F9C338',
                this.logsPaused ? '#0A683F' : '#EAB120'
              )
            )
            .borderRadius(10)
            .hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              this.handleHover('btn_pause', isHover);
            })
            .onTouch((ev: TouchEvent) => {
              this.handleTouch('btn_pause', ev);
            })
            .onClick(() => {
              this.onTogglePause();
            })

          Button({ type: ButtonType.Normal }) {
            if (this.compactActions) {
              SymbolGlyph($r('sys.symbol.doc_text_on_doc_text')).fontSize(17).fontColor([this.palette.accent])
            } else {
              Text(this.strings.copyLogs).fontSize(this.sz(13)).fontWeight(600).fontColor(this.palette.accent)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }
            .height(38)
            .constraintSize({ minWidth: this.compactActions ? 38 : 64 })
            .padding({ left: this.compactActions ? 8 : 16, right: this.compactActions ? 8 : 16 })
            .accessibilityText(this.strings.copyLogs)
            .backgroundColor(this.resolveBg('btn_copy', this.palette.bgChipActive,
              this.palette.bgChipActiveHover, this.palette.bgPressed))
            .borderRadius(10)
            .hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              this.handleHover('btn_copy', isHover);
            })
            .onTouch((ev: TouchEvent) => {
              this.handleTouch('btn_copy', ev);
            })
            .onClick(() => {
              const filtered = this.getFilteredLogs();
              const lines: string[] = [];
              for (let i = 0; i < filtered.length; i++) {
                const it = filtered[i];
                lines.push(`[${it.time}] [${it.level.toUpperCase()}] ${it.payload}`);
              }
              copyToClipboard(lines.join('\n'), this.getUIContext(), this.strings.copiedToast);
            })

          Button({ type: ButtonType.Normal }) {
            if (this.compactActions) {
              SymbolGlyph($r('sys.symbol.trash')).fontSize(17).fontColor([this.palette.danger])
            } else {
              Text(this.strings.clearLogs).fontSize(this.sz(13)).fontWeight(600).fontColor(this.palette.danger)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }
            .height(38)
            .constraintSize({ minWidth: this.compactActions ? 38 : 64 })
            .padding({ left: this.compactActions ? 8 : 16, right: this.compactActions ? 8 : 16 })
            .accessibilityText(this.strings.clearLogs)
            .backgroundColor(
              this.resolveBg('btn_clear', this.palette.bgDangerSoft, this.palette.bgDangerSoftHover, this.palette.bgDangerSoftPressed)
            )
            .borderRadius(10)
            .hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              this.handleHover('btn_clear', isHover);
            })
            .onTouch((ev: TouchEvent) => {
              this.handleTouch('btn_clear', ev);
            })
            .onClick(() => {
              this.onClearLogs();
            })
        } else if (this.connections.length > 0) {
          Button(this.strings.closeAllConnections, { type: ButtonType.Normal })
            .height(36)
            .padding({ left: 10, right: 10 })
            .fontSize(this.sz(12.5))
            .fontColor(this.palette.danger)
            .backgroundColor(
              this.resolveBg('btn_close_all', this.palette.bgDangerSoft, this.palette.bgDangerSoftHover, this.palette.bgDangerSoftPressed)
            )
            .borderRadius(10)
            .hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              this.handleHover('btn_close_all', isHover);
            })
            .onTouch((ev: TouchEvent) => {
              this.handleTouch('btn_close_all', ev);
            })
            .onClick(() => {
              this.onCloseAllConnections();
            })
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: this.isCompactHeight() ? 6 : 12 })

      Column({ space: this.isCompactHeight() ? 6 : 8 }) {
        SearchField({
          palette: this.palette, hint: this.strings.searchLogsPlaceholder, value: this.searchQuery,
          textSize: this.sz(14), fieldHeight: this.isCompactHeight() ? 34 : 42,
          onEdit: (value: string) => { this.searchQuery = value; }
        })

        if (this.subTab === 'logs') {
          Scroll() {
            Row({ space: 6 }) {
              ForEach(['all', 'info', 'warning', 'error', 'debug'], (lvl: string) => {
                Text(lvl.toUpperCase())
                  .fontSize(this.sz(11.5))
                  .fontWeight(this.levelFilter === lvl ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor(this.levelFilter === lvl ? this.palette.accent : this.palette.textSecondary)
                  .padding({ left: 12, right: 12, top: 5, bottom: 5 })
                  .borderRadius(14)
                  .backgroundColor(
                    this.resolveBg(
                      `lvl_${lvl}`,
                      this.levelFilter === lvl ? this.palette.bgChipActive : this.palette.bgCard,
                      this.levelFilter === lvl ? this.palette.bgChipActiveHover : this.palette.bgHover,
                      this.palette.bgPressed
                    )
                  )
                  .border({
                    width: 1,
                    color: this.levelFilter === lvl
                      ? this.palette.borderActive
                      : (this.hoveredKey === `lvl_${lvl}` ? this.palette.borderHover : this.palette.border)
                  })
                  .hoverEffect(HoverEffect.None)
                  .onHover((isHover: boolean) => {
                    this.handleHover(`lvl_${lvl}`, isHover);
                  })
                  .onTouch((ev: TouchEvent) => {
                    this.handleTouch(`lvl_${lvl}`, ev);
                  })
                  .onClick(() => {
                    this.levelFilter = lvl as LogLevelFilter;
                  })
              }, (lvl: string) => lvl)
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16 })

      if (this.subTab === 'logs') {
        if (this.getFilteredLogs().length === 0) {
          Scroll() {
            Column() {
              Text(this.strings.noLogsHint)
                .fontSize(this.sz(14))
                .fontColor(this.palette.textMuted)
            }
            .width('100%')
            .constraintSize({ minHeight: '100%' })
            .padding({ top: 16, bottom: 16 })
            .justifyContent(FlexAlign.Center)
          }
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        } else {
          List({ space: 6 }) {
            ForEach(this.getFilteredLogs(), (entry: LogEntry) => {
              ListItem() {
                Row({ space: 8 }) {
                  Text(entry.level.toUpperCase().slice(0, 4))
                    .fontSize(this.sz(10.5))
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.getLevelColor(entry.level))
                    .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    .borderRadius(6)
                    .backgroundColor(this.getLevelBg(entry.level))

                  Column({ space: 2 }) {
                    Text(entry.payload)
                      .fontSize(this.sz(12.5))
                      .fontColor(this.palette.textPrimary)
                      .lineHeight(this.sz(17))
                      .copyOption(CopyOptions.LocalDevice)
                    Text(entry.time)
                      .fontSize(this.sz(10.5))
                      .fontColor(this.palette.textMuted)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)
                .padding({ left: 12, right: 12, top: 9, bottom: 9 })
                .borderRadius(17)
                .backgroundColor(this.palette.bgCard)
              }
            }, (entry: LogEntry) => `${entry.seq}`)
          }
          .layoutWeight(1)
          .width('100%')
          .padding({ left: 16, right: 16 })
          .contentEndOffset(20 + this.dockInset)
          .scrollBar(BarState.Off)
        }
      } else {
        if (this.getFilteredConnections().length === 0) {
          Scroll() {
            Column() {
              Text(this.strings.noConnectionsHint)
                .fontSize(this.sz(14))
                .fontColor(this.palette.textMuted)
            }
            .width('100%')
            .constraintSize({ minHeight: '100%' })
            .padding({ top: 16, bottom: 16 })
            .justifyContent(FlexAlign.Center)
          }
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        } else {
          List({ space: 8 }) {
            ForEach(this.getFilteredConnections(), (conn: ConnectionItem) => {
              ListItem() {
                Row({ space: 10 }) {
                  Column({ space: 4 }) {
                    Row({ space: 6 }) {
                      Text(conn.network.toUpperCase())
                        .fontSize(this.sz(10.5))
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.palette.accent)
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                        .borderRadius(6)
                        .backgroundColor(this.palette.accentSoft)

                      Text(conn.host)
                        .fontSize(this.sz(14))
                        .fontWeight(600)
                        .fontColor(this.palette.textPrimary)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)
                    }
                    .width('100%')

                    Text(`${conn.rule}${conn.rulePayload.length > 0 ? '(' + conn.rulePayload + ')' : ''} → ${conn.chains.slice().reverse().join(' → ')}`)
                      .fontSize(this.sz(12))
                      .fontColor(this.palette.textSecondary)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })

                    Text(`↓ ${formatBytes(conn.download)} · ↑ ${formatBytes(conn.upload)}`)
                      .fontSize(this.sz(11.5))
                      .fontColor(this.palette.textMuted)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  SymbolGlyph($r('sys.symbol.xmark')).fontSize(14).fontColor([this.palette.danger])
                    .padding(8)
                    .borderRadius(18)
                    .backgroundColor(
                      this.resolveBg(
                        `conn_close_${conn.id}`,
                        this.palette.bgDangerSoft,
                        this.palette.bgDangerSoftHover,
                        this.palette.bgDangerSoftPressed
                      )
                    )
                    .hoverEffect(HoverEffect.None)
                    .onHover((isHover: boolean) => {
                      this.handleHover(`conn_close_${conn.id}`, isHover);
                    })
                    .onTouch((ev: TouchEvent) => {
                      this.handleTouch(`conn_close_${conn.id}`, ev);
                    })
                    .onClick(() => {
                      this.onCloseConnection(conn.id);
                    })
                }
                .width('100%')
                .padding(12)
                .borderRadius(17)
                .backgroundColor(this.palette.bgCard)
              }
            }, (conn: ConnectionItem) => `${conn.id}_${conn.download}_${conn.upload}`)
          }
          .layoutWeight(1)
          .width('100%')
          .padding({ left: 16, right: 16 })
          .contentEndOffset(20 + this.dockInset)
          .scrollBar(BarState.Off)
        }
      }
    }
    .width('100%')
    .height('100%')
    .constraintSize({ maxWidth: 1040 })
    .onAreaChange((_oldVal: Area, newVal: Area) => {
      this.compactActions = Number(newVal.width) < 580;
      const h = Number(newVal.height);
      if (h > 0 && Math.abs(h - this.contentHeightVp) >= 4) {
        this.contentHeightVp = h;
      }
    })
  }
}
