import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
};

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: cors });
  const reply = (status: number, data: unknown) => new Response(JSON.stringify(data), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json', 'Cache-Control': 'no-store', Pragma: 'no-cache' },
  });
  if (request.method !== 'POST') return reply(405, { error: 'Método no permitido' });

  const url = Deno.env.get('SUPABASE_URL');
  const anon = Deno.env.get('SUPABASE_ANON_KEY');
  const serviceRole = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !anon || !serviceRole) return reply(503, { error: 'Servicio de usuarios no configurado' });

  const actor = createClient(url, anon, {
    global: { headers: { Authorization: request.headers.get('Authorization') ?? '' } },
  });
  const { data: { user }, error: authError } = await actor.auth.getUser();
  if (authError || !user) return reply(401, { error: 'Inicie sesión' });

  let createdId: string | null = null;
  try {
    const body = await request.json();
    const empresaId = String(body.empresa_id ?? '');
    const email = String(body.email ?? '').trim().toLowerCase();
    const password = String(body.temporary_password ?? '');
    const rolEmpresa = String(body.rol_empresa ?? 'miembro');
    const asignaciones = body.asignaciones;
    if (!empresaId || !email.includes('@') || password.length < 8 || !Array.isArray(asignaciones) || asignaciones.length === 0) {
      return reply(422, { error: 'Correo, contraseña temporal y asignaciones son obligatorios' });
    }
    const { data: isAdmin } = await actor.rpc('sm_admin', { e: empresaId });
    if (!isAdmin) return reply(403, { error: 'Se requiere administrador activo de empresa' });

    const admin = createClient(url, serviceRole, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: created, error: createError } = await admin.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      app_metadata: { must_change_password: true },
    });
    if (createError || !created.user) {
      const duplicate = createError?.message.toLowerCase().includes('already') || createError?.status === 422;
      return reply(duplicate ? 409 : 422, { error: duplicate ? 'Ya existe una cuenta con ese correo' : 'No se pudo crear la cuenta' });
    }
    createdId = created.user.id;

    const { error: assignError } = await actor.rpc('asignar_personal_directo', {
      p_empresa_id: empresaId,
      p_usuario_id: createdId,
      p_rol_empresa: rolEmpresa,
      p_asignaciones: asignaciones,
    });
    if (assignError) {
      await admin.auth.admin.deleteUser(createdId);
      createdId = null;
      return reply(422, { error: assignError.message });
    }
    return reply(201, { usuario_id: createdId, email, must_change_password: true });
  } catch {
    return reply(400, { error: 'Solicitud inválida' });
  }
});
