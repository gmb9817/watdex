'use strict';
const {execFileSync}=require('node:child_process');
const fs=require('node:fs'),path=require('node:path');
const key=fs.readFileSync(path.join(__dirname,'link.key'),'utf8').trim();
const system=path.join(process.env.SystemRoot,'System32');
function owner(){
  const text=execFileSync(path.join(system,'netstat.exe'),['-ano','-p','TCP'],{encoding:'utf8',windowsHide:true});
  const match=text.match(/^\s*TCP\s+127\.0\.0\.1:37841\s+0\.0\.0\.0:0\s+\S+\s+(\d+)\s*$/mi);
  return match?Number(match[1]):null;
}
(async()=>{
  const pid=owner();
  if(!pid){console.log('실행 중인 Watdex 연결 프로그램이 없어요.');return;}
  const r=await fetch('http://127.0.0.1:37841/v1/status',{headers:{'X-JimBot':key},redirect:'error',signal:AbortSignal.timeout(3000)});
  const j=r.ok?await r.json():{};
  const exe=execFileSync(path.join(system,'tasklist.exe'),['/fi','PID eq '+pid,'/fo','csv','/nh'],{encoding:'utf8',windowsHide:true});
  if(j.name!=='JimBot'||j.v!==1||!/^"node\.exe",/i.test(exe.trim())||pid!==owner())throw Error('Watdex 연결 프로그램을 확인할 수 없어 종료하지 않았어요.');
  if(process.argv.includes('--check')){console.log('Watdex verified');return;}
  process.kill(pid,'SIGTERM');
  console.log('Watdex PC 연결 프로그램을 종료했어요.');
})().catch(e=>{console.error(e.message);process.exitCode=1;});
