// nb3-pixel-character-craft의 CC0 동물 한 장씩에 codixel 뼈대를 넣어 움직임을 만든다
// 실행: node pets_rig.js 받은폴더 나갈폴더 (먼저 kit.py pets가 네 배로 키운 그림을 만든다)
const P=require(process.argv[2]+'/mankidev_codixel/core/pixel.js'); const src=process.argv[2]+'/cayden970207_nb3-pixel-character-craft/starters/quad_pet_64/', out=process.argv[3];
const box=(x0,y0,x1,y1)=>[[x0,y0],[x1,y0],[x1,y1],[x0,y1]];
const A={
 calico_cat:{body:[29,38,37,38],head:[36,38,40,26],tail:[21,33,18,20],bl:[25,43,27,52],fl:[34,43,34,53],ff:[41,44,40,51],
  paint:{head:[[30,22],[49,20],[49,40],[40,41],[33,39],[30,34]],tail:[[13,16],[24,16],[24,28],[22,33],[15,33]],bl:[[21,45],[31,45],[31,55],[21,55]],fl:[[31,45],[38,45],[38,55],[31,55]],ff:[[38,44],[46,44],[46,55],[38,55]]}},
 shiba_inu:{body:[28,38,37,40],head:[37,37,41,24],tail:[24,31,21,22],bl:[25,43,27,51],fl:[35,45,35,53],ff:[42,46,41,51],
  paint:{head:[[32,18],[50,18],[50,38],[38,38],[32,31]],tail:[[14,16],[28,16],[28,28],[24,31],[14,31]],bl:[[20,45],[31,45],[31,55],[20,55]],fl:[[32,46],[38,46],[38,56],[32,56]],ff:[[39,45],[46,45],[46,55],[39,55]]}},
 teacup_piggy:{body:[28,41,36,42],head:[35,40,40,32],tail:[24,35,20,31],bl:[26,48,27,53],fl:[33,49,33,54],ff:[40,49,40,52],
  paint:{head:[[29,26],[50,26],[50,45],[40,46],[31,41]],tail:[[17,28],[25,28],[25,35],[17,37]],bl:[[22,49],[30,49],[30,56],[22,56]],fl:[[31,49],[36,49],[36,56],[31,56]],ff:[[37,48],[46,48],[46,56],[37,56]]}}};
for(const n in A){const a=A[n], s=P.load(out+'/'+n+'_4x.png'); const rig=new P.Rig(s);
 const b=(k,p)=>rig.bone(k,p,...a[k].map(v=>v*4+2)); b('body',null);b('head','body');b('tail','body');b('bl','body');b('fl','body');b('ff','body'); const pt={};for(const k in a.paint)pt[k]=a.paint[k].map(q=>q.map(v=>v*4));rig.bind({joint:7,paint:pt});
 const fr=[], T=Math.PI*2;
 const put=p=>{const f=new P.Buf(256,256); for(const k in p)if(p[k].dy)p[k].dy*=4; rig.draw(f,0,0,p,{flip:false}); fr.push(f)};
 for(let i=0;i<6;i++){const t=i/6*T; put({body:{a:0,dy:0},head:{a:.03*Math.sin(t),dy:Math.sin(t)>.3?1:0},tail:.22*Math.sin(t)})}
 for(let i=0;i<8;i++){const t=i/8*T, w=.42; put({body:{a:.03*Math.sin(t*2),dy:(-1.2*Math.abs(Math.sin(t)))},head:{a:.05*Math.sin(t*2+1),dy:(.7*Math.sin(t*2))},tail:.25*Math.sin(t),bl:w*Math.sin(t),fl:-w*Math.sin(t),ff:w*Math.sin(t+.4)})}
 for(let i=0;i<4;i++){const u=Math.sin((i+.5)/4*Math.PI); put({body:{a:-.1*u,dy:(-6*u)},head:{a:-.12*u},tail:.5*Math.sin(i*2),bl:.3*u,fl:-.45*u,ff:-.35*u})}
 P.save(P.pack(fr,{cols:18,pad:0}),out+'/'+n+'_rig.png');}
