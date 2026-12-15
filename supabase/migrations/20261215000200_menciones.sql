-- =============================================================================
-- ICEX Atlas · Menciones a socios y clubs en las publicaciones
--
-- Formato en el texto (lo escribe la app al elegir de la lista que sale con «@»):
--   @[Ana Ortega](u:<user_id>)   ·   @[Club Lima](c:<club_id>)
-- El texto sigue siendo la fuente de verdad (se ve igual en todas partes y no hay offsets que
-- se descuadren); al publicar, un trigger lo lee, guarda las menciones válidas en
-- feed.post_mentions y avisa a cada socio mencionado que pueda ver la publicación.
--   · Como mucho 20 menciones por publicación (las demás quedan como texto).
--   · No se avisa a quien tiene un bloqueo con el autor ni a quien no puede ver el post
--     (publicación solo para seguidores de alguien a quien no sigue).
--   · api.mention_suggestions: lo que ofrece la app al escribir «@»: primero tu red
--     (a quien sigues y quien te sigue), luego el resto de socios, y clubs por nombre.
-- =============================================================================

create table feed.post_mentions (
  post_id    uuid not null references feed.posts (id) on delete cascade,
  tipo       text not null check (tipo in ('socio', 'club')),
  target_id  uuid not null,
  created_at timestamptz not null default now(),
  primary key (post_id, target_id)
);
-- «Publicaciones en las que te mencionan» y borrado de cuentas.
create index post_mentions_target_idx on feed.post_mentions (target_id, created_at desc);
alter table feed.post_mentions enable row level security;
create policy post_mentions_select on feed.post_mentions for select to authenticated
  using (feed.can_view_post(post_id));
grant select on feed.post_mentions to authenticated;
grant all on feed.post_mentions to service_role;

-- ¿Puede p_viewer ver la publicación? (feed.can_view usa el usuario de la sesión).
create or replace function feed.can_view_as(p feed.posts, p_viewer uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select identity.is_member_id(p_viewer)
     and not p.oculto
     and not social.is_blocked_between(p_viewer, p.autor_id)
     and (p.visibilidad = 'socios' or p.autor_id = p_viewer or social.follows_user(p_viewer, p.autor_id));
$$;
revoke execute on function feed.can_view_as(feed.posts, uuid) from public, anon, authenticated;
grant execute on function feed.can_view_as(feed.posts, uuid) to service_role;

-- Menciones del texto, en orden de aparición y sin repetir: (tipo, id, nombre escrito).
create or replace function feed.parse_mentions(p_texto text)
returns table (tipo text, target_id uuid, nombre text)
language sql immutable parallel safe set search_path = ''
as $$
  select distinct on (m.id) m.tipo, m.id, m.nombre
    from (select case r[2] when 'u' then 'socio' else 'club' end as tipo, r[3]::uuid as id, r[1] as nombre, n
            from regexp_matches(coalesce(p_texto, ''),
                   '@\[([^\]\[]{1,120})\]\((u|c):([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\)',
                   'g') with ordinality as t(r, n)) m
   order by m.id, m.n;
$$;

-- Texto sin el marcado de menciones («@[Ana](u:…)» → «@Ana»): vistas previas, push, búsqueda.
create or replace function feed.plain_text(p_texto text)
returns text language sql immutable parallel safe set search_path = ''
as $$
  select regexp_replace(coalesce(p_texto, ''),
    '@\[([^\]\[]{1,120})\]\((u|c):[0-9a-fA-F-]{36}\)', '@\1', 'g');
$$;
grant execute on function feed.parse_mentions(text), feed.plain_text(text) to authenticated, service_role;

create or replace function feed.on_post_mentions()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare r record;
begin
  if new.texto is null or position('@[' in new.texto) = 0 then return null; end if;
  for r in
    select m.tipo, m.target_id from feed.parse_mentions(new.texto) m
     where (m.tipo = 'socio' and m.target_id <> new.autor_id
            and exists (select 1 from identity.members x where x.user_id = m.target_id and x.status = 'active'))
        or (m.tipo = 'club' and exists (select 1 from clubs.clubs c where c.id = m.target_id))
     limit 20
  loop
    insert into feed.post_mentions (post_id, tipo, target_id) values (new.id, r.tipo, r.target_id)
    on conflict do nothing;
    if r.tipo = 'socio' and feed.can_view_as(new, r.target_id) then
      perform notifications.notify(r.target_id, 'mencion', new.autor_id,
        jsonb_build_object('post_id', new.id), 'mencion:' || new.id::text);
    end if;
  end loop;
  return null;
end;
$$;
revoke execute on function feed.on_post_mentions() from public, anon, authenticated;
create trigger posts_mentions after insert on feed.posts
  for each row execute function feed.on_post_mentions();

-- Push de menciones: preferencia «actividad social», como comentarios y recomendaciones.
create or replace function notifications.wants_push(p_user uuid, p_tipo notifications.tipo)
returns boolean language sql stable security definer set search_path = ''
as $$
  select coalesce((
    select case
      when p_tipo = 'mensaje' then p.push_mensajes
      when p_tipo in ('nuevo_seguidor', 'recomendacion', 'comentario', 'compartido', 'club_miembro',
                      'club_solicitud', 'club_aceptado', 'mencion') then p.push_social
      when p_tipo in ('evento', 'evento_inscripcion', 'evento_plaza') then p.push_eventos
      when p_tipo in ('reto', 'reto_resultado') then p.push_juegos
      when p_tipo = 'novedad' then p.push_novedades
      else true end
    from notifications.preferences p where p.user_id = p_user), true);
$$;

-- Sugerencias al escribir «@». Socios: tu red primero (sigues o te siguen), luego el resto;
-- sin bloqueos ni bajas. Clubs: por nombre o ciudad, los tuyos primero.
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
  with net as (
    select f.seguido_id as id from social.follows f where f.seguidor_id = v_uid
    union select f.seguidor_id from social.follows f where f.seguido_id = v_uid),
  candidates as (
    -- Tu red (no hace falta índice: es acotada).
    (select p.user_id, true as mine from profiles.profiles p join net on net.id = p.user_id
      where v_q = '' or util.normalize(p.nombre) like '%' || v_q || '%'
      order by p.nombre limit 50)
    union all
    -- El resto: índice trigram de búsqueda (solo con 2+ letras).
    (select p.user_id, false from profiles.profiles p
      where char_length(v_q) >= 2 and p.busqueda like '%' || v_q || '%'
        and util.normalize(p.nombre) like '%' || v_q || '%'
      order by p.seguidores_count desc, p.user_id limit 50))
  select coalesce(jsonb_agg(x.j order by x.mine desc, x.starts desc, x.nombre), '[]'::jsonb) into v_people
    from (select distinct on (p.user_id) profiles.card(p, v_uid, c.mine) as j, c.mine,
                 util.normalize(p.nombre) like v_q || '%' as starts, p.nombre
            from candidates c
            join profiles.profiles p on p.user_id = c.user_id
            join identity.members m on m.user_id = p.user_id and m.status = 'active'
           where p.user_id <> v_uid and not social.is_blocked_between(v_uid, p.user_id)
           order by p.user_id, c.mine desc) x;
  v_people := coalesce((select jsonb_agg(e order by n) from jsonb_array_elements(v_people) with ordinality as t(e, n)
                         where n <= v_limit), '[]'::jsonb);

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
revoke execute on function api.mention_suggestions(text, int) from public, anon;
grant execute on function api.mention_suggestions(text, int) to authenticated;
