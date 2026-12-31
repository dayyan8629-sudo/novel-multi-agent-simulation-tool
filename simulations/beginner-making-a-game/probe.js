const mk=require('./bot.js');
for(const f of process.argv.slice(2)){let ear=0,near=0,falls=0,offAir=0,flySeen=0,flyReach=0;
 // early press: player presses 5 frames before landing and holds; does the jump charge?
 let ok=0,tot=0;for(let n=0;n<200;n++){const g=mk(f);g.G().pads.splice(1,0,{x:g.G().pads[0].x+60,y:450,w:300});g.P();for(let i=0;i<15;i++)g.U();g.R();
  let k=0;while(!g.G().frog.on&&k<200&&g.G().frog.y<=640){if(g.G().frog.vy>0&&g.G().frog.y>390&&!g.pr){g.pr=1;g.P()}g.U();k++}
  if(g.G().frog.on){tot++;for(let i=0;i<20;i++)g.U();if(g.G().holding&&g.G().power>0)ok++}}
 // visual overlap: does frog body (18px half width) touch pad edge yet drown?
 let vis=0,dr=0;for(let off=0;off<=24;off++){const g=mk(f);const s=g.G();s.pads.length=1;s.pads[0].x=100;s.pads[0].w=100;s.frog.on=false;s.frog.vx=0;s.frog.vy=1;s.frog.x=200+off;s.frog.y=420;g.U();for(let i=0;i<20;i++)g.U();if(!s.frog.on&&off<18)dr++;if(s.frog.on&&off>=18)vis++}
 console.log(f,'early press charges:',ok+'/'+tot,'| visibly touching but drowns (px):',dr,'of 18 | lands while visibly in air:',vis)}
