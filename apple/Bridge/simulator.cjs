'use strict';
// Local-only launcher for an Xcode simulator. Never provision or replace a physical watch's credentials.
const path = require('node:path');
const fs = require('node:fs');
const {execFileSync, execFile} = require('node:child_process');
const {createBridge} = require('./server.cjs');

const apple = path.resolve(__dirname, '..');
const build = path.resolve(apple, '../.local/WatchSimulator');
function simctl(...args) {
  return execFileSync('xcrun', ['simctl', ...args], {encoding: 'utf8'}).trim();
}
const platforms = JSON.parse(simctl('list', 'runtimes', '--json')).runtimes;
const runtime = platforms.filter(p => p.platform === 'watchOS' && p.isAvailable && parseInt(p.version, 10) >= 10)
  .sort((a,b) => b.version.localeCompare(a.version, 'en', {numeric:true}))[0];
if (!runtime) {
  console.error('watchOS 시뮬레이터가 필요해요. xcodebuild -downloadPlatform watchOS 를 먼저 실행하세요.');
  process.exit(1);
}
const devices = JSON.parse(simctl('list', 'devices', 'available', '--json')).devices[runtime.identifier] || [];
const name = 'Watdex Watch';
let id = devices.find(d => d.name === name)?.udid;
if (!id) {
  const type = runtime.supportedDeviceTypes.find(t => /4[56]mm/.test(t.name)) || runtime.supportedDeviceTypes[0];
  id = simctl('create', name, type.identifier, runtime.identifier);
}
console.log(name + ' · ' + runtime.name + ' 준비 중…');
simctl('bootstatus', id, '-b');
execFileSync('xcodebuild', ['-quiet', '-project', 'Watdex.xcodeproj', '-scheme', 'Watdex',
  '-configuration', 'Debug', '-destination', 'platform=watchOS Simulator,id=' + id,
  '-derivedDataPath', build, 'build'], {cwd: apple, stdio: 'inherit'});
const app = path.join(build, 'Build/Products/Debug-watchsimulator/Watdex.app');
const bundleID = execFileSync('/usr/bin/plutil', ['-extract','CFBundleIdentifier','raw',path.join(app,'Info.plist')],
  {encoding:'utf8'}).trim();
simctl('install', id, app);
const {server, code, pin} = createBridge({root:path.resolve(apple, '../.local/apple-simulator'), pair:true});
server.on('error', e => { console.error('Watdex:', e.code); process.exitCode = 1; });
server.listen(37842, '127.0.0.1', () => {
  execFile('xcrun', ['simctl', 'launch', '--terminate-running-process', id, bundleID], {
    env: {...process.env, SIMCTL_CHILD_WATDEX_SIM_CODE: code, SIMCTL_CHILD_WATDEX_SIM_PIN: pin}
  }, err => {
    if (err) { console.error(err.message); server.close(); process.exitCode = 1; return; }
    console.log('Watdex 실행 중 · ' + name + ' 창을 여세요. 종료는 Ctrl+C');
    if (!process.argv.includes('--headless')) {
      const developer = execFileSync('xcode-select', ['-p'], {encoding: 'utf8'}).trim();
      const hub = path.resolve(developer, '../Applications/DeviceHub.app');
      if (fs.existsSync(hub)) execFile('open', [hub]);
      else execFile('open', ['-a', 'Simulator', '--args', '-CurrentDeviceUDID', id]);
    }
  });
});
