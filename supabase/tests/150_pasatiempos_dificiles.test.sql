-- Pasatiempos más difíciles: una semana entera de días generados cumple las nuevas reglas.
begin;
\ir helpers.inc
select plan(10);

select tests.clear_authentication();
select games.ensure_day(games.today() + i) from generate_series(1, 7) i;

create temp table semana on commit drop as
select d.*, s.solucion as sol from games.daily_puzzles d
  join lateral (select d.solucion) s on true
 where d.fecha between games.today() + 1 and games.today() + 7;

select is((select count(*)::int from semana), 42, 'Siete días con sus seis pasatiempos');
select is((select count(*)::int from semana where juego = 'sudoku' and (contenido ->> 'size')::int <> 9), 0,
  'Sudoku: siempre 9×9');
select ok((select max(length(replace(contenido ->> 'givens', '0', ''))) from semana where juego = 'sudoku') <= 27,
  'Sudoku: como mucho 27 pistas (antes hasta 36)');
select ok((select min((contenido ->> 'size')::int) from semana where juego = 'sedes') >= 8,
  'Sedes: tableros de 8×8 o más');
select ok(exists (select 1 from semana where juego = 'sedes' and (contenido ->> 'size')::int = 9),
  'Sedes: hay tableros de 9×9 durante la semana');
-- Cada solución de sedes es válida: una por fila, columna y región, sin tocarse.
select is((select count(*)::int from semana s,
             lateral (select (s.contenido ->> 'size')::int as n) n
            where s.juego = 'sedes' and not (
              (select count(distinct q) from jsonb_array_elements_text(s.sol -> 'queens') q) = n.n
              and (select count(distinct substr(s.contenido ->> 'regions', (o - 1)::int * n.n + q::int + 1, 1))
                     from jsonb_array_elements_text(s.sol -> 'queens') with ordinality x(q, o)) = n.n
              and not exists (select 1 from jsonb_array_elements_text(s.sol -> 'queens') with ordinality a(q, o)
                                join jsonb_array_elements_text(s.sol -> 'queens') with ordinality b(q, o)
                                  on b.o = a.o + 1 and abs(b.q::int - a.q::int) <= 1))), 0,
  'Sedes: las soluciones de 9×9 respetan las reglas');
select ok((select min(jsonb_array_length(contenido -> 'opciones')) from semana where juego = 'mercado') >= 190,
  '¿Qué mercado es?: el autocompletado ofrece todos los países');
select is((select count(*)::int from semana where juego = 'mercado'
            and not contenido -> 'opciones' ? (sol ->> 'nombre')), 0,
  '¿Qué mercado es?: la respuesta siempre está entre las opciones');
select is((select min(jsonb_array_length(contenido -> 'pares')) from semana where juego = 'memoria'), 12,
  'Memoria: doce parejas');

select tests.create_member('Socia Curiosa') as socia \gset
select tests.authenticate_as(:'socia');
select throws_ok($$select 1 from games.paises$$, '42501', null,
  'games.paises (negativo): no se lee directamente');

select * from finish();
rollback;
