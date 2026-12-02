'use strict';

const path = require('path');

const candidates = [
  '@multislicecrew/network',
  path.join(__dirname, '..', '..', '.haxelib', 'network', 'git', 'server', 'src', 'server.js')
];

function load() {
  if (process.env.NETWORK_SERVER) return require(path.resolve(process.env.NETWORK_SERVER));
  for (const candidate of candidates) {
    try {
      return require(candidate);
    } catch (error) {
      if (error.code !== 'MODULE_NOT_FOUND') throw error;
    }
  }
  throw new Error('The network server was not found. Run "npm install" in this folder or "hmm install" in the game folder.');
}

module.exports = load();
