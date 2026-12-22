import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'ClashStoreSearch';
const SEARCH_ENDPOINT = 'https://next.vcck.cn/api/apps/search-by-name';
const MAX_RESPONSE_CHARS = 512 * 1024;
const MAX_RESULTS = 20;
const BUNDLE_PATTERN = /^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$/;

interface StoreSearchPayloadItem {
  name?: string;
  pkg_name?: string;
  icon_url?: string;
  developer_name?: string;
}

interface StoreSearchPayload {
  success?: boolean;
  data?: StoreSearchPayloadItem[];
}

export interface StoreSearchItem {
  name: string;
  bundleName: string;
  developer: string;
  iconUrl: string;
}

export async function searchStoreApps(rawQuery: string): Promise<StoreSearchItem[]> {
  const query = rawQuery.trim().replace(/\s+/g, ' ');
  if (query.length === 0 || query.length > 64) { return []; }
  const req = http.createHttp();
  try {
    const url = `${SEARCH_ENDPOINT}?q=${encodeURIComponent(query)}&page=1&page_size=${MAX_RESULTS}`;
    const resp = await req.request(url, {
      method: http.RequestMethod.GET,
      connectTimeout: 8000,
      readTimeout: 10000,
      expectDataType: http.HttpDataType.STRING,
      usingProxy: false,
      header: {
        'Accept': 'application/json',
        'User-Agent': 'ClashVia'
      }
    });
    if (resp.responseCode < 200 || resp.responseCode >= 300) {
      hilog.warn(DOMAIN, TAG, 'Store catalog HTTP %{public}d', resp.responseCode);
      throw new Error('store_http');
    }
    const raw = typeof resp.result === 'string' ? resp.result : '';
    if (raw.length === 0 || raw.length > MAX_RESPONSE_CHARS) { throw new Error('store_size'); }
    const payload = JSON.parse(raw) as StoreSearchPayload;
    if (payload.success !== true || !Array.isArray(payload.data)) { throw new Error('store_payload'); }
    const rawItems: StoreSearchPayloadItem[] = payload.data as StoreSearchPayloadItem[];
    const results: StoreSearchItem[] = [];
    const seen: Record<string, boolean> = {};
    for (let i = 0; i < rawItems.length && results.length < MAX_RESULTS; i++) {
      const item: StoreSearchPayloadItem = rawItems[i];
      if (!item || typeof item.name !== 'string' || typeof item.pkg_name !== 'string') { continue; }
      const name = item.name.trim().slice(0, 100);
      const bundleName = item.pkg_name.trim();
      if (name.length === 0 || bundleName.length > 160 || !BUNDLE_PATTERN.test(bundleName) || seen[bundleName] === true) {
        continue;
      }
      seen[bundleName] = true;
      const developer = typeof item.developer_name === 'string' ? item.developer_name.trim().slice(0, 100) : '';
      let iconUrl = typeof item.icon_url === 'string' ? item.icon_url.trim() : '';
      if (!(iconUrl.startsWith('https://') || iconUrl.startsWith('http://')) || iconUrl.length > 500) {
        iconUrl = '';
      }
      results.push({ name: name, bundleName: bundleName, developer: developer, iconUrl: iconUrl });
    }
    return results;
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Store catalog search failed');
    throw new Error('store_search');
  } finally {
    req.destroy();
  }
}
