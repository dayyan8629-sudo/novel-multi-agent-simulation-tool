def sub(s,a,b):
    assert s.count(a)==1,(s.count(a),a); return s.replace(a,b)
s=open('v3.html').read()
# T4
s=sub(s,"score,best=0,over","score,best=0,flies=[],tongue=0,eaten=0,over")
s=sub(s,"y:450,w})}","y:450,w});if(Math.random()<.6)flies.push({x:l.x+l.w+40+Math.random()*60,y:300+Math.random()*80})}")
s=sub(s,"on:true};pads=[","on:true};flies=[];eaten=0;tongue=0;pads=[")
s=sub(s,"holding=true;power=0}}","holding=true;power=0}else tongue=12}")
s=sub(s," cam+="," if(tongue>0){tongue--;flies=flies.filter(f=>{if(Math.hypot(f.x-frog.x,f.y-frog.y)<70){score+=3;eaten++;return false}return true})}\n cam+=")
s=sub(s,"x.fillStyle='#7e4';x.beginPath();x.arc(frog.x,frog.y,15,0,7);x.fill();x.restore();","""x.fillStyle='#222';for(const f of flies){x.beginPath();x.arc(f.x,f.y+Math.sin(f.x+performance.now()/100)*3,4,0,7);x.fill()}
 if(tongue>0){x.strokeStyle='#f58';x.lineWidth=5;x.beginPath();x.moveTo(frog.x+8,frog.y);x.lineTo(frog.x+60,frog.y-30);x.stroke()}
 const q=holding?power*5:0;x.fillStyle='#7e4';x.beginPath();x.ellipse(frog.x,frog.y+q,18+q,13-q,0,0,7);x.fill();
 for(const d of [-8,8]){x.fillStyle='#7e4';x.beginPath();x.arc(frog.x+d,frog.y-11+q,6,0,7);x.fill();x.fillStyle='#000';x.beginPath();x.arc(frog.x+d+1,frog.y-12+q,3,0,7);x.fill()}
 x.restore();""")
open('v4.html','w').write(s)
# T5 wrong guess
s5=sub(s,"frog.vy+=0.35","frog.vy+=0.5"); open('v5.html','w').write(s5)
# T6: claude widens the landing test to the body, and enlarges pads
s6=sub(s5,"frog.x>p.x&&frog.x<p.x+p.w","frog.x>p.x-15&&frog.x<p.x+p.w+15")
s6=sub(s6,"const w=50+Math.random()*50","const w=70+Math.random()*50")
s6=sub(s6,"x.fillStyle='#222'","x.fillStyle='#ffe066'")
open('v6.html','w').write(s6)

# T7
s7=sub(s6,"const w=70+Math.random()*50;","const d=Math.min(1,score/60),w=(70+Math.random()*50)*(1-d*.5);")
s7=sub(s7,"l.x+l.w+60+Math.random()*120","l.x+l.w+60+Math.random()*120+d*80")
s7=sub(s7,"holding=false,power=0","holding=false,down=false,power=0")
s7=sub(s7,"function press(){","function press(){down=true;")
s7=sub(s7,"function release(){","function release(){down=false;")
s7=sub(s7,"frog.vx=frog.vy=0;","frog.vx=frog.vy=0;if(down){holding=true;power=0}")
open('v7.html','w').write(s7)
# T8
s7=sub(s7,"function reset(){","function reset(){score=0;")
s8=sub(s7,"y:450,w});","y:450,w,m:score>5&&Math.random()<.3?1:0,t:0});")
s8=sub(s8," if(holding)power"," for(const p of pads)if(p.m){p.t+=.03;const dx=Math.cos(p.t)*1.2;p.x+=dx;if(frog.on&&frog.pad===p)frog.x+=dx}\n if(holding)power")
s8=sub(s8,"frog.on=true;","frog.on=true;frog.pad=p;beep(200,.08);")
s8=sub(s8,"frog.on=false;frog.vx","frog.on=false;beep(300+power*300,.15);frog.vx")
s8=sub(s8,"eaten++;","eaten++;beep(900,.1);")
s8=sub(s8,"over=true;","over=true;beep(80,.4);")
s8=sub(s8,"function addPad","let ac;function beep(f,d){ac=ac||new AudioContext();const o=ac.createOscillator(),g=ac.createGain();o.frequency.value=f;g.gain.setValueAtTime(.2,ac.currentTime);g.gain.exponentialRampToValueAtTime(.001,ac.currentTime+d);o.connect(g).connect(ac.destination);o.start();o.stop(ac.currentTime+d)}\nfunction addPad")
open('v8.html','w').write(s8)
s9=sub(s8,"frog.vy+=0.5","frog.vy+=0.35");open('v9.html','w').write(s9)
s10=sub(s9,"function loop(){update();draw();requestAnimationFrame(loop)}reset();loop();","let last=0,acc=0;function loop(n){acc+=Math.min(100,n-last||0);last=n;while(acc>=1000/60){update();acc-=1000/60}draw();requestAnimationFrame(loop)}reset();requestAnimationFrame(loop);")
open('v10.html','w').write(s10);open('game.html','w').write(s10)
