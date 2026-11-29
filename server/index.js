'use strict';

const config = require('./src/config');
const { OnlineServer } = require('./src/server');

const server = new OnlineServer(config);

server.listen().then((address) => {
  console.log(`MultiSlice Online server listening on ${address.address}:${address.port}`);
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
