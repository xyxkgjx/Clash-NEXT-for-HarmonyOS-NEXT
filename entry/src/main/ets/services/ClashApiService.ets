import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  ConnectionItem,
  DEFAULT_CONTROLLER_PORT,
  DEFAULT_TEST_URL,
  LogEntry,
  ProxyGroup,
  ProxyNode,
  ProxyProviderItem,
  RuleProviderItem,
  TrafficSnapshot,
  TunnelMode
} from '../model/Types';

const DOMAIN = 0x0000;
const TAG = 'ClashApi';

export interface SharedListener {
  port: number;
  mixed: boolean;
  bind: string;
  auth: boolean;
}

interface RawStatsResponse {
  running?: boolean;
  upNow?: number;
  downNow?: number;
  upTotal?: number;
  downTotal?: number;
  connections?: number;
  memory?: number;
  mode?: string;
  uptimeSec?: number;
  coreVersion?: string;
}

interface RawLogsResponse {
  logs?: LogEntry[];
  lastSeq?: number;
}

interface RawDelayHistoryItem {
  delay?: number;
}

interface RawProxyEntry {
  name?: string;
  type?: string;
  now?: string;
  all?: string[];
  hidden?: boolean;
  icon?: string;
  alive?: boolean;
  udp?: boolean;
  history?: RawDelayHistoryItem[];
}

interface RawProxiesResponse {
  proxies?: Record<string, RawProxyEntry>;
}

interface RawDelayResponse {
  delay?: number;
}

interface RawSubInfo {
  Upload?: number;
  Download?: number;
  Total?: number;
  Expire?: number;
}

interface RawProxyProviderEntry {
  name?: string;
  type?: string;
  vehicleType?: string;
  proxies?: RawProxyEntry[];
  updatedAt?: string;
  subscriptionInfo?: RawSubInfo;
}

interface RawProxyProvidersResponse {
  providers?: Record<string, RawProxyProviderEntry>;
}

interface RawRuleProviderEntry {
  name?: string;
  behavior?: string;
  vehicleType?: string;
  ruleCount?: number;
  updatedAt?: string;
}

interface RawRuleProvidersResponse {
  providers?: Record<string, RawRuleProviderEntry>;
}

interface RawConnMetadata {
  host?: string;
  destinationIP?: string;
  destinationPort?: string;
  network?: string;
  type?: string;
}

interface RawConnectionEntry {
  id?: string;
  metadata?: RawConnMetadata;
  upload?: number;
  download?: number;
  start?: string;
  chains?: string[];
  rule?: string;
  rulePayload?: string;
}

interface RawConnectionsResponse {
  connections?: RawConnectionEntry[];
}

export interface ProxiesFetchResult {
  groups: ProxyGroup[];
  nodeMap: Record<string, ProxyNode>;
}

export interface LogsFetchResult {
  logs: LogEntry[];
  lastSeq: number;
}

interface JsonApiResult {
  ok: boolean;
  status: number;
  body: string;
}

interface ApiErrorLike {
  code?: number;
  message?: string;
}

function formatApiError(err: Object): string {
  const e = err as ApiErrorLike;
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

const GROUP_TYPES: string[] = ['Selector', 'URLTest', 'Fallback', 'LoadBalance', 'Relay'];

export class ClashApiService {
  private host: string = '127.0.0.1';
  private port: number = DEFAULT_CONTROLLER_PORT;
  private secret: string = '';
  private lastError: string = '';

  getLastError(): string {
    return this.lastError;
  }

  configure(host: string, port: number, secret: string): void {
    this.host = host.length > 0 ? host : '127.0.0.1';
    this.port = port > 0 ? port : DEFAULT_CONTROLLER_PORT;
    this.secret = secret;
  }

  private baseUrl(): string {
    return `http://${this.host}:${this.port}`;
  }

  private async requestJson(
    method: http.RequestMethod,
    path: string,
    bodyStr: string = '',
    timeoutMs: number = 3000
  ): Promise<JsonApiResult> {
    const req = http.createHttp();
    try {
      const headers: Record<string, string> = {
        'Content-Type': 'application/json'
      };
      if (this.secret.length > 0) {
        headers['Authorization'] = `Bearer ${this.secret}`;
      }
      const options: http.HttpRequestOptions = {
        method: method,
        usingCache: false,
        usingProxy: false,
        connectTimeout: timeoutMs,
        readTimeout: timeoutMs,
        expectDataType: http.HttpDataType.STRING,
        header: headers
      };
      if (bodyStr.length > 0) {
        options.extraData = bodyStr;
      }
      const resp = await req.request(`${this.baseUrl()}${path}`, options);
      const text = typeof resp.result === 'string' ? resp.result : '';
      const isOk = resp.responseCode >= 200 && resp.responseCode < 300;
      if (isOk) {
        this.lastError = '';
      } else {
        this.lastError = `HTTP ${resp.responseCode}`;
      }
      return {
        ok: isOk,
        status: resp.responseCode,
        body: text
      };
    } catch (err) {
      this.lastError = formatApiError(err as Object);
      return { ok: false, status: 0, body: '' };
    } finally {
      req.destroy();
    }
  }

  async fetchStats(): Promise<TrafficSnapshot | null> {
    const res = await this.requestJson(http.RequestMethod.GET, '/ohos/stats', '', 1500);
    if (!res.ok || res.body.length === 0) {
      return null;
    }
    try {
      const p = JSON.parse(res.body) as RawStatsResponse;
      const modeVal: TunnelMode =
        p.mode === 'global' ? 'global' : (p.mode === 'direct' ? 'direct' : 'rule');
      return {
        running: p.running === true,
        upNow: p.upNow ?? 0,
        downNow: p.downNow ?? 0,
        upTotal: p.upTotal ?? 0,
        downTotal: p.downTotal ?? 0,
        connections: p.connections ?? 0,
        memory: p.memory ?? 0,
        mode: modeVal,
        uptimeSec: p.uptimeSec ?? 0,
        coreVersion: p.coreVersion ?? 'mihomo'
      };
    } catch (e) {
      return null;
    }
  }

  async fetchLogs(sinceSeq: number, limit: number = 200): Promise<LogsFetchResult> {
    const res = await this.requestJson(
      http.RequestMethod.GET,
      `/ohos/logs?since=${sinceSeq}&limit=${limit}`,
      '',
      2000
    );
    if (!res.ok || res.body.length === 0) {
      return { logs: [], lastSeq: sinceSeq };
    }
    try {
      const p = JSON.parse(res.body) as RawLogsResponse;
      return {
        logs: Array.isArray(p.logs) ? p.logs : [],
        lastSeq: p.lastSeq ?? sinceSeq
      };
    } catch (e) {
      return { logs: [], lastSeq: sinceSeq };
    }
  }

  async fetchProxies(mode: TunnelMode): Promise<ProxiesFetchResult> {
    const res = await this.requestJson(http.RequestMethod.GET, '/proxies', '', 3000);
    return this.parseProxies(res.ok ? res.body : '', mode);
  }

  parseProxies(body: string, mode: TunnelMode): ProxiesFetchResult {
    const groups: ProxyGroup[] = [];
    const nodeMap: Record<string, ProxyNode> = {};
    if (!body) { return { groups, nodeMap }; }
    try {
      const parsed = JSON.parse(body) as RawProxiesResponse;
      const rawMap = parsed.proxies;
      if (!rawMap) {
        return { groups, nodeMap };
      }

      const keys = Object.keys(rawMap);
      for (let i = 0; i < keys.length; i++) {
        const name = keys[i];
        const entry = rawMap[name];
        let delay = 0;
        if (entry.history && entry.history.length > 0) {
          const last = entry.history[entry.history.length - 1];
          if (last.delay !== undefined) {
            delay = last.delay > 0 ? last.delay : -1;
          }
        }
        nodeMap[name] = {
          name: entry.name ?? name,
          type: entry.type ?? 'Unknown',
          delay: delay,
          alive: entry.alive !== false,
          udp: entry.udp === true
        };
      }

      // Extract ordered groups starting from GLOBAL's `all` list (just like CMFA)
      const orderedNames: string[] = [];
      const globalEntry = rawMap['GLOBAL'];
      if (mode === 'global' && globalEntry) {
        orderedNames.push('GLOBAL');
      }
      if (globalEntry && Array.isArray(globalEntry.all)) {
        for (let i = 0; i < globalEntry.all.length; i++) {
          const candName = globalEntry.all[i];
          const cand = rawMap[candName];
          if (cand && GROUP_TYPES.indexOf(cand.type ?? '') >= 0 && !cand.hidden) {
            if (orderedNames.indexOf(candName) < 0) {
              orderedNames.push(candName);
            }
          }
        }
      }
      // Fallback: append any remaining non-hidden groups
      for (let i = 0; i < keys.length; i++) {
        const name = keys[i];
        if (name === 'GLOBAL' && mode !== 'global') {
          continue;
        }
        const entry = rawMap[name];
        if (GROUP_TYPES.indexOf(entry.type ?? '') >= 0 && !entry.hidden) {
          if (orderedNames.indexOf(name) < 0) {
            orderedNames.push(name);
          }
        }
      }

      for (let i = 0; i < orderedNames.length; i++) {
        const gName = orderedNames[i];
        const g = rawMap[gName];
        if (!g) {
          continue;
        }
        groups.push({
          name: g.name ?? gName,
          type: g.type ?? 'Selector',
          now: g.now ?? '',
          all: Array.isArray(g.all) ? g.all : [],
          hidden: g.hidden === true,
          icon: g.icon ?? ''
        });
      }
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'fetchProxies parse err: %{public}s', JSON.stringify(err));
    }
    return { groups, nodeMap };
  }

  async selectProxy(groupName: string, proxyName: string): Promise<boolean> {
    const encodedGroup = encodeURIComponent(groupName);
    const body = JSON.stringify({ name: proxyName });
    const res = await this.requestJson(http.RequestMethod.PUT, `/proxies/${encodedGroup}`, body, 2500);
    return res.ok;
  }

  async testProxyDelay(proxyName: string, url: string = DEFAULT_TEST_URL, timeoutMs: number = 5000): Promise<number> {
    const encodedProxy = encodeURIComponent(proxyName);
    const encodedUrl = encodeURIComponent(url);
    const res = await this.requestJson(
      http.RequestMethod.GET,
      `/proxies/${encodedProxy}/delay?timeout=${timeoutMs}&url=${encodedUrl}`,
      '',
      timeoutMs + 1500
    );
    if (!res.ok || res.body.length === 0) {
      return 0;
    }
    try {
      const p = JSON.parse(res.body) as RawDelayResponse;
      return p.delay ?? 0;
    } catch (e) {
      return 0;
    }
  }

  async testGroupDelay(groupName: string, url: string = DEFAULT_TEST_URL, timeoutMs: number = 5000): Promise<boolean> {
    const encodedGroup = encodeURIComponent(groupName);
    const encodedUrl = encodeURIComponent(url);
    const res = await this.requestJson(
      http.RequestMethod.GET,
      `/group/${encodedGroup}/delay?timeout=${timeoutMs}&url=${encodedUrl}&keep-fixed=true`,
      '',
      timeoutMs + 3000
    );
    return res.ok;
  }

  async patchMode(mode: TunnelMode): Promise<boolean> {
    const res = await this.requestJson(
      http.RequestMethod.POST,
      '/ohos/mode',
      JSON.stringify({ mode: mode }),
      2000
    );
    return res.ok;
  }

  async fetchProxyProviders(): Promise<ProxyProviderItem[]> {
    const res = await this.requestJson(http.RequestMethod.GET, '/providers/proxies', '', 3000);
    const list: ProxyProviderItem[] = [];
    if (!res.ok || res.body.length === 0) {
      return list;
    }
    try {
      const parsed = JSON.parse(res.body) as RawProxyProvidersResponse;
      const map = parsed.providers;
      if (!map) {
        return list;
      }
      const keys = Object.keys(map);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        const e = map[k];
        if (k === 'default' && (e.vehicleType === 'Compatible' || e.type === 'Proxy')) {
          continue;
        }
        list.push({
          name: e.name ?? k,
          type: e.type ?? 'Proxy',
          vehicleType: e.vehicleType ?? 'HTTP',
          proxyCount: Array.isArray(e.proxies) ? e.proxies.length : 0,
          updatedAt: e.updatedAt ?? '',
          upload: e.subscriptionInfo?.Upload ?? 0,
          download: e.subscriptionInfo?.Download ?? 0,
          total: e.subscriptionInfo?.Total ?? 0,
          expire: e.subscriptionInfo?.Expire ?? 0
        });
      }
    } catch (e) {
      // ignore
    }
    return list;
  }

  async updateProxyProvider(name: string): Promise<boolean> {
    const res = await this.requestJson(
      http.RequestMethod.PUT,
      `/providers/proxies/${encodeURIComponent(name)}`,
      '',
      15000
    );
    return res.ok;
  }

  async fetchRuleProviders(): Promise<RuleProviderItem[]> {
    const res = await this.requestJson(http.RequestMethod.GET, '/providers/rules', '', 3000);
    const list: RuleProviderItem[] = [];
    if (!res.ok || res.body.length === 0) {
      return list;
    }
    try {
      const parsed = JSON.parse(res.body) as RawRuleProvidersResponse;
      const map = parsed.providers;
      if (!map) {
        return list;
      }
      const keys = Object.keys(map);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        const e = map[k];
        list.push({
          name: e.name ?? k,
          behavior: e.behavior ?? 'domain',
          vehicleType: e.vehicleType ?? 'HTTP',
          ruleCount: e.ruleCount ?? 0,
          updatedAt: e.updatedAt ?? ''
        });
      }
    } catch (e) {
      // ignore
    }
    return list;
  }

  async updateRuleProvider(name: string): Promise<boolean> {
    const res = await this.requestJson(
      http.RequestMethod.PUT,
      `/providers/rules/${encodeURIComponent(name)}`,
      '',
      15000
    );
    return res.ok;
  }

  async fetchConnections(): Promise<ConnectionItem[]> {
    const res = await this.requestJson(http.RequestMethod.GET, '/connections', '', 2000);
    const list: ConnectionItem[] = [];
    if (!res.ok || res.body.length === 0) {
      return list;
    }
    try {
      const parsed = JSON.parse(res.body) as RawConnectionsResponse;
      if (!Array.isArray(parsed.connections)) {
        return list;
      }
      for (let i = 0; i < parsed.connections.length; i++) {
        const c = parsed.connections[i];
        const hostName = (c.metadata?.host && c.metadata.host.length > 0)
          ? c.metadata.host
          : (c.metadata?.destinationIP ?? 'unknown');
        const port = c.metadata?.destinationPort ?? '';
        list.push({
          id: c.id ?? `${i}`,
          host: port.length > 0 ? `${hostName}:${port}` : hostName,
          network: c.metadata?.network ?? 'tcp',
          type: c.metadata?.type ?? 'TUN',
          rule: c.rule ?? '',
          rulePayload: c.rulePayload ?? '',
          chains: Array.isArray(c.chains) ? c.chains : [],
          upload: c.upload ?? 0,
          download: c.download ?? 0,
          start: c.start ?? ''
        });
      }
    } catch (e) {
      // ignore
    }
    return list;
  }

  async closeConnection(id: string): Promise<boolean> {
    const res = await this.requestJson(http.RequestMethod.DELETE, `/connections/${encodeURIComponent(id)}`, '', 2000);
    return res.ok;
  }

  async closeAllConnections(): Promise<boolean> {
    const res = await this.requestJson(http.RequestMethod.DELETE, '/connections', '', 2000);
    return res.ok;
  }

  // -1 means the controller is unavailable. Zero means no shared mixed listener.
  async fetchSharedListener(): Promise<SharedListener> {
    const info: SharedListener = { port: -1, mixed: false, bind: '', auth: false };
    const res = await this.requestJson(http.RequestMethod.GET, '/configs', '', 1500);
    if (!res.ok) { return info; }
    try {
      const cfg = JSON.parse(res.body) as Record<string, Object>;
      const mixed = cfg['mixed-port'];
      const bind = cfg['bind-address'];
      info.bind = typeof bind === 'string' ? bind : '';
      info.port = 0;
      if (cfg['allow-lan'] !== true || info.bind.startsWith('127.') ||
        info.bind === 'localhost' || info.bind === '::1') { return info; }
      info.mixed = typeof mixed === 'number' && mixed > 0 && mixed <= 65535;
      const port = info.mixed ? mixed : cfg['port'];
      info.port = typeof port === 'number' && port > 0 && port <= 65535 ? port : 0;
      const auth = cfg['authentication'];
      info.auth = Array.isArray(auth) && auth.length > 0;
    } catch (err) { info.port = -1; }
    return info;
  }

  async fetchUnifiedDelay(): Promise<string> {
    const res = await this.requestJson(http.RequestMethod.GET, '/configs', '', 1500);
    if (!res.ok) { return ''; }
    try {
      const cfg = JSON.parse(res.body) as Record<string, Object>;
      const value = cfg['unified-delay'];
      if (typeof value === 'boolean') { return value ? 'true' : 'false'; }
    } catch (err) { return ''; }
    return '';
  }

  async fetchLocalProxyPort(): Promise<number> {
    const res = await this.requestJson(http.RequestMethod.GET, '/configs', '', 1500);
    if (!res.ok || res.body.length === 0) {
      return 0;
    }
    try {
      const rec = JSON.parse(res.body) as Record<string, Object>;
      const mixedPort = rec['mixed-port'];
      if (typeof mixedPort === 'number' && mixedPort > 0 && mixedPort <= 65535) {
        return Math.floor(mixedPort);
      }
      const httpPort = rec['port'];
      if (typeof httpPort === 'number' && httpPort > 0 && httpPort <= 65535) {
        return Math.floor(httpPort);
      }
    } catch (e) {
      // ignore
    }
    return 0;
  }
}

export const clashApiService = new ClashApiService();
