-- =============================================================================
-- ICEX Atlas · Orientador sin IA: buscar publicaciones y afinar (D-049)
--
-- api.search_posts busca en el feed por palabras (en español: «prácticas» encuentra «práctica», sin
-- importar las tildes) y por filtros: tipo, país, sector y antigüedad.
--   · p_textos: lo que la persona ha ido escribiendo. Dentro de cada texto basta con una palabra
--     (cuantas más coincidan, más arriba); entre textos se exigen todos: cada uno afina la búsqueda.
--   · País: lo menciona la publicación, se celebra allí o es donde está quien la escribe.
--   · Primera página: además, cuántas hay de cada tipo, país y sector, para proponer cómo afinar.
-- =============================================================================

create function feed.search_vector(p_titulo text, p_etiqueta text, p_texto text, p_lugar text)
returns tsvector language sql immutable parallel safe set search_path = ''
as $$
  select to_tsvector('pg_catalog.spanish', util.f_unaccent(
    coalesce(p_titulo, '') || ' ' || coalesce(p_etiqueta, '') || ' ' || feed.plain_text(p_texto) || ' ' || coalesce(p_lugar, '')));
$$;
grant execute on function feed.search_vector(text, text, text, text) to authenticated, service_role;

-- Guardado (como profiles.busqueda) y no solo como índice: los filtros sin texto y el orden por
-- coincidencias lo leen de muchas publicaciones, y calcularlo cada vez es lento.
alter table feed.posts add column busqueda tsvector
  generated always as (feed.search_vector(titulo, etiqueta, texto, lugar)) stored;
create index posts_busqueda_idx on feed.posts using gin (busqueda) where not oculto;

-- Palabras con significado de un texto, ya en su raíz («las prácticas en México» → {mexic,practic}).
create function feed.search_lexemes(p_texto text)
returns text[] language sql immutable parallel safe set search_path = ''
as $$ select tsvector_to_array(to_tsvector('pg_catalog.spanish', util.f_unaccent(left(coalesce(p_texto, ''), 200)))); $$;

-- security definer: con RLS, Postgres no puede usar el índice de texto (el operador @@ no es
-- «leakproof») y recorrería toda la tabla. A cambio, las reglas de feed.can_view van aquí
-- escritas por conjuntos: ni ocultas, ni con bloqueo de por medio, ni «solo seguidores» ajenas.
create function api.search_posts(
  p_textos text[] default '{}', p_tipo feed.post_tipo default null, p_pais text default null,
  p_sector text default null, p_dias int default null, p_cursor text default null, p_limit int default 10)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_limit int := least(greatest(coalesce(p_limit, 10), 1), 30);
  v_lexemas text[];
  v_q tsquery;
  v_pais text := nullif(trim(left(p_pais, 80)), '');
  v_pais_code char(2);
  v_pais_q tsquery;
  v_sector text := nullif(trim(left(p_sector, 80)), '');
  v_sector_q tsquery;
  v_c_score int := split_part(p_cursor, '|', 1)::int;
  v_c_ts timestamptz := util.cursor_ts(substr(p_cursor, strpos(p_cursor, '|') + 1));
  v_c_id uuid := util.cursor_id(substr(p_cursor, strpos(p_cursor, '|') + 1));
  v_res jsonb;
begin
  -- (palabra | palabra) & (palabra) …: un grupo por texto; los que no dicen nada no cuentan.
  select string_agg(g.q, ' & ')::tsquery into v_q
    from unnest(p_textos[1:8]) t (texto)
    cross join lateral (
      select '(' || string_agg('''' || replace(replace(l, '\', '\\'), '''', '''''') || '''', ' | ') || ')' as q
        from unnest(feed.search_lexemes(t.texto)) l) g;
  select array_agg(distinct l) into v_lexemas
    from unnest(p_textos[1:8]) t (texto) cross join lateral unnest(feed.search_lexemes(t.texto)) l;

  if v_pais is not null then
    v_pais_code := geo.pais_code(v_pais);
    -- Todos los nombres del país («EE. UU.», «Estados Unidos»…), salvo siglas de 2-3 letras.
    select string_agg('(' || q::text || ')', ' | ')::tsquery into v_pais_q
      from (select phraseto_tsquery('pg_catalog.spanish', n.nombre) q
              from (select nombre from geo.paises where pais_code = v_pais_code and length(nombre) > 3
                    union select util.normalize(v_pais)) n) x
     where numnode(q) > 0;
  end if;
  if v_sector is not null then
    v_sector_q := plainto_tsquery('pg_catalog.spanish', util.f_unaccent(v_sector));
  end if;

  -- País y sector de quien escribe se comparan una vez por persona, no por publicación.
  with autores as materialized (
    select a.user_id,
           v_pais is not null and (a.pais_code = v_pais_code or util.normalize(a.pais) = util.normalize(v_pais)) as del_pais,
           v_sector is not null and util.normalize(a.sector) = util.normalize(v_sector) as del_sector
      from profiles.profiles a
     where a.user_id <> v_uid and a.user_id not in (select social.my_blocked_ids())),
  hits as materialized (
    select p.id, p.autor_id, p.tipo, p.created_at,
           case when v_lexemas is null then 0 else
             (select count(*)::int from unnest(tsvector_to_array(p.busqueda)) w where w = any (v_lexemas)) end as score
      from feed.posts p
      join autores a on a.user_id = p.autor_id
     where not p.oculto
       and (p.visibilidad = 'socios' or p.autor_id in (select social.my_followed_ids()))
       -- Un evento que ya pasó no sirve como recomendación.
       and not (p.tipo = 'evento' and p.fecha_inicio is not null and p.fecha_inicio < now() - interval '1 day')
       and (v_q is null or p.busqueda @@ v_q)
       and (p_tipo is null or p.tipo = p_tipo)
       and (p_dias is null or p.created_at >= now() - make_interval(days => p_dias))
       and (v_pais is null
            or a.del_pais
            or p.busqueda @@ v_pais_q
            or (p.lugar is not null and exists (select 1 from geo.ciudades c
                        where c.nombre = geo.norm(split_part(p.lugar, ',', 1)) and c.pais_code = v_pais_code)))
       and (v_sector is null
            or a.del_sector
            or p.busqueda @@ v_sector_q)),
  page as (
    select h.* from hits h
     where p_cursor is null or (h.score, h.created_at, h.id) < (v_c_score, v_c_ts, v_c_id)
     order by h.score desc, h.created_at desc, h.id desc
     limit v_limit + 1),
  shown as (select * from page order by score desc, created_at desc, id desc limit v_limit)
  select jsonb_build_object(
    'items', coalesce((select jsonb_agg(feed.post_json(p, v_uid) order by s.score desc, s.created_at desc, s.id desc)
                         from shown s join feed.posts p on p.id = s.id), '[]'::jsonb),
    'total', (select count(*) from hits),
    'next_cursor', case when (select count(*) from page) > v_limit then
       (select s.score || '|' || util.encode_cursor(s.created_at, s.id) from shown s
         order by s.score, s.created_at, s.id limit 1) end)
    || case when p_cursor is not null then '{}'::jsonb else jsonb_build_object('facetas', jsonb_build_object(
      'tipos', coalesce((select jsonb_agg(jsonb_build_object('valor', f.tipo, 'n', f.n) order by f.n desc, f.tipo)
                 from (select h.tipo, count(*) n from hits h group by 1) f), '[]'::jsonb),
      'paises', coalesce((select jsonb_agg(jsonb_build_object('valor', f.pais, 'n', f.n) order by f.n desc, f.pais)
                 from (select a.pais, count(*) n from hits h join profiles.profiles a on a.user_id = h.autor_id
                        where a.pais <> '' group by 1 order by 2 desc, 1 limit 6) f), '[]'::jsonb),
      'sectores', coalesce((select jsonb_agg(jsonb_build_object('valor', f.sector, 'n', f.n) order by f.n desc, f.sector)
                 from (select a.sector, count(*) n from hits h join profiles.profiles a on a.user_id = h.autor_id
                        where a.sector <> '' group by 1 order by 2 desc, 1 limit 6) f), '[]'::jsonb))) end
    into v_res;
  return v_res;
end;
$$;
revoke execute on function api.search_posts(text[], feed.post_tipo, text, text, int, text, int) from public, anon;
grant execute on function api.search_posts(text[], feed.post_tipo, text, text, int, text, int) to authenticated;

-- «Exportar mis datos» vuelca cada publicación entera: sin la columna interna de búsqueda. Se
-- retoca la definición vigente (en vez de copiarla) para no deshacer cambios de otras migraciones.
do $$
declare
  v_def text := pg_get_functiondef('api.export_my_data()'::regprocedure);
  v_new text := replace(v_def, 'jsonb_agg(to_jsonb(p)), ''[]'') from feed.posts p',
                               'jsonb_agg(to_jsonb(p) - ''busqueda''), ''[]'') from feed.posts p');
begin
  if v_new = v_def then
    raise exception 'export_my_data ha cambiado: quita a mano feed.posts.busqueda de la exportación';
  end if;
  execute v_new;
end $$;
