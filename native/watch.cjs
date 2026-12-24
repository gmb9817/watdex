'use strict';
const fs = require('node:fs');
const path = require('node:path');
const {execFileSync} = require('node:child_process');
const adb = [
  process.env.WATDEX_ADB,
  process.env.ANDROID_HOME && path.join(process.env.ANDROID_HOME, 'platform-tools/adb.exe'),
  process.env.LOCALAPPDATA && path.join(process.env.LOCALAPPDATA, 'Android/Sdk/platform-tools/adb.exe')
].find(file => file && fs.existsSync(file)) || 'adb.exe';
const run = (...args) => execFileSync(adb, args, {
  encoding: 'utf8', timeout: 20000, windowsHide: true
}).trim();
const base = '/data/local/tmp/jimbot-codex-0180';

function inspect(id, exec = run) {
  const lines = exec('-s', id, 'shell', [
    'getprop ro.product.manufacturer', 'getprop ro.product.model',
    'getprop ro.build.version.sdk', 'uname -m', 'pm has-feature android.hardware.type.watch',
    'if test -d /apex/com.android.conscrypt/cacerts || test -d /system/etc/security/cacerts; then echo yes; else echo no; fi'
  ].join('; ')).split(/\r?\n/).map(s => s.trim());
  const [manufacturer, model, sdk, arch, watch, certs] = lines;
  if (lines.length !== 6 || !model || !/^samsung$/i.test(manufacturer) || watch !== 'true')
    throw Error('Select a Samsung Wear OS watch.');
  if (!/^\d+$/.test(sdk) || Number(sdk) < 33) throw Error('Watdex requires API 33 or newer.');
  // A 32-bit shell can report armv8l on a kernel capable of running AArch64.
  if (!['aarch64', 'armv8l'].includes(arch)) throw Error('Unsupported CPU architecture.');
  if (certs !== 'yes') throw Error('System CA directory unavailable.');
  return {model, sdk: Number(sdk), arch, tested: model === 'SM-L305N' && sdk === '37'};
}

async function selectWatch(requireRuntime, exec = run) {
  exec('start-server');
  const found = new Map();
  for (let attempt = 0; attempt < 5; attempt++) {
    const devices = exec('devices', '-l').split(/\r?\n/).filter(s => /^\S+\s+device(?:\s|$)/.test(s));
    for (const line of devices) {
      const id = line.split(/\s+/)[0];
      try {
        if (!exec('-s', id, 'shell', 'pm', 'path', 'dev.jimbot.watch').startsWith('package:')) continue;
        inspect(id, exec);
        if (requireRuntime && exec('-s', id, 'shell', 'test -x ' + base + '/codex && echo ready') !== 'ready') continue;
        const serial = exec('-s', id, 'shell', 'getprop', 'ro.serialno');
        found.set(serial && serial !== 'unknown' ? serial : id, id);
      } catch { /* ADB may also list phones, offline transports or older watches. */ }
    }
    if (found.size || attempt === 4) break;
    await new Promise(resolve => setTimeout(resolve, 800));
  }
  if (found.size !== 1) throw Error('Watdex가 설치된 Galaxy Watch 한 대만 연결해 주세요. 무선 디버깅과 설치 상태를 확인하세요.');
  return found.values().next().value;
}
if (require.main === module) {
  try {
    if (!process.argv[2]) throw Error('An ADB device identifier is required.');
    console.log(JSON.stringify(inspect(process.argv[2])));
  } catch (err) { console.error(err.message); process.exitCode = 1; }
}
module.exports = {run, base, inspect, selectWatch};
