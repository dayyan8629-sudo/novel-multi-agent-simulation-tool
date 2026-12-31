const mk=require('./bot.js'),fs=require('fs');
for(const f of process.argv.slice(2)){const G=+/frog.vy\+=([\d.]+)/.exec(fs.readFileSync(f,'utf8'))[1];const reach=7*2*11/G;
 // score-60 world; pads as generated
 const g=mk(f);require('vm').runInContext('score=60;for(let i=0;i<3000;i++)addPad();',g);const p=g.G().pads;let mx=0,over400=0;for(let i=8;i<p.length;i++){const gap=p[i].x-(p[i-1].x+p[i-1].w);mx=Math.max(mx,gap);if(p[i].x-(p[i-1].x+p[i-1].w/2)>300)over400++}
 console.log(f,'max reach',reach|0,'max gap@score60',mx|0,'next pad off right screen edge: ',(over400/3000*100).toFixed(1)+'%')}
