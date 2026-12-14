-- Avisos al momento: leer un chat avisa a la lista de conversaciones del lector, y un
-- resultado de pasatiempos avisa a quien juega y a su red (seguidos y seguidores).
begin;
\ir helpers.inc
select plan(8);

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

select * from finish();
rollback;
