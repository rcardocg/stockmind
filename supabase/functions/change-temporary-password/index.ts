import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
};

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: cors });
  const reply = (status: number, data: unknown) => new Response(JSON.stringify(data), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  });
  if (request.method !== 'POST') return reply(405, { error: 'Método no permitido' });
  const url = Deno.env.get('SUPABASE_URL');
  const anon = Deno.env.get('SUPABASE_ANON_KEY');
  const serviceRole = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !anon || !serviceRole) return reply(503, { error: 'Servicio de usuarios no configurado' });

  const client = createClient(url, anon, {
    global: { headers: { Authorization: request.headers.get('Authorization') ?? '' } },
  });
  const { data: { user }, error } = await client.auth.getUser();
  if (error || !user) return reply(401, { error: 'Inicie sesión' });
  if (user.app_metadata?.must_change_password !== true) return reply(409, { error: 'La cuenta no tiene un cambio pendiente' });

  try {
    const { new_password: password } = await request.json();
    if (typeof password !== 'string' || password.length < 8) return reply(422, { error: 'Use al menos 8 caracteres' });
    const admin = createClient(url, serviceRole, { auth: { persistSession: false, autoRefreshToken: false } });
    const { error: updateError } = await admin.auth.admin.updateUserById(user.id, {
      password,
      app_metadata: { ...user.app_metadata, must_change_password: false },
    });
    if (updateError) return reply(422, { error: 'No se pudo cambiar la contraseña' });
    return reply(200, { changed: true, refresh_session: true });
  } catch {
    return reply(400, { error: 'Solicitud inválida' });
  }
});
