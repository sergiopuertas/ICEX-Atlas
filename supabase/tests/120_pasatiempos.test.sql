-- Pasatiempos: contenido diario sin soluciones, validación en el servidor, racha, ranking
-- entre seguidos, retos, misiones discretas y avisos de toda interacción.
begin;
\ir helpers.inc
select plan(61);

select tests.create_member('Ana Juega') as ana \gset
select tests.create_member('Beto Seguido') as beto \gset
select tests.create_member('Carla Desconocida') as carla \gset
select tests.create_member('Dani Oculto') as dani \gset
select tests.create_unverified('No Socio') as nosocio \gset

-- Misiones fijas para el test: dos de red y una de pasatiempos.
update games.missions set activa = code in ('seguir_3', 'comentar_2', 'jugar_5');

-- ----------------------------------------------------------- contenido diario ---
select tests.authenticate_as(:'nosocio');
select throws_ok($$select api.games_today()$$, '42501', null, 'games_today (negativo): sin membresía no hay pasatiempos');

select tests.authenticate_as(:'ana');
select is(jsonb_array_length(api.games_today() -> 'juegos'), 6, 'Hay seis pasatiempos hoy');
select is((select count(*)::int from jsonb_array_elements(api.games_today() -> 'juegos') j
            where j ? 'solucion' and j -> 'solucion' <> 'null'::jsonb), 0, 'Antes de jugar no llega ninguna solución');
select ok(not exists (select 1 from jsonb_array_elements(api.games_today() -> 'juegos') j
                       where j -> 'contenido' ? 'queens' or j -> 'contenido' ? 'grid' or j -> 'contenido' ? 'answers'
                          or j -> 'contenido' ? 'alias'),
  'El contenido no lleva la solución (ni sedes, ni cuadrícula, ni respuestas, ni alias)');
select throws_ok($$select solucion from games.daily_puzzles limit 1$$, '42501', null,
  'daily_puzzles (negativo): la columna solución no se puede leer');
select is_empty($$select 1 from games.bank$$, 'bank_admin (negativo): un socio no lee el banco');

select tests.clear_authentication();
select games.ensure_day(games.today() + 1);
select tests.authenticate_as(:'ana');
select is((select count(*)::int from games.daily_puzzles where fecha > games.today()), 0,
  'daily_puzzles_read (negativo): los de mañana no se ven');
select is((select count(*)::int from games.daily_puzzles where fecha = games.today()), 6,
  'daily_puzzles_read: los de hoy sí');

-- Identificadores y soluciones (como postgres) para jugar en el test.
select tests.clear_authentication();
select id as sedes, solucion -> 'queens' as sedes_ok from games.daily_puzzles where fecha = games.today() and juego = 'sedes' \gset
select id as sudoku, solucion ->> 'grid' as sudoku_ok from games.daily_puzzles where fecha = games.today() and juego = 'sudoku' \gset
select id as cruci, solucion -> 'answers' as cruci_ok from games.daily_puzzles where fecha = games.today() and juego = 'crucigrama' \gset
select id as mercado, solucion ->> 'nombre' as mercado_nombre, solucion -> 'alias' ->> 0 as mercado_alias
  from games.daily_puzzles where fecha = games.today() and juego = 'mercado' \gset
select id as memoria from games.daily_puzzles where fecha = games.today() and juego = 'memoria' \gset
select id as serpiente from games.daily_puzzles where fecha = games.today() and juego = 'serpiente' \gset
select ok((select count(distinct (jsonb_build_object('h', h)))::int from games.daily_puzzles d,
             jsonb_array_elements_text(d.contenido -> 'hashes') h where d.id = :'cruci')
          = jsonb_array_length(:'cruci_ok'::jsonb), 'El crucigrama trae un resumen por palabra');
select is((select d.contenido -> 'hashes' ->> 0 from games.daily_puzzles d where d.id = :'cruci'),
  games.sha256(:'cruci' || ':0:' || (:'cruci_ok'::jsonb ->> 0)), 'Resumen = sha256(id:índice:RESPUESTA)');

-- ------------------------------------------------------------------- envío ---
select tests.authenticate_as(:'ana');
select throws_ok(format($$select api.games_submit(%L, '{"queens":[0,0,0,0,0,0]}', 60000)$$, :'sedes'), '22023', null,
  'Sedes (negativo): una solución incorrecta no cuenta');
select throws_ok(format($$select api.games_submit(%L, %L, 10)$$, :'sedes', jsonb_build_object('queens', :'sedes_ok'::jsonb)),
  '22023', null, 'Tiempo imposible rechazado');
select is((api.games_submit(:'sedes', jsonb_build_object('queens', :'sedes_ok'::jsonb), 45000)) ->> 'completado', 'true',
  'Sedes: solución correcta');
select ok((select puntuacion between 100 and 200 from games.results where user_id = :'ana' and puzzle_id = :'sedes'),
  'La puntuación la calcula el servidor (100–200)');
select is((api.games_submit(:'sedes', jsonb_build_object('queens', :'sedes_ok'::jsonb), 2000)) ->> 'nuevo', 'false',
  'Repetir un pasatiempo de solución única no mejora el resultado');
select is((select tiempo_ms from games.results where user_id = :'ana' and puzzle_id = :'sedes'), 45000,
  'Vale el primer resultado');
select is((select racha from games.players where user_id = :'ana'), 1, 'Primer día jugado: racha 1');

select is((api.games_submit(:'sudoku', jsonb_build_object('grid', :'sudoku_ok'), 300000)) ->> 'completado', 'true', 'Sudoku correcto');
select is((api.games_submit(:'cruci', jsonb_build_object('answers',
            (select jsonb_agg(lower(a) order by o) from jsonb_array_elements_text(:'cruci_ok'::jsonb) with ordinality x(a, o))),
            120000)) ->> 'completado', 'true', 'Crucigrama: se aceptan minúsculas (se normaliza)');
select ok((api.games_today() -> 'juegos') @> jsonb_build_array(jsonb_build_object('juego', 'crucigrama')) and
  exists (select 1 from jsonb_array_elements(api.games_today() -> 'juegos') j
           where j ->> 'juego' = 'crucigrama' and j -> 'solucion' -> 'answers' = :'cruci_ok'::jsonb),
  'Tras terminar el crucigrama, se puede repasar la solución');

select is((select r ->> 'puntuacion' from (select api.games_submit(:'mercado',
            jsonb_build_object('intentos', jsonb_build_array('Atlántida', lower(:'mercado_alias'))), 30000) as r) x),
  '160', '¿Qué mercado es?: acierto en el 2.º intento = 160 puntos');
select is((select pistas::int from games.results where user_id = :'ana' and puzzle_id = :'mercado'), 2, 'Se guardan las pistas vistas');

select throws_ok(format($$select api.games_submit(%L, '{}', 5000, 3)$$, :'memoria'), '22023', null,
  'Memoria (negativo): menos movimientos que parejas es imposible');
select lives_ok(format($$select api.games_submit(%L, '{}', 40000, 12)$$, :'memoria'), 'Memoria: partida válida');

select throws_ok(format($$select api.games_submit(%L, '{"puntos": 300}', 10000)$$, :'serpiente'), '22023', null,
  'Serpiente (negativo): puntos imposibles para el tiempo jugado');
select lives_ok(format($$select api.games_submit(%L, '{"puntos": 12}', 40000)$$, :'serpiente'), 'Serpiente: primera partida');
select lives_ok(format($$select api.games_submit(%L, '{"puntos": 7}', 30000)$$, :'serpiente'), 'Serpiente: segunda partida peor');
select is((select puntos || '/' || partidas from games.results where user_id = :'ana' and puzzle_id = :'serpiente'), '12/2',
  'En Serpiente cuenta la mejor partida del día');

select throws_ok($$insert into games.results (user_id, puzzle_id, juego, fecha, completado, tiempo_ms)
  select auth.uid(), id, juego, fecha, true, 1000 from games.daily_puzzles limit 1$$, '42501', null,
  'results (negativo): no se escriben resultados a mano');

-- -------------------------------------------------------------- racha -------
select tests.clear_authentication();
insert into games.players (user_id, racha, racha_max, ultimo_dia) values (:'beto', 4, 4, games.today() - 1);
select tests.authenticate_as(:'beto');
select is((api.games_submit(:'sedes', jsonb_build_object('queens', :'sedes_ok'::jsonb), 90000)) ->> 'racha', '5',
  'Jugar el día siguiente alarga la racha');

-- ------------------------------------------------------------- ranking ------
select tests.authenticate_as(:'ana');
select api.follow(:'beto');
select api.follow(:'dani');
select tests.authenticate_as(:'carla');
select api.games_submit(:'sedes', jsonb_build_object('queens', :'sedes_ok'::jsonb), 20000);
select tests.authenticate_as(:'dani');
select api.games_submit(:'sedes', jsonb_build_object('queens', :'sedes_ok'::jsonb), 30000);
select is(api.games_update_settings('{"mostrar_en_ranking": false}') ->> 'mostrar_en_ranking', 'false',
  'Dani se oculta del ranking');

select tests.authenticate_as(:'ana');
create function pg_temp.board_ids(p_juego games.kind, p_periodo text default 'hoy') returns uuid[] language sql as $$
  select coalesce(array_agg((i -> 'perfil' ->> 'user_id')::uuid order by (i ->> 'posicion')::int), '{}')
    from jsonb_array_elements(api.games_leaderboard(p_juego, p_periodo) -> 'items') i $$;
select is(pg_temp.board_ids('sedes'), array[:'ana'::uuid, :'beto'::uuid], 'Ranking de hoy: yo y quien sigo, por puntuación');
select ok(not (:'carla'::uuid = any (pg_temp.board_ids('sedes'))), 'Ranking (negativo): quien no sigo no aparece');
select ok(not (:'dani'::uuid = any (pg_temp.board_ids('sedes'))), 'Ranking (negativo): quien se oculta no aparece');
select is((select (i ->> 'racha')::int from jsonb_array_elements(api.games_leaderboard('sedes') -> 'items') i
            where i -> 'perfil' ->> 'user_id' = :'beto'), 5, 'El ranking muestra la racha');
select ok(array_length(pg_temp.board_ids(null, 'semana'), 1) = 2, 'Ranking semanal (todos los juegos)');
select tests.authenticate_as(:'beto');
select ok(:'ana'::uuid = any (pg_temp.board_ids('sedes')),
  'Ranking: también sale quien te sigue aunque tú no le sigas (todos ven la misma red)');
select tests.authenticate_as(:'ana');
select is((select count(*)::int from games.results where user_id = :'beto'), 1, 'results_read: veo los resultados de quien sigo');
select is((select count(*)::int from games.results where user_id = :'carla'), 0, 'results_read (negativo): ni de quien no sigo');
select is((select count(*)::int from games.results where user_id = :'dani'), 0, 'results_read (negativo): ni de quien se oculta');
select api.block(:'beto');
select ok(not (:'beto'::uuid = any (pg_temp.board_ids('sedes'))), 'Ranking (negativo): un bloqueo lo saca del ranking');
select tests.clear_authentication();
delete from social.blocks where bloqueador_id = :'ana';
select tests.authenticate_as(:'ana');
select api.follow(:'beto');

-- --------------------------------------------------------------- retos ------
select tests.authenticate_as(:'beto');
select api.follow(:'ana');
select is(api.games_challenge(:'sedes', array[:'carla'::uuid]), 0, 'Reto (negativo): solo a personas de tu red');
select throws_ok(format($$select api.games_challenge(%L, array[%L::uuid])$$, :'cruci', :'ana'), '22023', null,
  'Reto (negativo): hay que jugar antes de retar');
select tests.authenticate_as(:'ana');
select is(api.games_challenge(:'sudoku', array[:'beto'::uuid]), 1, 'Ana reta a Beto al sudoku');
select is(api.games_challenge(:'sudoku', array[:'beto'::uuid]), 0, 'El mismo reto no se repite');
select tests.authenticate_as(:'beto');
select is((select n.payload ->> 'route' from notifications.notifications n where n.user_id = :'beto' and n.tipo = 'reto'),
  '/pasatiempos/sudoku', 'Beto recibe el aviso del reto (con la ruta al pasatiempo)');
select is(jsonb_array_length((select j -> 'retos' from jsonb_array_elements(api.games_today() -> 'juegos') j
                               where j ->> 'juego' = 'sudoku')), 1, 'El reto aparece en el pasatiempo');
select api.games_submit(:'sudoku', jsonb_build_object('grid', :'sudoku_ok'), 100000);
select tests.authenticate_as(:'ana');
select is((select n.payload ->> 'supera' from notifications.notifications n
            where n.user_id = :'ana' and n.tipo = 'reto_resultado'), 'true',
  'Ana recibe el resultado del reto (Beto la supera)');

-- ------------------------------------------------------------- misiones -----
select tests.authenticate_as(:'ana');
select is((select (m ->> 'progreso')::int from jsonb_array_elements(api.games_today() -> 'misiones') m
            where m ->> 'code' = 'seguir_3'), 3, 'Seguir a 3 personas completa la misión de red');
select is((select (m ->> 'completada')::boolean from jsonb_array_elements(api.games_today() -> 'misiones') m
            where m ->> 'code' = 'jugar_5'), true, 'Completar 5 pasatiempos completa la misión de juego');
select is((select count(*)::int from notifications.notifications where user_id = :'ana' and tipo = 'sistema'), 0,
  'Las misiones nunca generan avisos');
select api.games_update_settings('{"mostrar_misiones": false}');
select is(jsonb_array_length(api.games_today() -> 'misiones'), 0, 'Se pueden ocultar las misiones');

-- ------------------------------------------- avisos de toda interacción -----
select tests.clear_authentication();
insert into feed.posts (id, autor_id, texto) values ('01900000-0000-7000-8000-00000000a001', :'carla', 'Original de Carla');
select tests.authenticate_as(:'dani');
select api.create_post('01900000-0000-7000-8000-00000000a002', 'Lo comparto', p_compartido_de => '01900000-0000-7000-8000-00000000a001');
select tests.authenticate_as(:'carla');
select is((select n.tipo::text || ':' || (n.payload ->> 'post_id') from notifications.notifications n
            where n.user_id = :'carla' and n.tipo = 'compartido'), 'compartido:01900000-0000-7000-8000-00000000a002',
  'Compartir tu publicación avisa a su autora');
select is(api.get_notification((select id from notifications.notifications where user_id = :'carla' and tipo = 'compartido'))
          -> 'actores' -> 0 ->> 'user_id', :'dani', 'get_notification: la notificación con quién la hizo');
select tests.authenticate_as(:'ana');
select is(api.get_notification((select id from notifications.notifications where user_id = :'carla' and tipo = 'compartido' limit 1)),
  null, 'get_notification (negativo): no se leen avisos ajenos');

select tests.clear_authentication();
insert into clubs.clubs (id, nombre, ciudad, pais, ubicacion)
  values ('01900000-0000-7000-8000-0000000c1b99', 'Club Pasatiempos', 'Lima', 'Perú', extensions.st_makepoint(-77, -12)::extensions.geography);
insert into clubs.club_members (club_id, user_id, rol) values ('01900000-0000-7000-8000-0000000c1b99', :'carla', 'organizador');
insert into clubs.events (id, club_id, titulo, inicio, aforo, created_by)
  values ('01900000-0000-7000-8000-0000000e0e99', '01900000-0000-7000-8000-0000000c1b99', 'Afterwork', now() + interval '2 days', 1, :'carla');
select tests.authenticate_as(:'ana');
select api.join_club('01900000-0000-7000-8000-0000000c1b99');
select api.register_event('01900000-0000-7000-8000-0000000e0e99');
select tests.authenticate_as(:'beto');
select api.register_event('01900000-0000-7000-8000-0000000e0e99');
select tests.clear_authentication();
select is((select count(*)::int from notifications.notifications where user_id = :'carla' and tipo = 'club_miembro'), 1,
  'Unirse a un club avisa a quien lo organiza');
select is((select total from notifications.notifications where user_id = :'carla' and tipo = 'evento_inscripcion'), 2,
  'Apuntarse a un evento avisa a quien lo organiza (agrupado)');
select tests.authenticate_as(:'ana');
select api.cancel_event_registration('01900000-0000-7000-8000-0000000e0e99');
select tests.clear_authentication();
select is((select count(*)::int from notifications.notifications where user_id = :'beto' and tipo = 'evento_plaza'), 1,
  'Salir de la lista de espera avisa a quien consigue la plaza');

update notifications.preferences set push_juegos = false where user_id = :'beto';
select is(notifications.wants_push(:'beto', 'reto'), false, 'push_juegos=false: los retos no envían push');
select is(notifications.wants_push(:'beto', 'compartido'), true, 'Compartir sigue la preferencia social');

-- ---------------------------------------------------------------- RGPD -------
select tests.authenticate_as(:'ana');
select ok(jsonb_array_length(api.export_my_data() -> 'pasatiempos' -> 'resultados') >= 5,
  'La exportación de datos incluye los pasatiempos');

select * from finish();
rollback;
