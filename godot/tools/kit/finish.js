// codixel로 아이콘 마무리: 외톨이 점 지우기, 빛 받는 가장자리, 색 있는 외곽선. 실행: node finish.js 받은폴더 목록.json
const P=require(process.argv[2]+'/mankidev_codixel/core/pixel.js'), fs=require('fs');
for(const [src,dst,w,rim] of JSON.parse(fs.readFileSync(process.argv[3]))){let b=P.trim(P.cleanup(P.load(src),{tol:16}),0);
 const pal=P.quantize(b,12).palette.map(P.col), L=c=>{const r=c&255,g=c>>8&255,bl=c>>16&255;return r*.3+g*.59+bl*.11};
 pal.sort((p,q)=>L(p)-L(q)); if(rim) b=P.rimLight(b,pal,{dir:[-1,-1]}); b=P.outline(b,'#1e120e');
 const o=new P.Buf(w,w); const X=Math.floor((w-b.w)/2), Y=Math.floor((w-b.h)/2);
 for(let y=0;y<b.h;y++)for(let x=0;x<b.w;x++){const c=b.get(x,y); if(c) o.pset(x+X,y+Y,c)} P.save(o,dst)}
