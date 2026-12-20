import { UIAbility } from '@kit.AbilityKit';

// Only the app's own non-exported abilities can enqueue a command.
export default class ProxyControl extends UIAbility {
  onCreate(): void { this.forward().catch(() => {}); }
  onNewWant(): void { this.forward().catch(() => {}); }

  private async forward(): Promise<void> {
    try {
      const action = this.context.abilityInfo.name === 'ConnectAbility' ? 'start' : 'stop';
      AppStorage.setOrCreate<string>('proxyCommand', action);
      AppStorage.setOrCreate<number>('proxyCommandSeq', Date.now());
      await this.context.startAbility({ bundleName: 'com.hmcm.clashmeta', abilityName: 'EntryAbility' });
    } finally {
      await this.context.terminateSelf();
    }
  }
}
