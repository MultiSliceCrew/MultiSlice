'use strict';

const config = require('./src/config');
const { OnlineServer } = require('./src/server');

const server = new OnlineServer(config);

server.listen().then((address) => {
  console.log(`${config.serverName} ${config.version} listening on ${address.address}:${address.port}`);
  if (config.discoveryPort > 0) console.log(`LAN discovery on UDP ${config.discoveryPort}`);
  if (config.statusPort > 0) console.log(`Status page on http://${address.address}:${config.statusPort}/`);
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
