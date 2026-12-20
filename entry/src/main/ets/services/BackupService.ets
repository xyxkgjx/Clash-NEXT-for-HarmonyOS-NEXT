import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import native from 'libclash_napi.so';
import { storageService } from './StorageService';
import { AppPreferences, NetworkSettings, OverrideSettings, MetaFeatureSettings, ProfileItem, APP_VERSION_NAME } from '../model/Types';

export interface Archive {
  format: number;
  version: string;
  created: number;
  profiles: ProfileItem[];
  documents: string[];
  preferences: AppPreferences;
  network: NetworkSettings;
  override: OverrideSettings;
  meta: MetaFeatureSettings;
}

function checkSettings(value: Object, defaults: Object): void {
  const values = value as Record<string, Object>;
  const schema = defaults as Record<string, Object>;
  if (!value || typeof value !== 'object' || Array.isArray(value)) { throw new Error('settings'); }
  for (const key of Object.keys(schema)) {
    if (values[key] === null || typeof values[key] !== typeof schema[key]) { throw new Error('field'); }
    if (Array.isArray(schema[key])) {
      const list = values[key] as string[];
      if (!Array.isArray(list) || list.some((item: string) => typeof item !== 'string')) { throw new Error('list'); }
    }
  }
}

export async function exportBackup(context: common.UIAbilityContext, password: string): Promise<boolean> {
  const profiles = storageService.loadProfiles();
  if (profiles.length > 500) { throw new Error('profiles'); }
  const data: Archive = {
    format: 1, version: APP_VERSION_NAME, created: Date.now(), profiles: profiles,
    documents: profiles.map((p: ProfileItem) => fs.readTextSync(p.filePath)),
    preferences: storageService.loadPreferences(), network: storageService.loadNetworkSettings(),
    override: storageService.loadOverrideSettings(), meta: storageService.loadMetaSettings()
  };
  const encrypted = await native.backupAsync(password, JSON.stringify(data), true);
  const opts = new picker.DocumentSaveOptions();
  opts.newFileNames = ['Clash-NEXT-' + data.created + '.cnb'];
  const paths = await new picker.DocumentViewPicker(context).save(opts);
  if (!paths.length) { return false; }
  const file = fs.openSync(paths[0], fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
  try {
    if (fs.writeSync(file.fd, encrypted) !== encrypted.length) { throw new Error('write'); }
  } finally { fs.closeSync(file); }
  return true;
}

export async function previewBackup(context: common.UIAbilityContext, password: string): Promise<Archive | null> {
  const opts = new picker.DocumentSelectOptions();
  opts.maxSelectNumber = 1;
  const paths = await new picker.DocumentViewPicker(context).select(opts);
  if (!paths.length) { return null; }
  const file = fs.openSync(paths[0], fs.OpenMode.READ_ONLY);
  let text = '';
  try {
    const size = fs.statSync(file.fd).size;
    if (size <= 0 || size > 46 * 1024 * 1024) { throw new Error('size'); }
    const bytes = new Uint8Array(size);
    const chunk = new ArrayBuffer(Math.min(1024 * 1024, size));
    let offset = 0;
    while (offset < size) {
      const count = fs.readSync(file.fd, chunk, { length: Math.min(chunk.byteLength, size - offset) });
      if (count <= 0) { throw new Error('read'); }
      bytes.set(new Uint8Array(chunk, 0, count), offset);
      offset += count;
    }
    text = util.TextDecoder.create('utf-8').decodeToString(bytes);
  } finally { fs.closeSync(file); }
  const data = JSON.parse(await native.backupAsync(password, text, false)) as Archive;
  if (data.format !== 1 || !Number.isFinite(data.created) || typeof data.version !== 'string' ||
      !/^\d+\.\d+\.\d+([+-][a-zA-Z0-9.-]+)?$/.test(data.version) ||
      !Array.isArray(data.profiles) || !Array.isArray(data.documents) || data.profiles.length > 500 ||
      data.profiles.length !== data.documents.length) { throw new Error('archive'); }
  checkSettings(data.preferences, new AppPreferences());
  checkSettings(data.network, new NetworkSettings());
  checkSettings(data.override, new OverrideSettings());
  checkSettings(data.meta, new MetaFeatureSettings());
  for (let i = 0; i < data.profiles.length; i++) {
    const item = data.profiles[i];
    if (!item || typeof item.active !== 'boolean' || !Number.isFinite(item.updatedAt) ||
        !Number.isFinite(item.updateIntervalMin) || typeof item.name !== 'string' || !item.name || typeof item.url !== 'string' ||
        (item.type !== 'url' && item.type !== 'file') || typeof data.documents[i] !== 'string' ||
        !data.documents[i].trim()) { throw new Error('profile'); }
  }
  return data;
}

// Never accept paths from the archive. Publish the profile index last.
export async function restoreBackup(context: common.UIAbilityContext, data: Archive): Promise<void> {
  const old = storageService.loadProfiles();
  const staged: string[] = [];
  const previous: boolean[] = [];
  const scratch: string[] = [];
  const changed: string[] = [];
  const prefix = 'prof_restore_' + Date.now() + '_';
  try {
    for (let i = 0; i < data.profiles.length; i++) {
      const p = data.profiles[i];
      p.id = prefix + i;
      p.filePath = storageService.getProfilesDir() + '/' + p.id + '.yaml';
      if (fs.accessSync(p.filePath)) { throw new Error('duplicate'); }
      staged.push(p.filePath);
      storageService.writeProfileYaml(p.filePath, data.documents[i]);
      if (fs.readTextSync(p.filePath) !== data.documents[i]) { throw new Error('write'); }
      const result = await native.validateConfigAsync(storageService.getClashHomeDir(), p.filePath);
      if (!result.ok) { throw new Error('yaml'); }
    }
    if (storageService.loadVpnState().running) { throw new Error('running'); }
    const names = ['preferences', 'network', 'override', 'meta', 'profiles'];
    const files = [JSON.stringify(data.preferences), JSON.stringify(data.network), JSON.stringify(data.override),
      JSON.stringify(data.meta), JSON.stringify(data.profiles)];
    for (let i = 0; i < names.length; i++) {
      const path = context.filesDir + '/config/' + names[i] + '.json';
      const tmp = path + '.restore';
      scratch.push(tmp);
      storageService.writeProfileYaml(tmp, files[i]);
      if (fs.readTextSync(tmp) !== files[i]) { throw new Error('write'); }
      previous.push(fs.accessSync(path));
    }
    for (let i = 0; i < names.length; i++) {
      const path = context.filesDir + '/config/' + names[i] + '.json';
      if (previous[i]) { fs.renameSync(path, path + '.previous'); }
      changed.push(path);
      fs.renameSync(scratch[i], path);
    }
  } catch (err) {
    for (let i = changed.length - 1; i >= 0; i--) {
      if (previous[i]) {
        try { fs.renameSync(changed[i] + '.previous', changed[i]); } catch (rollbackErr) { /* Keep previous copy. */ }
      } else { storageService.deleteProfileYaml(changed[i]); }
    }
    scratch.forEach((file: string) => storageService.deleteProfileYaml(file));
    staged.forEach((file: string) => storageService.deleteProfileYaml(file));
    throw new Error('restore');
  }
  changed.forEach((path: string) => storageService.deleteProfileYaml(path + '.previous'));
  old.forEach((p: ProfileItem) => storageService.deleteProfileYaml(p.filePath));
}
