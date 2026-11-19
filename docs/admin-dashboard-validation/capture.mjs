import {spawn} from 'node:child_process';
import {mkdir,writeFile} from 'node:fs/promises';

const root=process.cwd();
const out=`${root}/docs/admin-dashboard-validation/after`;
const delay=ms=>new Promise(resolve=>setTimeout(resolve,ms));
const server=spawn('python3',['-m','http.server','8767','--bind','127.0.0.1','--directory',`${root}/build/web`],{stdio:'ignore'});
const browser=spawn('chromium-browser',['--headless','--no-sandbox','--disable-gpu','--disable-background-networking','--no-first-run','--remote-debugging-port=9228',`--user-data-dir=/tmp/stockmind-shell-chromium-${Date.now()}`,'about:blank'],{stdio:'ignore'});
let ws;
const pending=new Map();let sequence=0;
const errors=[];const blocked=[];
async function connect() {
  for(let i=0;i<50;i++){
    try{
      const targets=await (await fetch('http://127.0.0.1:9228/json')).json();
      const target=targets.find(x=>x.type==='page');
      if(target){
        ws=new WebSocket(target.webSocketDebuggerUrl);
        await new Promise((resolve,reject)=>{ws.onopen=resolve;ws.onerror=reject;});
        ws.onmessage=async ({data})=>{
          const msg=JSON.parse(data);
          if(msg.id){const job=pending.get(msg.id);pending.delete(msg.id);msg.error?job.reject(new Error(msg.error.message)):job.resolve(msg.result);}
          if(msg.method==='Runtime.exceptionThrown')errors.push(msg.params.exceptionDetails.text);
          if(msg.method==='Runtime.consoleAPICalled'){
            const text=msg.params.args.map(x=>x.value??'').join(' ');
            if(/overflowed|EXCEPTION CAUGHT|RenderFlex/i.test(text))errors.push(text);
          }
          if(msg.method==='Fetch.requestPaused'){
            const {requestId,request}=msg.params;
            const allowed=request.url.startsWith('http://127.0.0.1:8767/')||request.url.startsWith('data:')||request.url.startsWith('blob:');
            if(!allowed)blocked.push(new URL(request.url).protocol);
            await cdp(allowed?'Fetch.continueRequest':'Fetch.failRequest',allowed?{requestId}:{requestId,errorReason:'BlockedByClient'}).catch(()=>{});
          }
        };
        return;
      }
    }catch{}
    await delay(200);
  }
  throw new Error('Chromium did not start');
}
function cdp(method,params={}){return new Promise((resolve,reject)=>{const id=++sequence;pending.set(id,{resolve,reject});ws.send(JSON.stringify({id,method,params}));});}
async function evaluate(expression){const result=await cdp('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true});if(result.exceptionDetails)throw new Error(result.exceptionDetails.text);return result.result.value;}
async function ready(){
  for(let i=0;i<60;i++){
    await evaluate(`document.querySelector('flt-semantics-placeholder')?.click()`);
    if(await evaluate(`!!document.querySelector('flt-semantics[role="button"]')`))return;
    await delay(300);
  }
  throw new Error('Flutter accessibility did not initialize');
}
async function clickLabel(label){
  const result=await evaluate(`(()=>{const nodes=[...document.querySelectorAll('flt-semantics[role="button"],flt-semantics[role="menuitem"],flt-semantics[role="menuitemcheckbox"]')];const node=nodes.find(e=>e.getAttribute('aria-label')===${JSON.stringify(label)}||e.textContent.trim()===${JSON.stringify(label)});if(!node)return {labels:nodes.map(e=>e.getAttribute('aria-label')||e.textContent.trim())};const r=node.getBoundingClientRect();return {x:r.x+r.width/2,y:r.y+r.height/2};})()`);
  if(!('x' in result))throw new Error(`Control missing: ${label}; available ${JSON.stringify(result.labels)}`);
  await cdp('Input.dispatchMouseEvent',{type:'mousePressed',x:result.x,y:result.y,button:'left',clickCount:1});
  await cdp('Input.dispatchMouseEvent',{type:'mouseReleased',x:result.x,y:result.y,button:'left',clickCount:1});
  await delay(700);
}
async function capture(name,width,height){
  await cdp('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
  await delay(800);
  const {data}=await cdp('Page.captureScreenshot',{format:'png',captureBeyondViewport:false});
  await writeFile(`${out}/${name}.png`,Buffer.from(data,'base64'));
  const dimensions=await evaluate(`({width:innerWidth,height:innerHeight,scrollWidth:document.documentElement.scrollWidth})`);
  console.log(name,JSON.stringify(dimensions));
}
try {
  await mkdir(out,{recursive:true});
  await connect();
  await cdp('Page.enable');await cdp('Runtime.enable');
  await cdp('Fetch.enable',{patterns:[{urlPattern:'*'}]});
  await cdp('Emulation.setDeviceMetricsOverride',{width:1440,height:900,deviceScaleFactor:1,mobile:false});
  await cdp('Page.navigate',{url:'http://127.0.0.1:8767/'});
  await ready();
  await evaluate(`localStorage.setItem('flutter.stockmind.presentation.theme','light')`);
  await cdp('Page.reload');await delay(1500);await ready();
  await clickLabel('Entrar como ADMIN');
  for (const [w,h] of [[1440,900],[1280,800],[768,1024],[390,844]]) await capture(`${w}x${h}-light`,w,h);
  await cdp('Emulation.setDeviceMetricsOverride',{width:1440,height:900,deviceScaleFactor:1,mobile:false});
  await delay(500);
  await clickLabel('Tema de apariencia');
  await clickLabel('Oscuro');
  for (const [w,h] of [[1440,900],[1280,800],[768,1024],[390,844]]) await capture(`${w}x${h}-dark`,w,h);
  await cdp('Input.dispatchMouseEvent',{type:'mouseWheel',x:200,y:500,deltaY:620,deltaX:0});
  await delay(500);
  await capture('390x844-dark-details',390,844);
  await cdp('Input.dispatchMouseEvent',{type:'mouseWheel',x:200,y:500,deltaY:900,deltaX:0});
  await delay(500);
  await capture('390x844-dark-management',390,844);
  await cdp('Emulation.setDeviceMetricsOverride',{width:1440,height:900,deviceScaleFactor:1,mobile:false});
  await delay(500);
  await cdp('Input.dispatchMouseEvent',{type:'mouseWheel',x:1050,y:600,deltaY:550,deltaX:0});
  await delay(500);
  await capture('1440x900-dark-management',1440,900);
  await clickLabel('Tema de apariencia');
  await clickLabel('Sistema');
  await cdp('Emulation.setEmulatedMedia',{features:[{name:'prefers-color-scheme',value:'dark'}]});
  await capture('1440x900-system-dark',1440,900);
  await cdp('Emulation.setEmulatedMedia',{features:[{name:'prefers-color-scheme',value:'light'}]});
  await capture('1440x900-system-light',1440,900);
  await writeFile(`${out}/browser-results.json`,JSON.stringify({errors,blockedExternalRequests:blocked.length},null,2));
  console.log(JSON.stringify({errors,blockedExternalRequests:blocked.length}));
} finally {ws?.close();browser.kill();server.kill();}
