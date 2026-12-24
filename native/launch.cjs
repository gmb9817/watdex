'use strict';
const path=require('node:path');
const {run,base,selectWatch}=require('./watch.cjs');
async function main(){
 const action=process.argv[2];
 if(!['start','stop'].includes(action))throw Error('Choose start or stop.');
 const id=await selectWatch(true);
 run('-s',id,'push',path.join(__dirname,'on-watch.sh'),base+'/on-watch.sh');
 console.log(run('-s',id,'shell','sh',base+'/on-watch.sh',action));
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
