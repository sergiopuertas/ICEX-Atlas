// Clientes de Supabase para Edge Functions.
// - userClient: actúa con el JWT del socio → RLS y api.* aplican como en la app.
// - serviceClient: service_role (solo dentro de funciones; NUNCA en la app).
import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2.119.0';

// deno-lint-ignore no-explicit-any
export type Db = SupabaseClient<any, any, any>;

export function env(name: string, fallback?: string): string {
  const v = Deno.env.get(name) ?? fallback;
  if (v === undefined) throw new Error(`Falta la variable de entorno ${name}`);
  return v;
}

export function serviceClient(schema = 'api'): Db {
  return createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), {
    auth: { persistSession: false, autoRefreshToken: false },
    db: { schema },
  });
}

export function userClient(req: Request): Db {
  const authorization = req.headers.get('Authorization') ?? '';
  return createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), {
    auth: { persistSession: false, autoRefreshToken: false },
    db: { schema: 'api' },
    global: { headers: { Authorization: authorization } },
  });
}

/** Compara sin atajos (el tiempo no revela cuántos caracteres coinciden). */
function sameSecret(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}

/** Claves que identifican al propio servidor (no a un socio). */
function serviceSecrets(): string[] {
  const keys: string[] = [];
  const legacy = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (legacy) keys.push(legacy);
  // Claves secretas nuevas (sb_secret_…): diccionario JSON nombre → clave.
  try {
    const dict = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}') as Record<string, unknown>;
    for (const v of Object.values(dict)) if (typeof v === 'string' && v) keys.push(v);
  } catch {
    // formato inesperado: se ignora
  }
  return keys;
}

/**
 * ¿La petición viene del propio servidor (pg_cron, pg_net, scripts de despliegue)?
 *  · Cabecera `x-service-secret` igual al secreto compartido SERVICE_CALL_SECRET, que el
 *    despliegue guarda a la vez en Vault (lo envía util.invoke_edge_function) y en las funciones.
 *    No depende de qué clave de servicio inyecte Supabase: antes se comparaba solo con
 *    SUPABASE_SERVICE_ROLE_KEY, que en el proyecto desplegado no coincidía con la de Vault, y
 *    todas las llamadas del cron recibían 401 (ningún aviso push salía).
 *  · O `Authorization: Bearer` / `apikey` con una clave de servicio del proyecto.
 */
export function isServiceCall(req: Request): boolean {
  const shared = Deno.env.get('SERVICE_CALL_SECRET') ?? '';
  const sent = req.headers.get('x-service-secret') ?? '';
  if (shared.length >= 32 && sent && sameSecret(sent, shared)) return true;
  const bearer = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');
  const apikey = req.headers.get('apikey') ?? '';
  return serviceSecrets().some((k) => (bearer && sameSecret(bearer, k)) || (apikey && sameSecret(apikey, k)));
}
