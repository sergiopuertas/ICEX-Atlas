-- Mapa: filtro «Mi red» (a quien sigues y quien te sigue) además de «Toda la comunidad».
-- Con la red activada siempre se calcula en vivo (la rejilla precalculada es de todos).
drop function if exists api.map_clusters(int, double precision, double precision, double precision,
  double precision, profiles.fase[], boolean);

create or replace function api.map_clusters(
  p_zoom int, p_west double precision, p_south double precision,
  p_east double precision, p_north double precision,
  p_fases profiles.fase[] default null, p_include_clubs boolean default true,
  p_red boolean default false)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_zoom int := least(greatest(coalesce(p_zoom, 2), 0), 18);
  v_cell double precision := 360.0 / power(2, v_zoom) / 3.0;
  v_w double precision := greatest(p_west, -180);
  v_s double precision := greatest(p_south, -85);
  v_e double precision := least(p_east, 180);
  v_n double precision := least(p_north, 85);
  v_env extensions.geometry;
  v_blocked uuid[];
  v_clusters jsonb;
  v_clubs jsonb := '[]'::jsonb;
  v_me jsonb;
begin
  -- Envolvente (sin cruzar el antimeridiano; el cliente parte la vista si hace falta).
  v_env := extensions.st_makeenvelope(v_w, v_s, v_e, v_n, 4326);
  select coalesce(array_agg(b), '{}') into v_blocked from social.my_blocked_ids() b;

  -- «Mi red» siempre va en vivo: la rejilla precalculada cuenta a toda la comunidad.
  if v_cell >= 1.0 and not coalesce(p_red, false) and profiles.aggregates_fresh() then
    -- Continente / mundo: re-agrupar la rejilla precalculada (miles de filas, no todos los socios).
    with g as (
      select * from profiles.map_grid mg
       where (p_fases is null or mg.fase = any (p_fases))
         and (mg.cell_x + 0.5) * 0.25 between v_w and v_e
         and (mg.cell_y + 0.5) * 0.25 between v_s and v_n),
    cells as (
      select sum(n)::int as n, sum(sum_lat) / sum(n) as lat, sum(sum_lng) / sum(n) as lng,
             any_value(any_user) as uno
        from g group by floor((cell_x + 0.5) * 0.25 / v_cell), floor((cell_y + 0.5) * 0.25 / v_cell)),
    shown as (
      select c.*, case when c.n = 1 then (
               -- Celda de un solo socio: comprobación en vivo antes de enseñar su ficha.
               select jsonb_build_object('user_id', p.user_id, 'slug', p.slug, 'nombre', p.nombre, 'fase', p.fase,
                        'promocion', p.promocion, 'foto_path', p.foto_path, 'ciudad', p.ciudad, 'pais', p.pais)
                 from profiles.profiles p
                 join identity.members m on m.user_id = p.user_id and m.status = 'active'
                where p.user_id = c.uno and p.ubicacion is not null
                  and coalesce(p.visibilidad ->> 'ubicacion', 'socios') = 'socios'
                  and p.user_id <> all (v_blocked)) end as alumni
        from cells c)
    select coalesce(jsonb_agg(jsonb_build_object(
             'lat', round(s.lat::numeric, 4), 'lng', round(s.lng::numeric, 4), 'count', s.n,
             'alumni', s.alumni) order by s.n desc), '[]'::jsonb)
      into v_clusters
      from shown s
     where s.n > 1 or s.alumni is not null;
  else
    -- Ciudad / región (o caché no disponible): en vivo, con el índice espacial.
    with pts as (
      select p.user_id, p.ubicacion::extensions.geometry as g
        from profiles.profiles p
        join identity.members m on m.user_id = p.user_id and m.status = 'active'
       where p.ubicacion is not null
         and extensions.st_intersects(p.ubicacion::extensions.geometry, v_env)
         and p.user_id <> v_uid    -- uno mismo va aparte, con su propio icono
         and coalesce(p.visibilidad ->> 'ubicacion', 'socios') = 'socios'
         and (p_fases is null or p.fase = any (p_fases))
         and p.user_id <> all (v_blocked)
         and (not coalesce(p_red, false) or exists (
               select 1 from social.follows f
                where (f.seguidor_id = v_uid and f.seguido_id = p.user_id)
                   or (f.seguidor_id = p.user_id and f.seguido_id = v_uid)))),
    cells as (
      select count(*) as n, avg(extensions.st_y(g)) as lat, avg(extensions.st_x(g)) as lng,
             any_value(user_id) as uno
        from pts group by extensions.st_snaptogrid(g, v_cell))
    select coalesce(jsonb_agg(jsonb_build_object(
             'lat', round(c.lat::numeric, 4), 'lng', round(c.lng::numeric, 4), 'count', c.n,
             'alumni', case when c.n = 1 then (
                select jsonb_build_object('user_id', p.user_id, 'slug', p.slug, 'nombre', p.nombre, 'fase', p.fase,
                         'promocion', p.promocion, 'foto_path', p.foto_path, 'ciudad', p.ciudad, 'pais', p.pais)
                  from profiles.profiles p where p.user_id = c.uno) end) order by c.n desc), '[]'::jsonb)
      into v_clusters from cells c;
  end if;

  if p_include_clubs then
    select coalesce(jsonb_agg(jsonb_build_object(
             'id', c.id, 'nombre', c.nombre, 'ciudad', c.ciudad, 'pais', c.pais,
             'lat', extensions.st_y(c.ubicacion::extensions.geometry),
             'lng', extensions.st_x(c.ubicacion::extensions.geometry),
             'miembros_count', c.miembros_count)), '[]'::jsonb)
      into v_clubs
      from clubs.clubs c
     where extensions.st_intersects(c.ubicacion::extensions.geometry, v_env);
  end if;

  -- Tu propio punto (aunque tengas la ubicación oculta para los demás).
  select jsonb_build_object('lat', round(extensions.st_y(p.ubicacion::extensions.geometry)::numeric, 4),
           'lng', round(extensions.st_x(p.ubicacion::extensions.geometry)::numeric, 4),
           'user_id', p.user_id, 'slug', p.slug, 'nombre', p.nombre, 'fase', p.fase,
           'promocion', p.promocion, 'foto_path', p.foto_path, 'ciudad', p.ciudad, 'pais', p.pais)
    into v_me
    from profiles.profiles p where p.user_id = v_uid and p.ubicacion is not null;

  return jsonb_build_object('zoom', v_zoom, 'cell_deg', v_cell,
    'total', (select coalesce(sum((c ->> 'count')::int), 0) from jsonb_array_elements(v_clusters) c),
    'clusters', v_clusters, 'clubs', v_clubs, 'me', v_me);
end;
$$;

revoke execute on function api.map_clusters(int, double precision, double precision, double precision,
  double precision, profiles.fase[], boolean, boolean) from public, anon;
grant execute on function api.map_clusters(int, double precision, double precision, double precision,
  double precision, profiles.fase[], boolean, boolean) to authenticated;
