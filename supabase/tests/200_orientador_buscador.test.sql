-- Orientador sin IA: api.search_posts (texto en español, filtros, visibilidad, cursor y facetas).
begin;
\ir helpers.inc
select plan(21);

delete from feed.posts;   -- solo cuentan las de este test (se deshace al acabar)
select tests.create_member('Lectora Buscadora') as lectora \gset
select tests.create_member('Autor México') as mex \gset
select tests.create_member('Autora Suecia') as sue \gset
select tests.create_member('Autor Bloqueado') as bloq \gset
update profiles.profiles set pais = 'México', pais_code = 'MX', sector = 'Turismo' where user_id = :'mex';
update profiles.profiles set pais = 'Suecia', pais_code = 'SE', sector = 'Energía' where user_id in (:'sue', :'bloq');

insert into feed.posts (id, autor_id, tipo, texto, visibilidad, oculto, created_at, lugar, fecha_inicio) values
  ('01900000-0000-7000-8000-000000190001', :'mex', 'oportunidad_laboral', 'Prácticas de marketing en nuestra oficina', 'socios', false, now() - interval '1 day', null, null),
  ('01900000-0000-7000-8000-000000190002', :'mex', 'general', 'Mi experiencia con el marketing digital', 'socios', false, now() - interval '40 days', null, null),
  ('01900000-0000-7000-8000-000000190003', :'sue', 'oportunidad_laboral', 'Buscamos una persona en prácticas para renovables', 'socios', false, now() - interval '2 days', null, null),
  ('01900000-0000-7000-8000-000000190004', :'sue', 'evento', 'Encuentro de prácticas', 'socios', false, now() - interval '3 days', 'Guadalajara, México', now() + interval '5 days'),
  ('01900000-0000-7000-8000-000000190005', :'sue', 'evento', 'Encuentro de prácticas ya pasado', 'socios', false, now() - interval '9 days', null, now() - interval '5 days'),
  ('01900000-0000-7000-8000-000000190006', :'sue', 'general', 'Prácticas, solo para seguidores', 'seguidores', false, now(), null, null),
  ('01900000-0000-7000-8000-000000190007', :'mex', 'general', 'Prácticas ocultas por moderación', 'socios', true, now(), null, null),
  ('01900000-0000-7000-8000-000000190008', :'bloq', 'general', 'Prácticas de alguien bloqueado', 'socios', false, now(), null, null),
  ('01900000-0000-7000-8000-000000190009', :'lectora', 'general', 'Prácticas: mi propia publicación', 'socios', false, now(), null, null);

create function pg_temp.ids(j jsonb) returns text language sql as
  $$ select coalesce(string_agg(right(e ->> 'id', 1), ',' order by n), '') from jsonb_array_elements(j -> 'items') with ordinality x (e, n) $$;
grant execute on function pg_temp.ids(jsonb) to authenticated, anon;

select tests.authenticate_as(:'lectora');
select lives_ok(format($$select api.block(%L)$$, :'bloq'), 'La lectora bloquea a alguien');

select is(pg_temp.ids(api.search_posts(array['practica'])), '1,3,4',
  'Encuentra «prácticas» con «practica»; fuera: pasadas, solo seguidores, ocultas, bloqueadas y propias');
select is(pg_temp.ids(api.search_posts(array['prácticas marketing'])), '1,3,4,2', 'Más coincidencias, más arriba; luego lo reciente');
select is(pg_temp.ids(api.search_posts(array['prácticas', 'marketing'])), '1', 'Cada texto nuevo afina');
select is(pg_temp.ids(api.search_posts(array['prácticas', 'de la'])), '1,3,4', 'Un texto sin palabras con significado no filtra');
select is(pg_temp.ids(api.search_posts(array['prácticas'], 'oportunidad_laboral')), '1,3', 'Filtro por tipo');
select is(pg_temp.ids(api.search_posts(array['prácticas'], null, 'México')), '1,4', 'País: de quien escribe o donde se celebra');
select is(pg_temp.ids(api.search_posts('{}', null, null, 'Energía')), '3,4', 'Filtro por sector');
select is(pg_temp.ids(api.search_posts(array['marketing'], null, null, null, 7)), '1', 'Filtro por antigüedad');
select is(pg_temp.ids(api.search_posts(array['it''s \ | & ! (x):* prácticas'])), '1,3,4', 'Los símbolos no rompen la búsqueda');
select is((api.search_posts(array['submarinismo']) ->> 'total')::int, 0, 'Sin resultados: total 0');

select is((api.search_posts(array['prácticas']) ->> 'total')::int, 3, 'Total');
select is(api.search_posts(array['prácticas']) -> 'facetas' -> 'tipos' -> 0, '{"valor": "oportunidad_laboral", "n": 2}'::jsonb, 'Facetas por tipo');
select is(api.search_posts(array['prácticas']) -> 'facetas' -> 'paises' -> 0, '{"valor": "Suecia", "n": 2}'::jsonb, 'Facetas por país');

select api.search_posts(array['prácticas marketing'], p_limit => 2) ->> 'next_cursor' as cur \gset
select is(pg_temp.ids(api.search_posts(array['prácticas marketing'], p_cursor => :'cur', p_limit => 2)), '4,2',
  'La segunda página sigue donde acabó la primera');
select ok(api.search_posts(array['prácticas marketing'], p_cursor => :'cur', p_limit => 2) ->> 'next_cursor' is null, 'Última página sin cursor');
select ok(not api.search_posts(array['prácticas marketing'], p_cursor => :'cur') ? 'facetas', 'Las facetas solo van en la primera página');

select lives_ok(format($$select api.follow(%L)$$, :'sue'), 'Sigue a la autora');
select is(pg_temp.ids(api.search_posts(array['prácticas'])), '6,1,3,4', 'Al seguirla, ve también lo que publica solo para seguidores');
select ok(not (api.export_my_data() -> 'publicaciones' -> 0) ? 'busqueda', 'La exportación no lleva la columna interna de búsqueda');

select tests.as_anon();
select throws_ok($$select api.search_posts(array['prácticas'])$$, '42501', null, 'Sin sesión no se puede buscar');

select * from finish();
rollback;
