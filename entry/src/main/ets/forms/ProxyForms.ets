import { Want } from '@kit.AbilityKit';
import { FormExtensionAbility, formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { storageService } from '../services/StorageService';

export default class ProxyForms extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    storageService.init(this.context);
    const id = String(want.parameters?.[formInfo.FormParam.IDENTITY_KEY] ?? '');
    const name = String(want.parameters?.[formInfo.FormParam.NAME_KEY] ?? 'Panel');
    storageService.trackForm(id, true, name);
    return storageService.formData(id);
  }

  onUpdateForm(id: string): void {
    storageService.init(this.context);
    storageService.trackForm(id, true);
    formProvider.updateForm(id, storageService.formData(id)).catch(() => {});
  }

  onRemoveForm(id: string): void {
    storageService.init(this.context);
    storageService.trackForm(id, false);
  }
}
