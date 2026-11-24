/**
 * Extract the approved sheet's independently composable print layers.
 * Dependencies: Node.js, @napi-rs/canvas 1.2.0, and cwebp.
 * node plates.cjs <delivery-folder> <walker-source.png> <three-houses-source.png>
 * The delivery folder supplies the approved model views / art, never satellite tiles.
 */
const {createCanvas, loadImage} = require('@napi-rs/canvas');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {execFileSync} = require('node:child_process');

const ROOT = path.resolve(__dirname, '../../..');
const DEST = path.join(ROOT, 'game/assets/field_atlas');
const manifest = JSON.parse(fs.readFileSync(path.join(ROOT,'game/data/field_atlas.json'),'utf8'));
const [W,H] = manifest.sheet;
const [left,top,width,height] = manifest.plate;
const scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'qingshan-print-'));

function surface(w,h) { return createCanvas(w,h); }
function pixels(image,w=image.width,h=image.height) {
    const cv=surface(w,h), ctx=cv.getContext('2d');
    ctx.drawImage(image,0,0,w,h);
    return ctx.getImageData(0,0,w,h).data;
}
function crop(im,x,y,w,h) {
    const cv=surface(Math.ceil(w),Math.ceil(h));
    cv.getContext('2d').drawImage(im,x,y,w,h,0,0,cv.width,cv.height);
    return cv;
}
function tight(im, cutoff=105) {
    const data=pixels(im), w=im.width, h=im.height;
    let x0=w, y0=h, x1=-1, y1=-1;
    for(let y=0;y<h;y++) for(let x=0;x<w;x++) {
        if(data[4*(y*w+x)+3]<cutoff) continue;
        x0=Math.min(x0,x); x1=Math.max(x1,x); y0=Math.min(y0,y); y1=Math.max(y1,y);
    }
    if(x1<x0) throw Error('Empty illustrated figure');
    return crop(im,x0,y0,x1-x0+1,y1-y0+1);
}
function save(name, im, limit=Infinity) {
    const dest=path.join(DEST,name);
    fs.mkdirSync(path.dirname(dest),{recursive:true});
    const factor=Math.min(1,limit/Math.max(im.width,im.height));
    if(factor<1) {
        const small=surface(Math.round(im.width*factor),Math.round(im.height*factor));
        small.getContext('2d').drawImage(im,0,0,small.width,small.height);
        im=small;
    }
    const png=im.toBuffer('image/png');
    if(name.endsWith('.png')) {fs.writeFileSync(dest,png);return;}
    const intermediate=path.join(scratch,'plate.png');
    fs.writeFileSync(intermediate,png);
    execFileSync('cwebp',['-quiet','-lossless','-m','5',intermediate,'-o',dest]);
}

function etch(im) {
    const w=im.width,h=im.height,a=pixels(im), bg=a.slice(0,3);
    const seen=new Uint8Array(w*h),queue=new Int32Array(w*h);
    let tail=0,head=0;
    function add(k) {
        if(k<0||k>=w*h||seen[k]) return;
        const d=k*4;
        if(Math.max(...[0,1,2].map(v=>Math.abs(a[d+v]-bg[v])))>21) return;
        seen[k]=1;queue[tail++]=k;
    }
    for(let x=0;x<w;x++){add(x);add((h-1)*w+x);}
    for(let y=0;y<h;y++){add(y*w);add(y*w+w-1);}
    while(head<tail) {
        const k=queue[head++],x=k%w;
        if(x>0)add(k-1);
        if(x<w-1)add(k+1);
        add(k-w);add(k+w);
    }
    const cv=surface(w,h), c=cv.getContext('2d'), out=c.createImageData(w,h);
    const grey=i=>a[i]*.25+a[i+1]*.55+a[i+2]*.20;
    const stock=[211,202,177],tone=[62,65,55];
    for(let y=2;y<h-2;y++) for(let x=2;x<w-2;x++) {
        const k=y*w+x,i=k*4;
        if(seen[k]||a[i+3]<80)continue;
        const g=grey(i),edge=Math.max(0,(grey(i-8)+grey(i+8)+grey(i-8*w)+grey(i+8*w))*.25-g);
        const shade=Math.max(0,Math.min(1,(196-g)/220+edge/83+(.5+.5*Math.sin(x*.91+y*.53))*Math.max(0,(160-g)/430)));
        for(let v=0;v<3;v++)out.data[i+v]=stock[v]*(1-shade)+tone[v]*shade;
        out.data[i+3]=240;
    }
    c.putImageData(out,0,0);
    return tight(cv);
}

function valley(D,C,M,strength) {
    const cv=surface(width,height),c=cv.getContext('2d'),im=c.createImageData(width,height);
    for(let y=0;y<height;y++) for(let x=0;x<width;x++) {
        const i=4*(y*width+x), grey=D[i]*.299+D[i+1]*.587+D[i+2]*.114;
        const shade=Math.max(0,Math.min(1,(236-grey)/204))*.85;
        const local=M[i]/255,forest=M[i+1]/255,water=M[i+2]/255;
        const density=Math.max(0,Math.min(1,(210-grey)/155));
        const amount=strength*(.20*forest+local*(.50*forest+.22)+water*.95)*Math.min(1,.34+.7*density);
        const teal=Math.max(0,Math.min(1,(C[i+1]-C[i])/60)),warm=Math.max(0,Math.min(1,(C[i]-C[i+1])/50));
        const pigment=water>.6?[-48,-9,0]:[-35-12*teal+6*warm,-4+7*teal,-23+10*teal-10*warm];
        const folds=1.7*Math.exp(-Math.pow((x+left-W*.333)/3,2))+2*Math.exp(-Math.pow((x+left-W*.665)/3,2))+1.6*Math.exp(-Math.pow((y+top-H*.52)/3,2));
        const grain=((Math.sin(x*19.592+y*71.13)*1652.277)%1)*2;
        for(let k=0;k<3;k++)im.data[i+k]=[228,217,190][k]*(1-shade)+[52,61,50][k]*shade+folds+pigment[k]*amount+grain;
        im.data[i+3]=255;
    }
    c.putImageData(im,0,0);
    return cv;
}

function paper(base,oldPrint) {
    const cv=surface(W,H),c=cv.getContext('2d');
    c.drawImage(base,0,0);
    // Restore the paper around the three UI fields and the navigation actions.
    c.drawImage(oldPrint,552,20,630,104,552,20,630,104);
    c.drawImage(oldPrint,621,883,583,91,621,883,583,91);
    const patch=surface(310,57),px=patch.getContext('2d');
    px.drawImage(oldPrint,1240,107,310,36,0,0,310,57);
    const im=px.getImageData(0,0,310,57);
    for(let y=0;y<57;y++) for(let x=0;x<310;x++)
        im.data[(y*310+x)*4+3]=Math.round(255*Math.max(0,Math.min(x/19,(309-x)/19,y/9,(56-y)/8,1)));
    px.putImageData(im,0,0);c.drawImage(patch,1240,43);
    c.fillStyle='#e4d9be';c.fillRect(left,top,width,height);
    return cv;
}

function tallyCard(base,cy) {
    const cv=surface(16,16),c=cv.getContext('2d');
    c.beginPath();c.arc(8,8,7.3,0,Math.PI*2);c.clip();
    c.drawImage(base,604-7.5,cy-7.5,15,15,.5,.5,15,15);
    return cv;
}
function glyph(base,stock,x,y,w,h,tone) {
    // Separate the original tiny drawing from its paper and surrounding meter ring.
    const img=crop(base,x,y,w,h),src=pixels(img),bg=pixels(crop(stock,x,y,w,h));
    const cv=surface(w,h),c=cv.getContext('2d'),im=c.createImageData(w,h);
    for(let i=0;i<src.length;i+=4) {
        let numerator=0,denominator=0;
        for(let k=0;k<3;k++){const d=bg[i+k]-tone[k];numerator+=d*(bg[i+k]-src[i+k]);denominator+=d*d;}
        const a=numerator/Math.max(1,denominator);
        if(a<.09)continue;
        im.data.set([...tone,Math.round(255*Math.min(1,a))],i);
    }
    c.putImageData(im,0,0);
    return cv;
}

async function run([delivery,characters,houses]) {
    if(!delivery||!characters||!houses)throw Error('Supply the delivery folder, walker sheet, and house sheet.');
    const approved=path.join(delivery,'青山村走访图·聚落校对稿');
    const geo=path.join(ROOT,'demos/qingshan-guide/游戏底图');
    const [ink,col,hyd,base,original,cold,clear,figures,homes]=await Promise.all([
        path.join(geo,'ink.png'),path.join(geo,'landscape.png'),path.join(__dirname,'hydrology.png'),
        path.join(delivery,'青山村走访图·筹码与浮标.png'),
        path.join(ROOT,'game/assets/field_desk/panorama/field_survey.webp'),
        path.join(approved,'01·冬末初访.png'),path.join(approved,'03·村巷新貌.png'),characters,houses
    ].map(f=>loadImage(f)));
    const stock=surface(W,H);stock.getContext('2d').drawImage(original,0,0,W,H);
    save('paper.webp',paper(base,stock));
    const layers=[ink,col,hyd].map(im=>pixels(im,width,height));
    for(const [name,strength,ref] of [['valley_winter',.012,cold],['valley_clear',1,clear]]) {
        const img=valley(...layers,strength);
        // This tiny north arrow is the only invariant printed symbol in the plate.
        img.getContext('2d').drawImage(ref,1434,190,34,57,1434-left,190-top,34,57);
        save(name+'.webp',img);
    }
    for(const [key,site] of Object.entries(manifest.sites)) {
        const folder=key==='market'?'塔边市场':site.new_name;
        for(const [age,file] of [['old','发展前全貌.jpg'],['new','模型全貌.jpg']]) {
            const view=await loadImage(path.join(delivery,'青山地标新旧设计/模型',folder,file));
            save('landmarks/'+key+'_'+age+'.webp',etch(view),512);
        }
    }
    for(let n=0;n<6;n++) {
        const w=figures.width/3,h=figures.height*.33;
        save('walkers/'+n+'.webp',tight(crop(figures,n%3*w,Math.floor(n/3)*h,w,h)),144);
    }
    for(let n=0;n<3;n++) {
        const w=homes.width/3;
        save('homes/'+n+'.webp',tight(crop(homes,n*w,0,w,homes.height)),384);
    }
    save('icons/tens.png',tallyCard(base,65));save('icons/ones.png',tallyCard(base,84));
    save('icons/hearth.png',glyph(base,stock,802,63,29,23,[86,79,62]));
    save('icons/water.png',glyph(base,stock,983,64,29,23,[73,96,84]));
}

run(process.argv.slice(2)).catch(error=>{console.error(error);process.exitCode=1;})
    .finally(()=>fs.rmSync(scratch,{recursive:true,force:true}));
