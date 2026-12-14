-- 1) Al leer una conversación, la lista de chats y el aviso de «mensaje nuevo» se enteran al
--    momento. Antes mark_read solo avisaba al canal de la conversación, así que la lista (que
--    escucha el canal del usuario) seguía mostrando el chat como no leído al salir.
-- 2) El ranking de pasatiempos se actualiza al momento: cada resultado nuevo o mejorado avisa
--    a quien juega y a su red (seguidos y seguidores) por su canal privado.
-- 3) Serpiente más rápida: el control antitrampas admite una pieza cada 100 ms (antes 200).
-- 4) La posición que devuelve games_submit cuenta la misma red que el ranking (seguidos y
--    seguidores). Antes solo contaba seguidos y no coincidía con la clasificación. Lo mismo
--    para «N personas de tu red han jugado» en cada pasatiempo (games.puzzle_json).

create or replace function api.mark_read(p_conversation uuid, p_message_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_ptr uuid;
begin
  if not messaging.is_participant(p_conversation, v_uid) then
    raise exception 'No participas en esta conversación' using errcode = '42501';
  end if;
  select greatest(coalesce(cm.ultimo_leido_id, p_message_id), p_message_id) into v_ptr
    from messaging.conversation_members cm
   where cm.conversation_id = p_conversation and cm.user_id = v_uid
     for update;
  update messaging.conversation_members
     set ultimo_leido_id = v_ptr,
         no_leidos = (select count(*) from messaging.messages m
                       where m.conversation_id = p_conversation and m.id > v_ptr and m.remitente_id <> v_uid)
   where conversation_id = p_conversation and user_id = v_uid;
  perform realtime.send(jsonb_build_object('user_id', v_uid, 'message_id', v_ptr),
    'message.read', 'conversation:' || p_conversation::text, true);
  perform realtime.send(jsonb_build_object('conversation_id', p_conversation, 'leido', true),
    'conversation.updated', 'user:' || v_uid::text, true);
end;
$$;

create or replace function games.notify_result()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_to uuid;
begin
  if tg_op = 'UPDATE' and new.puntuacion is not distinct from old.puntuacion
     and new.tiempo_ms is not distinct from old.tiempo_ms then
    return new;
  end if;
  for v_to in
    select new.user_id
    union
    select f.seguidor_id from social.follows f where f.seguido_id = new.user_id
    union
    select f.seguido_id from social.follows f where f.seguidor_id = new.user_id
  loop
    perform realtime.send(jsonb_build_object('juego', new.juego, 'fecha', new.fecha),
      'games.result', 'user:' || v_to::text, true);
  end loop;
  return new;
end;
$$;

drop trigger if exists results_notify on games.results;
create trigger results_notify after insert or update on games.results
  for each row execute function games.notify_result();

create or replace function api.games_submit(
  p_puzzle uuid, p_respuesta jsonb, p_tiempo_ms int, p_movimientos int default null)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  d games.daily_puzzles;
  v_prev games.results;
  v_completado boolean := false;
  v_pistas int;
  v_puntos int;
  v_mov int := p_movimientos;
  v_score int;
  v_guesses text[];
  v_first_of_day boolean;
  v_pl games.players;
  v_new boolean;
  c record;
begin
  select * into d from games.daily_puzzles where id = p_puzzle;
  if d.id is null then raise exception 'Pasatiempo no encontrado' using errcode = 'P0002'; end if;
  -- Se acepta el de hoy y el de ayer (partidas sin conexión que se envían al volver).
  if d.fecha not between games.today() - 1 and games.today() then
    raise exception 'Este pasatiempo ya no admite resultados' using errcode = '22023';
  end if;
  if p_tiempo_ms is null or p_tiempo_ms < 1000 or p_tiempo_ms > 21600000 then
    raise exception 'Tiempo no válido' using errcode = '22023';
  end if;

  case d.juego
    when 'sedes' then
      v_completado := p_respuesta -> 'queens' = d.solucion -> 'queens';
    when 'sudoku' then
      v_completado := p_respuesta ->> 'grid' = d.solucion ->> 'grid';
    when 'crucigrama' then
      v_completado := (select array_agg(games.normalize_answer(a) order by o)
                         from jsonb_array_elements_text(p_respuesta -> 'answers') with ordinality x(a, o))
                      = (select array_agg(a order by o)
                           from jsonb_array_elements_text(d.solucion -> 'answers') with ordinality x(a, o));
    when 'mercado' then
      select array_agg(games.normalize_answer(g) order by o) into v_guesses
        from jsonb_array_elements_text(p_respuesta -> 'intentos') with ordinality x(g, o);
      if coalesce(array_length(v_guesses, 1), 0) = 0
         or array_length(v_guesses, 1) > jsonb_array_length(d.contenido -> 'pistas') then
        raise exception 'Intentos no válidos' using errcode = '22023';
      end if;
      select min(o) into v_pistas from unnest(v_guesses) with ordinality x(g, o)
       where d.solucion -> 'alias' ? g;
      v_completado := v_pistas is not null;
      v_pistas := coalesce(v_pistas, array_length(v_guesses, 1));
    when 'memoria' then
      if v_mov is null or v_mov < jsonb_array_length(d.contenido -> 'pares')
         or p_tiempo_ms < 300 * jsonb_array_length(d.contenido -> 'pares') then
        raise exception 'Partida no válida' using errcode = '22023';
      end if;
      v_completado := true;
    when 'serpiente' then
      v_puntos := coalesce((p_respuesta ->> 'puntos')::int, -1);
      -- Plausible: como mucho una pieza cada 100 ms (la serpiente ahora va más rápida) y un
      -- máximo absoluto.
      if v_puntos < 0 or v_puntos > 400 or v_puntos * 100 > p_tiempo_ms then
        raise exception 'Partida no válida' using errcode = '22023';
      end if;
      v_completado := true;
  end case;

  if d.juego in ('sedes', 'sudoku', 'crucigrama') and not v_completado then
    -- La app solo envía al terminar; una respuesta incorrecta no cuenta (ni consume el intento).
    raise exception 'La solución no es correcta' using errcode = '22023';
  end if;

  v_score := games.score(d.juego, d.contenido, v_completado, p_tiempo_ms, v_mov, v_pistas, v_puntos);
  select * into v_prev from games.results where user_id = v_uid and puzzle_id = d.id for update;
  v_first_of_day := not exists (select 1 from games.results r where r.user_id = v_uid and r.fecha = d.fecha);
  v_new := v_prev.user_id is null;

  if v_new then
    insert into games.results (user_id, puzzle_id, juego, fecha, completado, tiempo_ms, movimientos, pistas, puntos, puntuacion)
    values (v_uid, d.id, d.juego, d.fecha, v_completado, p_tiempo_ms, v_mov, v_pistas, v_puntos, v_score)
    on conflict (user_id, puzzle_id) do nothing;
    v_new := found;   -- dos envíos simultáneos: solo uno cuenta como nuevo
  end if;
  if not v_new and d.juego in ('memoria', 'serpiente') then
    update games.results r
       set partidas = r.partidas + 1,
           tiempo_ms = case when v_score > r.puntuacion or (v_score = r.puntuacion and p_tiempo_ms < r.tiempo_ms)
                            then p_tiempo_ms else r.tiempo_ms end,
           movimientos = case when v_score > r.puntuacion then v_mov else r.movimientos end,
           puntos = greatest(r.puntos, v_puntos),
           puntuacion = greatest(r.puntuacion, v_score)
     where r.user_id = v_uid and r.puzzle_id = d.id;
  end if;

  -- Racha: días seguidos con al menos un pasatiempo.
  if v_first_of_day then
    insert into games.players (user_id) values (v_uid) on conflict do nothing;
    update games.players p
       set racha = case when p.ultimo_dia = d.fecha - 1 then p.racha + 1
                        when p.ultimo_dia >= d.fecha then p.racha else 1 end,
           ultimo_dia = greatest(coalesce(p.ultimo_dia, d.fecha), d.fecha)
     where p.user_id = v_uid
    returning * into v_pl;
    update games.players set racha_max = greatest(racha_max, racha) where user_id = v_uid returning * into v_pl;
    perform games.bump_mission(v_uid, 'racha_3', 0, v_pl.racha);
  else
    select * into v_pl from games.players where user_id = v_uid;
  end if;

  if v_new then
    if v_completado then perform games.bump_mission(v_uid, 'jugar_5'); end if;
    -- Retos pendientes sobre este pasatiempo: avisar a quien retó.
    for c in update games.challenges ch
                set estado = 'completado', completed_at = now(),
                    resultado = jsonb_build_object('puntuacion', v_score, 'tiempo_ms', p_tiempo_ms, 'completado', v_completado)
              where ch.puzzle_id = d.id and ch.retado_id = v_uid and ch.estado = 'pendiente'
              returning ch.retador_id loop
      perform notifications.notify(c.retador_id, 'reto_resultado', v_uid,
        jsonb_build_object('juego', d.juego, 'puzzle_id', d.id, 'route', '/pasatiempos/' || d.juego,
          'supera', v_score > coalesce((select r.puntuacion from games.results r
                                        where r.user_id = c.retador_id and r.puzzle_id = d.id), 0)),
        'reto_resultado:' || d.id::text);
    end loop;
  end if;

  return jsonb_build_object(
    'completado', v_completado,
    'puntuacion', (select r.puntuacion from games.results r where r.user_id = v_uid and r.puzzle_id = d.id),
    'nuevo', v_new,
    'racha', coalesce(v_pl.racha, 0),
    'racha_max', coalesce(v_pl.racha_max, 0),
    'solucion', case when d.juego in ('crucigrama', 'mercado') then d.solucion end,
    'posicion', (select 1 + count(*) from games.results r
                  where r.puzzle_id = d.id and r.user_id <> v_uid and games.can_see_player(r.user_id)
                    and r.puntuacion > (select r2.puntuacion from games.results r2
                                         where r2.user_id = v_uid and r2.puzzle_id = d.id)),
    'participantes', 1 + (select count(*) from games.results r
                           where r.puzzle_id = d.id and r.user_id <> v_uid and games.can_see_player(r.user_id)));
end;
$$;

create or replace function games.puzzle_json(d games.daily_puzzles, p_uid uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'id', d.id, 'juego', d.juego, 'fecha', d.fecha, 'numero', d.numero, 'tematica', d.tematica,
    'dificultad', d.dificultad, 'contenido', d.contenido,
    'mi_resultado', (select jsonb_build_object('completado', r.completado, 'tiempo_ms', r.tiempo_ms,
                       'movimientos', r.movimientos, 'pistas', r.pistas, 'puntos', r.puntos,
                       'puntuacion', r.puntuacion, 'partidas', r.partidas)
                       from games.results r where r.user_id = p_uid and r.puzzle_id = d.id),
    -- Solución solo para quien ya ha terminado (para repasar el crucigrama o ver el país).
    'solucion', case when d.juego in ('crucigrama', 'mercado') and exists (
                  select 1 from games.results r where r.user_id = p_uid and r.puzzle_id = d.id)
                then d.solucion end,
    -- «Tu red» = a quien sigues y quien te sigue (igual que el ranking).
    'seguidos_jugado', (select count(*) from games.results r
                         where r.puzzle_id = d.id and r.user_id <> p_uid
                           and games.can_see_player(r.user_id)),
    'seguidos_muestra', (select coalesce(jsonb_agg(profiles.card(pr, p_uid, true)), '[]'::jsonb)
                           from (select r.user_id from games.results r
                                  where r.puzzle_id = d.id and r.user_id <> p_uid
                                    and games.can_see_player(r.user_id)
                                  order by r.puntuacion desc, r.tiempo_ms limit 3) x
                           join profiles.profiles pr on pr.user_id = x.user_id),
    'retos', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'de', profiles.card(pr, p_uid, true))
                       order by c.created_at), '[]'::jsonb)
                from games.challenges c join profiles.profiles pr on pr.user_id = c.retador_id
               where c.puzzle_id = d.id and c.retado_id = p_uid and c.estado = 'pendiente'
                 and not social.is_blocked_between(p_uid, c.retador_id)));
$$;
