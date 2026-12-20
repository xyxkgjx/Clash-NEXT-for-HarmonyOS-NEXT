const SwitchCardStorage = new LocalStorage();
@Entry(SwitchCardStorage)
@Component
struct SwitchCard {
  @LocalStorageProp('online') online: boolean = false;

  build() {
    Column({ space: 6 }) {
      Text(this.online ? '■' : '▶')
        .fontSize(14).fontColor('#FFFFFF').textAlign(TextAlign.Center)
        .width(32).height(32).borderRadius(36)
        .backgroundColor(this.online ? $r('app.color.widget_disconnect') : $r('app.color.widget_connect'))
        .accessibilityText(this.online ? $r('app.string.disconnect') : $r('app.string.connect'))
        .onClick(() => {
          postCardAction(this, {
            action: 'router',
            abilityName: this.online ? 'DisconnectAbility' : 'ConnectAbility'
          });
        })
      Text(this.online ? $r('app.string.connected') : $r('app.string.disconnected')).fontSize(10).fontWeight(600).fontColor($r('app.color.widget_text')).maxLines(1)
    }
    .width('100%').height('100%').justifyContent(FlexAlign.Center)
    .linearGradient({ angle: 130, colors: [[$r('app.color.widget_start'), 0], [$r('app.color.widget_end'), 1]] })
  }
}
