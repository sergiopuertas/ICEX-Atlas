-- =============================================================================
-- ICEX Atlas · Guardar publicaciones (como «Guardados» de LinkedIn)
--
-- Cada socio guarda publicaciones para leerlas después (una oferta, un evento, un artículo).
-- Es privado: nadie más ve lo que guardas y el autor no recibe aviso.
--   · feed.saved_posts (PK usuario+post) con RLS solo para su dueño.
--   · api.save_post / api.unsave_post (idempotentes) y api.get_saved_posts (keyset por fecha
--     de guardado). Solo devuelve lo que sigues pudiendo ver (bloqueos, ocultos, visibilidad).
--   · feed.post_json añade «guardado».
-- =============================================================================

create table feed.saved_posts (
  user_id    uuid not null references identity.members (user_id) on delete cascade,
  post_id    uuid not null references feed.posts (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);
create index saved_posts_user_created_idx on feed.saved_posts (user_id, created_at desc, post_id desc);
create index saved_posts_post_idx on feed.saved_posts (post_id);
alter table feed.saved_posts enable row level security;
create policy saved_posts_own on feed.saved_posts for all to authenticated
  using (user_id = (select auth.uid()) and (select identity.is_member()))
  with check (user_id = (select auth.uid()) and (select identity.is_member()));
grant select, insert, delete on feed.saved_posts to authenticated;
grant all on feed.saved_posts to service_role;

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
    'guardado', exists (select 1 from feed.saved_posts s where s.user_id = p_viewer and s.post_id = p.id),
    'autor', (select profiles.card(pr, p_viewer, social.follows_user(p_viewer, pr.user_id))
                from profiles.profiles pr where pr.user_id = p.autor_id),
    'compartido', case when p.compartido_de is null then null else (
       select jsonb_build_object('id', o.id, 'tipo', o.tipo, 'texto', o.texto, 'created_at', o.created_at,
                'autor', (select profiles.card(pr, p_viewer, false) from profiles.profiles pr where pr.user_id = o.autor_id))
         from feed.posts o where o.id = p.compartido_de and feed.can_view(o)) end,
    '_cursor', util.encode_cursor(p.created_at, p.id));
$$;

create or replace function api.save_post(p_post uuid)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  if not feed.can_view_post(p_post) then
    raise exception 'Publicación no disponible' using errcode = 'P0002';
  end if;
  insert into feed.saved_posts (user_id, post_id) values (v_uid, p_post) on conflict do nothing;
  return jsonb_build_object('guardado', true);
end;
$$;

create or replace function api.unsave_post(p_post uuid)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  delete from feed.saved_posts where user_id = v_uid and post_id = p_post;
  return jsonb_build_object('guardado', false);
end;
$$;

-- Guardados, del más reciente al más antiguo. El cursor es la fecha en que se guardó.
create or replace function api.get_saved_posts(p_cursor text default null, p_limit int default 20)
returns jsonb language plpgsql stable security invoker set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_limit int := least(greatest(coalesce(p_limit, 20), 1), 50);
  v_items jsonb;
  v_n int;
  v_last text;
begin
  -- Se pagina por lo guardado, no por lo visible: si un post guardado ya no se puede ver
  -- (borrado, oculto, bloqueo) la página sale más corta pero la lista no se corta.
  with page as (
    select s.created_at, s.post_id from feed.saved_posts s
     where s.user_id = v_uid
       and (s.created_at, s.post_id) < (coalesce(util.cursor_ts(p_cursor), 'infinity'),
                                        coalesce(util.cursor_id(p_cursor), 'ffffffff-ffff-ffff-ffff-ffffffffffff'))
     order by s.created_at desc, s.post_id desc limit v_limit)
  select coalesce(jsonb_agg(feed.post_json(p, v_uid)
                    || jsonb_build_object('_cursor', util.encode_cursor(s.created_at, s.post_id),
                                          'guardado_en', s.created_at)
                    order by s.created_at desc, s.post_id desc)
                  filter (where p.id is not null and feed.can_view(p)), '[]'::jsonb),
         count(*),
         (select util.encode_cursor(l.created_at, l.post_id) from page l
           order by l.created_at asc, l.post_id asc limit 1)
    into v_items, v_n, v_last
    from page s left join feed.posts p on p.id = s.post_id;
  return jsonb_build_object('items', v_items, 'next_cursor', case when v_n = v_limit then v_last end);
end;
$$;

revoke all on function api.save_post(uuid), api.unsave_post(uuid), api.get_saved_posts(text, int) from public, anon;
grant execute on function api.save_post(uuid), api.unsave_post(uuid), api.get_saved_posts(text, int) to authenticated;
