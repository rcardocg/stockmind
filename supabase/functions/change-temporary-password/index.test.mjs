import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { runInNewContext } from 'node:vm';
import assert from 'node:assert/strict';

const raw=readFileSync(new URL('./index.ts',import.meta.url),'utf8').replace(/^import .*;\n/m,'');
const source=stripTypeScriptTypes(raw);
let handler,marked=true,updated;
const env={SUPABASE_URL:'https://local.test',SUPABASE_ANON_KEY:'anon',SUPABASE_SERVICE_ROLE_KEY:'service'};
const createClient=(url,key)=>key==='service'
  ? {auth:{admin:{updateUserById:async(id,payload)=>{updated=payload;return {error:null};}}}}
  : {auth:{getUser:async()=>({data:{user:{id:'user',app_metadata:{must_change_password:marked,other:'kept'}}},error:null})}};
runInNewContext(source,{Deno:{env:{get:key=>env[key]},serve:fn=>handler=fn},createClient,Response,Request,JSON});
const call=password=>handler(new Request('https://local.test',{method:'POST',headers:{Authorization:'Bearer test','Content-Type':'application/json'},body:JSON.stringify({new_password:password})}));
assert.equal((await call('short')).status,422);
marked=false;assert.equal((await call('Strong-password-1')).status,409);marked=true;
assert.equal((await call('Strong-password-1')).status,200);
assert.equal(updated.app_metadata.must_change_password,false);assert.equal(updated.app_metadata.other,'kept');
console.log('PASS: required temporary marker, password validation and metadata preservation');
