import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import native from 'libclash_napi.so';
import { storageService } from './StorageService';
import { AppPreferences, NetworkSettings, OverrideSettings, MetaFeatureSettings, ProfileItem, APP_VERSION_NAME } from '../model/Types';

export interface ArchiveBackgroundImages {
  light?: string;
  dark?: string;
}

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
  backgroundImages?: ArchiveBackgroundImages;
}

const MAX_BACKGROUND_BYTES = 8 * 1024 * 1024;
const MAX_BACKGROUND_BASE64_CHARS = 11 * 1024 * 1024;
const BACKGROUND_PREF_KEYS: string[] = [
  'backgroundLightMode', 'backgroundDarkMode', 'backgroundLightColor', 'backgroundDarkColor',
  'backgroundLightImage', 'backgroundDarkImage', 'powerSaving'
];

function checkSettings(value: Object, defaults: Object, optionalKeys: string[] = []): void {
  const values = value as Record<string, Object>;
  const schema = defaults as Record<string, Object>;
  if (!value || typeof value !== 'object' || Array.isArray(value)) { throw new Error('settings'); }
  for (const key of Object.keys(schema)) {
    if (values[key] === undefined && optionalKeys.indexOf(key) >= 0) { continue; }
    if (values[key] === undefined || values[key] === null || typeof values[key] !== typeof schema[key]) { throw new Error('field'); }
    if (Array.isArray(schema[key]) && key !== 'customAppRecords') {
      const list = values[key] as string[];
      if (!Array.isArray(list) || list.some((item: string) => typeof item !== 'string')) { throw new Error('list'); }
    }
  }
}

function checkCustomAppRecords(network: NetworkSettings): void {
  if (network.customAppRecords === undefined) { return; }
  if (!Array.isArray(network.customAppRecords) || network.customAppRecords.length > 1000) { throw new Error('apps'); }
  for (let i = 0; i < network.customAppRecords.length; i++) {
    const item = network.customAppRecords[i];
    if (!item || typeof item.bundleName !== 'string' || typeof item.name !== 'string' ||
        typeof item.developer !== 'string' || item.bundleName.length === 0 || item.bundleName.length > 160 ||
        item.name.length > 100 || item.developer.length > 100) { throw new Error('apps'); }
    if (item.iconUrl !== undefined && (typeof item.iconUrl !== 'string' || item.iconUrl.length > 500)) {
      throw new Error('apps');
    }
  }
}

function checkBackgroundBase64(value: string): void {
  if (typeof value !== 'string' || value.length === 0 || value.length > MAX_BACKGROUND_BASE64_CHARS ||
      value.length % 4 !== 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(value)) { throw new Error('background'); }
}

function checkBackgroundImages(images: ArchiveBackgroundImages | undefined): void {
  if (images === undefined) { return; }
  if (!images || typeof images !== 'object' || Array.isArray(images)) { throw new Error('background'); }
  if (images.light !== undefined) { checkBackgroundBase64(images.light); }
  if (images.dark !== undefined) { checkBackgroundBase64(images.dark); }
}

function encodeFileBase64(path: string): string {
  if (path.length === 0 || !fs.accessSync(path)) { return ''; }
  const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
  try {
    const size = fs.statSync(file.fd).size;
    if (size <= 0 || size > MAX_BACKGROUND_BYTES) { throw new Error('background_size'); }
    const bytes = new Uint8Array(size);
    const chunk = new ArrayBuffer(Math.min(1024 * 1024, size));
    let offset = 0;
    while (offset < size) {
      const count = fs.readSync(file.fd, chunk, { offset: offset, length: Math.min(chunk.byteLength, size - offset) });
      if (count <= 0) { throw new Error('background_read'); }
      bytes.set(new Uint8Array(chunk, 0, count), offset);
      offset += count;
    }
    return new util.Base64Helper().encodeToStringSync(bytes);
  } finally {
    fs.closeSync(file);
  }
}

function writeBinaryFile(path: string, bytes: Uint8Array): void {
  const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
  try {
    const buffer = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
    if (fs.writeSync(file.fd, buffer) !== bytes.byteLength) { throw new Error('write'); }
  } finally {
    fs.closeSync(file);
  }
}

export async function exportBackup(context: common.UIAbilityContext, password: string): Promise<boolean> {
  const profiles = storageService.loadProfiles();
  if (profiles.length > 500) { throw new Error('profiles'); }
  const preferences = storageService.loadPreferences();
  // v1.1.0 reads a single flag instead of the two per-theme modes.
  preferences.colorfulBackground = preferences.backgroundLightMode === 'gradient' ||
    preferences.backgroundDarkMode === 'gradient';
  const backgroundImages: ArchiveBackgroundImages = {};
  if (preferences.backgroundLightImage.length > 0) {
    const encoded = encodeFileBase64(preferences.backgroundLightImage);
    if (encoded.length > 0) { backgroundImages.light = encoded; }
  }
  if (preferences.backgroundDarkImage.length > 0) {
    const encoded = encodeFileBase64(preferences.backgroundDarkImage);
    if (encoded.length > 0) { backgroundImages.dark = encoded; }
  }
  const data: Archive = {
    format: 1, version: APP_VERSION_NAME, created: Date.now(), profiles: profiles,
    documents: profiles.map((p: ProfileItem) => fs.readTextSync(p.filePath)),
    preferences: preferences, network: storageService.loadNetworkSettings(),
    override: storageService.loadOverrideSettings(), meta: storageService.loadMetaSettings(),
    backgroundImages: backgroundImages
  };
  const encrypted = await native.backupAsync(password, JSON.stringify(data), true);
  const opts = new picker.DocumentSaveOptions();
  opts.newFileNames = ['Clash-Via-' + data.created + '.cnb'];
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
  checkSettings(data.preferences, new AppPreferences(), BACKGROUND_PREF_KEYS);
  if (data.preferences.powerSaving === undefined) { data.preferences.powerSaving = true; }
  checkSettings(data.network, new NetworkSettings(), ['customAppRecords']);
  checkSettings(data.override, new OverrideSettings(), ['oneClickDns', 'dnsProxyNameserver']);
  checkSettings(data.meta, new MetaFeatureSettings(), ['delayDefaultsV3', 'unifiedDelay']);
  if (data.meta.delayDefaultsV3 !== true || data.meta.unifiedDelay === undefined) {
    data.meta.unifiedDelay = 'true';
    data.meta.delayDefaultsV3 = true;
  }
  const hadLightMode: boolean = data.preferences.backgroundLightMode !== undefined;
  const hadDarkMode: boolean = data.preferences.backgroundDarkMode !== undefined;
  const legacyColorful: boolean = data.preferences.colorfulBackground !== false;
  if (!hadLightMode) { data.preferences.backgroundLightMode = legacyColorful ? 'gradient' : 'default'; }
  if (!hadDarkMode) { data.preferences.backgroundDarkMode = legacyColorful ? 'gradient' : 'default'; }
  checkCustomAppRecords(data.network);
  checkBackgroundImages(data.backgroundImages);
  for (let i = 0; i < data.profiles.length; i++) {
    const item = data.profiles[i];
    if (!item || (item.presetDns !== undefined && typeof item.presetDns !== 'boolean') ||
        typeof item.active !== 'boolean' || !Number.isFinite(item.updatedAt) ||
        !Number.isFinite(item.updateIntervalMin) || typeof item.name !== 'string' || !item.name || typeof item.url !== 'string' ||
        (item.type !== 'url' && item.type !== 'file') || typeof data.documents[i] !== 'string' ||
        !data.documents[i].trim()) { throw new Error('profile'); }
  }
  return data;
}

// Never accept paths from the archive. Publish the profile index last.
export async function restoreBackup(context: common.UIAbilityContext, data: Archive): Promise<void> {
  const old = storageService.loadProfiles();
  const oldPreferences = storageService.loadPreferences();
  const staged: string[] = [];
  const stagedImages: string[] = [];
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
    const imageDir = `${context.filesDir}/backgrounds`;
    let lightImage = '';
    let darkImage = '';
    const helper = new util.Base64Helper();
    const archiveImages = data.backgroundImages;
    if (archiveImages !== undefined) {
      if (archiveImages.light !== undefined) {
        const bytes = helper.decodeSync(archiveImages.light);
        if (bytes.byteLength <= 0 || bytes.byteLength > MAX_BACKGROUND_BYTES) { throw new Error('background'); }
        if (!fs.accessSync(imageDir)) { fs.mkdirSync(imageDir, true); }
        lightImage = `${imageDir}/restore-${Date.now()}-light.jpg`;
        writeBinaryFile(lightImage, bytes);
        stagedImages.push(lightImage);
        if (fs.statSync(lightImage).size !== bytes.byteLength) { throw new Error('write'); }
      }
      if (archiveImages.dark !== undefined) {
        const bytes = helper.decodeSync(archiveImages.dark);
        if (bytes.byteLength <= 0 || bytes.byteLength > MAX_BACKGROUND_BYTES) { throw new Error('background'); }
        if (!fs.accessSync(imageDir)) { fs.mkdirSync(imageDir, true); }
        darkImage = `${imageDir}/restore-${Date.now()}-dark.jpg`;
        writeBinaryFile(darkImage, bytes);
        stagedImages.push(darkImage);
        if (fs.statSync(darkImage).size !== bytes.byteLength) { throw new Error('write'); }
      }
    }
    data.preferences.backgroundLightImage = lightImage;
    data.preferences.backgroundDarkImage = darkImage;
    if (lightImage.length === 0 && data.preferences.backgroundLightMode === 'image') {
      data.preferences.backgroundLightMode = 'gradient';
    }
    if (darkImage.length === 0 && data.preferences.backgroundDarkMode === 'image') {
      data.preferences.backgroundDarkMode = 'gradient';
    }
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
    stagedImages.forEach((file: string) => { if (fs.accessSync(file)) { fs.unlinkSync(file); } });
    throw new Error('restore');
  }
  changed.forEach((path: string) => storageService.deleteProfileYaml(path + '.previous'));
  old.forEach((p: ProfileItem) => storageService.deleteProfileYaml(p.filePath));
  if (oldPreferences.backgroundLightImage.length > 0 && oldPreferences.backgroundLightImage !== data.preferences.backgroundLightImage &&
      oldPreferences.backgroundLightImage.startsWith(`${context.filesDir}/backgrounds/`) && fs.accessSync(oldPreferences.backgroundLightImage)) {
    fs.unlinkSync(oldPreferences.backgroundLightImage);
  }
  if (oldPreferences.backgroundDarkImage.length > 0 && oldPreferences.backgroundDarkImage !== data.preferences.backgroundDarkImage &&
      oldPreferences.backgroundDarkImage.startsWith(`${context.filesDir}/backgrounds/`) && fs.accessSync(oldPreferences.backgroundDarkImage)) {
    fs.unlinkSync(oldPreferences.backgroundDarkImage);
  }
}
