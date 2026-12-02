'use strict';

const { createServer } = require('./network');
const { MultiSlice } = require('./multislice');

function createOnlineServer(config, log = console.log) {
  const server = createServer({
    host: config.host,
    port: config.port,
    path: config.path,
    name: config.serverName,
    game: 'multislice',
    protocol: config.protocolVersion,
    motd: config.motd,
    uniqueNames: true,
    maxNameLength: 20,
    maxClients: config.maxClients,
    maxRooms: config.maxRooms,
    maxPlayersPerRoom: config.maxPlayersLimit,
    maxSpectators: config.maxSpectators,
    heartbeatInterval: config.heartbeatMs,
    heartbeatTimeout: config.timeoutMs,
    graceMs: config.graceMs,
    allowedOrigins: config.origins,
    discoveryPort: config.discoveryPort,
    discoveryRequest: 'MULTISLICE_DISCOVER',
    discoveryTag: 'multislice',
    log: false
  });
  server.use(new MultiSlice(config, log));
  return server;
}

module.exports = { createOnlineServer };
