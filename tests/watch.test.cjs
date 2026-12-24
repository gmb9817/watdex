'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const {inspect,selectWatch} = require('../native/watch.cjs');
const device = (overrides = {}) => () => Object.values({
  make:'samsung', model:'SM-L305N', sdk:'37', arch:'armv8l', watch:'true', certs:'yes',
  ...overrides
}).join('\r\n');

test('Known Watch7 shell and an experimental Samsung watch pass static checks', () => {
  assert.equal(inspect('id',device()).tested,true);
  assert.equal(inspect('id',device({model:'other',sdk:'33',arch:'aarch64'})).tested,false);
  assert.equal(inspect('id',device({sdk:'36'})).tested,false);
});
test('Reject non-watch, wrong platform, old SDK, missing CA directory and malformed results', () => {
  for(const invalid of [{make:'other'},{watch:'false'},{sdk:'32'},{sdk:''},{arch:'x86_64'},{certs:'no'}])
    assert.throws(()=>inspect('id',device(invalid)));
  assert.throws(()=>inspect('id',()=> ''));
});
function simulate(devices) {
  return (arg,id,shell,cmd) => {
    if(arg==='start-server')return '';
    if(arg==='devices')return Object.keys(devices).map(k=>k+' device product:test').join('\n');
    const d=devices[id];
    if(cmd==='pm')return d.installed===false?'':'package:/data/app/example/base.apk';
    if(cmd==='getprop')return d.serial;
    if(cmd.startsWith('test -x'))return d.runtime===false?'':'ready';
    return device({model:'example',watch:d.phone?'false':'true'})();
  };
}
test('Select the installed watch once, even when both Wi-Fi transports are listed',async()=>{
  const exec=simulate({phone:{phone:true},one:{serial:'same'},two:{serial:'same'},other:{installed:false}});
  assert.equal(await selectWatch(true,exec),'two');
});
test('The runtime launcher checks for the CLI and the PC bridge rejects ambiguous targets',async()=>{
  const exec=simulate({a:{serial:'A'},b:{serial:'B',runtime:false}});
  assert.equal(await selectWatch(true,exec),'a');
  await assert.rejects(selectWatch(false,exec),/Galaxy Watch/);
});
