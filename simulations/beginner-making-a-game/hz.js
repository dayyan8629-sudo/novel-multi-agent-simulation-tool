// call loop() at a faked refresh rate for 1s of wall time, count physics steps
const mk=require('./bot.js'),vm=require('vm');
for(const f of ['v3.html','v9.html','v10.html'])for(const hz of [60,90,120]){const g=mk(f);let c=vm.runInContext(`let N=0;{const u=update;update=()=>{N++;u()}};for(let i=1;i<=${hz};i++)loop(i*1000/${hz});N`,g);console.log(f,hz+'Hz ->',c,'physics steps/s')}
