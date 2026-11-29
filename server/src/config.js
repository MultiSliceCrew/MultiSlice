'use strict';

function readInt(name, fallback) {
  const value = parseInt(process.env[name] ?? '', 10);
  return Number.isFinite(value) && value > 0 ? value : fallback;
}

module.exports = {
  host: process.env.HOST || '0.0.0.0',
  port: readInt('PORT', 7777),
  maxClients: readInt('MAX_CLIENTS', 256),
  maxPlayersPerRoom: readInt('MAX_PLAYERS', 4),
  maxRooms: readInt('MAX_ROOMS', 64),
  maxLineLength: 4096,
  maxMessagesPerSecond: 20,
  heartbeatMs: readInt('HEARTBEAT_MS', 15000),
  timeoutMs: readInt('TIMEOUT_MS', 45000),
  motd: process.env.MOTD || 'Welcome to MultiSlice Online!',
  protocolVersion: 1
};
