-- Pasatiempos más difíciles:
--   · Sudoku siempre 9×9; fuera los 6×6 y los 9×9 de 31–36 pistas (quedan los de 27 y los
--     nuevos de 22–25 de la migración anterior).
--   · Sedes de 8×8 y 9×9 (fuera los de 6×6 y 7×7).
--   · ¿Qué mercado es?: el autocompletado ofrece todos los países del mundo.
--   · Memoria: 12 parejas.
-- Los días ya creados se quedan como están; los futuros sin partidas se vuelven a crear.

update games.bank set activo = false
 where (kind = 'sudoku' and (ref like 'sudoku6-%' or (ref like 'sudoku9-0%' and dificultad < 3)))
    or (kind = 'sedes' and (ref like 'sedes6-%' or ref like 'sedes7-%'));

create or replace function games.ensure_day(p_fecha date default null)
returns int language plpgsql security definer set search_path = ''
as $$
declare
  v_fecha date := coalesce(p_fecha, games.today());
  v_dow int := extract(isodow from v_fecha)::int;   -- 1 = lunes
  v_numero int := v_fecha - date '2026-11-30';      -- n.º 1 = 1/12/2026 (siempre positivo)
  v_seed text := v_fecha::text;
  v_new int := 0;
  v_id uuid;
  b games.bank;
  t jsonb;
  v_filter text;
  v_n int;
begin
  if exists (select 1 from games.daily_puzzles d where d.fecha = v_fecha
              group by d.fecha having count(*) >= 6) then
    return 0;
  end if;

  -- Sedes: 8×8 y 9×9 (antes 6×6 a 8×8), con 9×9 más a menudo hacia el fin de semana.
  v_n := (array[8, 8, 9, 8, 9, 9, 9])[v_dow];
  b := games.pick_bank('sedes', v_fecha, 'sedes' || v_n || '-%');
  if b.id is not null then
    t := games.transform_sedes(b.contenido ->> 'regions', b.solucion -> 'queens', v_n, v_seed);
    insert into games.daily_puzzles (juego, fecha, numero, tematica, dificultad, contenido, solucion, bank_ref)
    values ('sedes', v_fecha, v_numero, true, b.dificultad,
            jsonb_build_object('size', v_n, 'regions', t ->> 'regions'),
            jsonb_build_object('queens', t -> 'queens'), b.ref)
    on conflict (juego, fecha) do nothing;
    v_new := v_new + 1;
  end if;

  -- Sudoku: siempre 9×9 (fuera los 6×6 y los de muchas pistas).
  v_filter := 'sudoku9-%';
  b := games.pick_bank('sudoku', v_fecha, v_filter);
  if b.id is not null then
    t := games.transform_sudoku(b.contenido ->> 'givens', b.solucion ->> 'grid',
           (b.contenido ->> 'size')::int, (b.contenido ->> 'box_rows')::int, (b.contenido ->> 'box_cols')::int, v_seed);
    insert into games.daily_puzzles (juego, fecha, numero, tematica, dificultad, contenido, solucion, bank_ref)
    values ('sudoku', v_fecha, v_numero, false, b.dificultad,
            (b.contenido - 'givens') || jsonb_build_object('givens', t ->> 'givens'),
            jsonb_build_object('grid', t ->> 'grid'), b.ref)
    on conflict (juego, fecha) do nothing;
    v_new := v_new + 1;
  end if;

  -- Crucigrama: la app recibe un resumen por palabra para marcarla correcta sin conexión.
  b := games.pick_bank('crucigrama', v_fecha);
  if b.id is not null then
    v_id := util.uuid_v7();
    insert into games.daily_puzzles (id, juego, fecha, numero, tematica, dificultad, contenido, solucion, bank_ref)
    values (v_id, 'crucigrama', v_fecha, v_numero, b.tematica, b.dificultad,
            b.contenido || jsonb_build_object('hashes',
              (select coalesce(jsonb_agg(games.sha256(v_id::text || ':' || (o - 1) || ':' || a) order by o), '[]')
                 from jsonb_array_elements_text(b.solucion -> 'answers') with ordinality x(a, o))),
            b.solucion, b.ref)
    on conflict (juego, fecha) do nothing;
    v_new := v_new + 1;
  end if;

  -- ¿Qué mercado es?: pistas, lista de países para autocompletar y resúmenes de los alias.
  b := games.pick_bank('mercado', v_fecha);
  if b.id is not null then
    v_id := util.uuid_v7();
    insert into games.daily_puzzles (id, juego, fecha, numero, tematica, dificultad, contenido, solucion, bank_ref)
    values (v_id, 'mercado', v_fecha, v_numero, true, b.dificultad,
            jsonb_build_object(
              'pistas', b.contenido -> 'pistas',
              'max_intentos', jsonb_array_length(b.contenido -> 'pistas'),
              -- Todos los países del mundo (antes solo los ~50 del banco: era fácil descartar).
              'opciones', (select jsonb_agg(o.nombre order by o.nombre)
                             from (select p.nombre from games.paises p
                                   union
                                   select x.solucion ->> 'nombre' from games.bank x
                                    where x.kind = 'mercado' and x.activo) o),
              'hashes', (select coalesce(jsonb_agg(games.sha256(v_id::text || ':' || a)), '[]')
                           from jsonb_array_elements_text(b.solucion -> 'alias') a)),
            b.solucion, b.ref)
    on conflict (juego, fecha) do nothing;
    v_new := v_new + 1;
  end if;

  -- Memoria: 12 parejas país–capital del día (antes 8).
  insert into games.daily_puzzles (juego, fecha, numero, tematica, dificultad, contenido, solucion)
  select 'memoria', v_fecha, v_numero, true, 1,
         jsonb_build_object('pares', jsonb_agg(x.contenido || jsonb_build_object('id', x.ref) order by x.o),
                            'seed', abs(hashtext(v_seed || ':memoria'))),
         '{}'::jsonb
    from (select b2.ref, b2.contenido, md5(b2.ref || v_seed) as o from games.bank b2
           where b2.kind = 'memoria' and b2.activo order by md5(b2.ref || v_seed) limit 12) x
  having count(*) = 12
  on conflict (juego, fecha) do nothing;

  -- Serpiente: tablero y semilla del día (la comida sale de la semilla en la app).
  insert into games.daily_puzzles (juego, fecha, numero, tematica, dificultad, contenido)
  values ('serpiente', v_fecha, v_numero, false, 1,
          jsonb_build_object('cols', 15, 'rows', 19, 'seed', abs(hashtext(v_seed || ':serpiente')),
                             'mapa', ((v_numero % 4) + 4) % 4))
  on conflict (juego, fecha) do nothing;

  return v_new + 2;
end;
$$;

delete from games.daily_puzzles d
 where d.fecha > games.today()
   and not exists (select 1 from games.results r where r.puzzle_id = d.id);
