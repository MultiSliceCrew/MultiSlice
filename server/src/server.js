'use strict';

const { createServer } = require('./network');
const { MultiSlice } = require('./multislice');
const { Accounts } = require('./accounts');
const { createStore } = require('./store');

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
  const accounts = config.accounts === false ? null : new Accounts(createStore(config), log);
  server.use(new MultiSlice(config, log, accounts));
  server.accounts = accounts;
  return server;
}

module.exports = { createOnlineServer };
