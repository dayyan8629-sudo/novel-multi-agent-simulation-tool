// usage: node play.js file ; plays as each device, prints what a player would experience
const {chromium}=require('/opt/node-tools/node_modules/playwright');
(async()=>{const b=await chromium.launch({executablePath:'/usr/bin/google-chrome',args:['--no-sandbox']});
const p=await b.newPage({viewport:{width:390,height:700},hasTouch:true});const errs=[];p.on('pageerror',e=>errs.push(e.message));
await p.goto('file://'+__dirname+'/'+process.argv[2]);const s=()=>p.evaluate(()=>JSON.stringify({f:frog,score,over}));
await p.screenshot({path:process.argv[2]+'.png'});
const t=Date.now();await p.evaluate(()=>{window.n=0;const u=update;update=()=>{window.n++;u()}});await p.waitForTimeout(1000);
console.log('updates in 1s',await p.evaluate(()=>n));console.log('idle',await s());
await p.touchscreen.tap(300,300);await p.waitForTimeout(400);console.log('tap',await s());
for(let i=0;i<8;i++){await p.keyboard.down('ArrowRight');await p.waitForTimeout(200);await p.keyboard.up('ArrowRight')}console.log('keys',await s());console.log('errs',errs);await b.close()})()
