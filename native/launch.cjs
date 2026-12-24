'use strict';
const path=require('node:path'),fs=require('node:fs'),cp=require('node:child_process');
const adb=[process.env.JIMBOT_ADB,path.resolve(process.env.ANDROID_HOME||'.','platform-tools/adb.exe'),
  path.resolve(process.env.LOCALAPPDATA||'.','Android/Sdk/platform-tools/adb.exe')].find(f=>f&&fs.existsSync(f))||'adb.exe';
const run=(...args)=>cp.execFileSync(adb,args,{encoding:'utf8',timeout:20000,windowsHide:true}).trim();
async function main(){
 const action=process.argv[2];
 if(!['start','stop'].includes(action))throw Error('Choose start or stop.');
 run('start-server');let devices=[];
 for(let i=0;i<5&&!devices.length;i++){
   devices=run('devices','-l').split(/\r?\n/).filter(s=>/\sdevice\s.*\bmodel:SM_L305N\b/.test(s)).map(s=>s.split(/\s+/)[0]);
   if(!devices.length)await new Promise(r=>setTimeout(r,1000));
 }
 const valid=new Map(),base='/data/local/tmp/jimbot-codex-0180';
 for(const device of devices){
   if(!run('-s',device,'shell','pm','path','dev.jimbot.watch').includes('package:'))continue;
   if(run('-s',device,'shell','test','-x',base+'/codex')!=='')continue;
   valid.set(run('-s',device,'shell','getprop','ro.serialno'),device);
 }
 if(valid.size!==1)throw Error('기존에 설치된 워치7 한 대를 무선 디버깅에 연결하세요.');
 const id=valid.values().next().value;
 run('-s',id,'push',path.join(__dirname,'on-watch.sh'),base+'/on-watch.sh');
 console.log(run('-s',id,'shell','sh',base+'/on-watch.sh',action));
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
