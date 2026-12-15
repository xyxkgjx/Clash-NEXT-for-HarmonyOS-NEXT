import { common } from '@kit.AbilityKit';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { GeoFileStatus } from '../model/Types';

const DOMAIN = 0x0000;
const TAG = 'ClashGeoAsset';

interface GeoDescriptor {
  fileName: string;
  label: string;
  rawPath: string;
}

const GEO_FILES: GeoDescriptor[] = [
  { fileName: 'geoip.metadb', label: 'GeoIP (metadb)', rawPath: 'geo/geoip.metadb' },
  { fileName: 'GeoSite.dat', label: 'GeoSite (dat)', rawPath: 'geo/geosite.dat' },
  { fileName: 'ASN.mmdb', label: 'ASN (mmdb)', rawPath: 'geo/ASN.mmdb' }
];

export function getClashHomeDir(context: common.Context): string {
  return `${context.filesDir}/clash`;
}

function ensureDirSync(dirPath: string): void {
  try {
    if (!fs.accessSync(dirPath)) {
      fs.mkdirSync(dirPath, true);
    }
  } catch (err) {
    try {
      fs.mkdirSync(dirPath, true);
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'mkdir failed %{public}s: %{public}s', dirPath, JSON.stringify(e));
    }
  }
}

export async function ensureGeoAssets(context: common.Context): Promise<void> {
  const homeDir = getClashHomeDir(context);
  ensureDirSync(homeDir);
  const resMgr = context.resourceManager;

  for (let i = 0; i < GEO_FILES.length; i++) {
    const desc = GEO_FILES[i];
    const destPath = `${homeDir}/${desc.fileName}`;
    let exists = false;
    try {
      if (fs.accessSync(destPath)) {
        const st = fs.statSync(destPath);
        if (st.size > 1024) {
          exists = true;
        }
      }
    } catch (e) {
      exists = false;
    }

    if (exists) {
      continue;
    }

    try {
      const content = await resMgr.getRawFileContent(desc.rawPath);
      const file = fs.openSync(destPath, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.READ_WRITE);
      try {
        fs.writeSync(file.fd, content.buffer);
      } finally {
        fs.closeSync(file);
      }
      hilog.info(DOMAIN, TAG, 'Extracted geo asset: %{public}s (%{public}d bytes)', desc.fileName, content.byteLength);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed extracting %{public}s: %{public}s', desc.rawPath, JSON.stringify(err));
    }
  }
}

export function getGeoAssetStatuses(context: common.Context): GeoFileStatus[] {
  const homeDir = getClashHomeDir(context);
  const list: GeoFileStatus[] = [];
  for (let i = 0; i < GEO_FILES.length; i++) {
    const desc = GEO_FILES[i];
    const destPath = `${homeDir}/${desc.fileName}`;
    let exists = false;
    let sizeBytes = 0;
    try {
      if (fs.accessSync(destPath)) {
        const st = fs.statSync(destPath);
        exists = true;
        sizeBytes = st.size;
      }
    } catch (e) {
      exists = false;
      sizeBytes = 0;
    }
    list.push({
      fileName: desc.fileName,
      label: desc.label,
      exists: exists,
      sizeBytes: sizeBytes
    });
  }
  return list;
}

export async function importCustomGeoFile(context: common.UIAbilityContext, targetFileName: string): Promise<boolean> {
  try {
    const docPicker = new picker.DocumentViewPicker(context);
    const selectOpts = new picker.DocumentSelectOptions();
    selectOpts.maxSelectNumber = 1;
    const uris = await docPicker.select(selectOpts);
    if (!uris || uris.length === 0) {
      return false;
    }
    const homeDir = getClashHomeDir(context);
    ensureDirSync(homeDir);
    const destPath = `${homeDir}/${targetFileName}`;

    const srcFile = fs.openSync(uris[0], fs.OpenMode.READ_ONLY);
    const dstFile = fs.openSync(destPath, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.READ_WRITE);
    try {
      const buf = new ArrayBuffer(65536);
      while (true) {
        const readLen = fs.readSync(srcFile.fd, buf);
        if (readLen <= 0) {
          break;
        }
        fs.writeSync(dstFile.fd, buf, { length: readLen });
      }
    } finally {
      fs.closeSync(srcFile);
      fs.closeSync(dstFile);
    }
    return true;
  } catch (err) {
    hilog.error(DOMAIN, TAG, 'importCustomGeoFile failed: %{public}s', JSON.stringify(err));
    return false;
  }
}
