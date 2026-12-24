'use strict';
const fs=require('node:fs'),path=require('node:path');
const {execFileSync}=require('node:child_process');
const adb=[
  process.env.JIMBOT_ADB,
  path.resolve(process.env.ANDROID_HOME||'.','platform-tools/adb.exe'),
  path.resolve(process.env.LOCALAPPDATA||'.','Android/Sdk/platform-tools/adb.exe')
].find(f=>f&&fs.existsSync(f))||'adb.exe';
const run=(...args)=>execFileSync(adb,args,{encoding:'utf8',timeout:16000,windowsHide:true}).trim();
const sleep=ms=>new Promise(resolve=>setTimeout(resolve,ms));
async function connect(){
  run('start-server');
  let found=[];
  for(let i=0;i<6;i++){
    found=run('devices','-l').split(/\r?\n/).filter(s=>/\sdevice\s.*\bmodel:SM_L305N\b/.test(s)).map(s=>s.split(/\s+/)[0]);
    if(found.length)break;
    await sleep(800);
  }
  const choices=new Map();
  for (const id of found){
    if (!run('-s',id,'shell','pm','path','dev.jimbot.watch').includes('package:'))continue;
    const serial=run('-s',id,'shell','getprop','ro.serialno');
    choices.set(serial||id,id);
  }
  if(choices.size!==1)throw Error('짐봇을 설치한 워치7 한 대를 연결해 주세요. 무선 디버깅과 페어링을 확인해 주세요.');
  const id=Array.from(choices.values())[0];
  const mapping=run('-s',id,'reverse','--list').split(/\r?\n/).find(s=>/\stcp:37841\s/.test(s));
  if(mapping&&!mapping.endsWith(' tcp:37841'))throw Error('다른 연결이 37841 포트를 사용하고 있어요.');
  if(!mapping)run('-s',id,'reverse','--no-rebind','tcp:37841','tcp:37841');
  console.log('짐봇 워치 연결 준비 완료');
  function pair(){
    if(!process.argv.includes('--pair'))return;
    const ticket=require('./session.cjs').newPairing();
    try{
      run('-s',id,'shell','input','keyevent','KEYCODE_WAKEUP');
      const result=run('-s',id,'shell','am','start','-W','-n','dev.jimbot.watch/.PairActivity','--es','ticket',ticket);
      if(!result.includes('Status: ok'))throw Error();
      console.log('워치에서 짐봇의 연결 결과를 확인하세요.');
    }catch{throw Error('워치에서 짐봇을 실행할 수 없어요.')}
  }
  const headers={'X-JimBot':fs.readFileSync(path.join(__dirname,'link.key'),'utf8').trim()};
  let r;
  try{r=await fetch('http://127.0.0.1:37841/v1/status',{headers,signal:AbortSignal.timeout(1500)})}
  catch(e){if(e.cause?.code!=='ECONNREFUSED')throw e;}
  if(r){
    if(r.status!==200||(await r.json()).name!=='JimBot')throw Error('연결 프로그램이 다른 빌드에서 실행되고 있어요.');
    pair();console.log('PC 연결 프로그램이 이미 실행 중이에요. 이 창을 닫아도 돼요.');return;
  }
  const {makeServer}=require('./bridge.cjs');
  const server=makeServer();
  server.on('error',err=>{console.error(err.message);process.exitCode=1;});
  server.listen(37841,'127.0.0.1',()=>{try{pair()}catch(e){console.error(e.message)}console.log('짐봇 실행 중. 종료하려면 이 창을 닫으세요.');});
}
connect().catch(e=>{console.error(e.message);process.exitCode=1});
