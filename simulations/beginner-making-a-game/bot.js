// headless bot: node bot.js file mode ; steps update() directly. mode: aim(best power by lookahead, with human error) ; hz=physics steps/sec
const fs=require('fs'),vm=require('vm');
function mk(f){let h=fs.readFileSync(f,'utf8');let js=h.split('<script>')[1].split('</script>')[0];
 const ctx=new Proxy({},{get:(t,k)=>k in t?t[k]:()=>({addColorStop(){}}),set:(t,k,v)=>(t[k]=v,true)});
 const el={getContext:()=>ctx,getBoundingClientRect:()=>({left:0,top:0,width:400,height:600}),width:400,height:600,style:{}};
 const any=()=>new Proxy(function(){},{get:(t,k)=>k===Symbol.toPrimitive?()=>0:any(),set:()=>true,apply:()=>any()});const A=function(){return any()};
 const g={document:{getElementById:()=>el},requestAnimationFrame(){},localStorage:{},Math,console,AudioContext:A,performance:{now:()=>0}};g.window=g;vm.createContext(g);
 vm.runInContext(js+';this.G=()=>({frog,pads,score,over,holding,power,flies:typeof flies=="undefined"?[]:flies,eaten:typeof eaten=="undefined"?0:eaten});this.U=update;this.P=press;this.R=release;this.D=draw;this.RS=reset;',g);return g}
module.exports=mk;
if(require.main===module){const f=process.argv[2],GR=+/frog.vy\+=([\d.]+)/.exec(fs.readFileSync(process.argv[2],"utf8"))[1],err=+(process.argv[3]||3),N=200;const sc=[];let stuck=0,ex={};
for(let n=0;n<N;n++){const g=mk(f);let t=0;try{
 while(!g.G().over&&t<20000&&g.G().score<100){const s=g.G();if(!s.frog.on){g.U();t++;continue}
  const cur=s.pads.filter(p=>p.x>s.frog.x).sort((a,b)=>a.x-b.x)[0];const want=cur.x+cur.w/2-s.frog.x;
  let bi=0,bd=1e9;for(let i=0;i<=50;i++){const p=i/50;const vx=2+p*5,vy=6+p*5;const d=Math.abs(vx*2*vy/GR-want);if(d<bd){bd=d;bi=i}}
  const hold=Math.max(1,Math.round(bi+(Math.random()*2-1)*err));g.P();for(let i=0;i<hold;i++){g.U();t++}g.R()}
 if(t>=20000)stuck++;}catch(e){ex[e.message]=1}sc.push(g.G().score)}
sc.sort((a,b)=>a-b);console.log(f,'err±'+err+'frames','median',sc[N/2],'p90',sc[N*.9|0],'stuck',stuck,'exceptions',Object.keys(ex))}
