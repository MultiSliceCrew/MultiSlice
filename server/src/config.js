'use strict';

function readInt(name, fallback, allowZero = false) {
  const value = parseInt(process.env[name] ?? '', 10);
  if (!Number.isFinite(value)) return fallback;
  if (value < 0 || (!allowZero && value === 0)) return fallback;
  return value;
}

const cloud = Boolean(process.env.RENDER || process.env.FLY_APP_NAME || process.env.RAILWAY_ENVIRONMENT || process.env.K_SERVICE || process.env.KOYEB_APP_NAME || process.env.DYNO);

module.exports = {
  cloud,
  host: process.env.HOST || '0.0.0.0',
  port: readInt('PORT', 7777),
  path: process.env.NETWORK_PATH || '/',
  discoveryPort: readInt('DISCOVERY_PORT', cloud ? 0 : 7778, true),
  serverName: process.env.SERVER_NAME || 'MultiSlice Server',
  maxClients: readInt('MAX_CLIENTS', 256),
  maxPlayersPerRoom: readInt('MAX_PLAYERS', 4),
  maxPlayersLimit: readInt('MAX_PLAYERS_LIMIT', 8),
  maxSpectators: readInt('MAX_SPECTATORS', 8, true),
  maxRooms: readInt('MAX_ROOMS', 64),
  heartbeatMs: readInt('HEARTBEAT_MS', 5000),
  timeoutMs: readInt('TIMEOUT_MS', 30000),
  graceMs: readInt('GRACE_MS', 60000),
  loadTimeoutMs: readInt('LOAD_TIMEOUT_MS', 20000),
  goDelayMs: readInt('GO_DELAY_MS', 1500),
  motd: process.env.MOTD || 'Welcome to MultiSlice Online!',
  origins: (process.env.ORIGINS || '').split(',').map((origin) => origin.trim()).filter((origin) => origin.length > 0),
  upstashUrl: process.env.UPSTASH_REDIS_REST_URL || '',
  upstashToken: process.env.UPSTASH_REDIS_REST_TOKEN || '',
  accountsFile: process.env.ACCOUNTS_FILE || (cloud ? '' : 'data/accounts.json'),
  protocolVersion: 3,
  version: '3.0.0'
};
