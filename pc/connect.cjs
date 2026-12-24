'use strict';
const fs=require('node:fs'),path=require('node:path');
const {run,selectWatch}=require('../native/watch.cjs');
async function connect(){
  const id=await selectWatch(false);
  const mapping=run('-s',id,'reverse','--list').split(/\r?\n/).find(s=>/\stcp:37841\s/.test(s));
  if(mapping&&!mapping.endsWith(' tcp:37841'))throw Error('다른 연결이 37841 포트를 사용하고 있어요.');
  if(!mapping)run('-s',id,'reverse','--no-rebind','tcp:37841','tcp:37841');
  console.log('Watdex 워치 연결 준비 완료');
  function pair(){
    if(!process.argv.includes('--pair'))return;
    const ticket=require('./session.cjs').newPairing();
    try{
      run('-s',id,'shell','input','keyevent','KEYCODE_WAKEUP');
      const result=run('-s',id,'shell','am','start','-W','-n','dev.jimbot.watch/.PairActivity','--es','ticket',ticket);
      if(!result.includes('Status: ok'))throw Error();
      console.log('워치에서 Watdex의 연결 결과를 확인하세요.');
    }catch{throw Error('워치에서 Watdex를 실행할 수 없어요.')}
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
  server.listen(37841,'127.0.0.1',()=>{try{pair()}catch(e){console.error(e.message)}console.log('Watdex 실행 중. 종료하려면 이 창을 닫으세요.');});
}
connect().catch(e=>{console.error(e.message);process.exitCode=1});
