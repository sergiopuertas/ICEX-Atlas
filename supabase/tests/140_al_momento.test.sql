-- Avisos al momento: leer un chat avisa a la lista de conversaciones del lector, y un
-- resultado de pasatiempos avisa a quien juega y a su red (seguidos y seguidores).
begin;
\ir helpers.inc
select plan(17);

select tests.create_member('Ana Lee') as ana \gset
select tests.create_member('Beto Escribe') as beto \gset
select tests.create_member('Carla Seguidora') as carla \gset
select tests.create_member('Dani Ajeno') as dani \gset

-- ------------------------------------------------------------------ leídos ---
select tests.authenticate_as(:'beto');
select api.send_message('01900000-0000-7000-8000-0000000bb001', 'Hola Ana', null, :'ana');
select api.find_direct_conversation(:'ana') as conv \gset

select tests.clear_authentication();
delete from realtime.messages;
select tests.authenticate_as(:'ana');
select lives_ok(format($$select api.mark_read(%L, '01900000-0000-7000-8000-0000000bb001')$$, :'conv'),
  'mark_read: Ana lee el chat');
select tests.clear_authentication();
select ok(exists (select 1 from realtime.messages
                   where topic = 'user:' || :'ana' and event = 'conversation.updated'
                     and payload ->> 'conversation_id' = :'conv'),
  'mark_read avisa a la lista de chats de quien lee (se quita el aviso de mensaje nuevo)');
select ok(exists (select 1 from realtime.messages
                   where topic = 'conversation:' || :'conv' and event = 'message.read'),
  'mark_read sigue avisando a la conversación (doble check)');
select ok(not exists (select 1 from realtime.messages where topic = 'user:' || :'beto'),
  'mark_read (negativo): no avisa al canal de la otra persona');

-- --------------------------------------------------------------- ranking ---
select tests.authenticate_as(:'ana');
select api.follow(:'beto');
select tests.authenticate_as(:'carla');
select api.follow(:'ana');
select tests.authenticate_as(:'ana');
select jsonb_array_length(api.games_today() -> 'juegos');
select tests.clear_authentication();
select id as serpiente from games.daily_puzzles where fecha = games.today() and juego = 'serpiente' \gset
-- Beto y Carla tienen la app abierta.
update identity.members set last_seen_at = now() where user_id in (:'beto', :'carla');
delete from realtime.messages;

select tests.authenticate_as(:'ana');
select api.games_submit(:'serpiente', '{"puntos": 5}', 20000);
select tests.clear_authentication();
select is((select array_agg(substr(topic, 6)::uuid order by topic) from realtime.messages
            where event = 'games.result'),
          (select array_agg(u order by 'user:' || u::text) from unnest(array[:'ana'::uuid, :'beto'::uuid, :'carla'::uuid]) u),
  'Un resultado avisa al momento a quien juega, a quien sigue y a quien le sigue');
select ok(not exists (select 1 from realtime.messages where topic = 'user:' || :'dani'),
  'Ranking (negativo): quien no es de su red no recibe el aviso');

delete from realtime.messages;
select tests.authenticate_as(:'ana');
select api.games_submit(:'serpiente', '{"puntos": 2}', 20000);
select tests.clear_authentication();
select is((select count(*)::int from realtime.messages where event = 'games.result'), 0,
  'Una partida peor no cambia el ranking y no avisa a nadie');

delete from realtime.messages;
select tests.authenticate_as(:'ana');
select api.games_submit(:'serpiente', '{"puntos": 9}', 30000);
select tests.clear_authentication();
select is((select count(*)::int from realtime.messages where event = 'games.result'), 3,
  'Mejorar la marca vuelve a avisar a toda la red');

-- Carla (que sigue a Ana, pero Ana no a ella) juega: cuenta en «tu red ha jugado» de Ana.
select tests.authenticate_as(:'carla');
select api.games_submit(:'serpiente', '{"puntos": 3}', 20000);
select tests.authenticate_as(:'ana');
select is((select (j ->> 'seguidos_jugado')::int from jsonb_array_elements(api.games_today() -> 'juegos') j
            where j ->> 'juego' = 'serpiente'), 1,
  '«Personas de tu red que han jugado» cuenta también a quien te sigue, como el ranking');

-- ------------------------------------------------------- mapa: mi red ---
-- Ana sigue a Beto y Carla sigue a Ana; Dani no tiene relación con ella. Todos en Oslo.
select tests.authenticate_as(:'beto');
select api.update_my_profile(p_lat => 59.91, p_lng => 10.75, p_ciudad => 'Oslo');
select tests.authenticate_as(:'carla');
select api.update_my_profile(p_lat => 59.92, p_lng => 10.74, p_ciudad => 'Oslo');
select tests.authenticate_as(:'dani');
select api.update_my_profile(p_lat => 59.915, p_lng => 10.76, p_ciudad => 'Oslo');
select tests.authenticate_as(:'ana');
select api.update_my_profile(p_lat => 59.91, p_lng => 10.76, p_ciudad => 'Oslo');

create temp table ids_mapa on commit drop as
select c -> 'alumni' ->> 'user_id' as id
  from jsonb_array_elements(api.map_clusters(16, 10.6, 59.8, 10.9, 60.0, p_include_clubs => false, p_red => true) -> 'clusters') c;
select ok(exists (select 1 from ids_mapa where id = :'beto'), 'Mi red: sale a quien sigo');
select ok(exists (select 1 from ids_mapa where id = :'carla'), 'Mi red: sale quien me sigue');
select ok(not exists (select 1 from ids_mapa where id = :'dani'), 'Mi red (negativo): no sale quien no es de mi red');
select is(api.map_clusters(16, 10.6, 59.8, 10.9, 60.0, p_red => true) -> 'me' ->> 'user_id', :'ana',
  'Mi red: tu propio punto sigue apareciendo');
select ok((api.map_clusters(16, 10.6, 59.8, 10.9, 60.0) ->> 'total')::int
          > (api.map_clusters(16, 10.6, 59.8, 10.9, 60.0, p_red => true) ->> 'total')::int,
  'Toda la comunidad muestra más gente que mi red');

-- ------------------------------------------------------ push al momento ---
select has_trigger('messaging', 'messages', 'messages_nudge_push',
  'Cada mensaje nuevo despierta al repartidor de push (sin esperar al cron)');
select has_trigger('notifications', 'notifications', 'notifications_nudge_push',
  'Cada notificación nueva despierta al repartidor de push');
select tests.authenticate_as(:'dani');
select lives_ok($$select api.send_message('01900000-0000-7000-8000-0000000bb0ff', 'Hola', null,
  (select user_id from profiles.profiles where nombre = 'Ana Lee'))$$,
  'Enviar un mensaje no falla aunque el aviso al repartidor no se pueda hacer');

select * from finish();
rollback;
