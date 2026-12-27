-- =============================================================================
-- ICEX Atlas · Listas por lotes y reparto acotado (objetivo: 1.000 socios activos)
--
--   1) Clubs, miembros, solicitudes e inscritos se piden por páginas (funciones *_page). Las
--      versiones sin paginar siguen para las betas ya instaladas, pero con un tope de filas.
--   2) get_comments: la 2.ª página de una publicación muy comentada recorría todos sus
--      comentarios comprobando permisos uno a uno (2.000 comentarios ≈ 500 ms). Ahora el
--      permiso sobre la publicación se comprueba una vez y se entra por índice.
--   3) list_conversations devuelve el total de chats: la app ya no los tiene todos cargados.
--   4) Resultados de pasatiempos: el aviso en tiempo real va solo a quien está conectado. Antes
--      se enviaba a toda la red de quien jugaba, estuviera o no en la app.
--   5) El historial de pg_cron se purga: crecía sin límite (una tarea corre cada 10 s).
--   6) mention_suggestions (se llama en cada letra tras «@») montaba 100 tarjetas para enseñar 8
--      y volvía a normalizar miles de nombres.
--
-- Cursores de las funciones nuevas: array JSON con la clave de orden de la última fila. Son
-- opacos para la app.
-- =============================================================================

-- ------------------------------------------------------------ 1. por páginas --

-- Clubs: primero los míos y después por país, ciudad y nombre.
create or replace function api.list_clubs_page(
  p_query text default null, p_cursor text default null, p_limit int default 30)
returns jsonb language plpgsql stable security invoker set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_limit int := least(greatest(coalesce(p_limit, 30), 1), 100);
  v_q text := nullif(util.normalize(trim(coalesce(p_query, ''))), '');
  v_cur jsonb := p_cursor::jsonb;
  v_items jsonb;
  v_next text;
begin
  with rows as (
    select c as club,
           not exists (select 1 from clubs.club_members cm where cm.club_id = c.id and cm.user_id = v_uid) as ajeno
      from clubs.clubs c
     where v_q is null
        or position(v_q in util.normalize(c.nombre || ' ' || c.ciudad || ' ' || c.pais)) > 0),
  page as (
    select r.*, row_number() over (order by r.ajeno, (r.club).pais, (r.club).ciudad, (r.club).nombre, (r.club).id) as n
      from rows r
     where v_cur is null
        or (r.ajeno, (r.club).pais, (r.club).ciudad, (r.club).nombre, (r.club).id)
           > ((v_cur ->> 0)::boolean, v_cur ->> 1, v_cur ->> 2, v_cur ->> 3, (v_cur ->> 4)::uuid)
     order by n limit v_limit)
  select coalesce(jsonb_agg(clubs.club_json(p.club, v_uid) order by p.n), '[]'::jsonb),
         max(jsonb_build_array(p.ajeno, (p.club).pais, (p.club).ciudad, (p.club).nombre, (p.club).id)::text)
           filter (where p.n = v_limit)
    into v_items, v_next
    from page p;
  return jsonb_build_object('items', v_items, 'next_cursor', v_next);
end;
$$;

-- Miembros: admins primero y después por antigüedad.
create or replace function api.list_club_members_page(
  p_club uuid, p_cursor text default null, p_limit int default 30)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_limit int := least(greatest(coalesce(p_limit, 30), 1), 100);
  v_cur jsonb := p_cursor::jsonb;
  v_blocked uuid[];
  v_items jsonb;
  v_next text;
begin
  if not exists (select 1 from clubs.clubs where id = p_club) then
    raise exception 'Club no encontrado' using errcode = 'P0002';
  end if;
  select coalesce(array_agg(b), '{}') into v_blocked from social.my_blocked_ids() b;
  with page as (
    select cm.user_id, cm.rol, cm.created_at, cm.rol <> 'organizador' as socio,
           row_number() over (order by cm.rol <> 'organizador', cm.created_at, cm.user_id) as n
      from clubs.club_members cm
     where cm.club_id = p_club
       and not (cm.user_id = any (v_blocked))
       and (v_cur is null or (cm.rol <> 'organizador', cm.created_at, cm.user_id)
              > ((v_cur ->> 0)::boolean, (v_cur ->> 1)::timestamptz, (v_cur ->> 2)::uuid))
     order by n limit v_limit)
  select coalesce(jsonb_agg(jsonb_build_object('user', profiles.card(pr, v_uid, false), 'rol', p.rol) order by p.n), '[]'::jsonb),
         max(jsonb_build_array(p.socio, p.created_at, p.user_id)::text) filter (where p.n = v_limit)
    into v_items, v_next
    from page p join profiles.profiles pr on pr.user_id = p.user_id;
  return jsonb_build_object('items', v_items, 'next_cursor', v_next);
end;
$$;

-- Solicitudes de entrada, de la más antigua a la más reciente (solo admins del club).
create or replace function api.list_club_requests_page(
  p_club uuid, p_cursor text default null, p_limit int default 30)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_limit int := least(greatest(coalesce(p_limit, 30), 1), 100);
  v_cur jsonb := p_cursor::jsonb;
  v_items jsonb;
  v_next text;
begin
  if not (clubs.is_organizer_of(p_club, v_uid) or identity.is_admin()) then
    raise exception 'Solo los admins del club' using errcode = '42501';
  end if;
  with page as (
    select r.user_id, r.mensaje, r.created_at, row_number() over (order by r.created_at, r.user_id) as n
      from clubs.join_requests r
     where r.club_id = p_club
       and (v_cur is null or (r.created_at, r.user_id) > ((v_cur ->> 0)::timestamptz, (v_cur ->> 1)::uuid))
     order by n limit v_limit)
  select coalesce(jsonb_agg(jsonb_build_object('user', profiles.card(pr, v_uid, false), 'mensaje', p.mensaje,
                                               'created_at', p.created_at) order by p.n), '[]'::jsonb),
         max(jsonb_build_array(p.created_at, p.user_id)::text) filter (where p.n = v_limit)
    into v_items, v_next
    from page p join profiles.profiles pr on pr.user_id = p.user_id;
  return jsonb_build_object('items', v_items, 'next_cursor', v_next);
end;
$$;

-- Quién se ha apuntado a un evento u oferta: solo la autora (y administración).
create or replace function api.get_post_signups_page(
  p_post uuid, p_cursor text default null, p_limit int default 30)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_limit int := least(greatest(coalesce(p_limit, 30), 1), 100);
  v_cur jsonb := p_cursor::jsonb;
  v_items jsonb;
  v_next text;
begin
  if not exists (select 1 from feed.posts p where p.id = p_post and (p.autor_id = v_uid or identity.is_admin())) then
    raise exception 'Solo quien publica ve las inscripciones' using errcode = '42501';
  end if;
  with page as (
    select s.user_id, s.created_at, row_number() over (order by s.created_at, s.user_id) as n
      from feed.post_signups s
     where s.post_id = p_post
       and (v_cur is null or (s.created_at, s.user_id) > ((v_cur ->> 0)::timestamptz, (v_cur ->> 1)::uuid))
     order by n limit v_limit)
  select coalesce(jsonb_agg(profiles.card(pr, v_uid, false) order by p.n), '[]'::jsonb),
         max(jsonb_build_array(p.created_at, p.user_id)::text) filter (where p.n = v_limit)
    into v_items, v_next
    from page p join profiles.profiles pr on pr.user_id = p.user_id;
  return jsonb_build_object('items', v_items, 'next_cursor', v_next);
end;
$$;

revoke execute on function
  api.list_clubs_page(text, text, int), api.list_club_members_page(uuid, text, int),
  api.list_club_requests_page(uuid, text, int), api.get_post_signups_page(uuid, text, int)
  from public, anon;
grant execute on function
  api.list_clubs_page(text, text, int), api.list_club_members_page(uuid, text, int),
  api.list_club_requests_page(uuid, text, int), api.get_post_signups_page(uuid, text, int)
  to authenticated, service_role;

-- Versiones antiguas (betas ya instaladas, y respuesta de aceptar solicitudes y cambiar roles):
-- misma forma, con un tope de 100 filas.
create or replace function api.list_clubs(p_query text default null)
returns jsonb language sql stable security invoker set search_path = ''
as $$ select api.list_clubs_page(p_query, null, 100) -> 'items'; $$;

create or replace function api.list_club_members(p_club uuid)
returns jsonb language sql stable security invoker set search_path = ''
as $$ select api.list_club_members_page(p_club, null, 100) -> 'items'; $$;

create or replace function api.list_club_requests(p_club uuid)
returns jsonb language sql stable security invoker set search_path = ''
as $$ select api.list_club_requests_page(p_club, null, 100) -> 'items'; $$;

create or replace function api.get_post_signups(p_post uuid)
returns jsonb language sql stable security invoker set search_path = ''
as $$ select api.get_post_signups_page(p_post, null, 100) -> 'items'; $$;

-- ------------------------------------------------------------- 2. comentarios --
-- definer: aplica las mismas reglas que la política comments_select, pero una vez por consulta
-- (permiso sobre la publicación, moderación y bloqueos) en lugar de una vez por comentario.
create or replace function api.get_comments(p_post uuid, p_cursor text default null, p_limit int default 30)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_limit int := least(greatest(coalesce(p_limit, 30), 1), 100);
  v_ts timestamptz := coalesce(util.cursor_ts(p_cursor), '-infinity'::timestamptz);
  v_id uuid := coalesce(util.cursor_id(p_cursor), '00000000-0000-0000-0000-000000000000'::uuid);
  v_mod boolean := identity.is_moderator();
  v_blocked uuid[];
  v_items jsonb;
begin
  if not feed.can_view_post(p_post) then
    return jsonb_build_object('items', '[]'::jsonb, 'next_cursor', null);
  end if;
  select coalesce(array_agg(b), '{}') into v_blocked from social.my_blocked_ids() b;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', c.id, 'post_id', c.post_id, 'texto', c.texto, 'created_at', c.created_at,
           'autor', (select profiles.card(pr, v_uid, false) from profiles.profiles pr where pr.user_id = c.autor_id),
           '_cursor', util.encode_cursor(c.created_at, c.id))
         order by c.created_at, c.id), '[]'::jsonb)
    into v_items
    from (select * from feed.comments c
           where c.post_id = p_post
             and (c.created_at, c.id) > (v_ts, v_id)
             and (not c.oculto or c.autor_id = v_uid or v_mod)
             and not (c.autor_id = any (v_blocked))
           order by c.created_at, c.id limit v_limit) c;
  return jsonb_build_object('items', v_items,
    'next_cursor', case when jsonb_array_length(v_items) = v_limit then v_items -> (v_limit - 1) ->> '_cursor' end);
end;
$$;

-- ------------------------------------------------------------------- 3. chats --
create or replace function api.list_conversations(
  p_categoria messaging.categoria default null, p_cursor text default null, p_limit int default 30)
returns jsonb language plpgsql stable security invoker set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_limit int := least(greatest(coalesce(p_limit, 30), 1), 100);
  v_ts timestamptz := coalesce(util.cursor_ts(p_cursor), 'infinity'::timestamptz);
  v_id uuid := coalesce(util.cursor_id(p_cursor), 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid);
  v_items jsonb;
begin
  select coalesce(jsonb_agg(x.j order by x.ts desc, x.id desc), '[]'::jsonb) into v_items
  from (
    select c.id, coalesce(c.ultimo_mensaje_en, c.created_at) as ts,
           jsonb_build_object(
             'id', c.id, 'categoria', c.categoria, 'tipo', c.tipo,
             'ultimo_mensaje_en', c.ultimo_mensaje_en, 'ultimo_mensaje_preview', c.ultimo_mensaje_preview,
             'ultimo_mensaje_id', c.ultimo_mensaje_id,
             'no_leidos', me.no_leidos, 'silenciado', me.silenciado,
             'otro', (select profiles.card(pr, v_uid, false) || jsonb_build_object('ultimo_leido_id', o.ultimo_leido_id)
                        from messaging.conversation_members o join profiles.profiles pr on pr.user_id = o.user_id
                       where o.conversation_id = c.id and o.user_id <> v_uid limit 1),
             '_cursor', util.encode_cursor(coalesce(c.ultimo_mensaje_en, c.created_at), c.id)) as j
      from messaging.conversation_members me
      join messaging.conversations c on c.id = me.conversation_id
     where me.user_id = v_uid and not me.archivado
       and (p_categoria is null or c.categoria = p_categoria)
       and (coalesce(c.ultimo_mensaje_en, c.created_at), c.id) < (v_ts, v_id)
     order by coalesce(c.ultimo_mensaje_en, c.created_at) desc, c.id desc
     limit v_limit) x;
  return jsonb_build_object('items', v_items,
    -- Solo en la primera página: la app conserva el total mientras pagina.
    'total', case when p_cursor is null then
      (select count(*) from messaging.conversation_members me
         join messaging.conversations c on c.id = me.conversation_id
        where me.user_id = v_uid and not me.archivado
          and (p_categoria is null or c.categoria = p_categoria)) end,
    'total_no_leidos', (select coalesce(sum(no_leidos), 0) from messaging.conversation_members where user_id = v_uid),
    'next_cursor', case when jsonb_array_length(v_items) = v_limit then v_items -> (v_limit - 1) ->> '_cursor' end);
end;
$$;

-- ------------------------------------------------- 4. resultados de pasatiempos --
-- A quien juega y a la gente de su red que está ahora mismo en la app (heartbeat reciente: la
-- app late cada 60 s). El resto ve el ranking al día al abrirlo.
create or replace function games.notify_result()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and new.puntuacion is not distinct from old.puntuacion
     and new.tiempo_ms is not distinct from old.tiempo_ms then
    return new;
  end if;
  perform realtime.send(jsonb_build_object('juego', new.juego, 'fecha', new.fecha),
            'games.result', 'user:' || x.user_id::text, true)
     from (select new.user_id
           union
           select m.user_id
             from (select f.seguidor_id as id from social.follows f where f.seguido_id = new.user_id
                   union
                   select f.seguido_id from social.follows f where f.seguidor_id = new.user_id) red
             join identity.members m on m.user_id = red.id
            where m.last_seen_at > now() - interval '90 seconds') x;
  return new;
end;
$$;

-- ------------------------------------------------------- 5. historial de cron --
select cron.unschedule('cron-history-purge') where exists (select 1 from cron.job where jobname = 'cron-history-purge');
select cron.schedule('cron-history-purge', '20 3 * * *',
  $$delete from cron.job_run_details where end_time < now() - interval '3 days'$$);

-- ------------------------------------------------- 6. sugerencias al escribir «@» --

create or replace function api.mention_suggestions(p_query text default '', p_limit int default 8)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_q text := util.normalize(trim(coalesce(p_query, '')));
  v_limit int := least(greatest(coalesce(p_limit, 8), 1), 20);
  v_people jsonb;
  v_clubs jsonb;
begin
  if char_length(v_q) > 60 then v_q := left(v_q, 60); end if;
  -- «busqueda» empieza por el nombre ya normalizado: que la coincidencia empiece dentro del
  -- nombre se sabe por su posición, sin volver a normalizar miles de nombres en cada letra.
  with net as materialized (
    select f.seguido_id as id from social.follows f where f.seguidor_id = v_uid
    union select f.seguidor_id from social.follows f where f.seguido_id = v_uid),
  candidates as (
    -- Tu red (no hace falta índice: es acotada).
    (select p.user_id, p.nombre, true as mine, starts_with(p.busqueda, v_q) as starts from profiles.profiles p join net on net.id = p.user_id
      where v_q = '' or strpos(p.busqueda, v_q) between 1 and char_length(p.nombre)
      order by p.nombre limit 50)
    union all
    -- El resto: índice trigram de búsqueda (solo con 2+ letras).
    (select p.user_id, p.nombre, false, starts_with(p.busqueda, v_q) from profiles.profiles p
      where char_length(v_q) >= 2 and p.busqueda like '%' || v_q || '%'
        and strpos(p.busqueda, v_q) <= char_length(p.nombre)
      order by p.seguidores_count desc, p.user_id limit 50)),
  -- Primero se eligen los que salen y solo a esos se les monta la tarjeta.
  chosen as (
    select c.user_id, c.nombre, bool_or(c.mine) as mine, c.starts
      from candidates c
      join identity.members m on m.user_id = c.user_id and m.status = 'active'
     where c.user_id <> v_uid and not social.is_blocked_between(v_uid, c.user_id)
     group by c.user_id, c.nombre, c.starts
     order by mine desc, starts desc, c.nombre, c.user_id
     limit v_limit)
  select coalesce(jsonb_agg(profiles.card(p, v_uid, c.mine) order by c.mine desc, c.starts desc, c.nombre, c.user_id),
                  '[]'::jsonb)
    into v_people
    from chosen c join profiles.profiles p on p.user_id = c.user_id;

  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'nombre', c.nombre, 'ciudad', c.ciudad, 'pais', c.pais,
                    'miembros_count', c.miembros_count) order by c.mine desc, c.nombre), '[]'::jsonb)
    into v_clubs
    from (select x.id, x.nombre, x.ciudad, x.pais, x.miembros_count, x.mine
            from (select c.id, c.nombre, c.ciudad, c.pais, c.miembros_count,
                         exists (select 1 from clubs.club_members cm where cm.club_id = c.id and cm.user_id = v_uid) as mine
                    from clubs.clubs c
                   where v_q = '' or util.normalize(c.nombre || ' ' || c.ciudad) like '%' || v_q || '%') x
           order by x.mine desc, x.nombre limit 5) c;
  return jsonb_build_object('socios', v_people, 'clubs', v_clubs);
end;
$$;
