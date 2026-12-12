-- Beta de invitados: entrar sin autenticación (sesión anónima) solo con access.mode = guest_beta.
begin;
\ir helpers.inc
select plan(14);

create function pg_temp.anon_user(p_meta jsonb default '{}') returns uuid language sql as $$
  insert into auth.users (id, instance_id, aud, role, is_anonymous, raw_app_meta_data, raw_user_meta_data,
                          created_at, updated_at)
  values (gen_random_uuid(), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', true,
          '{}', p_meta, now(), now())
  returning id;
$$;
-- Lo que envía Auth al hook en `signInAnonymously` (sin provider en app_metadata).
create function pg_temp.anon_event() returns jsonb language sql as $$
  select jsonb_build_object('user', jsonb_build_object('is_anonymous', true, 'app_metadata', '{}'::jsonb,
                                                       'user_metadata', '{"name": "Invitada"}'::jsonb));
$$;
create function pg_temp.email_event() returns jsonb language sql as $$
  select jsonb_build_object('user', jsonb_build_object('app_metadata', '{"provider": "email"}'::jsonb,
                                                       'user_metadata', '{}'::jsonb));
$$;

-- --------------------------------------------- otros modos: invitados fuera ---
delete from config.app_config where key = 'access.mode';
select is(identity.before_user_created(pg_temp.anon_event()) -> 'error' ->> 'message', 'guest_access_closed',
  'modo alumni: la sesión anónima se rechaza');
select pg_temp.anon_user('{"name": "Colada"}') as colado \gset
select is((select count(*)::int from identity.members where user_id = :'colado'), 0,
  'modo alumni: un usuario anónimo no es socio');
select is(identity.custom_access_token(jsonb_build_object('user_id', :'colado', 'claims', '{}'::jsonb))
  -> 'error' ->> 'message', 'icex_member_not_active', 'modo alumni: el anónimo no obtiene token de socio');

insert into config.app_config (key, value) values ('access.mode', '"open_beta"');
select is(identity.before_user_created(pg_temp.anon_event()) -> 'error' ->> 'message', 'guest_access_closed',
  'beta abierta (email): la sesión anónima sigue cerrada');

-- -------------------------------------------------------- beta de invitados ---
update config.app_config set value = '"guest_beta"' where key = 'access.mode';
select is(identity.access_mode(), 'guest_beta', 'beta de invitados activada por configuración');
select is(identity.before_user_created(pg_temp.anon_event()), '{}'::jsonb, 'invitados: la sesión anónima se permite');
select is(identity.before_user_created(pg_temp.email_event()) -> 'error' ->> 'message', 'signup_closed',
  'invitados: el registro con email queda cerrado (no hace falta SMTP)');
select is(identity.before_user_created(jsonb_build_object('user', jsonb_build_object(
    'app_metadata', '{"provider": "custom:icex-alumni"}'::jsonb, 'user_metadata', '{}'::jsonb)))
  -> 'error' ->> 'message', 'icex_member_not_verified', 'invitados: el IdP sigue exigiendo socio verificado');

select pg_temp.anon_user('{"name": "Marta Invitada"}') as marta \gset
select is((select origen::text || '/' || status::text from identity.members where user_id = :'marta'), 'beta/active',
  'invitados: socio activo de origen beta');
select is((select nombre from profiles.profiles where user_id = :'marta'), 'Marta Invitada', 'invitados: nombre elegido');
select is((select promocion from profiles.profiles where user_id = :'marta'), 0::smallint, 'invitados: sin promoción');
select is(identity.custom_access_token(jsonb_build_object('user_id', :'marta', 'claims', '{}'::jsonb))
  -> 'claims' ->> 'icex_origen', 'beta', 'invitados: el token indica el origen beta');

select tests.authenticate_as(:'marta');
select is(api.me() ->> 'access_mode', 'guest_beta', 'me(): modo de acceso de invitados');
select lives_ok($$select api.get_feed()$$, 'un invitado usa la app como cualquier socio');

select * from finish();
rollback;
