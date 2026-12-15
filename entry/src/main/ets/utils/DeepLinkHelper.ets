export interface DeepLinkImportRequest {
  url: string;
  name: string;
}

function safeDecode(raw: string, plusAsSpace: boolean): string {
  const input = plusAsSpace ? raw.replace(/\+/g, ' ') : raw;
  try {
    return decodeURIComponent(input);
  } catch (e) {
    return input;
  }
}

export function parseImportDeepLink(raw: string): DeepLinkImportRequest | null {
  if (!raw || raw.trim().length === 0) {
    return null;
  }
  const trimmed = raw.trim();
  const lower = trimmed.toLowerCase();
  const supported =
    lower.startsWith('clash://') ||
    lower.startsWith('clashmeta://') ||
    lower.startsWith('clashmate://') ||
    lower.startsWith('mihomo://');
  if (!supported) {
    return null;
  }

  const queryIndex = trimmed.indexOf('?');
  if (queryIndex < 0) {
    return null;
  }

  const pathPart = lower.substring(0, queryIndex);
  const query = trimmed.substring(queryIndex + 1);
  const params: Record<string, string> = {};
  const pairs = query.split('&');
  for (let i = 0; i < pairs.length; i++) {
    const pair = pairs[i];
    const eq = pair.indexOf('=');
    if (eq <= 0) {
      continue;
    }
    const key = safeDecode(pair.substring(0, eq), false).trim().toLowerCase();
    const val = pair.substring(eq + 1);
    params[key] = val;
  }

  const rawUrl = params['url'];
  if (!rawUrl || rawUrl.length === 0) {
    return null;
  }
  if (pathPart.indexOf('install-config') < 0 && rawUrl.toLowerCase().indexOf('http') !== 0 &&
      safeDecode(rawUrl, false).toLowerCase().indexOf('http') !== 0) {
    return null;
  }

  const decodedUrl = safeDecode(rawUrl, false).trim();
  if (!/^https?:\/\//i.test(decodedUrl)) {
    return null;
  }

  const rawName = params['name'];
  const decodedName = rawName ? safeDecode(rawName, true).trim() : '';
  return {
    url: decodedUrl,
    name: decodedName
  };
}

export function extractImportRequestFromText(raw: string): DeepLinkImportRequest | null {
  if (!raw || raw.trim().length === 0) {
    return null;
  }
  const direct = parseImportDeepLink(raw);
  if (direct !== null) {
    return direct;
  }
  const schemeMatch = raw.match(/(clash|clashmeta|clashmate|mihomo):\/\/[^\s"'<>]+/i);
  if (schemeMatch !== null && schemeMatch.length > 0) {
    const embedded = parseImportDeepLink(schemeMatch[0]);
    if (embedded !== null) {
      return embedded;
    }
  }
  const httpMatch = raw.match(/https?:\/\/[^\s"'<>]+/i);
  if (httpMatch !== null && httpMatch.length > 0) {
    return {
      url: httpMatch[0].trim(),
      name: ''
    };
  }
  return null;
}
