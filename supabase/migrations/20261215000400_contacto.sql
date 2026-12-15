-- =============================================================================
-- ICEX Atlas · Datos de contacto en el perfil (como «Información de contacto» de LinkedIn)
--
-- Email, teléfono, LinkedIn y web, cada uno con su privacidad (socios, seguidores, solo yo).
--   · Tabla aparte (profiles.contacts) con RLS solo para su dueño: el teléfono y el correo
--     nunca salen en tarjetas, búsquedas ni listados; solo en el perfil, y solo a quien puede
--     verlos según su privacidad (profiles.contact_json).
--   · Por defecto: email y teléfono solo para seguidores; LinkedIn y web para todos los socios.
--   · api.set_my_contact: null deja el campo como está, '' lo borra. Se valida el formato.
--   · api.get_profile y api.me devuelven «contacto»; la exportación RGPD lo incluye (y los
--     guardados). Al borrar la cuenta se borra en cascada.
-- =============================================================================

create table profiles.contacts (
  user_id    uuid primary key references profiles.profiles (user_id) on delete cascade,
  email      text check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and char_length(email) <= 254),
  telefono   text check (telefono ~ '^\+?[0-9 ().-]{6,25}$'),
  linkedin   text check (linkedin ~* '^https://([a-z]{2,3}\.)?linkedin\.com/' and char_length(linkedin) <= 300),
  web        text check (web ~* '^https?://[^\s]+$' and char_length(web) <= 300),
  updated_at timestamptz not null default now()
);
alter table profiles.contacts enable row level security;
create policy contacts_own on profiles.contacts for all to authenticated
  using (user_id = (select auth.uid()) and (select identity.is_member()))
  with check (user_id = (select auth.uid()) and (select identity.is_member()));
grant select, insert, update, delete on profiles.contacts to authenticated;
grant all on profiles.contacts to service_role;
create trigger contacts_touch before update on profiles.contacts
  for each row execute function util.touch_updated_at();

-- Contacto visible para p_viewer según la privacidad de cada campo (null si no hay nada).
create or replace function profiles.contact_json(p profiles.profiles, p_viewer uuid, p_viewer_follows boolean)
returns jsonb language sql stable security definer set search_path = ''
as $$
  select nullif(jsonb_strip_nulls(jsonb_build_object(
      'email', case when profiles.can_see(v.vis, 'email', p.user_id = p_viewer, p_viewer_follows) then c.email end,
      'telefono', case when profiles.can_see(v.vis, 'telefono', p.user_id = p_viewer, p_viewer_follows) then c.telefono end,
      'linkedin', case when profiles.can_see(v.vis, 'linkedin', p.user_id = p_viewer, p_viewer_follows) then c.linkedin end,
      'web', case when profiles.can_see(v.vis, 'web', p.user_id = p_viewer, p_viewer_follows) then c.web end)), '{}'::jsonb)
    from profiles.contacts c,
         lateral (select jsonb_build_object('email', 'seguidores', 'telefono', 'seguidores')
                         || coalesce(p.visibilidad, '{}'::jsonb) as vis) v
   where c.user_id = p.user_id
     and not social.is_blocked_between(p.user_id, p_viewer);
$$;
revoke execute on function profiles.contact_json(profiles.profiles, uuid, boolean) from public, anon;
grant execute on function profiles.contact_json(profiles.profiles, uuid, boolean) to authenticated, service_role;

create or replace function api.set_my_contact(
  p_email text default null, p_telefono text default null, p_linkedin text default null, p_web text default null)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_linkedin text := nullif(trim(p_linkedin), '');
  v_web text := nullif(trim(p_web), '');
begin
  -- «linkedin.com/in/ana» o «www.ana.es» sin esquema: se completa con https://.
  if v_linkedin is not null and v_linkedin !~* '^https?://' then v_linkedin := 'https://' || v_linkedin; end if;
  if v_linkedin is not null then v_linkedin := regexp_replace(v_linkedin, '^http://', 'https://', 'i'); end if;
  if v_web is not null and v_web !~* '^https?://' then v_web := 'https://' || v_web; end if;
  begin
    insert into profiles.contacts as c (user_id, email, telefono, linkedin, web)
    values (v_uid, nullif(lower(trim(p_email)), ''), nullif(trim(p_telefono), ''), v_linkedin, v_web)
    on conflict (user_id) do update set
      email    = case when p_email is null then c.email else excluded.email end,
      telefono = case when p_telefono is null then c.telefono else excluded.telefono end,
      linkedin = case when p_linkedin is null then c.linkedin else excluded.linkedin end,
      web      = case when p_web is null then c.web else excluded.web end;
  exception when check_violation then
    raise exception 'Dato de contacto no válido' using errcode = '22023';
  end;
  return api.get_profile(p_user => v_uid);
end;
$$;
revoke execute on function api.set_my_contact(text, text, text, text) from public, anon;
grant execute on function api.set_my_contact(text, text, text, text) to authenticated;

create or replace function api.get_profile(p_slug text default null, p_user uuid default null)
returns jsonb language plpgsql stable security invoker set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  p profiles.profiles;
  v_follows boolean;
  v_is_owner boolean;
  v_exps jsonb;
begin
  select * into p from profiles.profiles pr
   where (p_user is not null and pr.user_id = p_user) or (p_slug is not null and pr.slug = p_slug)
   limit 1;
  if p.user_id is null then
    raise exception 'Perfil no encontrado' using errcode = 'P0002';
  end if;
  if social.is_blocked_between(v_uid, p.user_id) and p.user_id <> v_uid then
    raise exception 'Perfil no disponible' using errcode = 'P0002';
  end if;

  v_is_owner := p.user_id = v_uid;
  v_follows := social.follows_user(v_uid, p.user_id);

  if profiles.can_see(p.visibilidad, 'trayectoria', v_is_owner, v_follows) then
    select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'empresa', e.empresa, 'cargo', e.cargo,
             'desde', e.desde, 'hasta', e.hasta) order by e.desde desc), '[]'::jsonb)
      into v_exps from profiles.experiences e where e.user_id = p.user_id;
  else
    v_exps := '[]'::jsonb;
  end if;

  return profiles.card(p, v_uid, v_follows) || jsonb_build_object(
    'bio', case when profiles.can_see(p.visibilidad, 'bio', v_is_owner, v_follows) then p.bio end,
    'contacto', profiles.contact_json(p, v_uid, v_follows),
    'posts_count', p.posts_count,
    'experiences', v_exps,
    'is_self', v_is_owner,
    'is_following', v_follows,
    'follows_me', social.follows_user(p.user_id, v_uid),
    'visibilidad', case when v_is_owner then p.visibilidad end,
    'acepta_sugerencias', case when v_is_owner then p.acepta_sugerencias end);
end;
$$;

create or replace function api.set_privacy(p_visibilidad jsonb default null, p_acepta_sugerencias boolean default null)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  k text;
begin
  if p_visibilidad is not null then
    for k in select jsonb_object_keys(p_visibilidad) loop
      if k not in ('cargo', 'empresa', 'ciudad', 'ubicacion', 'bio', 'trayectoria',
                   'email', 'telefono', 'linkedin', 'web')
         or p_visibilidad ->> k not in ('socios', 'seguidores', 'solo_yo') then
        raise exception 'Valor de privacidad no válido: %', k using errcode = '22023';
      end if;
    end loop;
  end if;
  update profiles.profiles
     set visibilidad = case when p_visibilidad is null then visibilidad else visibilidad || p_visibilidad end,
         acepta_sugerencias = coalesce(p_acepta_sugerencias, acepta_sugerencias)
   where user_id = v_uid;
  return api.get_profile(p_user => v_uid);
end;
$$;

create or replace function api.me()
returns jsonb language plpgsql stable security invoker set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_role text;
  v_origen text;
  v_profile jsonb;
begin
  select m.role::text, m.origen::text into v_role, v_origen from identity.members m where m.user_id = v_uid;
  select profiles.card(p, v_uid, false) || jsonb_build_object(
           'bio', p.bio, 'pais_code', p.pais_code, 'visibilidad', p.visibilidad,
           'acepta_sugerencias', p.acepta_sugerencias, 'posts_count', p.posts_count,
           'contacto', profiles.contact_json(p, v_uid, false),
           'lat', extensions.st_y(p.ubicacion::extensions.geometry), 'lng', extensions.st_x(p.ubicacion::extensions.geometry))
    into v_profile
    from profiles.profiles p where p.user_id = v_uid;
  return jsonb_build_object('user_id', v_uid, 'role', v_role, 'origen', v_origen,
                            'access_mode', identity.access_mode(), 'profile', v_profile);
end;
$$;

create or replace function api.export_my_data()
returns jsonb language plpgsql stable security invoker set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  return jsonb_build_object(
    'generado_en', now(),
    'cuenta', (select jsonb_build_object('user_id', m.user_id, 'rol', m.role, 'estado', m.status,
                 'verificado_en', m.verified_at, 'alta', m.created_at) from identity.members m where m.user_id = v_uid),
    'perfil', (select to_jsonb(p) - 'busqueda' from profiles.profiles p where p.user_id = v_uid),
    'trayectoria', (select coalesce(jsonb_agg(to_jsonb(e)), '[]') from profiles.experiences e where e.user_id = v_uid),
    'contacto', (select to_jsonb(c) - 'user_id' from profiles.contacts c where c.user_id = v_uid),
    'guardados', (select coalesce(jsonb_agg(jsonb_build_object('post_id', s.post_id, 'fecha', s.created_at)), '[]')
                    from feed.saved_posts s where s.user_id = v_uid),
    'siguiendo', (select coalesce(jsonb_agg(jsonb_build_object('user_id', f.seguido_id, 'desde', f.created_at)), '[]')
                    from social.follows f where f.seguidor_id = v_uid),
    'seguidores', (select coalesce(jsonb_agg(jsonb_build_object('user_id', f.seguidor_id, 'desde', f.created_at)), '[]')
                     from social.follows f where f.seguido_id = v_uid),
    'bloqueos', (select coalesce(jsonb_agg(jsonb_build_object('user_id', b.bloqueado_id, 'desde', b.created_at)), '[]')
                   from social.blocks b where b.bloqueador_id = v_uid),
    'publicaciones', (select coalesce(jsonb_agg(to_jsonb(p)), '[]') from feed.posts p where p.autor_id = v_uid),
    'comentarios', (select coalesce(jsonb_agg(to_jsonb(c)), '[]') from feed.comments c where c.autor_id = v_uid),
    'recomendaciones', (select coalesce(jsonb_agg(to_jsonb(r)), '[]') from feed.recommendations r where r.user_id = v_uid),
    'mensajes_enviados', (select coalesce(jsonb_agg(messaging.message_json(m) order by m.id), '[]')
                            from messaging.messages m where m.remitente_id = v_uid),
    'conversaciones', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'categoria', c.categoria, 'creada', c.created_at)), '[]')
                         from messaging.conversations c where messaging.is_participant(c.id, v_uid)),
    'clubs', (select coalesce(jsonb_agg(to_jsonb(cm)), '[]') from clubs.club_members cm where cm.user_id = v_uid),
    'inscripciones', (select coalesce(jsonb_agg(to_jsonb(a)), '[]') from clubs.event_attendees a where a.user_id = v_uid),
    'notificaciones', (select coalesce(jsonb_agg(to_jsonb(n)), '[]') from notifications.notifications n where n.user_id = v_uid),
    'preferencias', (select to_jsonb(p) from notifications.preferences p where p.user_id = v_uid),
    'dispositivos_push', (select coalesce(jsonb_agg(jsonb_build_object('plataforma', t.plataforma, 'actualizado', t.updated_at)), '[]')
                            from notifications.push_tokens t where t.user_id = v_uid),
    'orientador_consultas', (select coalesce(jsonb_agg(to_jsonb(q)), '[]') from orientador.queries q where q.user_id = v_uid),
    'denuncias_presentadas', (select coalesce(jsonb_agg(jsonb_build_object('tipo', r.target_tipo, 'motivo', r.motivo,
                                'estado', r.estado, 'fecha', r.created_at)), '[]')
                                from moderation.reports r where r.reporter_id = v_uid),
    'pasatiempos', jsonb_build_object(
      'ajustes_y_racha', (select to_jsonb(p) - 'user_id' from games.players p where p.user_id = v_uid),
      'resultados', (select coalesce(jsonb_agg(to_jsonb(r) - 'user_id' order by r.fecha), '[]')
                       from games.results r where r.user_id = v_uid),
      'retos_enviados', (select coalesce(jsonb_agg(jsonb_build_object('a', c.retado_id, 'juego_id', c.puzzle_id,
                            'estado', c.estado, 'fecha', c.created_at)), '[]')
                           from games.challenges c where c.retador_id = v_uid),
      'retos_recibidos', (select coalesce(jsonb_agg(jsonb_build_object('de', c.retador_id, 'juego_id', c.puzzle_id,
                            'estado', c.estado, 'fecha', c.created_at)), '[]')
                            from games.challenges c where c.retado_id = v_uid),
      'misiones', (select coalesce(jsonb_agg(to_jsonb(m) - 'user_id'), '[]')
                     from games.mission_progress m where m.user_id = v_uid)));
end;
$$;
grant execute on function api.export_my_data() to authenticated;
