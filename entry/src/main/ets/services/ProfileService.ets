import { common } from '@kit.AbilityKit';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import clashNative, { ValidateConfigResult } from 'libclash_napi.so';
import { ProfileItem } from '../model/Types';
import { storageService } from './StorageService';

const DOMAIN = 0x0000;
const TAG = 'ClashProfileSvc';

export interface ProfileUpdateResult {
  ok: boolean;
  error: string;
  profile: ProfileItem | null;
}

interface SubscriptionMeta {
  upload: number;
  download: number;
  total: number;
  expire: number;
  updateIntervalMin: number;
}

interface HttpFetchResult {
  body: string;
  meta: SubscriptionMeta;
  error: string;
}

function generateId(): string {
  const ts = Date.now().toString(36);
  const rnd = Math.floor(Math.random() * 0xFFFFFF).toString(36);
  return `prof_${ts}_${rnd}`;
}

function parseUserInfoHeader(raw: string): SubscriptionMeta {
  const meta: SubscriptionMeta = {
    upload: 0,
    download: 0,
    total: 0,
    expire: 0,
    updateIntervalMin: 0
  };
  if (raw.length === 0) {
    return meta;
  }
  const parts = raw.split(';');
  for (let i = 0; i < parts.length; i++) {
    const kv = parts[i].trim().split('=');
    if (kv.length !== 2) {
      continue;
    }
    const key = kv[0].trim().toLowerCase();
    const num = Number(kv[1].trim());
    if (!Number.isFinite(num) || num < 0) {
      continue;
    }
    if (key === 'upload') {
      meta.upload = num;
    } else if (key === 'download') {
      meta.download = num;
    } else if (key === 'total') {
      meta.total = num;
    } else if (key === 'expire') {
      meta.expire = num;
    }
  }
  return meta;
}

function findHeaderValue(headers: Object | undefined, targetKey: string): string {
  if (headers === undefined || headers === null) {
    return '';
  }
  const lower = targetKey.toLowerCase();
  const keys = Object.keys(headers);
  const rec = headers as Record<string, Object>;
  for (let i = 0; i < keys.length; i++) {
    if (keys[i].toLowerCase() === lower) {
      const val = rec[keys[i]];
      if (typeof val === 'string') {
        return val;
      }
      if (Array.isArray(val) && val.length > 0 && typeof val[0] === 'string') {
        return val[0];
      }
    }
  }
  return '';
}

export class ProfileService {
  validateYamlFile(filePath: string): ValidateConfigResult {
    return clashNative.validateConfig(storageService.getClashHomeDir(), filePath);
  }

  async validateYamlFileAsync(filePath: string): Promise<ValidateConfigResult> {
    return await clashNative.validateConfigAsync(storageService.getClashHomeDir(), filePath);
  }

  validateYamlContent(yamlContent: string): ValidateConfigResult {
    const tmpPath = `${storageService.getProfilesDir()}/_validate_tmp.yaml`;
    storageService.writeProfileYaml(tmpPath, yamlContent);
    const res = clashNative.validateConfig(storageService.getClashHomeDir(), tmpPath);
    storageService.deleteProfileYaml(tmpPath);
    return res;
  }

  private async fetchUrl(url: string): Promise<HttpFetchResult> {
    const req = http.createHttp();
    try {
      const reqHeaders: Record<string, string> = {
        'User-Agent': 'ClashMetaForAndroid/2.11.38'
      };
      const resp = await req.request(url, {
        method: http.RequestMethod.GET,
        connectTimeout: 15000,
        readTimeout: 30000,
        expectDataType: http.HttpDataType.STRING,
        header: reqHeaders
      });
      if (resp.responseCode < 200 || resp.responseCode >= 300) {
        return {
          body: '',
          meta: { upload: 0, download: 0, total: 0, expire: 0, updateIntervalMin: 0 },
          error: `HTTP ${resp.responseCode}`
        };
      }
      const bodyStr = typeof resp.result === 'string' ? resp.result : '';
      if (bodyStr.trim().length === 0) {
        return {
          body: '',
          meta: { upload: 0, download: 0, total: 0, expire: 0, updateIntervalMin: 0 },
          error: 'Empty response body'
        };
      }
      const userInfo = findHeaderValue(resp.header, 'subscription-userinfo');
      const intervalHdr = findHeaderValue(resp.header, 'profile-update-interval');
      const meta = parseUserInfoHeader(userInfo);
      if (intervalHdr.length > 0) {
        const hrs = parseInt(intervalHdr.trim(), 10);
        if (Number.isFinite(hrs) && hrs > 0) {
          meta.updateIntervalMin = Math.max(15, hrs * 60);
        }
      }
      return { body: bodyStr, meta: meta, error: '' };
    } catch (err) {
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      hilog.warn(DOMAIN, TAG, 'fetchUrl error: %{public}s', msg);
      return {
        body: '',
        meta: { upload: 0, download: 0, total: 0, expire: 0, updateIntervalMin: 0 },
        error: msg
      };
    } finally {
      req.destroy();
    }
  }

  async importFromUrl(
    name: string,
    url: string,
    updateIntervalMin: number,
    existingProfiles: ProfileItem[]
  ): Promise<ProfileUpdateResult> {
    const fetched = await this.fetchUrl(url.trim());
    if (fetched.error.length > 0) {
      return { ok: false, error: fetched.error, profile: null };
    }

    const id = generateId();
    const filePath = `${storageService.getProfilesDir()}/${id}.yaml`;
    storageService.writeProfileYaml(filePath, fetched.body);

    const check = await this.validateYamlFileAsync(filePath);
    if (!check.ok) {
      storageService.deleteProfileYaml(filePath);
      return { ok: false, error: check.error, profile: null };
    }

    const finalInterval = updateIntervalMin > 0 ? updateIntervalMin : fetched.meta.updateIntervalMin;
    const item: ProfileItem = {
      id: id,
      name: name.trim().length > 0 ? name.trim() : 'Clash Profile',
      type: 'url',
      url: url.trim(),
      filePath: filePath,
      updatedAt: Date.now(),
      updateIntervalMin: finalInterval,
      upload: fetched.meta.upload,
      download: fetched.meta.download,
      total: fetched.meta.total,
      expire: fetched.meta.expire,
      presetDns: false,
      active: existingProfiles.length === 0
    };
    return { ok: true, error: '', profile: item };
  }

  async refreshProfile(item: ProfileItem): Promise<ProfileUpdateResult> {
    if (item.type !== 'url' || item.url.trim().length === 0) {
      return { ok: false, error: 'Not a URL profile', profile: null };
    }
    const fetched = await this.fetchUrl(item.url.trim());
    if (fetched.error.length > 0) {
      return { ok: false, error: fetched.error, profile: null };
    }

    const tmpPath = `${storageService.getProfilesDir()}/_refresh_${item.id}.yaml`;
    storageService.writeProfileYaml(tmpPath, fetched.body);
    const check = await this.validateYamlFileAsync(tmpPath);
    if (!check.ok) {
      storageService.deleteProfileYaml(tmpPath);
      return { ok: false, error: check.error, profile: null };
    }

    storageService.writeProfileYaml(item.filePath, fetched.body);
    storageService.deleteProfileYaml(tmpPath);

    const updated: ProfileItem = {
      id: item.id,
      name: item.name,
      type: item.type,
      url: item.url,
      filePath: item.filePath,
      updatedAt: Date.now(),
      updateIntervalMin: item.updateIntervalMin > 0 ? item.updateIntervalMin : fetched.meta.updateIntervalMin,
      upload: fetched.meta.total > 0 ? fetched.meta.upload : item.upload,
      download: fetched.meta.total > 0 ? fetched.meta.download : item.download,
      total: fetched.meta.total > 0 ? fetched.meta.total : item.total,
      expire: fetched.meta.expire > 0 ? fetched.meta.expire : item.expire,
      choicesJson: item.choicesJson,
      presetDns: item.presetDns,
      active: item.active
    };
    return { ok: true, error: '', profile: updated };
  }

  async chooseLocalFile(context: common.UIAbilityContext): Promise<string> {
    const docPicker = new picker.DocumentViewPicker(context);
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    const files = await docPicker.select(options);
    return files && files.length > 0 ? files[0] : '';
  }

  async importFromLocalFile(
    uri: string,
    customName: string,
    existingProfiles: ProfileItem[]
  ): Promise<ProfileUpdateResult> {
    try {
      const srcFile = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      let content = '';
      try {
        const chunks: Uint8Array[] = [];
        let totalLen = 0;
        const buf = new ArrayBuffer(65536);
        while (true) {
          const readLen = fs.readSync(srcFile.fd, buf);
          if (readLen <= 0) {
            break;
          }
          chunks.push(new Uint8Array(buf.slice(0, readLen)));
          totalLen += readLen;
        }
        const merged = new Uint8Array(totalLen);
        let offset = 0;
        for (let i = 0; i < chunks.length; i++) {
          merged.set(chunks[i], offset);
          offset += chunks[i].byteLength;
        }
        content = this.decodeUtf8(merged);
      } finally {
        fs.closeSync(srcFile);
      }

      if (content.trim().length === 0) {
        return { ok: false, error: 'File is empty', profile: null };
      }

      const id = generateId();
      const filePath = `${storageService.getProfilesDir()}/${id}.yaml`;
      storageService.writeProfileYaml(filePath, content);

      const check = await this.validateYamlFileAsync(filePath);
      if (!check.ok) {
        storageService.deleteProfileYaml(filePath);
        return { ok: false, error: check.error, profile: null };
      }

      let derivedName = customName.trim();
      if (derivedName.length === 0) {
        const uriParts = uri.split('/');
        const last = uriParts[uriParts.length - 1];
        derivedName = decodeURIComponent(last).replace(/\.(yaml|yml)$/i, '');
        if (derivedName.length === 0) {
          derivedName = 'Local Profile';
        }
      }

      const item: ProfileItem = {
        id: id,
        name: derivedName,
        type: 'file',
        url: '',
        filePath: filePath,
        updatedAt: Date.now(),
        updateIntervalMin: 0,
        upload: 0,
        download: 0,
        total: 0,
        expire: 0,
        presetDns: false,
        active: existingProfiles.length === 0
      };
      return { ok: true, error: '', profile: item };
    } catch (err) {
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      return { ok: false, error: msg, profile: null };
    }
  }

  createManualProfile(name: string, yamlText: string, existingProfiles: ProfileItem[]): ProfileUpdateResult {
    const id = generateId();
    const filePath = `${storageService.getProfilesDir()}/${id}.yaml`;
    storageService.writeProfileYaml(filePath, yamlText);

    const check = this.validateYamlFile(filePath);
    if (!check.ok) {
      storageService.deleteProfileYaml(filePath);
      return { ok: false, error: check.error, profile: null };
    }

    const item: ProfileItem = {
      id: id,
      name: name.trim().length > 0 ? name.trim() : 'Custom Profile',
      type: 'file',
      url: '',
      filePath: filePath,
      updatedAt: Date.now(),
      updateIntervalMin: 0,
      upload: 0,
      download: 0,
      total: 0,
      expire: 0,
      presetDns: false,
      active: existingProfiles.length === 0
    };
    return { ok: true, error: '', profile: item };
  }

  duplicateProfile(src: ProfileItem): ProfileItem {
    const id = generateId();
    const filePath = `${storageService.getProfilesDir()}/${id}.yaml`;
    const yamlContent = storageService.readProfileYaml(src.filePath);
    storageService.writeProfileYaml(filePath, yamlContent);
    return {
      id: id,
      name: `${src.name} (Copy)`,
      type: src.type,
      url: src.url,
      filePath: filePath,
      updatedAt: Date.now(),
      updateIntervalMin: src.updateIntervalMin,
      upload: src.upload,
      download: src.download,
      total: src.total,
      expire: src.expire,
      choicesJson: src.choicesJson,
      presetDns: src.presetDns,
      active: false
    };
  }

  private decodeUtf8(bytes: Uint8Array): string {
    let out = '';
    let i = 0;
    while (i < bytes.length) {
      const b1 = bytes[i++];
      if (b1 < 0x80) {
        out += String.fromCharCode(b1);
      } else if ((b1 & 0xE0) === 0xC0 && i < bytes.length) {
        const b2 = bytes[i++];
        out += String.fromCharCode(((b1 & 0x1F) << 6) | (b2 & 0x3F));
      } else if ((b1 & 0xF0) === 0xE0 && i + 1 < bytes.length) {
        const b2 = bytes[i++];
        const b3 = bytes[i++];
        out += String.fromCharCode(((b1 & 0x0F) << 12) | ((b2 & 0x3F) << 6) | (b3 & 0x3F));
      } else if ((b1 & 0xF8) === 0xF0 && i + 2 < bytes.length) {
        const b2 = bytes[i++];
        const b3 = bytes[i++];
        const b4 = bytes[i++];
        let cp = ((b1 & 0x07) << 18) | ((b2 & 0x3F) << 12) | ((b3 & 0x3F) << 6) | (b4 & 0x3F);
        cp -= 0x10000;
        out += String.fromCharCode(0xD800 + (cp >> 10), 0xDC00 + (cp & 0x3FF));
      }
    }
    return out;
  }
}

export const profileService = new ProfileService();
