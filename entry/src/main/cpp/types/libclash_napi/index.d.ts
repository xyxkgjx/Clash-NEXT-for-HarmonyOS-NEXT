export interface TrafficResult {
  upNow: number;
  downNow: number;
  upTotal: number;
  downTotal: number;
}

export interface ValidateConfigResult {
  ok: boolean;
  error: string;
  proxyCount: number;
  groupCount: number;
  ruleCount: number;
}

export const previewAsync: (input: string) => Promise<string>;
export const cancelPreview: () => number;
export const backupAsync: (password: string, input: string, encrypt: boolean) => Promise<string>;
export const initCore: (homeDir: string, versionName: string) => number;
export const startCore: (paramsJson: string) => string;
export const stopCore: () => number;
export const reloadConfig: (paramsJson: string) => string;
export const validateConfig: (homeDir: string, configPath: string) => ValidateConfigResult;
export const validateConfigAsync: (homeDir: string, configPath: string) => Promise<ValidateConfigResult>;
export const queryTraffic: () => TrafficResult;
export const queryLogs: (sinceSeq: number, maxCount: number) => string;
export const setMode: (mode: string) => number;
export const getCoreVersion: () => string;
// Comma-separated local IPv4|peer subnet pairs.
export const lanAddresses: () => string;
export const networkChanged: () => number;
export const refreshPhysicalNetwork: () => number;
