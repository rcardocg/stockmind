import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { runInNewContext } from 'node:vm';
import assert from 'node:assert/strict';

const raw=readFileSync(new URL('./index.ts',import.meta.url),'utf8').replace(/^import .*;\n/m,'');
const source=stripTypeScriptTypes(raw);
let handler,authenticated=true,admin=true,assignError=null,deleted=false;
const env={SUPABASE_URL:'https://local.test',SUPABASE_ANON_KEY:'anon',SUPABASE_SERVICE_ROLE_KEY:'service'};
const createClient=(url,key,options)=>key==='service'
  ? {auth:{admin:{createUser:async payload=>{assert.equal(payload.app_metadata.must_change_password,true);return {data:{user:{id:'new-user'}},error:null};},deleteUser:async()=>{deleted=true;},updateUserById:async()=>({error:null})}}}
  : {auth:{getUser:async()=>({data:{user:authenticated?{id:'actor'}:null},error:null})},rpc:async(name)=>name==='sm_admin'?{data:admin}:{error:assignError}};
runInNewContext(source,{Deno:{env:{get:key=>env[key]},serve:fn=>handler=fn},createClient,Response,Request,JSON,String,Array});
const call=()=>handler(new Request('https://local.test',{method:'POST',headers:{Authorization:'Bearer test','Content-Type':'application/json'},body:JSON.stringify({empresa_id:'company',email:'doctor@test.local',temporary_password:'Temporary-1',rol_empresa:'miembro',asignaciones:[{sucursal_id:'branch',rol:'medico',especialidades:['specialty']}]})}));
authenticated=false;assert.equal((await call()).status,401);authenticated=true;
admin=false;assert.equal((await call()).status,403);admin=true;
assert.equal((await call()).status,201);
assignError={message:'invalid assignment'};assert.equal((await call()).status,422);assert.equal(deleted,true);
console.log('PASS: staff provisioning authorization, temporary marker and compensation');
