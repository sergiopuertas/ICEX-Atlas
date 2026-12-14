-- Ranking de pasatiempos: «tu red» son las personas a las que sigues Y las que te siguen.
-- Antes solo contaban las que tú sigues, así que si Ana te seguía pero tú a ella no, ella te
-- veía en su ranking y tú a ella no: cada uno veía una clasificación distinta.

create or replace function games.can_see_player(p_user uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select p_user = (select auth.uid())
      or (exists (select 1 from social.follows f
                   where (f.seguidor_id = (select auth.uid()) and f.seguido_id = p_user)
                      or (f.seguidor_id = p_user and f.seguido_id = (select auth.uid())))
          and coalesce((select pl.mostrar_en_ranking from games.players pl where pl.user_id = p_user), true)
          and identity.is_member_id(p_user)
          and not social.is_blocked_between((select auth.uid()), p_user));
$$;

create or replace function api.games_leaderboard(p_juego games.kind default null, p_periodo text default 'hoy')
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_desde date := case when p_periodo = 'semana' then games.week_start() else games.today() end;
  v_items jsonb;
begin
  if p_periodo not in ('hoy', 'semana') then
    raise exception 'Periodo no válido' using errcode = '22023';
  end if;
  with players as (
    select v_uid as user_id
    union
    select f.seguido_id from social.follows f where f.seguidor_id = v_uid
    union
    select f.seguidor_id from social.follows f where f.seguido_id = v_uid
  ), agg as (
    select r.user_id, sum(r.puntuacion)::int as puntuacion, sum(r.tiempo_ms)::bigint as tiempo_ms,
           count(*)::int as juegos
      from games.results r join players p on p.user_id = r.user_id
     where r.fecha between v_desde and games.today()
       and (p_juego is null or r.juego = p_juego)
       and games.can_see_player(r.user_id)
     group by r.user_id
  ), ranked as (
    select a.*, rank() over (order by a.puntuacion desc, a.tiempo_ms) as posicion from agg a
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'posicion', x.posicion, 'puntuacion', x.puntuacion, 'tiempo_ms', x.tiempo_ms, 'juegos', x.juegos,
           'yo', x.user_id = v_uid,
           'racha', (select case when pl.ultimo_dia >= games.today() - 1 then pl.racha else 0 end
                       from games.players pl where pl.user_id = x.user_id),
           'perfil', profiles.card(pr, v_uid, true)) order by x.posicion, pr.nombre), '[]'::jsonb)
    into v_items
    from (select * from ranked order by posicion limit 100) x
    join profiles.profiles pr on pr.user_id = x.user_id;
  return jsonb_build_object('periodo', p_periodo, 'juego', p_juego, 'desde', v_desde, 'items', v_items,
    'mi_posicion', (select (i ->> 'posicion')::int from jsonb_array_elements(v_items) i where (i ->> 'yo')::boolean));
end;
$$;
