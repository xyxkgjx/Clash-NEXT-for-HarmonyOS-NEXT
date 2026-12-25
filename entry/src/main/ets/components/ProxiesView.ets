import { SectionPicker } from './SlidingSelection';
import { SearchField, GlassSurface, GlassMenu, MenuAnchor, settle } from './Glass';
﻿import {
  AppLocaleStrings,
  formatBytes,
  ProxyGroup,
  ProxyNode,
  ProxyProviderItem,
  ProxySortMode,
  RuleProviderItem,
  ThemePalette,
  TunnelMode,
  ZH_STRINGS
} from '../model/Types';

interface GroupWithIndex {
  group: ProxyGroup;
  origIndex: number;
}

interface NodeRowItem {
  key: string;
  nodes: ProxyNode[];
}

@Component
export struct ProxiesView {
  @Consume dockInset: number;
  @Prop listLayout: boolean = false;
  onChangeLayout: (list: boolean) => void = () => {};
  @Consume sharedMenu: MenuAnchor;
  @Prop previewHint: string = '';
  @Prop isRunning: boolean = false;
  @Prop mode: TunnelMode = 'rule';
  @Prop groups: ProxyGroup[] = [];
  @Prop nodeMap: Record<string, ProxyNode> = {};
  @Prop proxyProviders: ProxyProviderItem[] = [];
  @Prop ruleProviders: RuleProviderItem[] = [];
  @Prop activeGroupIndex: number = 0;
  @Prop sortMode: ProxySortMode = 'default';
  @Prop testingGroupName: string = '';
  @Prop testingNodeName: string = '';
  @Prop updatingProviderName: string = '';
  @Prop isWideScreen: boolean = false;
  @Prop fontScale: number = 1.0;
  @Prop palette: ThemePalette;
  @Prop strings: AppLocaleStrings = ZH_STRINGS;

  onSelectGroup: (index: number) => void = () => {};
  onSelectProxy: (groupName: string, proxyName: string) => void = () => {};
  onTestGroupDelay: (groupName: string) => void = () => {};
  onTestSingleDelay: (proxyName: string) => void = () => {};
  onChangeSortMode: (mode: ProxySortMode) => void = () => {};
  onUpdateProxyProvider: (name: string) => void = () => {};
  onUpdateRuleProvider: (name: string) => void = () => {};
  onUpdateAllProviders: () => void = () => {};

  @State private subTab: 'nodes' | 'providers' = 'nodes';
  @State private searchQuery: string = '';
  @State private contentWidthVp: number = 0;
  @State private contentHeightVp: number = 0;
  @State private pressedKey: string = '';
  @State private hoveredKey: string = '';

  private touchStartX: number = 0;
  private touchStartY: number = 0;
  private hoverStack: string[] = [];
  private groupListScroller: Scroller = new Scroller();
  private pillScroller: Scroller = new Scroller();
  private isProgrammaticScroll: boolean = false;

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

  private isCompactHeight(): boolean {
    return this.contentHeightVp > 0 && this.contentHeightVp < 380;
  }

  private sz(base: number): number {
    return Math.round(base * this.fontScale);
  }

  private getNodeCardHeight(): number {
    return Math.round(64 * Math.max(1.0, this.fontScale));
  }

  private getGroupPillHeight(): number {
    return Math.round((this.isCompactHeight() ? 40 : 50) * Math.max(1.0, this.fontScale));
  }

  private getCurrentGroup(): ProxyGroup | null {
    if (this.groups.length === 0) {
      return null;
    }
    const idx = Math.max(0, Math.min(this.groups.length - 1, this.activeGroupIndex));
    return this.groups[idx];
  }

  private getNodesForGroup(grp: ProxyGroup): ProxyNode[] {
    const q = this.searchQuery.trim().toLowerCase();
    const items: ProxyNode[] = [];
    for (let i = 0; i < grp.all.length; i++) {
      const nName = grp.all[i];
      const info = this.nodeMap[nName];
      const node: ProxyNode = info !== undefined ? info : {
        name: nName,
        type: 'Unknown',
        delay: 0,
        alive: true,
        udp: false
      };
      if (q.length > 0) {
        const matchName = node.name.toLowerCase().indexOf(q) >= 0;
        const matchType = node.type.toLowerCase().indexOf(q) >= 0;
        if (!matchName && !matchType) {
          continue;
        }
      }
      items.push(node);
    }

    if (this.sortMode === 'title') {
      items.sort((a: ProxyNode, b: ProxyNode): number => a.name.localeCompare(b.name));
    } else if (this.sortMode === 'delay') {
      items.sort((a: ProxyNode, b: ProxyNode): number => {
        const da = a.delay > 0 ? a.delay : 999999;
        const db = b.delay > 0 ? b.delay : 999999;
        return da - db;
      });
    }
    return items;
  }

  private getVisibleGroups(): GroupWithIndex[] {
    const q = this.searchQuery.trim();
    const out: GroupWithIndex[] = [];
    for (let i = 0; i < this.groups.length; i++) {
      const grp = this.groups[i];
      if (q.length > 0 && this.getNodesForGroup(grp).length === 0) {
        continue;
      }
      out.push({ group: grp, origIndex: i });
    }
    return out;
  }

  private chunkGroupNodes(grp: ProxyGroup): NodeRowItem[] {
    const nodes = this.getNodesForGroup(grp);
    const cols = this.getEffectiveColumns();
    const rows: NodeRowItem[] = [];
    for (let i = 0; i < nodes.length; i += cols) {
      const slice: ProxyNode[] = [];
      let key = `${grp.name}_${i}`;
      for (let j = 0; j < cols && i + j < nodes.length; j++) {
        const n = nodes[i + j];
        slice.push(n);
        key += `|${n.name}_${n.delay}`;
      }
      key += `|${grp.now}`;
      rows.push({ key: key, nodes: slice });
    }
    return rows;
  }

  private getEmptySpacerCount(rowLen: number): number[] {
    const cols = this.getEffectiveColumns();
    const diff = cols - rowLen;
    const arr: number[] = [];
    for (let i = 0; i < diff; i++) {
      arr.push(i);
    }
    return arr;
  }

  private jumpToGroup(origIdx: number): void {
    this.onSelectGroup(origIdx);
    const vis = this.getVisibleGroups();
    let visIdx = -1;
    for (let i = 0; i < vis.length; i++) {
      if (vis[i].origIndex === origIdx) {
        visIdx = i;
        break;
      }
    }
    if (visIdx >= 0) {
      this.isProgrammaticScroll = true;
      try {
        this.groupListScroller.scrollToIndex(visIdx, true, ScrollAlign.START);
      } catch (e) {
        // ignore
      }
      try {
        this.pillScroller.scrollToIndex(origIdx, true, ScrollAlign.CENTER);
      } catch (e) {
        // ignore
      }
      setTimeout(() => {
        this.isProgrammaticScroll = false;
      }, 450);
    }
  }

  private getDelayColor(delay: number): string {
    if (delay < 0) { return this.palette.danger; }
    if (delay === 0) {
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

  private getDelayBg(delay: number): string {
    if (delay < 0) { return this.palette.bgDangerSoft; }
    if (delay === 0) {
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

  private getMaxAllowedColumns(): number {
    const actualWidth = this.contentWidthVp > 0 ? this.contentWidthVp : (this.isWideScreen ? 760 : 360);
    const avail = Math.max(200, actualWidth - 28);
    return Math.max(1, Math.min(4, Math.floor((avail + 8) / (avail < 405 ? 160 : 186))));
  }

  private getEffectiveColumns(): number {
    return this.listLayout ? 1 : this.getMaxAllowedColumns();
  }

  private getEstimatedCardWidth(): number {
    const actualWidth = this.contentWidthVp > 0 ? this.contentWidthVp : (this.isWideScreen ? 760 : 360);
    const avail = Math.max(200, actualWidth - 28);
    const cols = this.getEffectiveColumns();
    return (avail - (cols - 1) * 8) / cols;
  }

  private isSelectableGroup(grp: ProxyGroup | null): boolean {
    if (grp === null) {
      return false;
    }
    return grp.type === 'Selector' || grp.type === 'Fallback' || grp.type === 'URLTest';
  }

  @Builder
  buildSortMenu() {
    ForEach(['default', 'title', 'delay'], (m: string) => {
      MenuItem({ content: m === 'default' ? this.strings.sortDefault : (m === 'title' ? this.strings.sortName : this.strings.sortDelay) })
        .selected(this.sortMode === m)
        .selectIcon(true)
        .contentFontColor(this.sortMode === m ? this.palette.accent : this.palette.textPrimary)
        .onClick(() => {
          this.sharedMenu = new MenuAnchor();
          this.clearHover();
          this.onChangeSortMode(m as ProxySortMode);
        })
    }, (m: string) => m)
  }

  @Builder
  buildTopHeader() {
    Column({ space: this.isCompactHeight() ? 6 : 10 }) {
      Row({ space: this.contentWidthVp < 450 ? 5 : 10 }) {
        Row() {
          SectionPicker({
            first: this.strings.proxiesTabNodes, second: this.strings.proxiesTabProviders,
            selected: this.subTab === 'nodes' ? 0 : 1, fontSize: this.sz(13), palette: this.palette,
            onSelect: (index: number) => { this.subTab = index === 0 ? 'nodes' : 'providers'; }
          }).width('100%').constraintSize({ maxWidth: 280 })
        }.layoutWeight(1)

        if (this.subTab === 'nodes' && this.groups.length > 0) {
          SymbolGlyph(this.listLayout ? $r('sys.symbol.square_grid_2x2') : $r('sys.symbol.list_bullet'))
            .fontSize(18).fontColor([this.palette.textPrimary]).padding(9).borderRadius(18)
            .attributeModifier(new GlassSurface(this.palette, 'control'))
            .accessibilityText(this.listLayout ? this.strings.extra['grid'] : this.strings.extra['list'])
            .onClick(() => this.onChangeLayout(!this.listLayout))
          Row() {
            SymbolGlyph($r('sys.symbol.sort')).fontSize(18).fontColor([this.palette.textPrimary])
          }
          .width(36)
          .height(36)
          .justifyContent(FlexAlign.Center)
          .borderRadius(18)
          .attributeModifier(new GlassSurface(this.palette, 'control',
            this.resolveBg('btn_sort', this.palette.bgCard, this.palette.bgHover, this.palette.bgPressed)))
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            this.handleHover('btn_sort', isHover);
          })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('btn_sort', ev);
          })
          .onMouse((ev: MouseEvent) => {
            if (ev.button === MouseButton.Right && ev.action === MouseAction.Press) {
              ev.stopPropagation();
              this.sharedMenu = MenuAnchor.at('sort', ev.windowX, ev.windowY);
            }
          })
          .gesture(LongPressGesture({ duration: 480 }).onAction((ev: GestureEvent) => {
            const finger = ev.fingerList[0];
            if (finger) {
              this.sharedMenu = MenuAnchor.at('sort', finger.globalX, finger.globalY);
            }
          }))
          .onClick((event: ClickEvent) => {
            this.clearHover();
            this.sharedMenu = new MenuAnchor('sort', event);
          })

          Button({ type: ButtonType.Normal }) {
            Row({ space: 6 }) {
              if (this.testingGroupName.length > 0) {
                LoadingProgress().width(15).height(15).color('#FFFFFF')
              } else {
                SymbolGlyph($r('sys.symbol.bolt')).fontSize(15).fontColor(['#FFFFFF'])
              }
              if (this.contentWidthVp >= 450) {
                Text(this.testingGroupName.length > 0 ? this.strings.testingDelay : this.strings.delayTestBtn)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                .fontSize(this.sz(13))
                .fontWeight(600)
                .fontColor('#FFFFFF')
              }
            }
            .padding({ left: 12, right: 12 })
          }
          .height(36)
          .constraintSize({ maxWidth: this.contentWidthVp < 450 ? 38 : '24%' })
          .accessibilityText(this.strings.delayTestBtn)
          .borderRadius(18)
          .backgroundColor(this.resolveBg('btn_test_delay', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed))
          .enabled(this.testingGroupName.length === 0)
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            if (this.testingGroupName.length === 0) {
              this.handleHover('btn_test_delay', isHover);
            }
          })
          .onTouch((ev: TouchEvent) => {
            if (this.testingGroupName.length === 0) {
              this.handleTouch('btn_test_delay', ev);
            }
          })
          .onClick(() => {
            const grp = this.getCurrentGroup();
            if (grp !== null) {
              this.onTestGroupDelay(grp.name);
            }
          })
        } else if (this.subTab === 'providers' && this.isRunning && (this.proxyProviders.length > 0 || this.ruleProviders.length > 0)) {
          Button({ type: ButtonType.Normal }) {
            Text(this.strings.updateAll)
              .fontSize(this.sz(13))
              .fontWeight(600)
              .fontColor('#FFFFFF')
              .padding({ left: 12, right: 12 })
          }
          .height(36)
          .borderRadius(18)
          .backgroundColor(
            this.resolveBg('btn_update_all_prov', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed)
          )
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            this.handleHover('btn_update_all_prov', isHover);
          })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('btn_update_all_prov', ev);
          })
          .onClick(() => {
            this.onUpdateAllProviders();
          })
        }
      }
      .width('100%')

      if (this.subTab === 'nodes' && this.groups.length > 0) {
        SearchField({
          palette: this.palette, hint: this.strings.searchProxyPlaceholder, value: this.searchQuery,
          textSize: this.sz(14), fieldHeight: this.isCompactHeight() ? 34 : 42,
          onEdit: (value: string) => { this.searchQuery = value; }
        })
      }
    }
    .width('100%')
    .padding({
      left: 16,
      right: 16,
      top: this.isCompactHeight() ? 6 : 12,
      bottom: this.isCompactHeight() ? 4 : 8
    })
  }

  @Builder
  buildGroupPills() {
    List({ scroller: this.pillScroller, space: 8 }) {
      ForEach(this.groups, (grp: ProxyGroup, index: number) => {
        ListItem() {
          Column({ space: 2 }) {
            Row({ space: 6 }) {
              Text(grp.name)
                .fontSize(this.sz(13.5))
                .fontWeight(this.activeGroupIndex === index ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(this.activeGroupIndex === index ? this.palette.accent : this.palette.textPrimary)
                .maxLines(1)
              Text(grp.type)
                .fontSize(this.sz(10.5))
                .fontColor(this.activeGroupIndex === index ? this.palette.accent : this.palette.textMuted)
            }
            .height(Math.round(20 * Math.max(1.0, this.fontScale)))
            .alignItems(VerticalAlign.Center)

            Text(grp.now.length > 0 ? grp.now : '-')
              .fontSize(this.sz(11))
              .fontColor(this.palette.textMuted)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: 140 })
          }
          .alignItems(HorizontalAlign.Start)
          .justifyContent(FlexAlign.Center)
          .height(this.getGroupPillHeight())
          .padding({ left: 14, right: 14 })
          .borderRadius(14)
          .backgroundColor(
            this.resolveBg(
              `grp_pill_${index}`,
              this.activeGroupIndex === index ? this.palette.bgChipActive : this.palette.bgCard,
              this.activeGroupIndex === index ? this.palette.bgChipActiveHover : this.palette.bgHover,
              this.palette.bgPressed
            )
          )
          .border({
            width: this.activeGroupIndex === index ? 1.5 : 1,
            color: this.activeGroupIndex === index
              ? this.palette.borderActive
              : (this.hoveredKey === `grp_pill_${index}` ? this.palette.borderHover : this.palette.border)
          })
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            this.handleHover(`grp_pill_${index}`, isHover);
          })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch(`grp_pill_${index}`, ev);
          })
          .onClick(() => {
            this.clearHover();
            this.jumpToGroup(index);
          })
        }
      }, (grp: ProxyGroup, index: number) => `${grp.name}_${grp.now}_${this.activeGroupIndex === index}`)
    }
    .listDirection(Axis.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%')
    .height(this.getGroupPillHeight() + 8)
    .padding({ left: 16, right: 16, top: 2, bottom: 6 })
  }

  @Builder
  buildGroupSectionHeader(grp: ProxyGroup, origIndex: number) {
    Row({ space: 8 }) {
      Column({ space: 2 }) {
        Row({ space: 6 }) {
          Text(grp.name)
            .fontSize(this.sz(15))
            .fontWeight(FontWeight.Bold)
            .fontColor(this.activeGroupIndex === origIndex ? this.palette.accent : this.palette.textPrimary)
            .maxLines(1)
          Text(grp.type)
            .fontSize(this.sz(10.5))
            .fontColor(this.palette.textMuted)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(6)
            .backgroundColor(this.palette.bgChip)
        }
        Text(grp.now.length > 0 ? `${grp.now} · ${grp.all.length}` : `${grp.all.length}`)
          .fontSize(this.sz(11.5))
          .fontColor(this.palette.textMuted)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Row({ space: 4 }) {
        if (this.testingGroupName === grp.name) {
          LoadingProgress().width(13).height(13).color(this.palette.accent)
        } else {
          SymbolGlyph($r('sys.symbol.bolt')).fontSize(15).fontColor([this.palette.accent])
        }
        Text(this.testingGroupName === grp.name ? this.strings.testingDelay : this.strings.delayTestBtn)
          .fontSize(this.sz(12))
          .fontWeight(600)
          .fontColor(this.palette.accent)
      }
      .padding({ left: 10, right: 10, top: 5, bottom: 5 })
      .borderRadius(18)
      .attributeModifier(new GlassSurface(this.palette, 'button',
        this.resolveBg(`grp_test_${origIndex}`, this.palette.bgChipActive, this.palette.bgChipActiveHover, this.palette.bgPressed)))
      .hoverEffect(HoverEffect.None)
      .onHover((isHover: boolean) => {
        this.handleHover(`grp_test_${origIndex}`, isHover);
      })
      .onTouch((ev: TouchEvent) => {
        this.handleTouch(`grp_test_${origIndex}`, ev);
      })
      .onClick(() => {
        if (this.testingGroupName.length > 0) { return; }
        this.onSelectGroup(origIndex);
        this.onTestGroupDelay(grp.name);
      })
    }
    .width('100%')
    .padding({ top: 8, bottom: 8, left: 12, right: 10 })
    .borderRadius(15)
    .attributeModifier(new GlassSurface(this.palette, 'card', this.palette.bgFloating))
    .margin({ bottom: 6 })
  }

  @Builder
  buildNodesContent() {
    if (!this.isRunning && this.groups.length === 0) {
      Scroll() {
        Column({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.wifi_router')).fontSize(this.sz(44)).fontColor([this.palette.accent])
          Text(this.previewHint)
            .fontSize(this.sz(14.5))
            .fontColor(this.palette.textMuted)
            .textAlign(TextAlign.Center)
            .padding({ left: 24, right: 24 })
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
    } else if (this.groups.length === 0) {
      Scroll() {
        Column({ space: 10 }) {
          Text(this.strings.noProxyGroupsHint)
            .fontSize(this.sz(14.5))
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
      Column() {
        this.buildGroupPills()

        List({ scroller: this.groupListScroller, space: 8 }) {
          ForEach(this.getVisibleGroups(), (entry: GroupWithIndex) => {
            ListItemGroup({ header: this.buildGroupSectionHeader(entry.group, entry.origIndex), space: 8 }) {
              ForEach(this.chunkGroupNodes(entry.group), (rowItem: NodeRowItem) => {
                ListItem() {
                  Row({ space: 8 }) {
                    ForEach(rowItem.nodes, (node: ProxyNode) => {
                      Column() {
                        this.buildNodeCard(entry.group, node)
                      }
                      .layoutWeight(1)
                    }, (node: ProxyNode) => `${entry.group.name}_${node.name}_${node.delay}_${entry.group.now}_${this.getEffectiveColumns()}_${Math.round(this.getEstimatedCardWidth())}`)

                    ForEach(this.getEmptySpacerCount(rowItem.nodes.length), (slot: number) => {
                      Column().layoutWeight(1)
                    }, (slot: number) => `${rowItem.key}_empty_${slot}_${this.getEffectiveColumns()}`)
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Top)
                }
              }, (rowItem: NodeRowItem) => `${rowItem.key}_${this.getEffectiveColumns()}`)
            }
          }, (entry: GroupWithIndex) => `${entry.group.name}_${entry.group.now}_${this.activeGroupIndex === entry.origIndex}_${this.getEffectiveColumns()}`)
        }
        .sticky(StickyStyle.Header)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 14, right: 14 })
        .contentEndOffset(24 + this.dockInset)
        .onScrollIndex((start: number) => {
          if (this.isProgrammaticScroll) {
            return;
          }
          const vis = this.getVisibleGroups();
          if (start >= 0 && start < vis.length) {
            const mappedIdx = vis[start].origIndex;
            if (mappedIdx !== this.activeGroupIndex) {
              this.onSelectGroup(mappedIdx);
              try {
                this.pillScroller.scrollToIndex(mappedIdx, true, ScrollAlign.CENTER);
              } catch (e) {
                // ignore
              }
            }
          }
        })
      }
      .layoutWeight(1)
      .width('100%')
    }
  }

  @Builder
  buildNodeCard(grp: ProxyGroup, node: ProxyNode) {
    Column({ space: 4 }) {
      Row({ space: 5 }) {
        Text(node.name)
          .fontSize(this.sz(13.5))
          .fontWeight(grp.now === node.name ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(grp.now === node.name ? this.palette.accent : this.palette.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        if (grp.now === node.name) {
          SymbolGlyph($r('sys.symbol.checkmark')).fontSize(14).fontColor([this.palette.accent])
        }
      }
      .width('100%')
      .height(Math.round(20 * Math.max(1.0, this.fontScale)))
      .alignItems(VerticalAlign.Center)

      Row({ space: 5 }) {
        Text(node.type)
          .fontSize(this.sz(10.5))
          .fontColor(this.palette.textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: this.getEstimatedCardWidth() < 185 ? 62 : 84 })
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .borderRadius(6)
          .backgroundColor(this.palette.bgElevated)

        if (node.udp && this.getEstimatedCardWidth() >= 195) {
          Text('UDP')
            .fontSize(this.sz(10))
            .fontColor(this.palette.textMuted)
            .padding({ left: 5, right: 5, top: 2, bottom: 2 })
            .borderRadius(6)
            .backgroundColor(this.palette.bgElevated)
            .flexShrink(0)
        }

        Blank()

        Row() {
          if (this.testingGroupName === grp.name || this.testingNodeName === node.name) {
            LoadingProgress().width(14).height(14).color(this.palette.accent)
              .accessibilityText(this.strings.testingDelay)
          } else {
            Text(node.delay > 0 ? `${node.delay} ms` : (node.delay < 0 ? 'Timeout' : '--'))
              .fontSize(this.sz(11))
              .fontWeight(600)
              .fontColor(this.getDelayColor(node.delay))
              .maxLines(1)
          }
        }
        .height(Math.round(20 * Math.max(1.0, this.fontScale)))
        .alignItems(VerticalAlign.Center)
        .padding({ left: 7, right: 7 })
        .borderRadius(7)
        .backgroundColor(
          this.pressedKey === `node_delay_${grp.name}_${node.name}`
            ? this.palette.bgPressed
            : (this.testingGroupName === grp.name || this.testingNodeName === node.name
              ? this.palette.bgChipActive : this.getDelayBg(node.delay))
        )
        .flexShrink(0)
        .onTouch((ev: TouchEvent) => {
          ev.stopPropagation();
          this.handleTouch(`node_delay_${grp.name}_${node.name}`, ev);
        })
        .onClick(() => {
          if (this.testingGroupName !== grp.name) { this.onTestSingleDelay(node.name); }
        })
      }
      .width('100%')
      .height(Math.round(22 * Math.max(1.0, this.fontScale)))
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .height(this.getNodeCardHeight())
    .justifyContent(FlexAlign.SpaceBetween)
    .padding({ left: 10, right: 10, top: 9, bottom: 9 })
    .borderRadius(18)
    .clip(true)
    .scale({ x: this.pressedKey === 'node_' + grp.name + '_' + node.name ? 0.965 : 1,
      y: this.pressedKey === 'node_' + grp.name + '_' + node.name ? 0.965 : 1 })
    .animation({ duration: 260, curve: settle() })
    .backgroundColor(
      this.resolveBg(
        `node_${grp.name}_${node.name}`,
        grp.now === node.name ? this.palette.bgChipActive : this.palette.bgCard,
        grp.now === node.name ? this.palette.bgChipActiveHover : this.palette.bgHover,
        this.palette.bgPressed
      )
    )
    .border({
      width: grp.now === node.name ? 1.5 : 0,
      color: grp.now === node.name
        ? this.palette.borderActive
        : (this.hoveredKey === `node_${grp.name}_${node.name}` ? this.palette.borderHover : this.palette.border)
    })
    .hoverEffect(HoverEffect.None)
    .onHover((isHover: boolean) => {
      this.handleHover(`node_${grp.name}_${node.name}`, isHover);
    })
    .onTouch((ev: TouchEvent) => {
      this.handleTouch(`node_${grp.name}_${node.name}`, ev);
    })
    .onClick(() => {
      if (this.isSelectableGroup(grp)) {
        this.clearHover();
        this.onSelectProxy(grp.name, node.name);
      } else {
        this.onTestSingleDelay(node.name);
      }
    })
  }

  @Builder
  buildProvidersContent() {
    if (!this.isRunning) {
      Scroll() {
        Column() {
          Text(this.strings.startVpnToManageProxies)
            .fontSize(this.sz(14.5))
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
    } else if (this.proxyProviders.length === 0 && this.ruleProviders.length === 0) {
      Scroll() {
        Column() {
          Text(this.strings.noProviders)
            .fontSize(this.sz(14.5))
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
      Scroll() {
        Column({ space: 14 }) {
          if (this.proxyProviders.length > 0) {
            Text(this.strings.proxyProvidersTitle)
              .fontSize(this.sz(13))
              .fontWeight(600)
              .fontColor(this.palette.textMuted)
              .alignSelf(ItemAlign.Start)

            ForEach(this.proxyProviders, (p: ProxyProviderItem) => {
              Column({ space: 8 }) {
                Row({ space: 10 }) {
                  Column({ space: 3 }) {
                    Text(p.name)
                      .fontSize(this.sz(15))
                      .fontWeight(600)
                      .fontColor(this.palette.textPrimary)
                    Text(`${p.vehicleType} · ${p.proxyCount} nodes`)
                      .fontSize(this.sz(12))
                      .fontColor(this.palette.textMuted)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  if (this.updatingProviderName === p.name) {
                    LoadingProgress().width(20).height(20).color(this.palette.accent)
                  } else {
                    SymbolGlyph($r('sys.symbol.arrow_clockwise')).fontSize(17).fontColor([this.palette.accent])
                      .padding(6)
                      .borderRadius(8)
                      .backgroundColor(
                        this.resolveBg(`prov_proxy_${p.name}`, Color.Transparent, this.palette.bgHover, this.palette.bgPressed)
                      )
                      .hoverEffect(HoverEffect.None)
                      .onHover((isHover: boolean) => {
                        this.handleHover(`prov_proxy_${p.name}`, isHover);
                      })
                      .onTouch((ev: TouchEvent) => {
                        this.handleTouch(`prov_proxy_${p.name}`, ev);
                      })
                      .onClick(() => {
                        this.onUpdateProxyProvider(p.name);
                      })
                  }
                }
                .width('100%')

                if (p.total > 0) {
                  Progress({
                    value: Math.min(p.total, p.upload + p.download),
                    total: p.total,
                    type: ProgressType.Linear
                  })
                    .width('100%')
                    .height(5)
                    .color(this.palette.accent)
                    .backgroundColor(this.palette.bgInput)

                  Text(`${formatBytes(p.upload + p.download)} / ${formatBytes(p.total)}`)
                    .fontSize(this.sz(11.5))
                    .fontColor(this.palette.textSecondary)
                }
              }
              .width('100%')
              .padding(14)
              .borderRadius(14)
              .backgroundColor(this.palette.bgCard)
              .border({ width: 1, color: this.palette.border })
            }, (p: ProxyProviderItem) => `${p.name}_${p.updatedAt}`)
          }

          if (this.ruleProviders.length > 0) {
            Text(this.strings.ruleProvidersTitle)
              .fontSize(this.sz(13))
              .fontWeight(600)
              .fontColor(this.palette.textMuted)
              .alignSelf(ItemAlign.Start)
              .margin({ top: 4 })

            ForEach(this.ruleProviders, (rp: RuleProviderItem) => {
              Row({ space: 10 }) {
                Column({ space: 3 }) {
                  Text(rp.name)
                    .fontSize(this.sz(15))
                    .fontWeight(600)
                    .fontColor(this.palette.textPrimary)
                  Text(`${rp.behavior} · ${rp.vehicleType} · ${rp.ruleCount} rules`)
                    .fontSize(this.sz(12))
                    .fontColor(this.palette.textMuted)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                if (this.updatingProviderName === rp.name) {
                  LoadingProgress().width(20).height(20).color(this.palette.accent)
                } else {
                  SymbolGlyph($r('sys.symbol.arrow_clockwise')).fontSize(17).fontColor([this.palette.accent])
                    .padding(6)
                    .borderRadius(8)
                    .backgroundColor(
                      this.resolveBg(`prov_rule_${rp.name}`, Color.Transparent, this.palette.bgHover, this.palette.bgPressed)
                    )
                    .hoverEffect(HoverEffect.None)
                    .onHover((isHover: boolean) => {
                      this.handleHover(`prov_rule_${rp.name}`, isHover);
                    })
                    .onTouch((ev: TouchEvent) => {
                      this.handleTouch(`prov_rule_${rp.name}`, ev);
                    })
                    .onClick(() => {
                      this.onUpdateRuleProvider(rp.name);
                    })
                }
              }
              .width('100%')
              .padding(14)
              .borderRadius(14)
              .backgroundColor(this.palette.bgCard)
              .border({ width: 1, color: this.palette.border })
            }, (rp: RuleProviderItem) => `${rp.name}_${rp.updatedAt}`)
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 4, bottom: 28 + this.dockInset })
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
    }
  }

  build() {
    Stack() {
      Column() {
        this.buildTopHeader()
        if (this.subTab === 'nodes') {
          this.buildNodesContent()
        } else {
          this.buildProvidersContent()
        }
      }
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: 1080 })
      .onAreaChange((_oldVal: Area, newVal: Area) => {
        const w = Number(newVal.width);
        const h = Number(newVal.height);
        if (w > 0 && Math.abs(w - this.contentWidthVp) >= 4) {
          this.contentWidthVp = w;
        }
        if (h > 0 && Math.abs(h - this.contentHeightVp) >= 4) {
          this.contentHeightVp = h;
        }
      })
      if (this.sharedMenu.key === 'sort') {
        GlassMenu({ palette: this.palette, menuWidth: 180 }) {
          this.buildSortMenu()
        }
      }
    }.width('100%').height('100%')
  }
}
