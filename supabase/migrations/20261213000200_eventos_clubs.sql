-- =============================================================================
-- ICEX Atlas · Eventos y ofertas con inscripción · Clubs creados por socios con admins
--
-- 1. Publicaciones de tipo evento / oportunidad laboral: título, fecha, lugar, plazas e
--    inscripción («Me apunto»); la autora ve quién se ha apuntado y, en los eventos, añade
--    las fotos del «después» (las de la publicación son el «antes»).
-- 2. Clubs: cualquier socio crea un club y queda como admin (rol organizador). Si el club
--    pide aprobación, unirse crea una solicitud que un admin acepta o rechaza.
-- Los comentarios ya funcionan en cualquier publicación (api.add_comment).
-- =============================================================================

-- ------------------------------------------------------- 1. eventos y ofertas --
alter table feed.posts
  add column fecha_inicio    timestamptz,
  add column lugar           text check (char_length(lugar) <= 200),
  add column plazas          integer check (plazas is null or plazas between 1 and 10000),
  add column inscripcion     boolean not null default false,
  add column inscritos_count integer not null default 0 check (inscritos_count >= 0),
  add column media_despues   text[] not null default '{}' check (cardinality(media_despues) <= 6),
  add constraint posts_inscripcion_tipo check (not inscripcion or tipo in ('evento', 'oportunidad_laboral'));

comment on column feed.posts.media_despues is 'Eventos: fotos del «después», añadidas por la autora. media son las del «antes».';

create table feed.post_signups (
  post_id    uuid not null references feed.posts (id) on delete cascade,
  user_id    uuid not null references identity.members (user_id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
create index post_signups_user_idx on feed.post_signups (user_id);
alter table feed.post_signups enable row level security;

-- Lectura: las propias, o todas si eres la autora. La escritura va solo por api.signup_post
-- y api.cancel_post_signup (control de plazas).
create policy post_signups_select on feed.post_signups for select to authenticated
  using ((select identity.is_member()) and (user_id = (select auth.uid())
    or exists (select 1 from feed.posts p where p.id = post_id and p.autor_id = (select auth.uid()))));
grant select on feed.post_signups to authenticated;
grant all on feed.post_signups to service_role;

create or replace function feed.on_signup_change()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    update feed.posts set inscritos_count = inscritos_count + 1 where id = new.post_id;
    return new;
  end if;
  update feed.posts set inscritos_count = greatest(inscritos_count - 1, 0) where id = old.post_id;
  return old;
end;
$$;
create trigger post_signups_counts after insert or delete on feed.post_signups
  for each row execute function feed.on_signup_change();

-- Aviso a la autora (agrupado: «Ana y 3 más se han apuntado a…»).
create or replace function notifications.on_post_signup()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare p feed.posts;
begin
  select * into p from feed.posts where id = new.post_id;
  perform notifications.notify(p.autor_id, 'evento_inscripcion', new.user_id,
    jsonb_build_object('post_id', p.id, 'titulo', coalesce(p.titulo, left(p.texto, 80)),
                       'route', '/post/' || p.id),
    'post_signup:' || p.id::text);
  return null;
end;
$$;
create trigger post_signups_notify after insert on feed.post_signups
  for each row execute function notifications.on_post_signup();
revoke execute on function feed.on_signup_change(), notifications.on_post_signup() from public, anon, authenticated;

create or replace function feed.post_json(p feed.posts, p_viewer uuid)
returns jsonb language sql stable set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id,
    'tipo', p.tipo,
    'titulo', p.titulo,
    'etiqueta', p.etiqueta,
    'texto', p.texto,
    'media', to_jsonb(p.media),
    'media_despues', to_jsonb(p.media_despues),
    'fecha_inicio', p.fecha_inicio,
    'lugar', p.lugar,
    'plazas', p.plazas,
    'inscripcion', p.inscripcion,
    'inscritos_count', p.inscritos_count,
    'inscrito', p.inscripcion and exists (select 1 from feed.post_signups s
                                          where s.post_id = p.id and s.user_id = p_viewer),
    'visibilidad', p.visibilidad,
    'club_id', p.club_id,
    'fijado', p.fijado,
    'recomendaciones_count', p.recomendaciones_count,
    'comentarios_count', p.comentarios_count,
    'compartidos_count', p.compartidos_count,
    'created_at', p.created_at,
    'recomendado', exists (select 1 from feed.recommendations r where r.post_id = p.id and r.user_id = p_viewer),
    'autor', (select profiles.card(pr, p_viewer, social.follows_user(p_viewer, pr.user_id))
                from profiles.profiles pr where pr.user_id = p.autor_id),
    'compartido', case when p.compartido_de is null then null else (
       select jsonb_build_object('id', o.id, 'tipo', o.tipo, 'texto', o.texto, 'created_at', o.created_at,
                'autor', (select profiles.card(pr, p_viewer, false) from profiles.profiles pr where pr.user_id = o.autor_id))
         from feed.posts o where o.id = p.compartido_de and feed.can_view(o)) end,
    '_cursor', util.encode_cursor(p.created_at, p.id));
$$;

-- Publicar: mismos parámetros que antes más los de eventos y ofertas (todos opcionales, al
-- final, así las llamadas existentes siguen funcionando).
drop function api.create_post(uuid, text, feed.post_tipo, text[], feed.post_visibilidad, uuid, uuid);
create function api.create_post(
  p_id uuid, p_texto text, p_tipo feed.post_tipo default 'general', p_media text[] default '{}',
  p_visibilidad feed.post_visibilidad default 'socios', p_club_id uuid default null,
  p_compartido_de uuid default null, p_titulo text default null, p_fecha_inicio timestamptz default null,
  p_lugar text default null, p_plazas int default null, p_inscripcion boolean default false)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_existing feed.posts;
  v_evento boolean := p_tipo in ('evento', 'oportunidad_laboral');
  m text;
begin
  if p_tipo = 'novedad_oficial' then
    raise exception 'Las novedades oficiales las publica la cuenta de la asociación' using errcode = '42501';
  end if;
  if not v_evento and (coalesce(p_inscripcion, false) or p_fecha_inicio is not null or p_plazas is not null) then
    raise exception 'Solo los eventos y las ofertas admiten fecha, plazas e inscripción' using errcode = '22023';
  end if;
  if p_tipo = 'evento' and p_fecha_inicio is not null and p_fecha_inicio < now() - interval '1 hour' then
    raise exception 'La fecha del evento ya ha pasado' using errcode = '22023';
  end if;
  foreach m in array coalesce(p_media, '{}') loop
    if m not like v_uid::text || '/%' then
      raise exception 'Ruta de imagen no válida' using errcode = '22023';
    end if;
  end loop;
  if p_club_id is not null and (not clubs.lock_club(p_club_id)
                                or not exists (select 1 from clubs.my_club_ids() c where c = p_club_id)) then
    raise exception 'Solo puedes publicar en clubs de los que eres miembro' using errcode = '42501';
  end if;
  if p_compartido_de is not null and (not feed.lock_post(p_compartido_de) or not feed.can_view_post(p_compartido_de)) then
    raise exception 'Publicación original no disponible' using errcode = 'P0002';
  end if;

  select * into v_existing from feed.posts where id = p_id;
  if v_existing.id is not null then
    if v_existing.autor_id <> v_uid then raise exception 'Id en uso' using errcode = '23505'; end if;
    return feed.post_json(v_existing, v_uid);   -- reintento: misma respuesta
  end if;

  insert into feed.posts (id, autor_id, tipo, titulo, texto, media, visibilidad, club_id, compartido_de,
                          fecha_inicio, lugar, plazas, inscripcion)
  values (p_id, v_uid, p_tipo, nullif(trim(p_titulo), ''), trim(p_texto), coalesce(p_media, '{}'),
          p_visibilidad, p_club_id, p_compartido_de, p_fecha_inicio, nullif(trim(p_lugar), ''),
          case when coalesce(p_inscripcion, false) then p_plazas end, coalesce(p_inscripcion, false))
  on conflict (id) do nothing;
  return api.get_post(p_id);
end;
$$;

-- Apuntarse. Se bloquea la fila del post para que dos personas no se lleven la última plaza.
create or replace function api.signup_post(p_post uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  p feed.posts;
begin
  select * into p from feed.posts where id = p_post for update;
  if p.id is null or not feed.can_view(p) then
    raise exception 'Publicación no disponible' using errcode = 'P0002';
  end if;
  if not p.inscripcion then
    raise exception 'Esta publicación no admite inscripciones' using errcode = '22023';
  end if;
  if p.autor_id = v_uid then
    raise exception 'No puedes apuntarte a tu propia publicación' using errcode = '22023';
  end if;
  if exists (select 1 from feed.post_signups where post_id = p_post and user_id = v_uid) then
    return api.get_post(p_post);   -- reintento
  end if;
  if p.tipo = 'evento' and p.fecha_inicio is not null and p.fecha_inicio < now() then
    raise exception 'El evento ya ha empezado' using errcode = '22023';
  end if;
  if p.plazas is not null and p.inscritos_count >= p.plazas then
    raise exception 'No quedan plazas' using errcode = '22023';
  end if;
  insert into feed.post_signups (post_id, user_id) values (p_post, v_uid);
  return api.get_post(p_post);
end;
$$;

create or replace function api.cancel_post_signup(p_post uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  if not feed.lock_post(p_post) then
    raise exception 'Publicación no disponible' using errcode = 'P0002';
  end if;
  delete from feed.post_signups where post_id = p_post and user_id = v_uid;
  return api.get_post(p_post);
end;
$$;

-- Quién se ha apuntado: solo la autora (y administración).
create or replace function api.get_post_signups(p_post uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  if not exists (select 1 from feed.posts p where p.id = p_post and (p.autor_id = v_uid or identity.is_admin())) then
    raise exception 'Solo quien publica ve las inscripciones' using errcode = '42501';
  end if;
  return (select coalesce(jsonb_agg(profiles.card(pr, v_uid, false) order by s.created_at), '[]'::jsonb)
            from feed.post_signups s join profiles.profiles pr on pr.user_id = s.user_id
           where s.post_id = p_post);
end;
$$;

-- Fotos del «después» de un evento (sustituye la lista entera; vacía las quita).
create or replace function api.set_post_after_media(p_post uuid, p_media text[])
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  m text;
begin
  if not exists (select 1 from feed.posts p where p.id = p_post and p.autor_id = v_uid and p.tipo = 'evento') then
    raise exception 'Solo quien publica el evento añade las fotos del después' using errcode = '42501';
  end if;
  if cardinality(coalesce(p_media, '{}')) > 6 then
    raise exception 'Como mucho 6 fotos' using errcode = '22023';
  end if;
  foreach m in array coalesce(p_media, '{}') loop
    if m not like v_uid::text || '/%' then
      raise exception 'Ruta de imagen no válida' using errcode = '22023';
    end if;
  end loop;
  update feed.posts set media_despues = coalesce(p_media, '{}') where id = p_post;
  return api.get_post(p_post);
end;
$$;

-- ------------------------------------------------------------------ 2. clubs --
-- Los clubs que ya existían (creados por administración) siguen abiertos; los que crean
-- los socios piden aprobación por defecto.
alter table clubs.clubs
  add column requiere_aprobacion boolean not null default false,
  add column creado_por uuid references identity.members (user_id) on delete set null;

create table clubs.join_requests (
  club_id    uuid not null references clubs.clubs (id) on delete cascade,
  user_id    uuid not null references identity.members (user_id) on delete cascade,
  mensaje    text check (char_length(mensaje) <= 500),
  created_at timestamptz not null default now(),
  primary key (club_id, user_id)
);
create index join_requests_user_idx on clubs.join_requests (user_id);
alter table clubs.join_requests enable row level security;
create policy join_requests_select on clubs.join_requests for select to authenticated
  using ((select identity.is_member()) and (user_id = (select auth.uid()) or clubs.is_organizer(club_id)));
grant select on clubs.join_requests to authenticated;
grant all on clubs.join_requests to service_role;

create or replace function clubs.is_organizer_of(p_club uuid, p_user uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from clubs.club_members cm
                  where cm.club_id = p_club and cm.user_id = p_user and cm.rol = 'organizador');
$$;
grant execute on function clubs.is_organizer_of(uuid, uuid) to authenticated, service_role;

create or replace function clubs.club_json(c clubs.clubs, p_viewer uuid)
returns jsonb language sql stable set search_path = ''
as $$
  select jsonb_build_object('id', c.id, 'nombre', c.nombre, 'ciudad', c.ciudad, 'pais', c.pais,
    'descripcion', c.descripcion, 'miembros_count', c.miembros_count,
    'lat', extensions.st_y(c.ubicacion::extensions.geometry), 'lng', extensions.st_x(c.ubicacion::extensions.geometry),
    'requiere_aprobacion', c.requiere_aprobacion,
    'mi_rol', (select cm.rol from clubs.club_members cm where cm.club_id = c.id and cm.user_id = p_viewer),
    'solicitud_pendiente', exists (select 1 from clubs.join_requests r where r.club_id = c.id and r.user_id = p_viewer),
    'solicitudes_count', case when clubs.is_organizer_of(c.id, p_viewer) or identity.is_admin()
                              then (select count(*) from clubs.join_requests r where r.club_id = c.id) end);
$$;

create or replace function api.create_club(p_id uuid, p_nombre text, p_ciudad text, p_pais text,
  p_lat double precision, p_lng double precision, p_descripcion text default null,
  p_requiere_aprobacion boolean default true)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_existing clubs.clubs;
begin
  select * into v_existing from clubs.clubs where id = p_id;
  if v_existing.id is not null then
    if v_existing.creado_por is distinct from v_uid then raise exception 'Id en uso' using errcode = '23505'; end if;
    return api.get_club(p_id);   -- reintento
  end if;
  if coalesce(trim(p_ciudad), '') = '' or coalesce(trim(p_pais), '') = '' then
    raise exception 'Indica la ciudad y el país del club' using errcode = '22023';
  end if;
  if p_lat is null or p_lng is null or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'Ubicación no válida' using errcode = '22023';
  end if;
  if (select count(*) from clubs.clubs c where c.creado_por = v_uid)
       >= (config.get('clubs.max_por_socio', '5'))::int then
    raise exception 'Has llegado al máximo de clubs creados' using errcode = 'P0001', hint = 'rate_limited';
  end if;
  insert into clubs.clubs (id, nombre, ciudad, pais, ubicacion, descripcion, requiere_aprobacion, creado_por)
  values (p_id, trim(p_nombre), trim(p_ciudad), trim(p_pais),
          extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
          nullif(trim(p_descripcion), ''), coalesce(p_requiere_aprobacion, true), v_uid);
  insert into clubs.club_members (club_id, user_id, rol) values (p_id, v_uid, 'organizador');
  return api.get_club(p_id);
end;
$$;

create or replace function api.update_club(p_club uuid, p_nombre text default null,
  p_descripcion text default null, p_requiere_aprobacion boolean default null)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  if not (clubs.is_organizer_of(p_club, v_uid) or identity.is_admin()) then
    raise exception 'Solo los admins del club' using errcode = '42501';
  end if;
  update clubs.clubs set
    nombre = coalesce(nullif(trim(p_nombre), ''), nombre),
    descripcion = case when p_descripcion is null then descripcion else nullif(trim(p_descripcion), '') end,
    requiere_aprobacion = coalesce(p_requiere_aprobacion, requiere_aprobacion)
   where id = p_club;
  return api.get_club(p_club);
end;
$$;

-- Unirse: directo si el club es abierto (o no tiene admins que puedan aceptar); si pide
-- aprobación, queda una solicitud.
drop function api.join_club(uuid);
create function api.join_club(p_club uuid, p_mensaje text default null)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  c clubs.clubs;
begin
  if not clubs.lock_club(p_club) then
    raise exception 'Club no encontrado' using errcode = 'P0002';
  end if;
  select * into c from clubs.clubs where id = p_club;
  if exists (select 1 from clubs.club_members where club_id = p_club and user_id = v_uid) then
    return api.get_club(p_club);
  end if;
  if c.requiere_aprobacion
     and exists (select 1 from clubs.club_members where club_id = p_club and rol = 'organizador') then
    insert into clubs.join_requests (club_id, user_id, mensaje)
    values (p_club, v_uid, left(nullif(trim(p_mensaje), ''), 500))
    on conflict do nothing;
  else
    insert into clubs.club_members (club_id, user_id) values (p_club, v_uid) on conflict do nothing;
  end if;
  return api.get_club(p_club);
end;
$$;

create or replace function api.cancel_club_request(p_club uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  delete from clubs.join_requests where club_id = p_club and user_id = v_uid;
  return api.get_club(p_club);
end;
$$;

-- Salir. La última persona admin no puede irse dejando al club sin nadie que lo gestione.
create or replace function api.leave_club(p_club uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  if not clubs.lock_club(p_club) then
    raise exception 'Club no encontrado' using errcode = 'P0002';
  end if;
  if clubs.is_organizer_of(p_club, v_uid)
     and not exists (select 1 from clubs.club_members
                      where club_id = p_club and rol = 'organizador' and user_id <> v_uid)
     and exists (select 1 from clubs.club_members where club_id = p_club and user_id <> v_uid) then
    raise exception 'Nombra a otra persona admin del club antes de salir' using errcode = '22023';
  end if;
  delete from clubs.club_members where club_id = p_club and user_id = v_uid;
  delete from clubs.join_requests where club_id = p_club and user_id = v_uid;
  return api.get_club(p_club);
end;
$$;

create or replace function api.list_club_requests(p_club uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  if not (clubs.is_organizer_of(p_club, v_uid) or identity.is_admin()) then
    raise exception 'Solo los admins del club' using errcode = '42501';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object(
             'user', profiles.card(pr, v_uid, false), 'mensaje', r.mensaje, 'created_at', r.created_at)
           order by r.created_at), '[]'::jsonb)
            from clubs.join_requests r join profiles.profiles pr on pr.user_id = r.user_id
           where r.club_id = p_club);
end;
$$;

create or replace function api.resolve_club_request(p_club uuid, p_user uuid, p_aceptar boolean)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  if not (clubs.is_organizer_of(p_club, v_uid) or identity.is_admin()) then
    raise exception 'Solo los admins del club' using errcode = '42501';
  end if;
  if not clubs.lock_club(p_club) then
    raise exception 'Club no encontrado' using errcode = 'P0002';
  end if;
  delete from clubs.join_requests where club_id = p_club and user_id = p_user;
  if not found then
    raise exception 'Solicitud no encontrada' using errcode = 'P0002';
  end if;
  if p_aceptar then
    insert into clubs.club_members (club_id, user_id) values (p_club, p_user) on conflict do nothing;
    perform notifications.notify(p_user, 'club_aceptado', v_uid,
      jsonb_build_object('club_id', p_club, 'nombre', (select nombre from clubs.clubs where id = p_club),
                         'route', '/clubs/' || p_club));
  end if;
  return api.list_club_requests(p_club);
end;
$$;

-- Miembros (con su rol), para que los admins puedan nombrar a otros admins.
create or replace function api.list_club_members(p_club uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  if not exists (select 1 from clubs.clubs where id = p_club) then
    raise exception 'Club no encontrado' using errcode = 'P0002';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('user', profiles.card(pr, v_uid, false), 'rol', cm.rol)
           order by cm.rol desc, cm.created_at), '[]'::jsonb)
            from clubs.club_members cm join profiles.profiles pr on pr.user_id = cm.user_id
           where cm.club_id = p_club and not social.is_blocked_between(v_uid, cm.user_id));
end;
$$;

create or replace function api.set_club_member_role(p_club uuid, p_user uuid, p_rol clubs.club_rol)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  if not (clubs.is_organizer_of(p_club, v_uid) or identity.is_admin()) then
    raise exception 'Solo los admins del club' using errcode = '42501';
  end if;
  if not clubs.lock_club(p_club) then
    raise exception 'Club no encontrado' using errcode = 'P0002';
  end if;
  if p_rol = 'miembro' and clubs.is_organizer_of(p_club, p_user)
     and not exists (select 1 from clubs.club_members
                      where club_id = p_club and rol = 'organizador' and user_id <> p_user) then
    raise exception 'El club necesita al menos una persona admin' using errcode = '22023';
  end if;
  update clubs.club_members set rol = p_rol where club_id = p_club and user_id = p_user;
  if not found then
    raise exception 'No es miembro del club' using errcode = 'P0002';
  end if;
  return api.list_club_members(p_club);
end;
$$;

-- Aviso a los admins del club cuando alguien pide entrar.
create or replace function notifications.on_join_request()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare o record; v_nombre text;
begin
  select nombre into v_nombre from clubs.clubs where id = new.club_id;
  for o in select cm.user_id from clubs.club_members cm
            where cm.club_id = new.club_id and cm.rol = 'organizador' loop
    perform notifications.notify(o.user_id, 'club_solicitud', new.user_id,
      jsonb_build_object('club_id', new.club_id, 'nombre', v_nombre,
                         'route', '/clubs/' || new.club_id || '/solicitudes'),
      'club_req:' || new.club_id::text);
  end loop;
  return null;
end;
$$;
create trigger join_requests_notify after insert on clubs.join_requests
  for each row execute function notifications.on_join_request();
revoke execute on function notifications.on_join_request() from public, anon, authenticated;

create or replace function notifications.wants_push(p_user uuid, p_tipo notifications.tipo)
returns boolean language sql stable security definer set search_path = ''
as $$
  select coalesce((
    select case
      when p_tipo = 'mensaje' then p.push_mensajes
      when p_tipo in ('nuevo_seguidor', 'recomendacion', 'comentario', 'compartido', 'club_miembro',
                      'club_solicitud', 'club_aceptado') then p.push_social
      when p_tipo in ('evento', 'evento_inscripcion', 'evento_plaza') then p.push_eventos
      when p_tipo in ('reto', 'reto_resultado') then p.push_juegos
      when p_tipo = 'novedad' then p.push_novedades
      else true end
    from notifications.preferences p where p.user_id = p_user), true);
$$;

-- ---------------------------------------------------------------- permisos --
revoke all on function
  api.create_post(uuid, text, feed.post_tipo, text[], feed.post_visibilidad, uuid, uuid, text, timestamptz, text, int, boolean),
  api.signup_post(uuid), api.cancel_post_signup(uuid), api.get_post_signups(uuid),
  api.set_post_after_media(uuid, text[]),
  api.create_club(uuid, text, text, text, double precision, double precision, text, boolean),
  api.update_club(uuid, text, text, boolean), api.join_club(uuid, text), api.cancel_club_request(uuid),
  api.leave_club(uuid), api.list_club_requests(uuid), api.resolve_club_request(uuid, uuid, boolean),
  api.list_club_members(uuid), api.set_club_member_role(uuid, uuid, clubs.club_rol)
  from public, anon;
grant execute on function
  api.create_post(uuid, text, feed.post_tipo, text[], feed.post_visibilidad, uuid, uuid, text, timestamptz, text, int, boolean),
  api.signup_post(uuid), api.cancel_post_signup(uuid), api.get_post_signups(uuid),
  api.set_post_after_media(uuid, text[]),
  api.create_club(uuid, text, text, text, double precision, double precision, text, boolean),
  api.update_club(uuid, text, text, boolean), api.join_club(uuid, text), api.cancel_club_request(uuid),
  api.leave_club(uuid), api.list_club_requests(uuid), api.resolve_club_request(uuid, uuid, boolean),
  api.list_club_members(uuid), api.set_club_member_role(uuid, uuid, clubs.club_rol)
  to authenticated, service_role;
