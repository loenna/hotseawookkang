// Window Seat | 16 bars, 72 BPM, D major. Circular stereo render.
const fs=require('fs')
const rate=44100, beat=60/72, frames=Math.round(64*beat*rate)
const dry=new Float32Array(frames*2), tau=2*Math.PI
const {sin,exp,pow}=Math
function play(when,key,beats,amp,pan,kind){
 const f=440*pow(2,(key-69)/12),start=Math.round(when*beat*rate),hold=beats*beat
 const pluck=kind==='nylon',bass=kind==='bass',bell=kind==='bell'
 const attack=bass?.032:pluck?.003:bell?.013:.016
 const decay=pluck?2.9:bass?1.1:bell?1.65:.91
 const release=pluck?8:bell?2.4:4
 const len=Math.ceil(rate*(hold+6/release))
 const left=Math.sqrt(1-pan)*amp,right=Math.sqrt(1+pan)*amp
 for(let i=0;i<len;i++){
  const t=i/rate,p=tau*f*t,j=2*((i+start)%frames)
  const env=(1-exp(-t/attack))*exp(-decay*t-release*Math.max(0,t-hold))*Math.min(1,(len-i)/400)
  const tone=pluck?sin(p)+.48*sin(2.001*p)*exp(-3*t)+.26*sin(3.003*p)*exp(-6*t)+.14*sin(5.009*p)*exp(-12*t)
   :bass?sin(p)+.31*sin(2*p)+.09*sin(3*p)
   :bell?sin(p)+.22*sin(2.75*p)*exp(-4*t)+.06*sin(4.07*p)*exp(-7*t)
   :sin(p+.43*exp(-3.6*t)*sin(2.001*p))+.25*sin(1.998*p)+.15*sin(1.002*p)
  dry[j]+=tone*env*left
  dry[j+1]+=tone*env*right
 }
}
const harmony=[
 [38,54,57,61,64],[37,52,57,61,64],[35,50,54,57,61],[33,52,55,57,62],
 [31,50,54,57,59],[42,52,57,61,64],[40,50,55,59,62],[33,52,55,59,61],
 [31,50,54,59,62],[42,52,57,61,64],[35,50,54,57,61],[38,52,54,57,64],
 [31,50,54,57,59],[40,50,55,59,62],[33,52,55,57,62],[38,54,57,59,64]]
const song=[
 [[0,69,1.4],[1.55,66,.45],[2.06,64,1.3],[3.52,66,.4]],
 [[0,69,1.8],[2.56,73,.5],[3.05,71,.74]],
 [[0,69,1],[1,66,1.7],[3,62,.6]],
 [[.04,64,2.1],[3.5,66,.42]],
 [[0,67,1.4],[1.55,71,.45],[2,69,1.3],[3.52,67,.4]],
 [[0,66,1.7],[2.05,64,.9],[3,61,.9]],
 [[0,62,1.3],[1.54,64,.42],[2,67,1.6]],
 [[0,64,2.3]],
 [[0,71,1.4],[1.55,69,.48],[2.05,67,1.2],[3.52,69,.4]],
 [[0,73,1.4],[1.6,69,.39],[2,66,1.6]],
 [[0,62,.9],[1,66,.49],[1.57,69,1.4],[3,71,.85]],
 [[0,69,2.3],[3.53,66,.37]],
 [[0,67,1.25],[1.52,66,.45],[2,62,1.6]],
 [[0,59,1.37],[1.54,62,.46],[2,64,.87],[3,67,.81]],
 [[0,66,1.3],[1.5,64,.9],[2.55,61,1]],
 [[0,62,2.6]]]
harmony.forEach(([root,...c],bar)=>{
 const t=bar*4
 play(t,root,2.6,.14,0,'bass')
 if(bar%4!==3)play(t+2.54,c[0]-12,.84,.068,0,'bass')
 c.forEach((n,k)=>play(t+.026*k,n,2.65,.061,-.24+.08*k,'keys'))
 const pattern=bar%2?[0,2,1,3,2]:[1,3,0,2,1]
 const times=[.54,1.02,1.55,2.52,3.04]
 if(bar!==15)pattern.forEach((k,i)=>play(t+times[i],c[k]+(i===4?12:0),.9,[.079,.096,.067,.089,.06][i],.36,'nylon'))
 song[bar].forEach(([a,n,d])=>play(t+a+.013,n,d,d<.55?.105:.156,-.13,'keys'))
 if([1,3,7,9,11,15].includes(bar)){
  play(t+2.52,c[2]+12,.8,.039,.52,'bell')
  play(t+3.05,c[3]+12,.75,.031,-.43,'bell')
 }
})
const mix=new Float32Array(dry.length)
for(let i=0;i<mix.length;i++)mix[i]=dry[i]
for(let k=0;k<30;k++){
 const delay=Math.round(rate*(.024+.0061*k+.00094*k*k))*2
 const gain=.082*exp(-k*.092),side=k%2
 let lp=0
 for(let i=0;i<frames*2;i+=2){
  lp+=.36*(dry[(i+dry.length-delay)%dry.length+side]-lp)
  mix[i+(1-side)]+=lp*gain
  mix[i+side]+=lp*gain*.47
 }
}
let peak=0,power=0
for(let i=0;i<mix.length;i++){
 mix[i]=.91*Math.tanh(mix[i]*1.42)
 peak=Math.max(peak,Math.abs(mix[i]));power+=mix[i]**2
}
console.log('peak',peak,'RMS',Math.sqrt(power/mix.length),'seconds',frames/rate)
fs.writeFileSync('concepts/luck-proof/window-seat.f32',Buffer.from(mix.buffer))
