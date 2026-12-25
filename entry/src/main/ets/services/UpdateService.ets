import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { APP_VERSION_NAME } from '../model/Types';

const GITHUB_OWNER = 'xyxkgjx';
const GITHUB_WEB_BASE_URL = 'https://github.com';
export const GITHUB_REPOSITORY_CANDIDATES: string[] = [
  'xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT',
  'xyxkgjx/Clash-Via-for-HarmonyOS-NEXT'
];
export const GITHUB_LATEST_RELEASE_API = buildGitHubLatestReleaseApi(GITHUB_REPOSITORY_CANDIDATES[0]);
export const GITHUB_RELEASES_PAGE_URL = buildGitHubReleasesPage(GITHUB_REPOSITORY_CANDIDATES[0]);
export const GITHUB_WEB_LATEST_RELEASE_URL = buildGitHubWebLatestRelease(GITHUB_REPOSITORY_CANDIDATES[0]);
export const GITHUB_RELEASES_ATOM_URL = buildGitHubReleasesAtom(GITHUB_REPOSITORY_CANDIDATES[0]);

export function buildGitHubLatestReleaseApi(repository: string): string {
  return `https://api.github.com/repos/${repository}/releases/latest`;
}

export function buildGitHubReleasesPage(repository: string): string {
  return `${GITHUB_WEB_BASE_URL}/${repository}/releases`;
}

export function buildGitHubWebLatestRelease(repository: string): string {
  return `${buildGitHubReleasesPage(repository)}/latest`;
}

export function buildGitHubReleasesAtom(repository: string): string {
  return `${GITHUB_WEB_BASE_URL}/${repository}/releases.atom`;
}

// Only accept repositories under the project's owner. This prevents a recreated
// old repository name from becoming an update source after a rename.
export function extractGitHubRepository(url: string): string {
  const clean = url.trim();
  const patterns: RegExp[] = [
    /github\.com\/([^/]+)\/([^/?#]+)\/releases/i,
    /api\.github\.com\/repos\/([^/]+)\/([^/?#]+)/i
  ];
  for (let i = 0; i < patterns.length; i++) {
    const match = clean.match(patterns[i]);
    if (match && match.length >= 3 && match[1].toLowerCase() === GITHUB_OWNER.toLowerCase()) {
      return `${GITHUB_OWNER}/${match[2]}`;
    }
  }
  return '';
}

const DOMAIN = 0x0000;
const TAG = 'ClashUpdate';

export interface UpdateProxyConfig {
  host: string;
  port: number;
  username?: string;
  password?: string;
}

export interface UpdateCheckResult {
  success: boolean;
  hasUpdate: boolean;
  currentVersion: string;
  latestVersion: string;
  releaseUrl: string;
  releaseNotes: string;
  publishedAt: string;
  errorMessage: string;
}

interface GitHubReleaseAsset {
  name?: string;
  browser_download_url?: string;
}

interface GitHubLatestReleasePayload {
  draft?: boolean;
  prerelease?: boolean;
  tag_name?: string;
  name?: string;
  html_url?: string;
  repository_url?: string;
  body?: string;
  published_at?: string;
  assets?: GitHubReleaseAsset[];
}

interface GitHubWebLatestPayload {
  tag_name?: string;
  update_url?: string;
}

interface ErrorLike {
  code?: number;
  message?: string;
}

function formatHttpError(err: Object): string {
  const e = err as ErrorLike;
  if (e.code !== undefined && e.message !== undefined && e.message.length > 0) {
    return `${e.code}: ${e.message}`;
  }
  if (e.code !== undefined) {
    return `code ${e.code}`;
  }
  if (err instanceof Error && err.message.length > 0) {
    return err.message;
  }
  return JSON.stringify(err);
}

function normalizeVersionTag(raw: string): string {
  const trimmed = raw.trim();
  if (trimmed.toLowerCase().startsWith('v')) {
    return trimmed.substring(1).trim();
  }
  return trimmed;
}

function parseSemverParts(version: string): number[] {
  const clean = normalizeVersionTag(version).split('-')[0].split('+')[0];
  if (clean.length === 0) {
    return [0, 0, 0];
  }
  const rawParts = clean.split('.');
  const out: number[] = [];
  for (let i = 0; i < rawParts.length; i++) {
    const parsed = parseInt(rawParts[i], 10);
    out.push(isNaN(parsed) ? 0 : parsed);
  }
  while (out.length < 3) {
    out.push(0);
  }
  return out;
}

export function compareSemver(a: string, b: string): number {
  const pa = parseSemverParts(a);
  const pb = parseSemverParts(b);
  const len = Math.max(pa.length, pb.length);
  for (let i = 0; i < len; i++) {
    const va = i < pa.length ? pa[i] : 0;
    const vb = i < pb.length ? pb[i] : 0;
    if (va > vb) {
      return 1;
    }
    if (va < vb) {
      return -1;
    }
  }
  const preA = normalizeVersionTag(a).split('+')[0].split('-').slice(1).join('-');
  const preB = normalizeVersionTag(b).split('+')[0].split('-').slice(1).join('-');
  if (!preA || !preB) { return preA ? -1 : (preB ? 1 : 0); }
  const aa = preA.split('.');
  const bb = preB.split('.');
  for (let i = 0; i < Math.min(aa.length, bb.length); i++) {
    if (aa[i] === bb[i]) { continue; }
    const na = /^\d+$/.test(aa[i]);
    const nb = /^\d+$/.test(bb[i]);
    if (na && nb) { return Number(aa[i]) - Number(bb[i]); }
    if (na !== nb) { return na ? -1 : 1; }
    return aa[i] > bb[i] ? 1 : -1;
  }
  return aa.length - bb.length;
}

function buildHttpProxy(cfg: UpdateProxyConfig): http.HttpProxy {
  const proxy: http.HttpProxy = {
    host: cfg.host,
    port: cfg.port,
    exclusionList: []
  };
  if (cfg.username && cfg.username.length > 0 && cfg.password && cfg.password.length > 0) {
    proxy.username = cfg.username;
    proxy.password = cfg.password;
  }
  return proxy;
}

function extractLocationHeader(headers: Object | undefined): string {
  if (headers === undefined || headers === null) {
    return '';
  }
  const keys = Object.keys(headers);
  const rec = headers as Record<string, Object>;
  for (let i = 0; i < keys.length; i++) {
    if (keys[i].toLowerCase() === 'location') {
      const val = rec[keys[i]];
      if (typeof val === 'string') {
        return val.trim();
      }
      if (Array.isArray(val) && val.length > 0 && typeof val[0] === 'string') {
        return val[0].trim();
      }
    }
  }
  return '';
}

function extractTagFromUrl(url: string): string {
  const marker = '/releases/tag/';
  const idx = url.indexOf(marker);
  if (idx < 0) {
    return '';
  }
  let rest = url.substring(idx + marker.length);
  const qIdx = rest.indexOf('?');
  if (qIdx >= 0) {
    rest = rest.substring(0, qIdx);
  }
  const hIdx = rest.indexOf('#');
  if (hIdx >= 0) {
    rest = rest.substring(0, hIdx);
  }
  const sIdx = rest.indexOf('/');
  if (sIdx >= 0) {
    rest = rest.substring(0, sIdx);
  }
  return rest.trim();
}

function decodeHtmlEntities(input: string): string {
  return input
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, '\'')
    .replace(/&#x27;/gi, '\'')
    .replace(/&apos;/g, '\'')
    .replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&');
}

function convertHtmlListsToMarkdown(input: string): string {
  const regex = /<(\/?)(ul|ol|li)\b[^>]*>/gi;
  let out = '';
  let lastIndex = 0;
  let depth = 0;
  let match: RegExpExecArray | null = regex.exec(input);
  while (match !== null) {
    out += input.substring(lastIndex, match.index);
    const isClose = match[1] === '/';
    const tag = match[2].toLowerCase();
    if (tag === 'ul' || tag === 'ol') {
      if (isClose) {
        depth = Math.max(0, depth - 1);
        out += '\n';
      } else {
        depth++;
      }
    } else if (tag === 'li') {
      if (!isClose) {
        const spaces = depth > 1 ? '  '.repeat(depth - 1) : '';
        out += `\n${spaces}- `;
      }
    }
    lastIndex = match.index + match[0].length;
    match = regex.exec(input);
  }
  out += input.substring(lastIndex);
  return out;
}

function htmlToMarkdownReleaseNotes(html: string): string {
  if (html.length === 0) {
    return '';
  }
  let text = decodeHtmlEntities(html);
  // Preserve <pre><code> blocks before inline <code> conversion
  text = text.replace(/<pre[^>]*>\s*<code[^>]*>([\s\S]*?)<\/code>\s*<\/pre>/gi, (_m: string, codeBody: string): string => {
    const cleanCode = codeBody.replace(/<[^>]+>/g, '').trim();
    return `\n\`\`\`\n${cleanCode}\n\`\`\`\n`;
  });
  text = text.replace(/<pre[^>]*>([\s\S]*?)<\/pre>/gi, (_m: string, preBody: string): string => {
    const cleanPre = preBody.replace(/<[^>]+>/g, '').trim();
    return `\n\`\`\`\n${cleanPre}\n\`\`\`\n`;
  });

  text = convertHtmlListsToMarkdown(text);

  text = text
    .replace(/<h1[^>]*>([\s\S]*?)<\/h1>/gi, '\n# $1\n')
    .replace(/<h2[^>]*>([\s\S]*?)<\/h2>/gi, '\n## $1\n')
    .replace(/<h3[^>]*>([\s\S]*?)<\/h3>/gi, '\n### $1\n')
    .replace(/<h[4-6][^>]*>([\s\S]*?)<\/h[4-6]>/gi, '\n#### $1\n')
    .replace(/<(?:strong|b)[^>]*>([\s\S]*?)<\/(?:strong|b)>/gi, '**$1**')
    .replace(/<(?:em|i)[^>]*>([\s\S]*?)<\/(?:em|i)>/gi, '*$1*')
    .replace(/<code[^>]*>([\s\S]*?)<\/code>/gi, '`$1`')
    .replace(/<a[^>]*href="([^"]*)"[^>]*>([\s\S]*?)<\/a>/gi, '[$2]($1)')
    .replace(/<blockquote[^>]*>([\s\S]*?)<\/blockquote>/gi, (_m: string, qBody: string): string => {
      return `\n> ${qBody.trim()}\n`;
    })
    .replace(/<hr\s*\/?>/gi, '\n---\n')
    .replace(/<br\s*\/?>/gi, '\n')
    .replace(/<\/p>/gi, '\n')
    .replace(/<p[^>]*>/gi, '\n')
    .replace(/<[^>]+>/g, '');

  const rawLines = text.replace(/\r\n/g, '\n').split('\n');
  const cleanLines: string[] = [];
  let inFence = false;
  let prevBlank = true;
  for (let i = 0; i < rawLines.length; i++) {
    const rawLine = rawLines[i];
    const trimmed = rawLine.trim();
    if (trimmed.startsWith('```')) {
      inFence = !inFence;
      cleanLines.push(trimmed);
      prevBlank = false;
      continue;
    }
    if (inFence) {
      cleanLines.push(rawLine);
      prevBlank = false;
      continue;
    }
    if (trimmed.length === 0) {
      if (!prevBlank) {
        cleanLines.push('');
        prevBlank = true;
      }
    } else {
      const rightTrimmed = rawLine.replace(/\s+$/, '');
      cleanLines.push(rightTrimmed);
      prevBlank = false;
    }
  }
  while (cleanLines.length > 0 && cleanLines[cleanLines.length - 1].trim().length === 0) {
    cleanLines.pop();
  }
  return cleanLines.join('\n').trim();
}

function makeFailure(current: string, errorMessage: string): UpdateCheckResult {
  return {
    success: false,
    hasUpdate: false,
    currentVersion: current,
    latestVersion: current,
    releaseUrl: GITHUB_RELEASES_PAGE_URL,
    releaseNotes: '',
    publishedAt: '',
    errorMessage: errorMessage
  };
}

export class UpdateService {
  private apiRetryAt: number = 0;
  private apiFailure: string = '';

  private bestRelease(items: string[], beta: boolean): string {
    let best = '';
    let version = '';
    for (const item of items) {
      const link = item.match(/href="[^"]*\/releases\/tag\/v?(\d+\.\d+\.\d+(?:-[\w.-]+)?)"/);
      if (!link || (!beta && link[1].includes('-'))) { continue; }
      if (!version || compareSemver(link[1], version) > 0) {
        best = item;
        version = link[1];
      }
    }
    return best;
  }

  private preferredRepository: string = '';

  private repositoryCandidates(): string[] {
    const out: string[] = [];
    if (this.preferredRepository.length > 0) {
      out.push(this.preferredRepository);
    }
    for (let i = 0; i < GITHUB_REPOSITORY_CANDIDATES.length; i++) {
      const candidate = GITHUB_REPOSITORY_CANDIDATES[i];
      if (out.indexOf(candidate) < 0 && out.indexOf(candidate.toLowerCase()) < 0) {
        out.push(candidate);
      }
    }
    return out;
  }

  private rememberRepository(url: string): string {
    const repository = extractGitHubRepository(url);
    if (repository.length > 0) {
      this.preferredRepository = repository;
    }
    return repository;
  }

  private releaseFallback(): string {
    const repository = this.preferredRepository.length > 0
      ? this.preferredRepository : GITHUB_REPOSITORY_CANDIDATES[0];
    return buildGitHubReleasesPage(repository);
  }

  private failure(current: string, message: string): UpdateCheckResult {
    return {
      success: false,
      hasUpdate: false,
      currentVersion: current,
      latestVersion: current,
      releaseUrl: this.releaseFallback(),
      releaseNotes: '',
      publishedAt: '',
      errorMessage: message
    };
  }

  private async fetchGitHubApi(usingProxy: boolean | http.HttpProxy, label: string, beta: boolean):
    Promise<UpdateCheckResult> {
    if (Date.now() < this.apiRetryAt) { return makeFailure(APP_VERSION_NAME, this.apiFailure); }
    const current = APP_VERSION_NAME;
    let lastError = 'Update check failed';
    const repositories = this.repositoryCandidates();
    for (let candidateIndex = 0; candidateIndex < repositories.length; candidateIndex++) {
      const repository = repositories[candidateIndex];
      const req = http.createHttp();
      try {
        const latestUrl = buildGitHubLatestReleaseApi(repository);
        const endpoint = beta ? latestUrl.replace('/latest', '?per_page=100') : latestUrl;
        const resp = await req.request(endpoint, {
          method: http.RequestMethod.GET,
          connectTimeout: 8000,
          readTimeout: 10000,
          expectDataType: http.HttpDataType.STRING,
          usingProxy: usingProxy,
          header: {
            'Accept': 'application/vnd.github+json',
            'User-Agent': `ClashVia/${current}`
          }
        });

        if (resp.responseCode < 200 || resp.responseCode >= 300) {
          lastError = `HTTP ${resp.responseCode}`;
          hilog.warn(DOMAIN, TAG, '[%{public}s] API HTTP %{public}d repository=%{public}s',
            label, resp.responseCode, repository);
          if (resp.responseCode === 403 || resp.responseCode === 429) {
            this.apiRetryAt = Date.now() + 60000;
            this.apiFailure = lastError;
            return makeFailure(current, lastError);
          }
          continue;
        }

        const rawText = typeof resp.result === 'string' ? resp.result : JSON.stringify(resp.result);
        let parsed: GitHubLatestReleasePayload;
        if (beta) {
          const list = (JSON.parse(rawText) as GitHubLatestReleasePayload[]).filter((r: GitHubLatestReleasePayload) =>
            !r.draft && /^v?\d+\.\d+\.\d+/.test(r.tag_name ?? ''));
          if (!list.length) {
            lastError = 'No releases';
            continue;
          }
          list.sort((a: GitHubLatestReleasePayload, b: GitHubLatestReleasePayload) => compareSemver(b.tag_name ?? '', a.tag_name ?? ''));
          parsed = list[0];
        } else {
          parsed = JSON.parse(rawText) as GitHubLatestReleasePayload;
        }

        const identityUrl = (parsed.repository_url ?? parsed.html_url ?? '').trim();
        if (identityUrl.length > 0 && this.rememberRepository(identityUrl).length === 0) {
          lastError = 'Unexpected repository identity';
          hilog.warn(DOMAIN, TAG, '[%{public}s] API ignored untrusted repository identity', label);
          continue;
        }
        const tagRaw = parsed.tag_name ?? parsed.name ?? '';
        const latestVersion = normalizeVersionTag(tagRaw);
        if (latestVersion.length === 0) {
          lastError = 'Empty release tag';
          hilog.warn(DOMAIN, TAG, '[%{public}s] API empty release tag', label);
          continue;
        }

        const hasUpdate = compareSemver(latestVersion, current) > 0;
        const htmlUrl = (parsed.html_url ?? '').trim();
        const releaseUrl = htmlUrl.length > 0 ? htmlUrl : buildGitHubReleasesPage(repository);
        const notes = (parsed.body ?? '').trim();
        const publishedAt = (parsed.published_at ?? '').trim();
        hilog.info(DOMAIN, TAG, '[%{public}s] API ok latest=%{public}s current=%{public}s hasUpdate=%{public}s notesLen=%{public}d',
          label, latestVersion, current, hasUpdate ? 'true' : 'false', notes.length);
        return {
          success: true, hasUpdate, currentVersion: current, latestVersion, releaseUrl,
          releaseNotes: notes, publishedAt, errorMessage: ''
        };
      } catch (err) {
        lastError = formatHttpError(err as Object);
        hilog.warn(DOMAIN, TAG, '[%{public}s] API error: %{public}s', label, lastError);
      } finally {
        req.destroy();
      }
    }
    return this.failure(current, lastError);
  }

  private async fetchGitHubAtomFeed(usingProxy: boolean | http.HttpProxy, label: string, beta: boolean = false): Promise<UpdateCheckResult> {
    const current = APP_VERSION_NAME;
    let lastError = 'Update check failed';
    const repositories = this.repositoryCandidates();
    for (let candidateIndex = 0; candidateIndex < repositories.length; candidateIndex++) {
      const repository = repositories[candidateIndex];
      const req = http.createHttp();
      try {
        const resp = await req.request(buildGitHubReleasesAtom(repository), {
          method: http.RequestMethod.GET,
          connectTimeout: 8000,
          readTimeout: 10000,
          expectDataType: http.HttpDataType.STRING,
          usingProxy: usingProxy,
          header: {
            'Accept': 'application/atom+xml, application/xml, text/xml',
            'User-Agent': `ClashVia/${current}`
          }
        });
        if (resp.responseCode < 200 || resp.responseCode >= 300) {
          lastError = `HTTP ${resp.responseCode}`;
          hilog.warn(DOMAIN, TAG, '[%{public}s] Atom HTTP %{public}d repository=%{public}s',
            label, resp.responseCode, repository);
          continue;
        }

        const xmlText = typeof resp.result === 'string' ? resp.result : JSON.stringify(resp.result);
        const entries = xmlText.match(/<entry[^>]*>[\s\S]*?<\/entry>/g);
        const entry = entries ? this.bestRelease(entries, beta) : '';
        if (!entry) {
          lastError = 'No matching Atom release';
          continue;
        }
        let releaseUrl = buildGitHubReleasesPage(repository);
        let latestVersion = '';
        const linkMatch = entry.match(/<link[^>]+href="([^"]+)"/);
        if (linkMatch && linkMatch.length > 1) {
          const href = linkMatch[1].trim();
          let absolute = href;
          if (href.startsWith('/')) {
            absolute = `${GITHUB_WEB_BASE_URL}${href}`;
          }
          if (absolute.startsWith('http')) {
            if (this.rememberRepository(absolute).length === 0) {
              lastError = 'Unexpected repository identity';
              continue;
            }
            releaseUrl = absolute;
          }
          latestVersion = normalizeVersionTag(extractTagFromUrl(href));
        }
        if (latestVersion.length === 0) {
          const idMatch = entry.match(/<id>([^<]+)<\/id>/);
          if (idMatch && idMatch.length > 1) {
            const idParts = idMatch[1].trim().split('/');
            latestVersion = normalizeVersionTag(idParts[idParts.length - 1] ?? '');
          }
        }
        if (latestVersion.length === 0) {
          lastError = 'Empty Atom release tag';
          continue;
        }
        let publishedAt = '';
        const updMatch = entry.match(/<updated>([^<]+)<\/updated>/);
        if (updMatch && updMatch.length > 1) { publishedAt = updMatch[1].trim(); }
        let notes = '';
        const contentMatch = entry.match(/<content[^>]*>([\s\S]*?)<\/content>/);
        if (contentMatch && contentMatch.length > 1) { notes = htmlToMarkdownReleaseNotes(contentMatch[1]); }
        if (!beta && latestVersion.includes('-')) {
          lastError = 'Preview release';
          continue;
        }
        const hasUpdate = compareSemver(latestVersion, current) > 0;
        hilog.info(DOMAIN, TAG, '[%{public}s] Atom ok latest=%{public}s current=%{public}s hasUpdate=%{public}s notesLen=%{public}d',
          label, latestVersion, current, hasUpdate ? 'true' : 'false', notes.length);
        return {
          success: true, hasUpdate, currentVersion: current, latestVersion, releaseUrl,
          releaseNotes: notes, publishedAt, errorMessage: ''
        };
      } catch (err) {
        lastError = formatHttpError(err as Object);
        hilog.warn(DOMAIN, TAG, '[%{public}s] Atom error: %{public}s', label, lastError);
      } finally {
        req.destroy();
      }
    }
    return this.failure(current, lastError);
  }

  private async fetchGitHubWebLatest(usingProxy: boolean | http.HttpProxy, label: string, beta: boolean = false): Promise<UpdateCheckResult> {
    const current = APP_VERSION_NAME;
    let lastError = 'Update check failed';
    const repositories = this.repositoryCandidates();
    for (let candidateIndex = 0; candidateIndex < repositories.length; candidateIndex++) {
      const repository = repositories[candidateIndex];
      const req = http.createHttp();
      try {
        const resp = await req.request(beta ? buildGitHubReleasesPage(repository) : buildGitHubWebLatestRelease(repository), {
          method: http.RequestMethod.GET,
          connectTimeout: 8000,
          readTimeout: 10000,
          expectDataType: http.HttpDataType.STRING,
          usingProxy: usingProxy,
          header: {
            'Accept': 'text/html, application/json',
            'User-Agent': `ClashVia/${current}`
          }
        });

        if (resp.responseCode >= 300 && resp.responseCode < 400) {
          const location = extractLocationHeader(resp.header);
          if (location.length > 0) {
            const absolute = location.startsWith('http') ? location : `${GITHUB_WEB_BASE_URL}${location}`;
            if (this.rememberRepository(absolute).length === 0) {
              lastError = 'Unexpected repository identity';
              continue;
            }
            const tagFromLoc = normalizeVersionTag(extractTagFromUrl(absolute));
            if (tagFromLoc.length > 0) {
              const hasUpdate = compareSemver(tagFromLoc, current) > 0;
              hilog.info(DOMAIN, TAG, '[%{public}s] Web redirect ok latest=%{public}s', label, tagFromLoc);
              return {
                success: true, hasUpdate, currentVersion: current, latestVersion: tagFromLoc,
                releaseUrl: absolute, releaseNotes: '', publishedAt: '', errorMessage: ''
              };
            }
          }
        }

        if (resp.responseCode < 200 || resp.responseCode >= 300) {
          lastError = `HTTP ${resp.responseCode}`;
          hilog.warn(DOMAIN, TAG, '[%{public}s] Web HTTP %{public}d repository=%{public}s',
            label, resp.responseCode, repository);
          continue;
        }

        const rawText = typeof resp.result === 'string' ? resp.result : JSON.stringify(resp.result);
        let latestVersion = '';
        let releaseUrl = buildGitHubReleasesPage(repository);
        if (beta) {
          const links = rawText.match(/href="\/[^"]+?\/releases\/tag\/[^"]+"/g);
          const prefix = 'href="/' + repository.toLowerCase() + '/releases/tag/';
          const best = links ? this.bestRelease(links.filter((l: string) => l.toLowerCase().startsWith(prefix)), true) : '';
          if (!best) { lastError = 'No matching release'; continue; }
          releaseUrl = GITHUB_WEB_BASE_URL + best.slice(6, -1);
          latestVersion = normalizeVersionTag(extractTagFromUrl(releaseUrl));
          return {
            success: true, hasUpdate: compareSemver(latestVersion, current) > 0, currentVersion: current,
            latestVersion, releaseUrl, releaseNotes: '', publishedAt: '', errorMessage: ''
          };
        }
        let identityOk = true;
        try {
          const parsed = JSON.parse(rawText) as GitHubWebLatestPayload;
          latestVersion = normalizeVersionTag(parsed.tag_name ?? '');
          const upd = (parsed.update_url ?? '').trim();
          if (upd.length > 0) {
            const absolute = upd.startsWith('http') ? upd : `${GITHUB_WEB_BASE_URL}${upd}`;
            if (this.rememberRepository(absolute).length === 0) {
              identityOk = false;
            } else {
              releaseUrl = absolute;
            }
          }
        } catch (jsonErr) {
          const canonical = rawText.match(/https:\/\/github\.com\/[^"'\s<>]+\/[^"'\s<>]+\/releases\/tag\/[^"'\s<>/?#]+/);
          if (canonical && canonical.length > 0) {
            if (this.rememberRepository(canonical[0]).length === 0) {
              identityOk = false;
            } else {
              releaseUrl = canonical[0];
            }
          }
          const tagMatch = rawText.match(/\/releases\/tag\/([^"'\s<>/?#]+)/);
          if (tagMatch && tagMatch.length > 1) {
            latestVersion = normalizeVersionTag(tagMatch[1]);
          }
        }
        if (!identityOk) {
          lastError = 'Unexpected repository identity';
          hilog.warn(DOMAIN, TAG, '[%{public}s] Web ignored untrusted repository identity', label);
          continue;
        }
        if (latestVersion.length === 0) {
          lastError = 'Empty release tag';
          continue;
        }
        const hasUpdate = compareSemver(latestVersion, current) > 0;
        hilog.info(DOMAIN, TAG, '[%{public}s] Web ok latest=%{public}s current=%{public}s hasUpdate=%{public}s',
          label, latestVersion, current, hasUpdate ? 'true' : 'false');
        return {
          success: true, hasUpdate, currentVersion: current, latestVersion, releaseUrl,
          releaseNotes: '', publishedAt: '', errorMessage: ''
        };
      } catch (err) {
        lastError = formatHttpError(err as Object);
        hilog.warn(DOMAIN, TAG, '[%{public}s] Web error: %{public}s', label, lastError);
      } finally {
        req.destroy();
      }
    }
    return this.failure(current, lastError);
  }

  async checkForUpdates(localProxy?: UpdateProxyConfig, beta: boolean = false): Promise<UpdateCheckResult> {
    if (localProxy !== undefined && localProxy.port > 0) {
      hilog.info(DOMAIN, TAG, 'Checking updates via local Clash proxy %{public}s:%{public}d', localProxy.host, localProxy.port);
      const httpProxy = buildHttpProxy(localProxy);
      const proxyApi = await this.fetchGitHubApi(httpProxy, 'proxy-api', beta);
      if (proxyApi.success) { return proxyApi; }
      const proxyAtom = await this.fetchGitHubAtomFeed(httpProxy, 'proxy-atom', beta);
      if (proxyAtom.success) { return proxyAtom; }
      const proxyWeb = await this.fetchGitHubWebLatest(httpProxy, 'proxy-web', beta);
      if (proxyWeb.success) { return proxyWeb; }
      const directApi = await this.fetchGitHubApi(false, 'direct-api', beta);
      if (directApi.success) { return directApi; }
      const directAtom = await this.fetchGitHubAtomFeed(false, 'direct-atom', beta);
      if (directAtom.success) { return directAtom; }
      const directWeb = await this.fetchGitHubWebLatest(false, 'direct-web', beta);
      if (directWeb.success) { return directWeb; }
      if (Date.now() < this.apiRetryAt) { return proxyApi; }
      if (proxyAtom.errorMessage.length > 0) { return proxyAtom; }
      return proxyApi.errorMessage.length > 0 ? proxyApi : proxyWeb;
    }

    hilog.info(DOMAIN, TAG, 'Checking updates directly (VPN off / no local proxy)');
    const sysApi = await this.fetchGitHubApi(true, 'sys-api', beta);
    if (sysApi.success) { return sysApi; }
    const sysAtom = await this.fetchGitHubAtomFeed(true, 'sys-atom', beta);
    if (sysAtom.success) { return sysAtom; }
    const sysWeb = await this.fetchGitHubWebLatest(true, 'sys-web', beta);
    if (sysWeb.success) { return sysWeb; }
    if (Date.now() < this.apiRetryAt) { return sysApi; }
    if (sysAtom.errorMessage.length > 0) { return sysAtom; }
    return sysApi.errorMessage.length > 0 ? sysApi : sysWeb;
  }
}

export const updateService = new UpdateService();
