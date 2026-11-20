// Bake the source walker's joint poses into native glTF animations.
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';

export async function exportFieldworker(T, GLTFExporter, walkerBody, modelDir, textureDir) {
  // The authoring model draws a twill swatch and a notebook cover on two canvases.
  const swatches = [];
  globalThis.document = {createElement() {
    const canvas = {width:0,height:0, marks:[]};
    const g = {
      createImageData:(w,h)=>({data:new Uint8ClampedArray(w*h*4)}),
      putImageData:im=>{canvas.pixels=im.data;},
      fillRect(x,y,w,h) {canvas.marks.push(['fill',this.fillStyle,x,y,w,h]);},
      strokeRect(x,y,w,h) {canvas.marks.push(['outline',this.strokeStyle,x,y,w,h]);},
      fillText(text,x,y) {canvas.marks.push(['text',this.fillStyle,x,y,text]);},
    };
    canvas.getContext=()=>g;
    swatches.push(canvas);
    return canvas;
  }};
  const scene=new T.Scene(), actor=walkerBody(scene);
  delete globalThis.document;
  const canvasNames=['field-twill','field-notebook'];
  for (const [i,c] of swatches.entries()) {
    const program = [
      'from PIL import Image, ImageDraw, ImageFont',
      'import sys, json, os',
      'w,h=map(int,sys.argv[1:3]); marks=json.loads(sys.argv[3]); raw=sys.stdin.buffer.read()',
      'im=Image.frombytes("RGBA",(w,h),raw) if raw else Image.new("RGB",(w,h)); d=ImageDraw.Draw(im)',
      'for kind,color,x,y,*args in marks:',
      ' if kind=="text":',
      '  paths=[os.getenv("QINGSHAN_FONT",""),"/System/Library/Fonts/Supplemental/Songti.ttc","/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc","C:/Windows/Fonts/simsun.ttc"]',
      '  font=ImageFont.truetype(next(p for p in paths if os.path.isfile(p)),28)',
      '  d.text((x,y),args[0],fill=color,font=font,anchor="ms")',
      ' else: d.rectangle((x,y,x+args[0]-1,y+args[1]-1),**({"fill":color} if kind=="fill" else {"outline":color,"width":2}))',
      'im.convert("RGB").save(sys.argv[4])',
    ].join('\n');
    execFileSync('python3',['-c',program,String(c.width),String(c.height),JSON.stringify(c.marks),path.join(textureDir,canvasNames[i]+'.png')],{input:c.pixels || Buffer.alloc(0)});
  }
  const joints=[], ghosts=[], maps=new Map();
  scene.traverse(n=>{
    if (n.isGroup) {n.name='Joint_'+joints.length;joints.push(n);}
    if (!n.isMesh) return;
    if (!n.material.colorWrite) {ghosts.push(n);return;}
    if (n.material.map) {
      const index=swatches.indexOf(n.material.map.image);
      maps.set(n.material,index);
      n.material.map=null;
    }
  });
  for (const ghost of ghosts) ghost.removeFromParent();
  const pose={x:0,z:0,elevation:0,yaw:0,velocity:[0,0],walkPhase:0};
  actor.update(pose,true,2.);
  const rest=joints.map(j=>[j.position.clone(),j.quaternion.clone()]);
  const times=Array.from({length:25},(_,i)=>i/24*.87);
  const rows=joints.map(()=>({position:[],quaternion:[]}));
  pose.velocity=[0,-2.7];
  for (const t of times) {
    pose.walkPhase=t/.87*4*Math.PI;
    actor.update(pose,true,2.);
    for (const [i,j] of joints.entries()) {
      rows[i].position.push(...j.position.toArray());
      rows[i].quaternion.push(...j.quaternion.toArray());
    }
  }
  const walk=[], idle=[];
  for (const [i,j] of joints.entries()) {
    for (const [key,base,Track] of [['position',rest[i][0],T.VectorKeyframeTrack],['quaternion',rest[i][1],T.QuaternionKeyframeTrack]]) {
      const ref=base.toArray(), values=rows[i][key];
      if (!values.some((v,k)=>Math.abs(v-ref[k%ref.length])>.00001)) continue;
      walk.push(new Track(j.name+'.'+key,times,values));
      idle.push(new Track(j.name+'.'+key,[0,.5],[...ref,...ref]));
    }
    j.position.copy(rest[i][0]);
    j.quaternion.copy(rest[i][1]);
  }
  const exporter=new GLTFExporter();
  exporter.register(writer=>({writeMaterialAsync(mat,def) {
    if (!maps.has(mat)) return;
    const doc=writer.json, index=maps.get(mat);
    doc.images ??= canvasNames.map(n=>({uri:'../../textures/qingshan/'+n+'.png'}));
    doc.textures ??= canvasNames.map((_,source)=>({source}));
    const info={index};
    if (index===0) {
      info.extensions={KHR_texture_transform:{scale:[6,4]}};
      writer.extensionsUsed.KHR_texture_transform=true;
    }
    def.pbrMetallicRoughness.baseColorTexture=info;
  }}));
  const animations=[new T.AnimationClip('walk_loop',.87,walk),new T.AnimationClip('idle',.5,idle)];
  const glb=await exporter.parseAsync(scene,{binary:true,animations});
  fs.writeFileSync(path.join(modelDir,'fieldworker.glb'),Buffer.from(glb));
}
