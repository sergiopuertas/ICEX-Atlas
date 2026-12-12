-- =============================================================================
-- ICEX Atlas · 20261212-0100 · Beta de invitados: entrar sin autenticación
-- Para probar la app sin cuentas, correos ni contraseñas: la app inicia una sesión
-- anónima de Supabase Auth (`signInAnonymously`) y la persona solo escribe su nombre.
-- No hace falta SMTP (Mailrelay) ni el IdP de WordPress.
--
--   config.app_config 'access.mode':
--     "alumni"      (por defecto) solo socios verificados por el IdP (OIDC).
--     "open_beta"   además, cualquiera con email y contraseña (cuenta de origen «beta»).
--     "guest_beta"  además, cualquiera sin cuenta (sesión anónima, origen «beta»).
--
-- La sesión anónima sigue siendo un usuario `authenticated` con su propio JWT: RLS, bloqueos,
-- exportación y borrado de cuenta funcionan igual. Solo se permite en el modo «guest_beta»,
-- que `scripts/deploy/configure_supabase.py` se niega a activar en producción.
-- =============================================================================

-- Hook Before User Created: socios del IdP, email en beta abierta o anónimo en beta de invitados.
create or replace function identity.before_user_created(event jsonb)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_meta jsonb := coalesce(event -> 'user' -> 'user_metadata', '{}'::jsonb);
  v_provider text := coalesce(event -> 'user' -> 'app_metadata' ->> 'provider', '');
  v_anonymous boolean := coalesce((event -> 'user' ->> 'is_anonymous')::boolean, false);
begin
  if v_anonymous then
    if identity.access_mode() = 'guest_beta' then
      return '{}'::jsonb;
    end if;
    return jsonb_build_object('error', jsonb_build_object('http_code', 403, 'message', 'guest_access_closed'));
  end if;
  if v_provider = 'custom:icex-alumni' and identity.claim_verified(v_meta) then
    return '{}'::jsonb;
  end if;
  if v_provider = 'email' and identity.access_mode() = 'open_beta' then
    return '{}'::jsonb;
  end if;
  return jsonb_build_object('error', jsonb_build_object(
    'http_code', 403,
    'message', case when v_provider = 'email' then 'signup_closed' else 'icex_member_not_verified' end));
end;
$$;

-- Alta en members: socio verificado (alumni), email en beta abierta o invitado (beta).
create or replace function identity.on_auth_user_created()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.is_anonymous then
    if identity.access_mode() = 'guest_beta' then
      insert into identity.members (user_id, status, origen)
      values (new.id, 'active', 'beta')
      on conflict (user_id) do nothing;
    end if;
  elsif identity.claim_verified(new.raw_user_meta_data) then
    insert into identity.members (user_id, wp_subject, status, origen)
    values (new.id, coalesce(new.raw_user_meta_data ->> 'sub', new.raw_user_meta_data -> 'custom_claims' ->> 'sub'),
            'active', 'alumni')
    on conflict (user_id) do nothing;
  elsif coalesce(new.raw_app_meta_data ->> 'provider', '') = 'email' and identity.access_mode() = 'open_beta' then
    insert into identity.members (user_id, status, origen)
    values (new.id, 'active', 'beta')
    on conflict (user_id) do nothing;
  end if;
  return new;
end;
$$;

comment on function identity.access_mode() is
  'alumni | open_beta (email y contraseña) | guest_beta (sin autenticación: sesión anónima)';
