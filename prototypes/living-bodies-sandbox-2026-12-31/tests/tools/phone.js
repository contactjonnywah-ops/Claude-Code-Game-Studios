const http=require('http'),fs=require('fs'),path=require('path'),{chromium}=require('playwright');
const [,,dir,out,W,H,port]=process.argv;const types={'.html':'text/html','.js':'text/javascript'};
const s=http.createServer((q,r)=>{const f=path.join(dir,q.url==='/'?'index.html':q.url);if(!fs.existsSync(f)){r.writeHead(404);return r.end()}r.writeHead(200,{'content-type':types[path.extname(f)]||'application/octet-stream'});fs.createReadStream(f).pipe(r)}).listen(+port,async()=>{
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const c=await b.newContext({viewport:{width:+W,height:+H},deviceScaleFactor:1.5,hasTouch:true,isMobile:true});const p=await c.newPage();p.on('pageerror',e=>console.log('ERR',e.message));
await p.goto('http://localhost:'+port);await p.waitForSelector('#wait',{state:'detached',timeout:40000});await p.waitForTimeout(4000);const n=k=>p.screenshot({path:`${out}_${k}.png`});await n(0);
const d=await c.newCDPSession(p);const t=(type,pts)=>d.send('Input.dispatchTouchEvent',{type,touchPoints:pts.map((q,i)=>({x:q[0],y:q[1],id:i}))});
const sx=84,sy=H-134;await t('touchStart',[[sx,sy]]);await t('touchMove',[[sx+20,sy-50]]);await p.waitForTimeout(2500);await t('touchStart',[[sx+20,sy-50],[W/2,H/2]]);for(let k=1;k<6;k++)await t('touchMove',[[sx+20,sy-50],[W/2+k*12,H/2]]);await p.waitForTimeout(1500);await n(1);await t('touchEnd',[]);
await p.touchscreen.tap(40,26);await p.waitForTimeout(1500);await n(2);
console.log('done');await b.close();s.close()});
