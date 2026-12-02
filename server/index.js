'use strict';

const config = require('./src/config');
const { createOnlineServer } = require('./src/server');

const server = createOnlineServer(config);

server.listen().then((address) => {
  console.log(`${config.serverName} ${config.version} listening on ws://${address.address}:${address.port}${config.path}`);
  if (config.discoveryPort > 0) console.log(`LAN discovery on UDP ${config.discoveryPort}`);
}).catch((error) => {
  console.error(`Could not start the server: ${error.message}`);
  process.exit(1);
});

function shutdown() {
  console.log('Shutting down...');
  server.close().then(() => process.exit(0));
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
