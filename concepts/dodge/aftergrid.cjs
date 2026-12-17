// Aftergrid / 144 BPM, 36 bars in F# minor. Render circularly so release tails cross the loop.
const fs=require('fs'), S=44100,N=S*60,step=S*60/144/4,T=Math.PI*2
const {sin,cos,exp,tanh,pow}=Math
const bus=()=>new Float32Array(N*2),dr=bus(),music=bus(),fx=bus()
let seed=37
function noise(){seed=1664525*seed+1013904223>>>0;return seed/2147483648-1}
function voice(buf,at,dur,amp,pan,fn){
 const start=Math.round(at*step),n=Math.round(S*dur),l=amp*Math.sqrt(1-pan),r=amp*Math.sqrt(1+pan)
 for(let i=0;i<n;i++){
  const j=2*((start+i)%N),x=fn(i/S)*Math.min(1,(n-i)/180)
  buf[j]+=x*l;buf[j+1]+=x*r
 }
}
function kick(at,a=1){
 voice(dr,at,.38,a*.83,0,t=>tanh(1.6*sin(T*(46*t+2.8*(1-exp(-54*t))+.21*(1-exp(-440*t)))))*exp(-10*t)+.17*noise()*exp(-360*t))
}
function hat(at,a,decay,pan){
 let z=0
 voice(dr,at,.42,a,pan,t=>{const v=noise(),h=v-z;z=v;return h*exp(-decay*t)*(.74+.26*sin(27289*t))})
}
function clap(at,a){
 let z=0,b=0
 voice(dr,at,.45,a,0,t=>{
 const v=noise();z+=.55*(v-z);b+=.13*(z-b)
 return .39*sin(T*(178*t+.52*(1-exp(-74*t))))*exp(-22*t)+(z-b)*(1.12*exp(-13*t)+.63*exp(-125*(t%.012))*(t<.036))
 })
}
function note(at,key,len,kind,amp,pan=0){
 const f=440*pow(2,(key-69)/12),dur=len*step/S
 if(kind==='bass')voice(music,at,dur,amp,0,t=>{
  const p=T*f*t
  return Math.min(1,t*260)*Math.min(1,(dur-t)*65)*tanh(1.3*sin(p)+.49*sin(2*p+1.7*exp(-26*t)*sin(p*3))+.24*sin(3.01*p)+.15*sin(5*p))})
 if(kind==='pad')for(let side of [-1,1])voice(music,at,dur+.58,amp*.67,side*.76,t=>{
  const p=T*f*t*(1+side*.003)
  return (sin(p)+.30*sin(2*p)+.16*sin(3*p)+.11*sin(4*p))*Math.min(1,t*6)*exp(-5*Math.max(0,t-dur))})
 if(kind==='arp')voice(fx,at,.48,amp,pan,t=>{
  const p=T*f*t
  return Math.min(1,t*520)*sin(p+1.8*exp(-35*t)*sin(2*p))*exp(-13*t)})
 if(kind==='lead')voice(fx,at,dur+.29,amp,pan,t=>{
  const p=T*f*t+.1*sin(T*5.7*t)-.35*(1-exp(-95*t))
  return Math.min(1,t*140)*exp(-11*Math.max(0,t-dur))*(.78+.22*exp(-14*t))*tanh(sin(p)+.65*sin(p*1.005)+.46*sin(2*p)+.3*sin(3*p)+.18*sin(5*p)+.12*sin(7*p))})
}
const chords=[[30,54,57,61,68],[26,50,57,61,66],[33,52,57,61,71],[28,52,56,59,66],[35,54,59,62,69],[25,49,56,59,65]]
const tune=[
 [[0,73,3],[3,76,1],[6,78,5],[13,73,2]],
 [[0,69,6],[7,73,2],[10,71,2],[12,69,3]],
 [[2,68,2],[5,69,1],[6,73,5],[12,76,3]],
 [[0,71,7],[8,68,3],[11,66,1],[14,64,2]],
 [[0,66,3],[4,69,1],[7,71,4],[12,74,3]],
 [[0,73,5],[6,68,2],[10,65,3],[14,68,1]]
]
for(let bar=0;bar<36;bar++){
 const at=bar*16,k=bar%6,section=bar/6|0,part=[0,0,1,1,3,5][k],c=chords[section===0?part:k],breakdown=section===4&&k<3
 const fill=k===5
 for(let j=1;j<5;j++)note(at,c[j],15.6,'pad',.066)
 if(!breakdown){
  for(let j of (fill?[0,4,8,11,14]:[0,4,8,12]))kick(at+j)
  for(let j of [4,12])clap(at+j,.53)
  if(fill)for(let j of [13,14,15,15.5])clap(at+j,.15+(j-13)*.045)
  for(let j=0;j<16;j++){
   if(j%2&&section===0)continue
   hat(at+j+(j%2?.04:0),j%4===2?.105:j%2?.039:.058,j%4===2?23:69,j%4===2?.28:-.34)
  }
  for(let j of [0,2,3,5,6,8,10,12,13,15]){
   const high=(j===3||j===10||j===15)
   note(at+j,c[0]+(high?12:0),[0,6,8,10,13].includes(j)?1.83:.88,'bass',high?.27:.40)
  }
 }else{kick(at,.75);clap(at+8,.46);note(at,c[0],10,'bass',.32)}
 if(section>0||k>=4){
  const seq=[1,3,2,4,3,2,4,3]
  for(let j=0;j<16;j+=section===3||section===5?1:2){
   const m=seq[section===3||section===5?j%8:j/2]
   note(at+j,c[m]+12,1,'arp',section===1?.14:.088,sin(j*2)*.53)
  }
 }
 if([2,3,5].includes(section))for(const [i,p,d] of tune[k]){
  note(at+i,p,d,'lead',.17)
  if(section===5)note(at+i,p-12,d,'lead',.085,-.35)
 }
 if(fill||bar===26){
  let z=0
  voice(fx,at,1.6666,.22,.12,t=>{z+=(noise()-z)*(.04+.4*t);return z*(t/1.67)**2})
 }
 if(k===0)hat(at,.13,4,.24)
}
const mix=bus()
for(let i=0;i<N;i++){
 const duck=1-.7*exp(-15*((i%(4*step))/S))
 for(let ch=0;ch<2;ch++){
  let echo=0
  for(let j=1;j<=5;j++)echo+=fx[2*((N+i-Math.round(j*step*3))%N)+(ch^(j%2))]*.39**j
  const k=i*2+ch
  mix[k]=.92*tanh(1.05*(dr[k]+duck*(music[k]+fx[k]+echo)))
 }
}
fs.writeFileSync('concepts/dodge/aftergrid.f32',Buffer.from(mix.buffer))

