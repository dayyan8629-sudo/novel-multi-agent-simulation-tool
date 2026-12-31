// tongue tap overlapping landing: press 5 frames before landing, release 4 frames after. Same input on each version.
const mk=require('./bot.js');
for(const f of process.argv.slice(2)){let safe=0,hop=0,drown=0,N=300;for(let n=0;n<N;n++){const g=mk(f);
 // settle a few frames, then drop the frog onto the middle of the next pad
 for(let i=0;i<5;i++)g.U();const s=g.G(),q=s.pads[1];Object.assign(s.frog,{on:false,x:q.x+q.w/2,y:435-60,vx:0,vy:4});
 let pressed=0;for(let i=0;i<60&&!s.frog.on;i++){if(!pressed&&s.frog.y>400){g.P();pressed=1}g.U()}
 for(let i=0;i<4;i++)g.U();g.R();if(s.frog.on)safe++;else{hop++;for(let i=0;i<200;i++)g.U();if(g.G().over)drown++}}
 console.log(f,'stays put',safe,'unwanted hop',hop,'of which drown',drown,'/',N)}
