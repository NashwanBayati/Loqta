'use strict';
// Load trigger declarations only, with an isolated demo project. Never invoke
// a deployed function or a deletion handler, and never query production data.
const assert = require('node:assert/strict');
const manifest = require('../package.json');
const lock = require('../package-lock.json');

assert.equal(process.versions.node.split('.')[0], '22');
assert.equal(manifest.engines.node, '22');
assert.equal(lock.packages[''].engines.node, manifest.engines.node);
process.env.GCLOUD_PROJECT = 'demo-loqta-runtime';
process.env.GOOGLE_CLOUD_PROJECT = 'demo-loqta-runtime';
process.env.FIREBASE_CONFIG = JSON.stringify({projectId: 'demo-loqta-runtime'});
delete process.env.GOOGLE_APPLICATION_CREDENTIALS;

const exported = require('../index.js');
const scheduled = exported.processPendingAccountDeletions;
const callable = exported.adminDeleteUserCompletely;
assert.equal(typeof scheduled, 'function');
assert.equal(typeof callable, 'function');
assert.equal(scheduled.__endpoint.platform, 'gcfv1');
assert.equal(callable.__endpoint.platform, 'gcfv1');
assert.equal(scheduled.__endpoint.scheduleTrigger.schedule, '0 2 * * *');
assert.equal(scheduled.__endpoint.scheduleTrigger.timeZone, 'Asia/Baghdad');
assert.ok(callable.__endpoint.callableTrigger);
console.log('Node ' + process.version + ': loaded existing function exports; account-deletion triggers and Baghdad schedule preserved. No handlers executed.');
