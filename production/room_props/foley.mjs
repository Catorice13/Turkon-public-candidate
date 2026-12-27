// Offline Foley source, no samples. Run `node foley.mjs` to rebuild the mono PCM bank.
import { mkdirSync, writeFileSync } from 'node:fs';
const dir = new URL('./sounds/', import.meta.url);
mkdirSync(dir, {recursive: true});
const rate = 44100;
let seed = 22083;
const noise = () => ((seed = (Math.imul(seed,1664525)+1013904223)>>>0) / 2147483648 - 1);
let samples;
function burst(at, length, gain, low, high, attack = .001, sweep = 0) {
  let a = 0, b = 0;
  for(let i = 0; i < length*rate; i++) {
    const t = i/rate, u = t/length, x = noise();
    a += (x-a)*(1-Math.exp(-6.28*low/rate));
    b += (x-b)*(1-Math.exp(-6.28*high*Math.pow(2,sweep*u)/rate));
    samples[Math.round(at*rate)+i] += gain*(b-a)*Math.min(t/attack,1)*Math.exp(-5*u);
  }
}
function ring(at, hz, decay, gain, bend=0) {
  for(let i = 0; i < decay*7*rate; i++) {
    const t = i/rate;
    const cycles = hz*(t+bend*.018*(1-Math.exp(-t/.018)));
    samples[Math.round(at*rate)+i] += gain*Math.sin(6.283185*cycles)*Math.exp(-t/decay)*Math.min(t/.0005,1);
  }
}
function body(at, gain) {
  ring(at,86,.037,gain,.94);
  ring(at,172,.023,gain*.51,.26);
  burst(at,.115,gain*1.9,100,1700);
}
function clay(at, scale, gain) {
  burst(at,.058,gain,1300,10200,.0003);
  [1564,2287,3798,5019,7823].forEach((hz,j) =>
    ring(at,hz*scale,.052/(1+j*.7),gain*.49/(1+j*.39)));
}
function board(at, gain, scale) {
  burst(at,.062,gain,240,6400);
  for(const h of [273,437,964,1883]) ring(at,h*scale,.025,gain*.27,.12);
}
function steel(at, gain) {
  for(const h of [428,691,1289,2541,3340]) ring(at,h,.115,gain*.14);
  burst(at,.15,gain,490,5900);
}
function bake(name, duration, make) {
  samples = new Float64Array(Math.ceil(rate*duration));
  make();
  const n = samples.length, wav = Buffer.alloc(44+2*n);
  wav.write('RIFF'); wav.writeUInt32LE(wav.length-8,4); wav.write('WAVEfmt ',8);
  wav.writeUInt32LE(16,16); wav.writeUInt16LE(1,20); wav.writeUInt16LE(1,22);
  wav.writeUInt32LE(rate,24); wav.writeUInt32LE(rate*2,28); wav.writeUInt16LE(2,32);
  wav.writeUInt16LE(16,34); wav.write('data',36); wav.writeUInt32LE(n*2,40);
  const peak = samples.reduce((v,x)=>Math.max(v,Math.abs(x)),.001);
  samples.forEach((x,i)=>wav.writeInt16LE(Math.round(26500*Math.tanh(x*1.55/peak)*Math.min(1,(n-i)/512)),44+i*2));
  writeFileSync(new URL(name+'.wav',dir),wav);
}
bake('ceramic',.55,()=>{
  body(0,.77); clay(.006,.57,.91); burst(.015,.13,.63,430,9200);
  for(let j=0;j<13;j++) clay(.025+j*.009+noise()*.005,1.21+noise()*.51,.53*Math.exp(-j*.13));
});
bake('wood',.43,()=>{
  body(0,1); board(.013,1,.77);
  for(let j=0;j<10;j++) board(.02+.011*j+noise()*.004,.58*Math.exp(-.15*j),1.46+noise()*.59);
  burst(.048,.27,.72,540,4500);
});
bake('furniture',.71,()=>{body(0,1); board(.015,.89,.85); steel(.039,.71); board(.082,.55,1.35);});
bake('tinkle',.29,()=>{clay(0,1.24,.79);clay(.044,1.53,.31);});
bake('knock',.22,()=>{board(0,.9,.72);body(.01,.55);});
bake('clang',.52,()=>{body(0,.75);steel(.004,1);});
bake('scuff',.22,()=>{burst(0,.19,1,310,3800,.008,-2);body(.005,.21);});
bake('swing',.29,()=>{burst(0,.29,1,70,1690,.055,-3);burst(.02,.23,.42,400,3400,.043,-2);});
bake('pop',.23,()=>{ring(0,164,.022,.68,2.7);burst(0,.108,.65,200,6100);});
bake('hit',.25,()=>{body(0,1);burst(.006,.087,1.33,450,5200);ring(.009,287,.02,.42,.33);});
bake('step',.19,()=>{burst(0,.104,1,65,1400);ring(.002,119,.018,.31,.21);burst(.034,.11,.35,510,4000);});
bake('wet',.28,()=>{
  burst(0,.198,.62,490,4240,.011);body(.004,.29);
  for(let i=0;i<16;i++)ring(.012+i*.006,840+noise()*620,.009,.09,-.53);
});
