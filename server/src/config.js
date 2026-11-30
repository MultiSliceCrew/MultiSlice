'use strict';

function readInt(name, fallback, allowZero = false) {
  const value = parseInt(process.env[name] ?? '', 10);
  if (!Number.isFinite(value)) return fallback;
  if (value < 0 || (!allowZero && value === 0)) return fallback;
  return value;
}

module.exports = {
  host: process.env.HOST || '0.0.0.0',
  port: readInt('PORT', 7777),
  discoveryPort: readInt('DISCOVERY_PORT', 7778, true),
  statusPort: readInt('STATUS_PORT', 0, true),
  serverName: process.env.SERVER_NAME || 'MultiSlice Server',
  maxClients: readInt('MAX_CLIENTS', 256),
  maxPlayersPerRoom: readInt('MAX_PLAYERS', 4),
  maxPlayersLimit: readInt('MAX_PLAYERS_LIMIT', 8),
  maxRooms: readInt('MAX_ROOMS', 64),
  maxLineLength: 4096,
  maxMessagesPerSecond: 20,
  heartbeatMs: readInt('HEARTBEAT_MS', 5000),
  timeoutMs: readInt('TIMEOUT_MS', 30000),
  graceMs: readInt('GRACE_MS', 60000),
  loadTimeoutMs: readInt('LOAD_TIMEOUT_MS', 20000),
  goDelayMs: readInt('GO_DELAY_MS', 1500),
  motd: process.env.MOTD || 'Welcome to MultiSlice Online!',
  protocolVersion: 2,
  version: '2.0.0'
};
