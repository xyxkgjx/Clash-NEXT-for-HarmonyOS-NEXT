import { SymbolGlyphModifier } from '@kit.ArkUI';
import { GlassSurface, GlassMenu, MenuAnchor, settle, layerTransition } from './Glass';
﻿import {
  AppLocaleStrings,
  formatBytes,
  formatExpireDate,
  formatRelativeTime,
  ProfileItem,
  ThemePalette,
  ZH_STRINGS
} from '../model/Types';
import { copyToClipboard, readClipboardText, showToast } from '../utils/FileHelper';
import { extractImportRequestFromText } from '../utils/DeepLinkHelper';

@Component
export struct ProfilesView {
  @Consume dockInset: number;
  @Consume dockHidden: boolean;

  aboutToDisappear(): void {
    if (this.dialogOwner === 'profiles') { this.dialogOwner = ''; }
    this.dockHidden = false;
  }

  private syncDock(): void {
    this.dockHidden = this.editingYamlProfile !== null;
  }

  @Consume dialogOwner: string;
  @Consume @Watch('onDialogBack') dialogBack: number;

  private syncDialog(): void {
    if (this.showCreateModal ||
      this.editingMetaProfile !== null ||
      this.deleteTargetId.length > 0) {
      this.dialogOwner = 'profiles';
    } else if (this.dialogOwner === 'profiles') {
      this.dialogOwner = '';
    }
  }

  private onDialogBack(): void {
    if (this.dialogOwner === 'profiles') { this.dismissDialog(); }
  }

  private dismissDialog(): void {
    if (this.isImporting) { return; }
    this.showCreateModal = false;
    this.editingMetaProfile = null;
    this.deleteTargetId = '';
    this.clearHover();
  }

  @Consume sharedMenu: MenuAnchor;
  @Prop profiles: ProfileItem[] = [];
  @Prop updatingIds: string[] = [];
  @Prop isUpdatingAll: boolean = false;
  @State private contentWidth: number = 0;
  @Prop fontScale: number = 1.0;
  @Prop palette: ThemePalette;
  @Prop strings: AppLocaleStrings = ZH_STRINGS;

  onActivateProfile: (id: string) => void = () => {};
  onRefreshProfile: (id: string) => void = () => {};
  onRefreshAll: () => void = () => {};
  onImportUrl: (name: string, url: string, intervalMin: number) => Promise<boolean> = async () => false;
  onPickFile: () => Promise<string> = async () => '';
  @State private fileUri: string = '';
  @State private fileName: string = '';
  @State private picking: boolean = false;
  onImportLocalFile: (name: string, uri: string) => Promise<boolean> = async () => false;
  onCreateManual: (name: string, yamlText: string) => boolean = () => false;
  onSaveProfileMeta: (id: string, name: string, url: string, intervalMin: number) => void = () => {};
  onLoadYaml: (id: string) => string = () => '';
  onValidateYamlText: (yamlText: string) => string = () => '';
  onSaveYaml: (id: string, yamlText: string) => string = () => '';
  onDuplicateProfile: (id: string) => void = () => {};
  onDeleteProfile: (id: string) => void = () => {};

  @State @Watch('syncDialog') private showCreateModal: boolean = false;
  @State private createMode: 'url' | 'file' | 'manual' = 'url';
  @State private inputName: string = '';
  @State private inputUrl: string = '';
  @State private inputInterval: string = '0';
  @State private inputYaml: string = 'mixed-port: 7890\nmode: rule\nlog-level: info\nproxies: []\nproxy-groups: []\nrules:\n  - MATCH,DIRECT\n';
  @State private isImporting: boolean = false;
  @State private createError: string = '';

  @State @Watch('syncDialog') private editingMetaProfile: ProfileItem | null = null;
  @State private editName: string = '';
  @State private editUrl: string = '';
  @State private editInterval: string = '0';

  @State @Watch('syncDock') private editingYamlProfile: ProfileItem | null = null;
  @State private yamlDraft: string = '';
  @State private yamlCheckMsg: string = '';
  @State private yamlCheckOk: boolean = true;

  @State private menuTarget: ProfileItem | null = null;
  @State @Watch('syncDialog') private deleteTargetId: string = '';
  @State private isClipboardImporting: boolean = false;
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

  private async handleClipboardImport(): Promise<void> {
    if (this.isClipboardImporting) {
      return;
    }
    this.isClipboardImporting = true;
    try {
      const text = await readClipboardText();
      const req = extractImportRequestFromText(text);
      if (req === null) {
        showToast(this.getUIContext(), this.strings.noClipboardSubToast);
        return;
      }
      showToast(this.getUIContext(), this.strings.importingClipboardToast);
      await this.onImportUrl(req.name, req.url, 0);
    } finally {
      this.isClipboardImporting = false;
    }
  }

  private sz(base: number): number {
    return Math.round(base * this.fontScale);
  }

  private getProfileCardHeight(): number {
    return Math.round(118 * Math.max(1.0, this.fontScale));
  }

  private isProfileUpdating(id: string): boolean {
    return this.updatingIds.indexOf(id) >= 0;
  }

  private openCreateModal(): void {
    this.createMode = 'url';
    this.fileUri = '';
    this.fileName = '';
    this.inputName = '';
    this.inputUrl = '';
    this.inputInterval = '0';
    this.createError = '';
    this.showCreateModal = true;
  }

  private openEditMeta(p: ProfileItem): void {
    this.editingMetaProfile = p;
    this.editName = p.name;
    this.editUrl = p.url;
    this.editInterval = `${p.updateIntervalMin}`;
  }

  private openYamlEditor(p: ProfileItem): void {
    this.yamlDraft = this.onLoadYaml(p.id);
    this.yamlCheckMsg = '';
    this.yamlCheckOk = true;
    this.editingYamlProfile = p;
  }

  @Builder
  buildProfileMenu(p: ProfileItem) {
    this.buildMenuItem($r('sys.symbol.square_and_pencil'), this.strings.editProfile, () => {
      this.sharedMenu = new MenuAnchor();
      this.openEditMeta(p);
    }, false)
    this.buildMenuItem($r('sys.symbol.doc_plaintext'), this.strings.editYaml, () => {
      this.sharedMenu = new MenuAnchor();
      this.openYamlEditor(p);
    }, false)
    this.buildMenuItem($r('sys.symbol.checkmark_circle'), this.strings.validateYaml, () => {
      this.sharedMenu = new MenuAnchor();
      const text = this.onLoadYaml(p.id);
      const err = this.onValidateYamlText(text);
      if (err.length === 0) {
        this.getUIContext().getPromptAction().showToast({ message: this.strings.yamlValidToast, duration: 1800 });
      } else {
        this.getUIContext().getPromptAction().showToast({ message: `${this.strings.yamlInvalidToast}${err}`, duration: 2400 });
      }
    }, false)
    if (p.type === 'url' && p.url.length > 0) {
      this.buildMenuItem($r('sys.symbol.link'), this.strings.copyUrl, () => {
        this.sharedMenu = new MenuAnchor();
        copyToClipboard(p.url, this.getUIContext(), this.strings.copiedToast);
      }, false)
    }
    this.buildMenuItem($r('sys.symbol.plus_square_on_square'), this.strings.duplicate, () => {
      this.sharedMenu = new MenuAnchor();
      this.onDuplicateProfile(p.id);
    }, false)
    this.buildMenuItem($r('sys.symbol.trash'), this.strings.deleteText, () => {
      this.sharedMenu = new MenuAnchor();
      this.deleteTargetId = p.id;
    }, true)
  }

  @Builder
  buildMenuItem(icon: Resource, label: string, action: () => void, danger: boolean) {
    MenuItem({
      content: label,
      symbolStartIcon: new SymbolGlyphModifier(icon)
        .fontColor([danger ? this.palette.danger : this.palette.textPrimary])
    })
      .contentFontColor(danger ? this.palette.danger : this.palette.textPrimary)
      .onClick(() => {
        this.clearHover();
        action();
      })
  }

  @Builder
  buildProfileCard(p: ProfileItem) {
    Column({ space: 10 }) {
      Row({ space: 10 }) {
        Stack({ alignContent: Alignment.Center }) {
          Column()
            .width(20)
            .height(20)
            .borderRadius(18)
            .border({
              width: p.active ? 2 : 1.5,
              color: p.active ? this.palette.accent : this.palette.textMuted
            })
          if (p.active) {
            Column()
              .width(10)
              .height(10)
              .borderRadius(5)
              .backgroundColor(this.palette.accent)
          }
        }
        .width(22)
        .height(22)

        Column({ space: 3 }) {
          Row({ space: 6 }) {
            Text(p.name)
              .fontSize(this.sz(15.5))
              .fontWeight(600)
              .fontColor(this.palette.textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)

            Text(p.type === 'url' ? this.strings.urlTag : this.strings.localFileTag)
              .fontSize(this.sz(11))
              .fontColor(p.active ? this.palette.accent : this.palette.textSecondary)
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(6)
              .backgroundColor(p.active ? this.palette.accentSoft : this.palette.bgElevated)
          }
          .width('100%')

          Text(formatRelativeTime(p.updatedAt, this.strings))
            .fontSize(this.sz(12))
            .fontColor(this.palette.textMuted)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        if (p.type === 'url') {
          Row() {
            if (this.isProfileUpdating(p.id)) {
              LoadingProgress().width(18).height(18).color(this.palette.accent)
            } else {
              SymbolGlyph($r('sys.symbol.arrow_clockwise')).fontSize(17).fontColor([this.palette.accent])
            }
          }
          .width(34)
          .height(34)
          .justifyContent(FlexAlign.Center)
          .borderRadius(18)
          .backgroundColor(
            this.resolveBg(`prof_refresh_${p.id}`, this.palette.bgElevated, this.palette.bgHover, this.palette.bgPressed)
          )
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            if (!this.isProfileUpdating(p.id)) {
              this.handleHover(`prof_refresh_${p.id}`, isHover);
            }
          })
          .onTouch((ev: TouchEvent) => {
            ev.stopPropagation();
            if (!this.isProfileUpdating(p.id)) {
              this.handleTouch(`prof_refresh_${p.id}`, ev);
            }
          })
          .onClick(() => {
            if (!this.isProfileUpdating(p.id)) {
              this.onRefreshProfile(p.id);
            }
          })
        }

        Row() {
          SymbolGlyph($r('sys.symbol.more')).fontSize(18).fontColor([this.palette.textSecondary])
        }
        .width(34)
        .height(34)
        .justifyContent(FlexAlign.Center)
        .borderRadius(18)
        .attributeModifier(new GlassSurface(this.palette, 'button',
          this.resolveBg(`prof_menu_${p.id}`, this.palette.bgElevated, this.palette.bgHover, this.palette.bgPressed)))
        .hoverEffect(HoverEffect.None)
        .onHover((isHover: boolean) => {
          this.handleHover(`prof_menu_${p.id}`, isHover);
        })
        .onTouch((ev: TouchEvent) => {
          ev.stopPropagation();
          this.handleTouch(`prof_menu_${p.id}`, ev);
        })
        .onClick((event: ClickEvent) => {
          this.clearHover();
          this.menuTarget = p;
          this.sharedMenu = new MenuAnchor('profile', event);
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (p.total > 0) {
        Column({ space: 6 }) {
          Progress({
            value: Math.min(p.total, p.upload + p.download),
            total: p.total,
            type: ProgressType.Linear
          })
            .width('100%')
            .height(6)
            .color(p.active ? this.palette.accent : this.palette.textSecondary)
            .backgroundColor(this.palette.bgInput)

          Row() {
            Text(`${formatBytes(p.upload + p.download)} / ${formatBytes(p.total)}`)
              .fontSize(this.sz(12))
              .fontColor(this.palette.textSecondary)
            Blank()
            Text(formatExpireDate(p.expire, this.strings))
              .fontSize(this.sz(11.5))
              .fontColor(this.palette.textMuted)
          }
          .width('100%')
        }
        .width('100%')
        .padding({ left: 32 })
      } else {
        Column({ space: 6 }) {
          Divider().color(this.palette.divider).strokeWidth(0.5)
          Text(p.type === 'url' && p.url.length > 0 ? p.url : this.strings.localFileTag)
            .fontSize(this.sz(11.5))
            .fontColor(this.palette.textMuted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ left: 32 })
      }
    }
    .width('100%')
    .height(this.getProfileCardHeight())
    .justifyContent(FlexAlign.SpaceBetween)
    .padding(16)
    .borderRadius(24)
    .scale({ x: this.pressedKey === 'prof_card_' + p.id ? 0.975 : 1, y: this.pressedKey === 'prof_card_' + p.id ? 0.975 : 1 })
    .animation({ duration: 280, curve: settle() })
    .attributeModifier(new GlassSurface(this.palette, 'button', this.resolveBg(
      `prof_card_${p.id}`, p.active ? this.palette.bgChipActive : this.palette.bgCard,
      p.active ? this.palette.bgChipActiveHover : this.palette.bgHover, this.palette.bgPressed)))
    .onMouse((ev: MouseEvent) => {
      if (ev.button === MouseButton.Right && ev.action === MouseAction.Press) {
        ev.stopPropagation();
        this.menuTarget = p; this.sharedMenu = MenuAnchor.at('profile', ev.windowX, ev.windowY);
      }
    })
    .gesture(LongPressGesture({ duration: 480 }).onAction((ev: GestureEvent) => {
      const finger = ev.fingerList[0];
      if (finger) {
        this.menuTarget = p; this.sharedMenu = MenuAnchor.at('profile', finger.globalX, finger.globalY);
      }
    }))
    .hoverEffect(HoverEffect.None)
    .onHover((isHover: boolean) => {
      this.handleHover(`prof_card_${p.id}`, isHover);
    })
    .onTouch((ev: TouchEvent) => {
      this.handleTouch(`prof_card_${p.id}`, ev);
    })
    .onClick(() => {
      if (!p.active) {
        this.clearHover();
        this.onActivateProfile(p.id);
      }
    })
  }

  @Builder
  buildCreateModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          if (!this.isImporting) {
            this.showCreateModal = false;
            this.clearHover();
          }
        })

      Column() {
        Scroll() {
          Column({ space: 14 }) {
            Row() {
              Text(this.strings.newProfile)
                .fontSize(this.sz(19))
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.textPrimary)
              Blank()
              SymbolGlyph($r('sys.symbol.xmark')).fontSize(14).fontColor([this.palette.textMuted])
                .padding(6)
                .borderRadius(8)
                .backgroundColor(this.resolveBg('create_close', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
                .hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  if (!this.isImporting) {
                    this.handleHover('create_close', isHover);
                  }
                })
                .onTouch((ev: TouchEvent) => {
                  if (!this.isImporting) {
                    this.handleTouch('create_close', ev);
                  }
                })
                .onClick(() => {
                  if (!this.isImporting) {
                    this.showCreateModal = false;
                    this.clearHover();
                  }
                })
            }
            .width('100%')

            Row({ space: 4 }) {
              ForEach(['url', 'file', 'manual'], (m: string) => {
                Row() {
                  Text(m === 'url' ? this.strings.importFromUrl : (m === 'file' ? this.strings.importFromFile : this.strings.createManual))
                    .fontSize(this.sz(12.5))
                    .fontWeight(this.createMode === m ? 600 : FontWeight.Medium)
                    .fontColor(this.createMode === m ? this.palette.textPrimary : this.palette.textMuted)
                    .maxLines(1)
                }
                .layoutWeight(1)
                .height(34)
                .justifyContent(FlexAlign.Center)
                .borderRadius(9)
                .backgroundColor(
                  this.resolveBg(
                    `create_mode_${m}`,
                    this.createMode === m ? this.palette.bgCard : Color.Transparent,
                    this.palette.bgHover,
                    this.palette.bgPressed
                  )
                )
                .hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover(`create_mode_${m}`, isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch(`create_mode_${m}`, ev);
                })
                .onClick(() => {
                  this.createMode = m as 'url' | 'file' | 'manual';
                  this.createError = '';
                })
              }, (m: string) => m)
            }
            .width('100%')
            .padding(3)
            .borderRadius(11)
            .backgroundColor(this.palette.bgInput)

            TextInput({ placeholder: this.strings.profileName, text: this.inputName })
              .height(44)
              .fontSize(this.sz(14))
              .fontColor(this.palette.textPrimary)
              .placeholderColor(this.palette.textMuted)
              .backgroundColor(this.palette.bgInput)
              .borderRadius(22)
              .padding({ left: 12, right: 12 })
              .onChange((val: string) => {
                this.inputName = val;
              })

            if (this.createMode === 'url') {
              TextInput({ placeholder: 'https://...', text: this.inputUrl })
                .height(44)
                .fontSize(this.sz(14))
                .fontColor(this.palette.textPrimary)
                .placeholderColor(this.palette.textMuted)
                .backgroundColor(this.palette.bgInput)
                .borderRadius(22)
                .padding({ left: 12, right: 12 })
                .onChange((val: string) => {
                  this.inputUrl = val;
                })

              Row({ space: 10 }) {
                Text(this.strings.autoUpdateInterval)
                  .fontSize(this.sz(13))
                  .fontColor(this.palette.textSecondary)
                TextInput({ placeholder: '0', text: this.inputInterval })
                  .width(82)
                  .height(38)
                  .type(InputType.Number)
                  .fontSize(this.sz(14))
                  .fontColor(this.palette.textPrimary)
                  .backgroundColor(this.palette.bgInput)
                  .borderRadius(18)
                  .padding({ left: 10, right: 10 })
                  .onChange((val: string) => {
                    this.inputInterval = val;
                  })
                Text(this.strings.minutesUnit)
                  .fontSize(this.sz(12))
                  .fontColor(this.palette.textMuted)
                  .layoutWeight(1)
              }
              .width('100%')
            } else if (this.createMode === 'file') {
              Row({ space: 10 }) {
                Text(this.fileName || (this.strings.extra['none']))
                  .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  .fontSize(this.sz(13)).fontColor(this.palette.textSecondary)
                Button(this.strings.extra['choose'])
                  .fontSize(this.sz(13)).fontColor(this.palette.accent).height(36)
                  .backgroundColor(this.palette.bgChipActive).borderRadius(22)
                  .enabled(!this.picking && !this.isImporting)
                  .onClick(() => { this.chooseFile(); })
              }.width('100%').padding({ left: 12 })
            } else if (this.createMode === 'manual') {
              TextArea({ text: this.inputYaml })
                .height(170)
                .fontSize(this.sz(12.5))
                .fontColor(this.palette.textPrimary)
                .backgroundColor(this.palette.bgInput)
                .borderRadius(22)
                .padding(10)
                .onChange((val: string) => {
                  this.inputYaml = val;
                })
            }

            if (this.createError.length > 0) {
              Text(this.createError)
                .fontSize(this.sz(12.5))
                .fontColor(this.palette.danger)
                .width('100%')
            }

            Row({ space: 12 }) {
              Button(this.strings.cancel)
                .layoutWeight(1)
                .height(44)
                .fontSize(this.sz(14.5))
                .fontColor(this.palette.textSecondary)
                .backgroundColor(this.resolveBg('create_cancel', this.palette.bgInput, this.palette.bgHover, this.palette.bgPressed))
                .borderRadius(22)
                .enabled(!this.isImporting)
                .hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  if (!this.isImporting) {
                    this.handleHover('create_cancel', isHover);
                  }
                })
                .onTouch((ev: TouchEvent) => {
                  if (!this.isImporting) {
                    this.handleTouch('create_cancel', ev);
                  }
                })
                .onClick(() => {
                  this.showCreateModal = false;
                  this.clearHover();
                })

              Button({ type: ButtonType.Capsule }) {
                Row({ space: 6 }) {
                  if (this.isImporting) {
                    LoadingProgress().width(16).height(16).color('#FFFFFF')
                  }
                  Text(this.strings.confirm)
                    .fontSize(this.sz(14.5))
                    .fontWeight(600)
                    .fontColor('#FFFFFF')
                }
              }
              .layoutWeight(1)
              .height(44)
              .backgroundColor(
                this.resolveBg('create_confirm', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed)
              )
              .borderRadius(22)
              .enabled(!this.isImporting && (this.createMode !== 'file' || this.fileUri.length > 0))
              .opacity(this.createMode === 'file' && !this.fileUri ? 0.42 : 1)
              .hoverEffect(HoverEffect.None)
              .onHover((isHover: boolean) => {
                if (!this.isImporting) {
                  this.handleHover('create_confirm', isHover);
                }
              })
              .onTouch((ev: TouchEvent) => {
                if (!this.isImporting) {
                  this.handleTouch('create_confirm', ev);
                }
              })
              .onClick(() => {
                this.handleCreateConfirm();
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
      .width('90%')
      .constraintSize({ maxWidth: 460, maxHeight: '88%' })
      .padding({ top: 24, left: 20, right: 20, bottom: 18 })
      .attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())
    }
    .width('100%')
    .height('100%')
  }

  private async chooseFile(): Promise<void> {
    this.picking = true;
    this.createError = '';
    try {
      const uri = await this.onPickFile();
      if (!uri) { return; }
      const parts = uri.split('/');
      this.fileName = decodeURIComponent(parts[parts.length - 1]);
      this.fileUri = uri;
    } catch (err) {
      this.createError = this.strings.extra['chooseError'];
    } finally { this.picking = false; }
  }

  private async handleCreateConfirm(): Promise<void> {
    this.createError = '';
    if (this.createMode === 'url') {
      const url = this.inputUrl.trim();
      if (!url.startsWith('http://') && !url.startsWith('https://')) {
        this.createError = 'Invalid URL (http/https required)';
        return;
      }
      this.isImporting = true;
      const mins = parseInt(this.inputInterval.trim(), 10);
      const ok = await this.onImportUrl(this.inputName, url, Number.isFinite(mins) && mins > 0 ? mins : 0);
      this.isImporting = false;
      if (ok) {
        this.showCreateModal = false;
      } else {
        this.createError = 'Download or validation failed';
      }
    } else if (this.createMode === 'file') {
      this.isImporting = true;
      const ok = await this.onImportLocalFile(this.inputName, this.fileUri);
      this.isImporting = false;
      if (ok) {
        this.showCreateModal = false;
      }
    } else {
      const ok = this.onCreateManual(this.inputName, this.inputYaml);
      if (ok) {
        this.showCreateModal = false;
      } else {
        this.createError = 'Invalid YAML configuration';
      }
    }
  }

  @Builder
  buildEditMetaModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.editingMetaProfile = null;
          this.clearHover();
        })

      Column() {
        Scroll() {
          Column({ space: 14 }) {
            Text(this.strings.editProfile)
              .fontSize(this.sz(19))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
              .width('100%').textAlign(TextAlign.Center)

            TextInput({ placeholder: this.strings.profileName, text: this.editName })
              .height(44)
              .fontSize(this.sz(14))
              .fontColor(this.palette.textPrimary)
              .backgroundColor(this.palette.bgInput)
              .borderRadius(22)
              .padding({ left: 12, right: 12 })
              .onChange((val: string) => {
                this.editName = val;
              })

            if (this.editingMetaProfile !== null && this.editingMetaProfile.type === 'url') {
              TextInput({ placeholder: 'https://...', text: this.editUrl })
                .height(44)
                .fontSize(this.sz(14))
                .fontColor(this.palette.textPrimary)
                .backgroundColor(this.palette.bgInput)
                .borderRadius(22)
                .padding({ left: 12, right: 12 })
                .onChange((val: string) => {
                  this.editUrl = val;
                })

              Row({ space: 10 }) {
                Text(this.strings.autoUpdateInterval)
                  .fontSize(this.sz(13))
                  .fontColor(this.palette.textSecondary)
                TextInput({ placeholder: '0', text: this.editInterval })
                  .width(82)
                  .height(38)
                  .type(InputType.Number)
                  .fontSize(this.sz(14))
                  .fontColor(this.palette.textPrimary)
                  .backgroundColor(this.palette.bgInput)
                  .borderRadius(18)
                  .padding({ left: 10, right: 10 })
                  .onChange((val: string) => {
                    this.editInterval = val;
                  })
                Text(this.strings.minutesUnit)
                  .fontSize(this.sz(12))
                  .fontColor(this.palette.textMuted)
                  .layoutWeight(1)
              }
              .width('100%')
            }

            Row({ space: 12 }) {
              Button(this.strings.cancel)
                .layoutWeight(1)
                .height(44)
                .fontColor(this.palette.accent)
                .backgroundColor(this.resolveBg('edit_cancel', this.palette.bgInput, this.palette.bgHover, this.palette.bgPressed))
                .borderRadius(22)
                .hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover('edit_cancel', isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch('edit_cancel', ev);
                })
                .onClick(() => {
                  this.editingMetaProfile = null;
                  this.clearHover();
                })

              Button(this.strings.save)
                .layoutWeight(1)
                .height(44)
                .fontColor('#FFFFFF')
                .backgroundColor(this.resolveBg('edit_save', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed))
                .borderRadius(22)
                .hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover('edit_save', isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch('edit_save', ev);
                })
                .onClick(() => {
                  if (this.editingMetaProfile !== null) {
                    const mins = parseInt(this.editInterval.trim(), 10);
                    this.onSaveProfileMeta(
                      this.editingMetaProfile.id,
                      this.editName,
                      this.editUrl,
                      Number.isFinite(mins) && mins >= 0 ? mins : 0
                    );
                  }
                  this.editingMetaProfile = null;
                  this.clearHover();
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
      .width('88%')
      .constraintSize({ maxWidth: 420, maxHeight: '88%' })
      .padding({ top: 24, left: 20, right: 20, bottom: 18 })
      .attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildYamlEditorOverlay() {
    Column({ space: 10 }) {
      Row({ space: 10 }) {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(19).fontColor([this.palette.textPrimary])
          .padding({ left: 8, right: 8, top: 6, bottom: 6 })
          .borderRadius(18)
          .backgroundColor(this.resolveBg('yaml_back', Color.Transparent, this.palette.bgHover, this.palette.bgPressed))
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            this.handleHover('yaml_back', isHover);
          })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('yaml_back', ev);
          })
          .onClick(() => {
            this.editingYamlProfile = null;
            this.clearHover();
          })

        Text(this.editingYamlProfile !== null ? this.editingYamlProfile.name : '')
          .fontSize(this.sz(16))
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.textPrimary)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Button(this.strings.validateYaml)
          .height(34)
          .fontSize(this.sz(12.5))
          .fontColor(this.palette.accent)
          .backgroundColor(this.resolveBg('yaml_validate', this.palette.bgChipActive, this.palette.bgChipActiveHover, this.palette.bgPressed))
          .borderRadius(18)
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            this.handleHover('yaml_validate', isHover);
          })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('yaml_validate', ev);
          })
          .onClick(() => {
            const err = this.onValidateYamlText(this.yamlDraft);
            if (err.length === 0) {
              this.yamlCheckOk = true;
              this.yamlCheckMsg = this.strings.yamlValidToast;
            } else {
              this.yamlCheckOk = false;
              this.yamlCheckMsg = `${this.strings.yamlInvalidToast}${err}`;
            }
          })

        Button(this.strings.saveAndValidate)
          .height(34)
          .fontSize(this.sz(12.5))
          .fontColor('#FFFFFF')
          .backgroundColor(this.resolveBg('yaml_save', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed))
          .borderRadius(18)
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            this.handleHover('yaml_save', isHover);
          })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('yaml_save', ev);
          })
          .onClick(() => {
            if (this.editingYamlProfile !== null) {
              const err = this.onSaveYaml(this.editingYamlProfile.id, this.yamlDraft);
              if (err.length === 0) {
                this.editingYamlProfile = null;
                this.clearHover();
              } else {
                this.yamlCheckOk = false;
                this.yamlCheckMsg = `${this.strings.yamlInvalidToast}${err}`;
              }
            }
          })
      }
      .width('100%')
      .padding({ left: 0, right: 4, top: 2, bottom: 2 })

      if (this.yamlCheckMsg.length > 0) {
        Text(this.yamlCheckMsg)
          .fontSize(this.sz(12.5))
          .fontColor(this.yamlCheckOk ? this.palette.success : this.palette.danger)
          .width('100%')
          .padding({ left: 16, right: 16, top: 6, bottom: 6 })
          .borderRadius(14)
          .backgroundColor(this.yamlCheckOk ? this.palette.bgSuccessSoft : this.palette.bgDangerSoft)
      }

      TextArea({ text: this.yamlDraft })
        .layoutWeight(1)
        .width('100%')
        .fontSize(this.sz(13))
        .fontColor(this.palette.textPrimary)
        .fontFamily('monospace')
        .backgroundColor(this.palette.isDark ? '#191E27' : '#F3F6FA')
        .borderRadius(18)
        .border({ width: 1, color: this.palette.border })
        .padding(14)
        .onChange((val: string) => {
          this.yamlDraft = val;
        })
    }
    .width('96%').height('96%')
    .constraintSize({ maxWidth: 1080 })
    .padding(14)
    .attributeModifier(new GlassSurface(this.palette, 'dialog'))
    .transition(layerTransition())
  }

  @Builder
  buildDeleteConfirmModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.deleteTargetId = '';
          this.clearHover();
        })

      Column() {
        Scroll() {
          Column({ space: 16 }) {
            Text(this.strings.deleteText)
              .fontSize(this.sz(19))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
            Text(this.profiles.find((item: ProfileItem) => item.id === this.deleteTargetId)?.name ?? '')
              .fontSize(this.sz(14))
              .fontColor(this.palette.textSecondary)
              .textAlign(TextAlign.Center).lineHeight(this.sz(22)).margin({ bottom: 6 })
            Row({ space: 12 }) {
              Button(this.strings.cancel)
                .layoutWeight(1)
                .height(44)
                .fontColor(this.palette.accent)
                .backgroundColor(this.resolveBg('del_cancel', this.palette.bgInput, this.palette.bgHover, this.palette.bgPressed))
                .borderRadius(22)
                .hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover('del_cancel', isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch('del_cancel', ev);
                })
                .onClick(() => {
                  this.deleteTargetId = '';
                  this.clearHover();
                })
              Button(this.strings.deleteText)
                .layoutWeight(1)
                .height(44)
                .fontColor('#FFFFFF')
                .backgroundColor(this.resolveBg('del_confirm', this.palette.danger, this.palette.bgDangerHover, this.palette.bgDangerPressed))
                .borderRadius(22)
                .hoverEffect(HoverEffect.None)
                .onHover((isHover: boolean) => {
                  this.handleHover('del_confirm', isHover);
                })
                .onTouch((ev: TouchEvent) => {
                  this.handleTouch('del_confirm', ev);
                })
                .onClick(() => {
                  const target = this.deleteTargetId;
                  this.deleteTargetId = '';
                  this.clearHover();
                  this.onDeleteProfile(target);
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
      .width('82%')
      .constraintSize({ maxWidth: 340, maxHeight: '88%' })
      .padding({ top: 24, left: 20, right: 20, bottom: 18 })
      .attributeModifier(new GlassSurface(this.palette, 'dialog'))
      .transition(layerTransition())
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildDialogs() {
    if (this.showCreateModal) {
      this.buildCreateModal()
    } else if (this.editingMetaProfile !== null) {
      this.buildEditMetaModal()
    } else if (this.deleteTargetId.length > 0) {
      this.buildDeleteConfirmModal()
    }
  }

  build() {
    Stack() {
      Column() {
        Row({ space: 10 }) {
          Text(this.strings.profilesTitle)
            .fontSize(this.sz(24)).maxLines(1).flexShrink(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.textPrimary)

          Blank()

          if (this.profiles.length > 0) {
            Button({ type: ButtonType.Normal }) {
              Row({ space: 6 }) {
                if (this.isUpdatingAll) {
                  LoadingProgress().width(15).height(15).color(this.palette.accent)
                } else {
                  SymbolGlyph($r('sys.symbol.arrow_clockwise')).fontSize(17).fontColor([this.palette.accent])
                }
                if (this.contentWidth >= 540) {
                  Text(this.strings.updateAllProfiles)
                    .fontSize(this.sz(13)).fontWeight(FontWeight.Medium).fontColor(this.palette.accent)
                }
              }
              .padding({ left: 10, right: 10 })
            }
            .height(36).accessibilityText(this.strings.updateAllProfiles)
            .borderRadius(18)
            .backgroundColor(
              this.resolveBg('prof_update_all', this.palette.bgChipActive, this.palette.bgChipActiveHover, this.palette.bgPressed)
            )
            .enabled(!this.isUpdatingAll)
            .hoverEffect(HoverEffect.None)
            .onHover((isHover: boolean) => {
              if (!this.isUpdatingAll) {
                this.handleHover('prof_update_all', isHover);
              }
            })
            .onTouch((ev: TouchEvent) => {
              if (!this.isUpdatingAll) {
                this.handleTouch('prof_update_all', ev);
              }
            })
            .onClick(() => {
              this.onRefreshAll();
            })
          }

          PasteButton({
            icon: PasteIconStyle.LINES,
            text: PasteDescription.PASTE,
            buttonType: ButtonType.Normal
          })
            .height(36)
            .borderRadius(18)
            .backgroundColor(this.palette.bgCard)
            .fontColor(this.palette.textPrimary)
            .iconColor(this.palette.textPrimary)
            .fontSize(13)
            .iconSize(15)
            .padding({ left: 12, right: 12 })
            .onClick((event: ClickEvent, result: PasteButtonOnClickResult) => {
              if (result === PasteButtonOnClickResult.SUCCESS) {
                this.handleClipboardImport();
              }
            })

          Button({ type: ButtonType.Normal }) {
            Text(`+ ${this.strings.newProfile}`)
              .fontSize(this.sz(13))
              .fontWeight(600)
              .fontColor('#FFFFFF')
              .padding({ left: 14, right: 14 })
          }
          .height(36)
          .borderRadius(18)
          .backgroundColor(
            this.resolveBg('prof_new_hdr', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed)
          )
          .hoverEffect(HoverEffect.None)
          .onHover((isHover: boolean) => {
            this.handleHover('prof_new_hdr', isHover);
          })
          .onTouch((ev: TouchEvent) => {
            this.handleTouch('prof_new_hdr', ev);
          })
          .onClick(() => {
            this.openCreateModal();
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 10 })

        if (this.profiles.length === 0) {
          Scroll() {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.doc_text')).fontSize(this.sz(44)).fontColor([this.palette.accent])
              Text(this.strings.emptyProfilesTitle)
                .fontSize(this.sz(17))
                .fontWeight(600)
                .fontColor(this.palette.textPrimary)
              Text(this.strings.emptyProfilesDesc)
                .fontSize(this.sz(13.5))
                .fontColor(this.palette.textMuted)
                .textAlign(TextAlign.Center)
                .padding({ left: 28, right: 28 })
              Row({ space: 10 }) {
                PasteButton({
                  icon: PasteIconStyle.LINES,
                  text: PasteDescription.PASTE,
                  buttonType: ButtonType.Normal
                })
                  .height(40)
                  .borderRadius(12)
                  .backgroundColor('#0F766E')
                  .fontColor('#FFFFFF')
                  .iconColor('#FFFFFF')
                  .fontSize(14)
                  .iconSize(16)
                  .padding({ left: 16, right: 16 })
                  .onClick((event: ClickEvent, result: PasteButtonOnClickResult) => {
                    if (result === PasteButtonOnClickResult.SUCCESS) {
                      this.handleClipboardImport();
                    }
                  })

                Button(`+ ${this.strings.newProfile}`)
                  .height(40)
                  .fontSize(this.sz(14))
                  .fontColor('#FFFFFF')
                  .backgroundColor(
                    this.resolveBg('prof_new_empty', this.palette.accent, this.palette.bgAccentHover, this.palette.bgAccentPressed)
                  )
                  .borderRadius(12)
                  .hoverEffect(HoverEffect.None)
                  .onHover((isHover: boolean) => {
                    this.handleHover('prof_new_empty', isHover);
                  })
                  .onTouch((ev: TouchEvent) => {
                    this.handleTouch('prof_new_empty', ev);
                  })
                  .onClick(() => {
                    this.openCreateModal();
                  })
              }
              .margin({ top: 6 })
            }
            .width('100%')
            .constraintSize({ minHeight: '100%' })
            .padding({ top: 16, bottom: 20 })
            .justifyContent(FlexAlign.Center)
          }
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        } else {
          Scroll() {
            Grid() {
              ForEach(this.profiles, (p: ProfileItem) => {
                GridItem() {
                  this.buildProfileCard(p)
                }
              }, (p: ProfileItem) => `${p.id}_${p.active}_${p.updatedAt}_${p.upload}_${p.download}`)
            }
            .columnsTemplate(this.contentWidth >= 680 ? '1fr 1fr' : '1fr')
            .columnsGap(12)
            .rowsGap(12)
            .width('100%')
            .padding({ left: 16, right: 16, top: 4, bottom: 28 + this.dockInset })
          }
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
      }
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: 1040 })
      .visibility(this.editingYamlProfile === null ? Visibility.Visible : Visibility.Hidden)
      .opacity(this.dialogOwner === 'profiles' ? 0.64 : 1)
      .enabled(this.dialogOwner !== 'profiles')
      .onAreaChange((_: Area, area: Area) => { this.contentWidth = Number(area.width); })

      if (this.editingYamlProfile !== null) {
        this.buildYamlEditorOverlay()
      }
      if (this.sharedMenu.key === 'profile' && this.menuTarget !== null) {
        GlassMenu({ palette: this.palette, menuWidth: 196 }) {
          this.buildProfileMenu(this.menuTarget as ProfileItem)
        }
      }
      this.buildDialogs()
    }
    .width('100%')
    .height('100%')
  }
}
