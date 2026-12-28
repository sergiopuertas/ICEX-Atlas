-- Listas por lotes: cada página trae lo que toca, sin repetir ni saltarse filas, y con los
-- mismos permisos que antes. Avisos de pasatiempos solo a quien está conectado.
begin;
\ir helpers.inc
select plan(20);

select tests.create_member('Ana Lotes', 'admin') as ana \gset
select tests.create_member('Beto Lotes') as beto \gset
select tests.create_member('Bloqueada Lotes') as bloq \gset
create temp table gente as select n, tests.create_member('Socio ' || n) as id from generate_series(1, 45) n;
grant select on gente to authenticated;

-- Recorre una función paginada hasta el final y devuelve los elementos, en orden.
create or replace function tests.all_pages(p_sql text, p_max int default 20)
returns jsonb language plpgsql as $$
declare v jsonb := '[]'; r jsonb; c text; i int := 0;
begin
  loop
    execute p_sql into r using c;
    v := v || (r -> 'items');
    c := r ->> 'next_cursor';
    i := i + 1;
    exit when c is null or i >= p_max;
  end loop;
  return v;
end $$;
grant execute on function tests.all_pages(text, int) to authenticated;

-- ------------------------------------------------------------- club grande --
insert into clubs.clubs (id, nombre, ciudad, pais, ubicacion)
values ('01900000-0000-7000-8000-00000000aa01', 'Club Lotes', 'Zamora', 'España',
        extensions.st_point(-5.7, 41.5)::extensions.geography);
insert into clubs.club_members (club_id, user_id, rol, created_at)
select '01900000-0000-7000-8000-00000000aa01', id, 'miembro', now() - n * interval '1 minute' from gente where n <= 40;
insert into clubs.club_members (club_id, user_id, rol) values ('01900000-0000-7000-8000-00000000aa01', :'beto', 'organizador');
insert into clubs.join_requests (club_id, user_id) select '01900000-0000-7000-8000-00000000aa01', id from gente where n > 40;

select tests.authenticate_as(:'beto');
select is(jsonb_array_length(api.list_club_members_page('01900000-0000-7000-8000-00000000aa01') -> 'items'), 30,
  'list_club_members_page: 30 por página');
select is(api.list_club_members_page('01900000-0000-7000-8000-00000000aa01') -> 'items' -> 0 ->> 'rol', 'organizador',
  'list_club_members_page: los admins, primero');
select is((select count(distinct e -> 'user' ->> 'user_id')::int || '/' || count(*)
             from jsonb_array_elements(tests.all_pages(
               $$select api.list_club_members_page('01900000-0000-7000-8000-00000000aa01', $1, 7)$$)) e), '41/41',
  'list_club_members_page: todas las páginas juntas = todos, sin repetidos');
-- Las 5 solicitudes tienen la misma fecha: el desempate por id evita saltos.
select is((select count(distinct e -> 'user' ->> 'user_id')::int || '/' || count(*)
             from jsonb_array_elements(tests.all_pages(
               $$select api.list_club_requests_page('01900000-0000-7000-8000-00000000aa01', $1, 2)$$)) e), '5/5',
  'list_club_requests_page: completa aunque coincidan las fechas');
select is(jsonb_typeof(api.list_club_members('01900000-0000-7000-8000-00000000aa01')), 'array',
  'list_club_members: las betas instaladas siguen recibiendo una lista');
select ok(jsonb_array_length(tests.all_pages($$select api.list_clubs_page(null, $1, 1)$$, 500))
          = (select count(*) from clubs.clubs), 'list_clubs_page: de uno en uno salen todos los clubs');
select is(api.list_clubs_page() -> 'items' -> 0 ->> 'nombre', 'Club Lotes', 'list_clubs_page: mis clubs, primero');
select is(api.list_clubs_page('ZAMORA') -> 'items' -> 0 ->> 'nombre', 'Club Lotes', 'list_clubs_page: busca en el servidor');
select is(jsonb_array_length(api.list_clubs_page('100%') -> 'items'), 0, 'list_clubs_page: «%» no es un comodín');
select tests.clear_authentication();
select id as uno from gente where n = 1 \gset
select tests.authenticate_as(:'uno');
select throws_ok($$select api.list_club_requests_page('01900000-0000-7000-8000-00000000aa01')$$, '42501', null,
  'list_club_requests_page (negativo): solo admins del club');

-- ------------------------------------------------------------ comentarios --
select tests.clear_authentication();
insert into feed.posts (id, autor_id, tipo, titulo, texto, inscripcion)
values ('01900000-0000-7000-8000-00000000bb01', :'beto', 'evento', 'Evento Lotes', 'Evento con mucha gente', true);
insert into feed.comments (post_id, autor_id, texto, created_at)
select '01900000-0000-7000-8000-00000000bb01', id, 'Comentario ' || n, now() - (100 - n) * interval '1 minute' from gente;
insert into feed.comments (post_id, autor_id, texto, oculto) values
  ('01900000-0000-7000-8000-00000000bb01', :'uno', 'Comentario oculto', true);
insert into feed.comments (post_id, autor_id, texto) values
  ('01900000-0000-7000-8000-00000000bb01', :'bloq', 'De alguien bloqueado');
insert into feed.post_signups (post_id, user_id) select '01900000-0000-7000-8000-00000000bb01', id from gente;
insert into social.blocks (bloqueador_id, bloqueado_id) values (:'beto', :'bloq');

select tests.authenticate_as(:'beto');
select is((select count(*)::int from jsonb_array_elements(tests.all_pages(
             $$select api.get_comments('01900000-0000-7000-8000-00000000bb01', $1, 10)$$))), 45,
  'get_comments: todos por páginas, sin los ocultos ni los de gente bloqueada');
select is(api.get_comments('01900000-0000-7000-8000-00000000bb01') -> 'items' -> 0 ->> 'texto', 'Comentario 1',
  'get_comments: del más antiguo al más reciente');
select is((select count(distinct e ->> 'user_id')::int from jsonb_array_elements(tests.all_pages(
             $$select api.get_post_signups_page('01900000-0000-7000-8000-00000000bb01', $1, 10)$$)) e), 45,
  'get_post_signups_page: quien publica ve a todos');
select tests.authenticate_as(:'uno');
select ok(tests.all_pages($$select api.get_comments('01900000-0000-7000-8000-00000000bb01', $1)$$)::text like '%Comentario oculto%',
  'get_comments: quien lo escribió sigue viendo su comentario oculto');
select throws_ok($$select api.get_post_signups_page('01900000-0000-7000-8000-00000000bb01')$$, '42501', null,
  'get_post_signups_page (negativo): solo quien publica');
select tests.authenticate_as(:'bloq');
select is(jsonb_array_length(api.get_comments('01900000-0000-7000-8000-00000000bb01') -> 'items'), 0,
  'get_comments (negativo): sin acceso a la publicación no hay comentarios');

-- ------------------------------------------------------------------ chats --
select tests.clear_authentication();
insert into messaging.conversations (id, direct_key, creado_por, ultimo_mensaje_en)
select ('01900000-0000-7000-8000-0000000c' || lpad(n::text, 4, '0'))::uuid, messaging.direct_key(:'ana', id), :'ana',
       now() - n * interval '1 hour' from gente;
insert into messaging.conversation_members (conversation_id, user_id)
select ('01900000-0000-7000-8000-0000000c' || lpad(n::text, 4, '0'))::uuid, u
  from gente cross join lateral unnest(array[id, :'ana'::uuid]) u;
select tests.authenticate_as(:'ana');
select is((api.list_conversations() ->> 'total')::int, 45, 'list_conversations: el total cuenta también lo que falta por cargar');
select is((select count(distinct e ->> 'id')::int from jsonb_array_elements(tests.all_pages(
             $$select api.list_conversations(null, $1)$$)) e), 45, 'list_conversations: se llega a todos los chats');

-- ----------------------------------------------- pasatiempos en tiempo real --
select tests.clear_authentication();
select games.ensure_day(games.today());
select id as serpiente from games.daily_puzzles where fecha = games.today() and juego = 'serpiente' \gset
insert into social.follows (seguidor_id, seguido_id) select id, :'ana' from gente where n <= 3;
update identity.members set last_seen_at = now() where user_id = :'uno';
update identity.members set last_seen_at = now() - interval '10 minutes' where user_id = (select id from gente where n = 2);
delete from realtime.messages;
select tests.authenticate_as(:'ana');
select api.games_submit(:'serpiente', '{"puntos": 5}', 20000);
select tests.clear_authentication();
select is((select count(*)::int from realtime.messages where event = 'games.result'), 2,
  'Un resultado avisa a quien juega y a su red conectada, no a toda su red');
select ok(exists (select 1 from realtime.messages where topic = 'user:' || :'uno'), 'Quien tiene la app abierta recibe el aviso');

select * from finish();
rollback;
