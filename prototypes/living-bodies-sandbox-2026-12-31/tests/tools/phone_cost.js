// the page on a slowed-down processor: what its own counter says about the people
const http=require('http'),fs=require('fs'),path=require('path'),{chromium}=require('playwright');
const [,,dir,out,slow,port]=process.argv;const types={'.html':'text/html','.js':'text/javascript'};
const s=http.createServer((q,r)=>{const f=path.join(dir,q.url==='/'?'index.html':q.url);if(!fs.existsSync(f)){r.writeHead(404);return r.end()}r.writeHead(200,{'content-type':types[path.extname(f)]||'application/octet-stream'});fs.createReadStream(f).pipe(r)}).listen(+port,async()=>{
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const c=await b.newContext({viewport:{width:500,height:280},deviceScaleFactor:1});const p=await c.newPage();p.on('console',m=>{if(/cost/.test(m.text()))console.log(m.text())});
await p.goto('http://localhost:'+port);await p.waitForSelector('#wait',{state:'detached',timeout:40000});const d=await c.newCDPSession(p);await d.send('Emulation.setCPUThrottlingRate',{rate:+slow});await p.waitForTimeout(9000);await p.screenshot({path:out+'.png'});await b.close();s.close()});
