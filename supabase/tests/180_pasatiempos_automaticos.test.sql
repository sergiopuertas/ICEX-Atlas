-- Pasatiempos automáticos: los generadores crean tableros válidos y distintos, sin banco.
begin;
\ir helpers.inc
select plan(24);

select tests.clear_authentication();
delete from games.daily_puzzles where fecha > games.today();

-- El cron crea un día por llamada hasta tener la semana entera, y entonces no hace nada.
select is(games.prepare_next(3), games.today() + 1, 'prepare_next: empieza por mañana');
select is(games.prepare_next(3), games.today() + 2, 'prepare_next: sigue por el primer día que falta');
select is(games.prepare_next(3), games.today() + 3, 'prepare_next: hasta el último día pedido');
select is(games.prepare_next(3), null, 'prepare_next: con todo listo no crea nada');
select is((select count(*)::int from games.daily_puzzles where fecha = games.today()), 6,
  'prepare_next: el día de hoy también existe');

select games.generate_day(games.today() + i) from generate_series(4, 7) i;
create temp table semana on commit drop as
  select * from games.daily_puzzles where fecha between games.today() + 1 and games.today() + 7;

select is((select count(*)::int from semana), 42, 'Siete días con sus seis pasatiempos');
select is((select count(*)::int from semana where bank_ref is not null), 0, 'Nada sale del banco: todo es nuevo');
select is(games.generate_day(games.today() + 1), 0, 'generate_day es idempotente');

-- Sudoku
select ok((select bool_and(length(replace(contenido ->> 'givens', '0', '')) between 17 and 27)
             from semana where juego = 'sudoku'), 'Sudoku: entre 17 y 27 pistas');
select ok((select bool_and(array_to_string(games.sudoku_solve(string_to_array(contenido ->> 'givens', null)::int[]), '')
                           = solucion ->> 'grid') from semana where juego = 'sudoku'),
  'Sudoku: resolverlo da la solución guardada');
select is(games.sudoku_solve(array[1, 1] || array_fill(0, array[79])), null, 'Sudoku (negativo): sin solución devuelve null');
-- Unicidad: ninguna casilla vacía admite otra cifra que lleve a una solución (un sudoku).
select is((select count(*)::int
             from (select string_to_array(contenido ->> 'givens', null)::int[] as g,
                          string_to_array(solucion ->> 'grid', null)::int[] as s
                     from semana where juego = 'sudoku' order by fecha limit 1) x,
                  generate_series(1, 81) i, generate_series(1, 9) d
            where x.g[i] = 0 and d <> x.s[i]
              and games.sudoku_solve(x.g[:i - 1] || d || x.g[i + 1:]) is not null), 0,
  'Sudoku: solución única');

-- Sedes
create temp table sedes on commit drop as
  select (contenido ->> 'size')::int as n, contenido ->> 'regions' as r,
         array(select ascii(ch) - 97 from regexp_split_to_table(contenido ->> 'regions', '') with ordinality t(ch, o) order by o) as reg,
         array(select q::int from jsonb_array_elements_text(solucion -> 'queens') with ordinality t(q, o) order by o) as q
    from semana where juego = 'sedes';
select ok((select bool_and(length(r) = n * n and n in (8, 9)) from sedes), 'Sedes: tableros de 8×8 y 9×9');
select ok((select bool_and(games.sedes_other(reg, n, q) is null) from sedes), 'Sedes: solución única');
select ok((select bool_and(games.sedes_other(reg, n, array_fill(-1, array[n])) = q) from sedes),
  'Sedes: buscarla desde cero da la solución guardada');

-- Crucigrama
create temp table cruci on commit drop as
  select d.id, d.contenido, w.o, w.w, d.solucion -> 'answers' ->> (w.o - 1)::int as a
    from semana d, jsonb_array_elements(d.contenido -> 'words') with ordinality w(w, o) where d.juego = 'crucigrama';
select ok((select min(c) >= 7 from (select count(*) c from cruci group by id) x), 'Crucigrama: siete palabras o más');
select is((select count(*)::int from (
             select id, (w ->> 'row')::int + case when w ->> 'dir' = 'V' then k else 0 end as r,
                    (w ->> 'col')::int + case when w ->> 'dir' = 'H' then k else 0 end as c,
                    count(distinct substr(a, k + 1, 1)) as letras
               from cruci, generate_series(0, length(a) - 1) k group by 1, 2, 3) x
            where letras > 1 or r not between 0 and 7 or c not between 0 and 7), 0,
  'Crucigrama: los cruces coinciden y nada se sale del tablero');
select ok((select bool_and(contenido -> 'hashes' ->> (o - 1)::int = games.sha256(id || ':' || (o - 1) || ':' || a)
                           and length(w ->> 'clue') > 0) from cruci), 'Crucigrama: resumen y pista en cada palabra');
select is((select count(*) - count(distinct a) from cruci)::int, 0, 'Crucigrama: ninguna palabra se repite en la semana');

-- ¿Qué mercado es? y Memoria
select ok((select bool_and(jsonb_array_length(contenido -> 'pistas') = 5 and not contenido -> 'pistas' @> '[null]'
                           and contenido -> 'opciones' ? (solucion ->> 'nombre')
                           and contenido -> 'hashes' ? games.sha256(id || ':' || games.normalize_answer(solucion ->> 'nombre')))
             from semana where juego = 'mercado'), '¿Qué mercado es?: cinco pistas y respuesta comprobable');
select is((select count(distinct solucion ->> 'nombre')::int from semana where juego = 'mercado'), 7,
  '¿Qué mercado es?: siete países distintos');
select ok((select bool_and((select count(distinct p ->> 'capital') from jsonb_array_elements(contenido -> 'pares') p) = 12)
             from semana where juego = 'memoria'), 'Memoria: doce parejas distintas');

-- Si un generador falla, ese juego sale del banco: nunca falta un pasatiempo.
update games.palabras set activa = false;
select games.generate_day(games.today() + 8);
select ok((select bank_ref is not null from games.daily_puzzles where fecha = games.today() + 8 and juego = 'crucigrama'),
  'Respaldo: sin palabras, el crucigrama sale del banco');

select tests.create_member('Socia Tramposa') as socia \gset
select tests.authenticate_as(:'socia');
select throws_ok($$select games.prepare_next()$$, '42501', null, 'prepare_next (negativo): un socio no puede generar');

select * from finish();
rollback;
