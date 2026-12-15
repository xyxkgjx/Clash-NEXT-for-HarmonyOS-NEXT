import { pasteboard } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { UIContext } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'ClashHelper';

export function showToast(uiContext: UIContext | null, message: string): void {
  if (uiContext === null || message.length === 0) {
    return;
  }
  try {
    uiContext.getPromptAction().showToast({
      message: message,
      duration: 2000
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'showToast failed: %{public}s', JSON.stringify(err));
  }
}

export async function copyToClipboard(
  text: string,
  uiContext: UIContext | null,
  toastMsg: string = 'Copied'
): Promise<boolean> {
  try {
    const pasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    const sysPasteboard = pasteboard.getSystemPasteboard();
    await sysPasteboard.setData(pasteData);
    showToast(uiContext, toastMsg);
    return true;
  } catch (err) {
    hilog.error(DOMAIN, TAG, 'copyToClipboard failed: %{public}s', JSON.stringify(err));
    return false;
  }
}

export async function readClipboardText(): Promise<string> {
  try {
    const sysPasteboard = pasteboard.getSystemPasteboard();
    const pasteData = await sysPasteboard.getData();
    const primary = pasteData.getPrimaryText();
    return primary !== undefined && primary !== null ? primary : '';
  } catch (err) {
    hilog.error(DOMAIN, TAG, 'readClipboardText failed: %{public}s', JSON.stringify(err));
    return '';
  }
}

export function openExternalUrl(url: string, uiContext: UIContext | null): void {
  if (uiContext === null) {
    return;
  }
  try {
    const context = uiContext.getHostContext() as common.UIAbilityContext;
    context.startAbility({
      action: 'ohos.want.action.viewData',
      entities: ['entity.system.browsable'],
      uri: url
    }).catch((err: Error) => {
      hilog.warn(DOMAIN, TAG, 'openExternalUrl err: %{public}s', err.message);
      showToast(uiContext, url);
    });
  } catch (err) {
    hilog.error(DOMAIN, TAG, 'openExternalUrl failed: %{public}s', JSON.stringify(err));
  }
}
