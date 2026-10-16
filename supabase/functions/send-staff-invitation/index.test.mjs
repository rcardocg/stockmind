// Isolated contract check of the actual Edge source. No network or dependencies.
// Run: node supabase/functions/send-staff-invitation/index.test.mjs
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { runInNewContext } from 'node:vm';
import assert from 'node:assert/strict';
const raw=readFileSync(new URL('./index.ts',import.meta.url),'utf8').replace(/^import .*;\n/m,'');
const source=stripTypeScriptTypes(raw);
let handler;
let authenticated=true,admin=true,readError=null,providerStatus=200;
let invitation={id:'invitation-id',empresa_id:'company-id',email:'invited@test.local',revocado:false,aceptado_en:null,vence_en:new Date(Date.now()+86400000).toISOString()};
let mail;
const env={SUPABASE_URL:'https://local.test',SUPABASE_ANON_KEY:'public',RESEND_API_KEY:'server-only-test',INVITATION_FROM:'Staff <staff@test.local>',APP_URL:'https://app.test'};
const createClient=(url,key,options)=>{
  assert.equal(options.global.headers.Authorization,'Bearer local-test');
  return {auth:{getUser:async()=>({data:{user:authenticated?{id:'actor'}:null},error:null})},
    from:()=>({select:()=>({eq:()=>({single:async()=>({data:invitation,error:readError})})})}),
    rpc:async(name,args)=>{assert.equal(name,'sm_admin');assert.equal(args.e,invitation.empresa_id);return {data:admin};}};
};
runInNewContext(source,{Deno:{env:{get:key=>env[key]},serve:fn=>handler=fn},createClient,Response,URL,Date,JSON,fetch:async(url,options)=>{assert.equal(url,'https://api.resend.com/emails');mail=JSON.parse(options.body);return new Response('{}',{status:providerStatus});}});
const call=()=>handler(new Request('https://local.test/invite',{method:'POST',headers:{Authorization:'Bearer local-test','Content-Type':'application/json'},body:JSON.stringify({invitation_id:invitation.id,email:'attacker@test.local'})}));
assert.equal((await handler(new Request('https://local.test',{method:'OPTIONS'}))).status,200);
authenticated=false;assert.equal((await call()).status,401);authenticated=true;
admin=false;assert.equal((await call()).status,403);admin=true;
invitation.revocado=true;assert.equal((await call()).status,403);invitation.revocado=false;
invitation.aceptado_en=new Date().toISOString();assert.equal((await call()).status,403);invitation.aceptado_en=null;
const expiry=invitation.vence_en;invitation.vence_en='2020-01-01';assert.equal((await call()).status,403);invitation.vence_en=expiry;
delete env.RESEND_API_KEY;assert.equal((await call()).status,503);env.RESEND_API_KEY='server-only-test';
providerStatus=503;assert.equal((await call()).status,502);providerStatus=200;
assert.equal((await call()).status,200);
assert.deepEqual(mail.to,['invited@test.local']);
assert.ok(mail.text.includes('https://app.test/?invitation=invitation-id'));
assert.equal(mail.text.includes('server-only-test'),false);
console.log('PASS: Edge authorization, expiry/revocation, required secrets, provider errors, server-selected recipient and link');
