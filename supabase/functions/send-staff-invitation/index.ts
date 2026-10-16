// Deploy with JWT verification enabled. No privileged key is shipped to Flutter.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
const cors = {'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization, apikey, content-type, x-client-info'};
Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok',{headers:cors});
  const reply=(status:number,data:unknown)=>new Response(JSON.stringify(data),{status,headers:{...cors,'Content-Type':'application/json'}});
  if(request.method!=='POST')return reply(405,{error:'Método no permitido'});
  const client=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_ANON_KEY')!,{global:{headers:{Authorization:request.headers.get('Authorization') ?? ''}}});
  const {data:{user},error}=await client.auth.getUser();
  if(error || !user)return reply(401,{error:'Inicie sesión'});
  try {
    const {invitation_id}=await request.json();
    const {data:inv,error:readError}=await client.from('invitaciones_personal').select('*').eq('id',invitation_id).single();
    if(readError || !inv)return reply(404,{error:'Invitación no disponible'});
    const {data:admin}=await client.rpc('sm_admin',{e:inv.empresa_id});
    if(!admin || inv.revocado || inv.aceptado_en || Date.parse(inv.vence_en)<=Date.now())return reply(403,{error:'Invitación no autorizada'});
    const key=Deno.env.get('RESEND_API_KEY'), from=Deno.env.get('INVITATION_FROM'), app=Deno.env.get('APP_URL');
    if(!key || !from || !app)return reply(503,{error:'Configure el correo de invitaciones; la invitación ya está guardada'});
    const link=new URL(app);link.searchParams.set('invitation',inv.id);
    const response=await fetch('https://api.resend.com/emails',{method:'POST',headers:{Authorization:`Bearer ${key}`,'Content-Type':'application/json','Idempotency-Key':inv.id},body:JSON.stringify({from,to:[inv.email],subject:'Invitación a StockMind',text:`Has recibido una invitación a StockMind. Inicia sesión o crea una cuenta con ${inv.email}, confirma tu correo y acepta la invitación en Mi organización. Vence: ${inv.vence_en}. ${link.toString()}`})});
    if(!response.ok)return reply(502,{error:'No se pudo enviar el correo. Puede reintentarlo.'});
    return reply(200,{sent:true});
  }catch {return reply(400,{error:'Solicitud inválida'});}
});
