const PanelCardStorage = new LocalStorage();
@Entry(PanelCardStorage)
@Component
struct PanelCard {
  @LocalStorageProp('online') online: boolean = false;

  @LocalStorageProp('profile') profile: string = '';

  build() {
    Column({ space: 5 }) {
      Text('Clash NEXT').fontWeight(700).fontSize(15).fontColor($r('app.color.widget_text'))
      Text(this.online ? '■' : '▶')
        .fontSize(20).fontColor('#FFFFFF').textAlign(TextAlign.Center)
        .width(46).height(46).borderRadius(36)
        .backgroundColor(this.online ? $r('app.color.widget_disconnect') : $r('app.color.widget_connect'))
        .accessibilityText(this.online ? $r('app.string.disconnect') : $r('app.string.connect'))
        .onClick(() => {
          postCardAction(this, {
            action: 'router',
            abilityName: this.online ? 'DisconnectAbility' : 'ConnectAbility'
          });
        })
      Text(this.online ? $r('app.string.connected') : $r('app.string.disconnected')).fontSize(14).fontWeight(600).fontColor($r('app.color.widget_text')).maxLines(1)
      if (this.profile.length > 0) {
        Text(this.profile)
          .fontSize(12).fontColor($r('app.color.widget_secondary')).textAlign(TextAlign.Center)
          .width('84%').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    .width('100%').height('100%').justifyContent(FlexAlign.Center)
    .linearGradient({ angle: 130, colors: [[$r('app.color.widget_start'), 0], [$r('app.color.widget_end'), 1]] })
  }
}
