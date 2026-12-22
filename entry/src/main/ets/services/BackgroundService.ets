import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'ClashBackground';
const MAX_SOURCE_PIXELS = 160000000;
const MAX_OUTPUT_EDGE = 2560;

export interface BackgroundCropSelection {
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface BackgroundImageInfo {
  width: number;
  height: number;
}

export type BackgroundSlot = 'light' | 'dark';

function clamp(value: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, value));
}

export function normalizeBackgroundColor(raw: string, fallback: string): string {
  const color = raw.trim().toUpperCase();
  return /^#[0-9A-F]{6}$/.test(color) ? color : fallback;
}

export function backgroundImageUri(path: string): string {
  if (path.length === 0 || path.startsWith('file://')) { return path; }
  return 'file://' + path;
}

export async function inspectBackgroundImage(uri: string): Promise<BackgroundImageInfo> {
  let source: image.ImageSource | null = null;
  let inputFd: number = -1;
  try {
    inputFd = fs.openSync(uri, fs.OpenMode.READ_ONLY).fd;
    source = image.createImageSource(inputFd);
    const info = await source.getImageInfo();
    const width = info.size.width;
    const height = info.size.height;
    if (width <= 0 || height <= 0 || width > 30000 || height > 30000 || width * height > MAX_SOURCE_PIXELS) {
      throw new Error('image_size');
    }
    return { width: width, height: height };
  } finally {
    if (source !== null) {
      try { await source.release(); } catch (releaseErr) { /* Already unavailable. */ }
    }
    if (inputFd >= 0) {
      try { fs.closeSync(inputFd); } catch (closeErr) { /* Already closed. */ }
    }
  }
}

export async function saveBackgroundImage(context: common.UIAbilityContext, uri: string,
  crop: BackgroundCropSelection, slot: BackgroundSlot): Promise<string> {
  let source: image.ImageSource | null = null;
  let pixelMap: image.PixelMap | null = null;
  let packer: image.ImagePacker | null = null;
  let outputPath = '';
  let inputFd: number = -1;
  const dir = `${context.filesDir}/backgrounds`;
  try {
    inputFd = fs.openSync(uri, fs.OpenMode.READ_ONLY).fd;
    source = image.createImageSource(inputFd);
    const info = await source.getImageInfo();
    const sourceWidth = info.size.width;
    const sourceHeight = info.size.height;
    if (sourceWidth <= 0 || sourceHeight <= 0 || sourceWidth > 30000 || sourceHeight > 30000 ||
        sourceWidth * sourceHeight > MAX_SOURCE_PIXELS) {
      throw new Error('image_size');
    }
    const width = clamp(crop.width, 0.05, 1);
    const height = clamp(crop.height, 0.05, 1);
    const left = Math.floor(clamp(crop.x, 0, 1 - width) * sourceWidth);
    const top = Math.floor(clamp(crop.y, 0, 1 - height) * sourceHeight);
    const cropWidth = Math.max(1, Math.min(sourceWidth - left, Math.round(width * sourceWidth)));
    const cropHeight = Math.max(1, Math.min(sourceHeight - top, Math.round(height * sourceHeight)));
    const scale = Math.min(1, MAX_OUTPUT_EDGE / Math.max(cropWidth, cropHeight));
    const outputWidth = Math.max(1, Math.round(cropWidth * scale));
    const outputHeight = Math.max(1, Math.round(cropHeight * scale));
    pixelMap = await source.createPixelMap({
      desiredRegion: { x: left, y: top, size: { width: cropWidth, height: cropHeight } },
      desiredSize: { width: outputWidth, height: outputHeight },
      cropAndScaleStrategy: image.CropAndScaleStrategy.CROP_FIRST,
      desiredPixelFormat: image.PixelMapFormat.RGBA_8888
    });
    packer = image.createImagePacker();
    const encoded = await packer.packToData(pixelMap, { format: 'image/jpeg', quality: 90 });
    if (encoded.byteLength <= 0) { throw new Error('encode'); }
    if (!fs.accessSync(dir)) { fs.mkdirSync(dir, true); }
    outputPath = `${dir}/${slot}-${Date.now()}.jpg`;
    const file = fs.openSync(outputPath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    try {
      const written = fs.writeSync(file.fd, encoded);
      if (written !== encoded.byteLength) { throw new Error('write'); }
    } finally {
      fs.closeSync(file);
    }
    return outputPath;
  } catch (err) {
    if (outputPath.length > 0) {
      try { fs.unlinkSync(outputPath); } catch (removeErr) { /* Ignore partial output cleanup. */ }
    }
    hilog.warn(DOMAIN, TAG, 'save background failed');
    throw new Error('background_save');
  } finally {
    if (packer !== null) {
      try { await packer.release(); } catch (packerErr) { /* Ignore release failures. */ }
    }
    if (pixelMap !== null) {
      try { await pixelMap.release(); } catch (pixelErr) { /* Ignore release failures. */ }
    }
    if (source !== null) {
      try { await source.release(); } catch (sourceErr) { /* Ignore release failures. */ }
    }
    if (inputFd >= 0) {
      try { fs.closeSync(inputFd); } catch (closeErr) { /* Ignore close failures. */ }
    }
  }
}

export function deleteBackgroundImage(context: common.UIAbilityContext, path: string): void {
  const dir = `${context.filesDir}/backgrounds/`;
  if (!path.startsWith(dir)) { return; }
  try {
    if (fs.accessSync(path)) { fs.unlinkSync(path); }
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'delete background failed');
  }
}
