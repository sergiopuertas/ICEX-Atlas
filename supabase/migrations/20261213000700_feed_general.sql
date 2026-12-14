-- Feed «General»: todas las publicaciones visibles de la comunidad, sigas o no a quien las
-- escribe (el de «Siguiendo» sigue siendo api.get_feed). Misma forma de respuesta y misma
-- paginación por cursor; la visibilidad la decide RLS (security invoker): bloqueos, ocultas y
-- publicaciones solo para seguidores quedan fuera igual que en el resto de la app.
create or replace function api.get_feed_general(p_cursor text default null, p_limit int default 20)
returns jsonb language plpgsql stable security invoker set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_limit int := least(greatest(coalesce(p_limit, (config.get('feed.page_size', '20'))::int), 1), 50);
  v_ts timestamptz := coalesce(util.cursor_ts(p_cursor), 'infinity'::timestamptz);
  v_id uuid := coalesce(util.cursor_id(p_cursor), 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid);
  v_items jsonb;
  v_pinned jsonb := '[]'::jsonb;
begin
  -- Recorre posts_created_idx (created_at desc, id desc) where not oculto.
  select coalesce(jsonb_agg(feed.post_json(pg, v_uid) order by pg.created_at desc, pg.id desc), '[]'::jsonb)
    into v_items
    from (select p.* from feed.posts p
           where not p.oculto
             and (p.created_at, p.id) < (v_ts, v_id)
             and not (p.tipo = 'novedad_oficial' and p.fijado)
           order by p.created_at desc, p.id desc
           limit v_limit) pg;

  if p_cursor is null then
    select coalesce(jsonb_agg(feed.post_json(p, v_uid) order by p.created_at desc), '[]'::jsonb)
      into v_pinned
      from (select * from feed.posts p
             where p.tipo = 'novedad_oficial' and p.fijado and not p.oculto
             order by p.created_at desc limit 3) p;
  end if;

  return jsonb_build_object(
    'items', v_items,
    'destacadas', v_pinned,
    'next_cursor', case when jsonb_array_length(v_items) = v_limit then v_items -> (v_limit - 1) ->> '_cursor' end);
end;
$$;

revoke execute on function api.get_feed_general(text, int) from public, anon;
grant execute on function api.get_feed_general(text, int) to authenticated;
