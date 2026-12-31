const src=require('fs').readFileSync('play.js','utf8');const {chromium}=require(/require\('(.*?)'\)/.exec(src)[1]);
(async()=>{const b=await chromium.launch({executablePath:'/usr/bin/google-chrome',args:['--no-sandbox']});const p=await b.newPage({viewport:{width:390,height:700}});const er=[];p.on('pageerror',e=>er.push(e.message));p.on('console',m=>er.push(m.text()));
await p.goto('file://'+__dirname+'/v7bug.html');await p.waitForTimeout(500);await p.screenshot({path:'v7bug.png'});
console.log('first',await p.evaluate(()=>JSON.stringify({pads,score,over})));
await p.keyboard.down(' ');await p.waitForTimeout(100);await p.keyboard.up(' ');await p.waitForTimeout(2500);console.log('dead',await p.evaluate(()=>over));
await p.keyboard.press(' ');await p.waitForTimeout(300);console.log('retry pads',await p.evaluate(()=>pads.length),'errors/logs',er);await b.close()})()
