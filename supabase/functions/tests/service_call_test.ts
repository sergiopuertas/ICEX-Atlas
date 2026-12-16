// ¿Quién puede llamar a las funciones «solo servicio» (cron, pg_net, despliegue)?
import { strictEqual } from 'node:assert/strict';
import { isServiceCall } from '../_shared/supabase.ts';

const req = (headers: Record<string, string>) => new Request('http://x/', { method: 'POST', headers });

function withEnv(vars: Record<string, string | undefined>, fn: () => void) {
  const old = Object.fromEntries(Object.keys(vars).map((k) => [k, Deno.env.get(k)]));
  for (const [k, v] of Object.entries(vars)) v === undefined ? Deno.env.delete(k) : Deno.env.set(k, v);
  try {
    fn();
  } finally {
    for (const [k, v] of Object.entries(old)) v === undefined ? Deno.env.delete(k) : Deno.env.set(k, v);
  }
}

const SHARED = 'secreto-compartido-de-prueba-con-mas-de-32-caracteres';

Deno.test('isServiceCall: el secreto compartido basta aunque la clave de servicio no coincida', () => {
  withEnv({ SERVICE_CALL_SECRET: SHARED, SUPABASE_SERVICE_ROLE_KEY: 'clave-del-entorno', SUPABASE_SECRET_KEYS: undefined }, () => {
    // Así llamaba el cron en staging: la clave de Vault no era la del entorno → 401 siempre.
    strictEqual(isServiceCall(req({ Authorization: 'Bearer clave-de-vault' })), false);
    strictEqual(isServiceCall(req({ Authorization: 'Bearer clave-de-vault', 'x-service-secret': SHARED })), true);
    strictEqual(isServiceCall(req({ 'x-service-secret': SHARED.slice(0, -1) + 'X' })), false);
  });
});

Deno.test('isServiceCall: clave de servicio clásica o claves secretas nuevas', () => {
  withEnv({ SERVICE_CALL_SECRET: undefined, SUPABASE_SERVICE_ROLE_KEY: 'jwt-servicio', SUPABASE_SECRET_KEYS: '{"default":"sb_secret_abc"}' }, () => {
    strictEqual(isServiceCall(req({ Authorization: 'Bearer jwt-servicio' })), true);
    strictEqual(isServiceCall(req({ Authorization: 'Bearer sb_secret_abc' })), true);
    strictEqual(isServiceCall(req({ apikey: 'sb_secret_abc' })), true);
    strictEqual(isServiceCall(req({ Authorization: 'Bearer token-de-un-socio' })), false);
    strictEqual(isServiceCall(req({})), false);
  });
});

Deno.test('isServiceCall: un secreto compartido corto no se acepta (mal configurado)', () => {
  withEnv({ SERVICE_CALL_SECRET: 'corto', SUPABASE_SERVICE_ROLE_KEY: 'jwt-servicio', SUPABASE_SECRET_KEYS: undefined }, () => {
    strictEqual(isServiceCall(req({ 'x-service-secret': 'corto' })), false);
  });
});
