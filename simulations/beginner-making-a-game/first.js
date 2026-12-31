const mk=require('./bot.js');const g=mk(process.argv[2]);const ok=()=>g.G().pads.filter(p=>p.w>0&&p.x>=0).length;
console.log(process.argv[2],'usable pads on first load:',ok(),'of',g.G().pads.length);g.P();g.U();g.R();let n=0;while(!g.G().over&&n++<999)g.U();g.P();console.log(' after dying + retry:',ok(),'of',g.G().pads.length)
