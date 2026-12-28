-- =============================================================================
-- ICEX Atlas · pasatiempos automáticos (2/2): generadores (D-048)
--
-- Cada día se crean pasatiempos NUEVOS dentro de la base de datos; ya no salen de una lista
-- cerrada de niveles que haya que ampliar con migraciones:
--   Sudoku              cuadrícula al azar; se quitan pistas mientras la solución sea única
--   Sedes               regiones al azar, corregidas hasta que la solución es única
--   Crucigrama          tablero nuevo con las palabras que hace más tiempo que no salen
--   ¿Qué mercado es?    país que hace más tiempo que no sale, con otra combinación de pistas
--   Memoria             doce países que hace tiempo que no salen
--   Serpiente           semilla del día (como hasta ahora)
--
-- pg_cron llama cada hora a games.prepare_next(), que crea UN día si falta alguno de los siete
-- siguientes: la generación va siempre por delante y nunca la espera un usuario. El banco
-- antiguo (games.bank, games.ensure_day) se queda como respaldo si un generador falla.
-- =============================================================================

-- ------------------------------------------------------------------ Sudoku -----
-- Resuelve un 9×9 (0 = vacía) probando siempre la casilla con menos opciones, y las cifras en
-- orden aleatorio. Devuelve una solución o null. Iterativo, con máscaras de bits.
create or replace function games.sudoku_solve(p_grid int[])
returns int[] language plpgsql volatile set search_path = ''
as $$
declare
  g int[] := p_grid;
  v_row int[] := array_fill(0, array[9]);
  v_col int[] := array_fill(0, array[9]);
  v_box int[] := array_fill(0, array[9]);
  v_empty int[] := '{}';
  v_pos int[] := '{}';       -- casilla elegida en cada nivel
  v_rem int[] := '{}';       -- cifras que quedan por probar en cada nivel
  v_depth int := 0;
  r int; c int; b int; i int; k int; m int; v_n int; v_bit int;
  v_best int; v_best_mask int; v_best_n int;
begin
  for i in 1 .. 81 loop
    if g[i] = 0 then
      v_empty := v_empty || i;
    else
      r := (i - 1) / 9 + 1; c := (i - 1) % 9 + 1; b := ((r - 1) / 3) * 3 + (c - 1) / 3 + 1;
      v_bit := 1 << (g[i] - 1);
      if (v_row[r] | v_col[c] | v_box[b]) & v_bit <> 0 then return null; end if;
      v_row[r] := v_row[r] | v_bit; v_col[c] := v_col[c] | v_bit; v_box[b] := v_box[b] | v_bit;
    end if;
  end loop;

  loop
    -- Baja un nivel: la casilla vacía con menos opciones.
    v_best := null; v_best_n := 10; v_best_mask := 0;
    foreach i in array v_empty loop
      continue when g[i] <> 0;
      r := (i - 1) / 9 + 1; c := (i - 1) % 9 + 1; b := ((r - 1) / 3) * 3 + (c - 1) / 3 + 1;
      m := 511 & ~(v_row[r] | v_col[c] | v_box[b]);
      v_n := bit_count(m::bit(9));
      if v_n < v_best_n then
        v_best := i; v_best_n := v_n; v_best_mask := m;
        exit when v_n <= 1;
      end if;
    end loop;
    if v_best is null then return g; end if;
    v_depth := v_depth + 1;
    v_pos[v_depth] := v_best;
    v_rem[v_depth] := v_best_mask;

    -- Prueba la siguiente cifra; si no quedan, deshace niveles.
    loop
      i := v_pos[v_depth];
      r := (i - 1) / 9 + 1; c := (i - 1) % 9 + 1; b := ((r - 1) / 3) * 3 + (c - 1) / 3 + 1;
      if g[i] <> 0 then
        v_bit := ~(1 << (g[i] - 1));
        v_row[r] := v_row[r] & v_bit; v_col[c] := v_col[c] & v_bit; v_box[b] := v_box[b] & v_bit;
        g[i] := 0;
      end if;
      m := v_rem[v_depth];
      if m <> 0 then
        k := floor(random() * 9)::int;
        while m & (1 << k) = 0 loop k := (k + 1) % 9; end loop;
        v_bit := 1 << k;
        v_rem[v_depth] := m & ~v_bit;
        g[i] := k + 1;
        v_row[r] := v_row[r] | v_bit; v_col[c] := v_col[c] | v_bit; v_box[b] := v_box[b] | v_bit;
        exit;
      end if;
      v_depth := v_depth - 1;
      if v_depth = 0 then return null; end if;
    end loop;
  end loop;
end;
$$;

-- Sudoku nuevo de solución única con unas p_pistas pistas (nunca más de 27).
create or replace function games.make_sudoku(p_pistas int default 25)
returns jsonb language plpgsql volatile set search_path = ''
as $$
declare
  v_full int[]; g int[]; t int[];
  v_best int[]; v_best_full int[]; v_best_n int := 82;
  v_n int; i int; d int; v int; v_unica boolean;
begin
  for v_try in 1 .. 6 loop
    v_full := games.sudoku_solve(array_fill(0, array[81]));
    g := v_full;
    v_n := 81;
    for i in select x from generate_series(1, 81) x order by random() loop
      exit when v_n <= p_pistas;
      v := g[i];
      v_unica := true;
      -- Sigue siendo única si ninguna otra cifra en esa casilla lleva a una solución.
      for d in 1 .. 9 loop
        continue when d = v;
        t := g; t[i] := d;
        if games.sudoku_solve(t) is not null then v_unica := false; exit; end if;
      end loop;
      if v_unica then g[i] := 0; v_n := v_n - 1; end if;
    end loop;
    if v_n < v_best_n then v_best := g; v_best_full := v_full; v_best_n := v_n; end if;
    exit when v_best_n <= p_pistas;
  end loop;
  if v_best_n > 27 then raise exception 'Sudoku: demasiadas pistas (%)', v_best_n; end if;
  return jsonb_build_object(
    'tematica', false,
    'dificultad', case when v_best_n >= 25 then 3 else 4 end,
    'contenido', jsonb_build_object('size', 9, 'box_rows', 3, 'box_cols', 3, 'givens', array_to_string(v_best, '')),
    'solucion', jsonb_build_object('grid', array_to_string(v_best_full, '')));
end;
$$;

-- ------------------------------------------------------------------- Sedes -----
-- Busca una colocación válida distinta de p_queens (columna de cada fila, desde 0): una por
-- fila, columna y región, sin tocarse. null = la solución es única.
create or replace function games.sedes_other(p_regions int[], p_n int, p_queens int[])
returns int[] language plpgsql immutable set search_path = ''
as $$
declare
  q int[] := array_fill(-1, array[p_n]);
  v_cols int := 0;
  v_regs int := 0;
  r int := 1;
  c int; v_reg int;
begin
  while r > 0 loop
    c := q[r];
    if c >= 0 then                                  -- quita la que había y sigue por la siguiente
      v_cols := v_cols & ~(1 << c);
      v_regs := v_regs & ~(1 << p_regions[(r - 1) * p_n + c + 1]);
    end if;
    c := c + 1;
    while c < p_n loop
      v_reg := p_regions[(r - 1) * p_n + c + 1];
      exit when v_cols & (1 << c) = 0 and v_regs & (1 << v_reg) = 0
            and (r = 1 or abs(q[r - 1] - c) > 1);
      c := c + 1;
    end loop;
    if c >= p_n then
      q[r] := -1;
      r := r - 1;
    else
      q[r] := c;
      if r = p_n then
        if q <> p_queens then return q; end if;     -- la propia solución: sigue buscando
        v_cols := v_cols | (1 << c); v_regs := v_regs | (1 << v_reg);
      else
        v_cols := v_cols | (1 << c); v_regs := v_regs | (1 << v_reg);
        r := r + 1;
      end if;
    end if;
  end loop;
  return null;
end;
$$;

-- Casillas vecinas (arriba, abajo, izquierda, derecha) de la casilla i (desde 1).
create or replace function games.neighbours(p_i int, p_n int)
returns int[] language sql immutable set search_path = ''
as $$
  select array_remove(array[
    case when p_i > p_n then p_i - p_n end,
    case when p_i <= p_n * (p_n - 1) then p_i + p_n end,
    case when (p_i - 1) % p_n > 0 then p_i - 1 end,
    case when (p_i - 1) % p_n < p_n - 1 then p_i + 1 end], null);
$$;

-- ¿Sigue siendo una sola pieza la región sin la casilla p_sin?
create or replace function games.region_connected(p_regions int[], p_n int, p_region int, p_sin int)
returns boolean language plpgsql immutable set search_path = ''
as $$
declare
  v_seen int[]; v_next int := 1; j int;
  v_total int := cardinality(array_positions(p_regions, p_region)) - 1;
begin
  if v_total < 2 then return false; end if;         -- sin regiones de una casilla: serían un regalo
  select array[x] into v_seen from unnest(array_positions(p_regions, p_region)) x where x <> p_sin limit 1;
  while v_next <= cardinality(v_seen) loop
    foreach j in array games.neighbours(v_seen[v_next], p_n) loop
      if j <> p_sin and p_regions[j] = p_region and not j = any (v_seen) then v_seen := v_seen || j; end if;
    end loop;
    v_next := v_next + 1;
  end loop;
  return cardinality(v_seen) = v_total;
end;
$$;

-- Tablero de Sedes nuevo de p_n × p_n con solución única.
create or replace function games.make_sedes(p_n int default 9)
returns jsonb language plpgsql volatile set search_path = ''
as $$
declare
  v_queens int[]; v_alt int[]; v_reg int[]; v_peso float8[];
  v_ok boolean; r int; c int; i int; j int; k int; v_libres int;
  v_map int[]; v_next int; v_out text; v_tam int[];
begin
  for v_try in 1 .. 200 loop
    -- La solución: una permutación sin columnas contiguas en filas seguidas.
    loop
      select array_agg(x order by random()) into v_queens from generate_series(0, p_n - 1) x;
      v_ok := true;
      for r in 2 .. p_n loop
        if abs(v_queens[r] - v_queens[r - 1]) <= 1 then v_ok := false; exit; end if;
      end loop;
      exit when v_ok;
    end loop;

    -- Las regiones crecen desde cada sede, a ritmos distintos (tamaños variados), pero primero
    -- las que tienen menos de tres casillas: una región diminuta regala la sede.
    v_tam := array_fill(1, array[p_n]);
    v_reg := array_fill(-1, array[p_n * p_n]);
    select array_agg(0.3 + 2.7 * random()) into v_peso from generate_series(1, p_n);
    for r in 1 .. p_n loop v_reg[(r - 1) * p_n + v_queens[r] + 1] := r - 1; end loop;
    v_libres := p_n * p_n - p_n;
    while v_libres > 0 loop
      select x.i, x.k into i, k
        from (select f.i, v_reg[nb] as k from generate_series(1, p_n * p_n) f(i),
                     unnest(games.neighbours(f.i, p_n)) nb
               where v_reg[f.i] < 0 and v_reg[nb] >= 0) x
       order by v_tam[x.k + 1] >= 3, -ln(1 - random()) / v_peso[x.k + 1] limit 1;
      v_reg[i] := k;
      v_tam[k + 1] := v_tam[k + 1] + 1;
      v_libres := v_libres - 1;
    end loop;

    -- Mientras haya otra solución, una de sus casillas pasa a la región vecina: esa
    -- solución deja de valer (dos sedes en una región) y la buena no se toca.
    for v_step in 1 .. 60 loop
      v_alt := games.sedes_other(v_reg, p_n, v_queens);
      if v_alt is null then
        -- Regiones con letras por orden de aparición: la app pinta cada letra de un color.
        v_map := array_fill(null::int, array[p_n]); v_next := 0; v_out := '';
        foreach k in array v_reg loop
          if v_map[k + 1] is null then v_map[k + 1] := v_next; v_next := v_next + 1; end if;
          v_out := v_out || chr(97 + v_map[k + 1]);
        end loop;
        return jsonb_build_object(
          'tematica', true, 'dificultad', p_n - 5,
          'contenido', jsonb_build_object('size', p_n, 'regions', v_out),
          'solucion', jsonb_build_object('queens', to_jsonb(v_queens)));
      end if;
      v_ok := false;
      for i, k in
        select x.i, v_reg[nb]
          from (select (f.r - 1) * p_n + v_alt[f.r] + 1 as i from generate_series(1, p_n) f(r)
                 where v_alt[f.r] <> v_queens[f.r]) x,
               unnest(games.neighbours(x.i, p_n)) nb
         where v_reg[nb] <> v_reg[x.i]
         order by random()
      loop
        if games.region_connected(v_reg, p_n, v_reg[i], i) then
          v_reg[i] := k; v_ok := true; exit;
        end if;
      end loop;
      exit when not v_ok;
    end loop;
  end loop;
  raise exception 'Sedes: sin tablero único de %×%', p_n, p_n;
end;
$$;

-- -------------------------------------------------------------- Crucigrama -----
-- Crucigrama libre de 8×8 con p_objetivo palabras (como mínimo 7), entre las que hace más
-- tiempo que no salen. Cada palabra usa su siguiente pista.
create or replace function games.make_crucigrama(p_fecha date, p_objetivo int default 8)
returns jsonb language plpgsql volatile set search_path = ''
as $$
declare
  n constant int := 8;
  v_pool text[]; v_words text[];
  g text[];                    -- letras del tablero (n × n)
  h int[];                     -- 1 = casilla de una horizontal, 2 = de una vertical, 3 = de las dos
  p_w text[]; p_r int[]; p_c int[]; p_v boolean[];
  b_w text[]; b_r int[]; b_c int[]; b_v boolean[];
  w text; ch text; v_vert boolean; v_ok boolean;
  v_len int; i int; j int; k int; x int; r int; c int; rr int; cc int; pos int; v_opts int;
  o_r int; o_c int; o_v boolean;
  v_contenido jsonb; v_answers jsonb; v_tem boolean;
begin
  -- La mitad del vocabulario que hace más que no sale: evita repetir palabras durante semanas y
  -- deja variedad de sobra para que encajen (con solo las más antiguas quedarían las difíciles).
  select array_agg(q.respuesta) into v_pool
    from (select pa.respuesta from games.palabras pa
           where pa.activa and length(pa.respuesta) <= n
           order by pa.ultimo_uso nulls first, random()
           limit (select greatest(60, count(*) / 2) from games.palabras x where x.activa)) q;

  for v_try in 1 .. 60 loop
    select array_agg(z.y) into v_words from (select y from unnest(v_pool) y order by random() limit 90) z;
    select y into w from unnest(v_words) with ordinality z(y, o) where length(y) >= 6 order by o limit 1;
    exit when w is null;
    g := array_fill(''::text, array[n * n]);
    h := array_fill(0, array[n * n]);
    r := 1 + floor(random() * (n - 2))::int;
    c := floor(random() * (n - length(w) + 1))::int;
    p_w := array[w]; p_r := array[r]; p_c := array[c]; p_v := array[false];
    for k in 1 .. length(w) loop
      g[r * n + c + k] := substr(w, k, 1); h[r * n + c + k] := 1;
    end loop;

    foreach w in array v_words loop
      exit when cardinality(p_w) >= p_objetivo;
      continue when w = p_w[1];
      v_len := length(w);
      v_opts := 0;
      for x in 1 .. cardinality(p_w) loop
        v_vert := not p_v[x];                       -- perpendicular a la palabra cruzada
        for i in 1 .. length(p_w[x]) loop
          ch := substr(p_w[x], i, 1);
          for j in 1 .. v_len loop
            continue when substr(w, j, 1) <> ch;
            if v_vert then r := p_r[x] - (j - 1); c := p_c[x] + (i - 1);
            else r := p_r[x] + (i - 1); c := p_c[x] - (j - 1); end if;
            continue when r < 0 or c < 0
              or (v_vert and r + v_len > n) or (not v_vert and c + v_len > n);
            -- No se pega por delante ni por detrás a otra palabra.
            if v_vert then
              continue when (r > 0 and g[(r - 1) * n + c + 1] <> '')
                or (r + v_len < n and g[(r + v_len) * n + c + 1] <> '');
            else
              continue when (c > 0 and g[r * n + c] <> '')
                or (c + v_len < n and g[r * n + c + v_len + 1] <> '');
            end if;
            v_ok := true;
            for k in 0 .. v_len - 1 loop
              if v_vert then rr := r + k; cc := c; else rr := r; cc := c + k; end if;
              pos := rr * n + cc + 1;
              if g[pos] <> '' then
                -- Cruce: misma letra y nunca encima de otra en la misma dirección.
                if g[pos] <> substr(w, k + 1, 1) or h[pos] & (case when v_vert then 2 else 1 end) <> 0 then
                  v_ok := false; exit;
                end if;
              elsif v_vert then
                if (cc > 0 and g[pos - 1] <> '') or (cc < n - 1 and g[pos + 1] <> '') then v_ok := false; exit; end if;
              else
                if (rr > 0 and g[pos - n] <> '') or (rr < n - 1 and g[pos + n] <> '') then v_ok := false; exit; end if;
              end if;
            end loop;
            if v_ok then
              v_opts := v_opts + 1;
              if random() < 1.0 / v_opts then o_r := r; o_c := c; o_v := v_vert; end if;
            end if;
          end loop;
        end loop;
      end loop;
      continue when v_opts = 0;
      p_w := p_w || w; p_r := p_r || o_r; p_c := p_c || o_c; p_v := p_v || o_v;
      for k in 0 .. v_len - 1 loop
        pos := case when o_v then (o_r + k) * n + o_c + 1 else o_r * n + o_c + k + 1 end;
        g[pos] := substr(w, k + 1, 1);
        h[pos] := h[pos] | (case when o_v then 2 else 1 end);
      end loop;
    end loop;

    if b_w is null or cardinality(p_w) > cardinality(b_w) then
      b_w := p_w; b_r := p_r; b_c := p_c; b_v := p_v;
    end if;
    exit when cardinality(b_w) >= p_objetivo;
  end loop;
  if coalesce(cardinality(b_w), 0) < 7 then
    raise exception 'Crucigrama: solo caben % palabras', coalesce(cardinality(b_w), 0);
  end if;

  -- Numeración clásica (orden de lectura de la primera casilla); primero las horizontales.
  with puestas as (
    select t.w, t.r, t.c, t.v, dense_rank() over (order by t.r, t.c) as num
      from unnest(b_w, b_r, b_c, b_v) t(w, r, c, v)
  ), con_pista as (
    select pu.*, pa.tematica, pa.pistas[1 + pa.usos % cardinality(pa.pistas)] as pista
      from puestas pu join games.palabras pa on pa.respuesta = pu.w
  )
  select jsonb_build_object('rows', n, 'cols', n, 'words', jsonb_agg(jsonb_build_object(
           'n', cp.num, 'dir', case when cp.v then 'V' else 'H' end, 'row', cp.r, 'col', cp.c,
           'len', length(cp.w), 'clue', cp.pista) order by cp.v, cp.num)),
         jsonb_agg(cp.w order by cp.v, cp.num),
         count(*) filter (where cp.tematica) * 2 >= count(*)
    into v_contenido, v_answers, v_tem from con_pista cp;

  update games.palabras set usos = usos + 1, ultimo_uso = p_fecha where respuesta = any (b_w);
  return jsonb_build_object('tematica', v_tem, 'dificultad', 2, 'contenido', v_contenido,
                            'solucion', jsonb_build_object('answers', v_answers));
end;
$$;

-- -------------------------------------------------------- ¿Qué mercado es? -----
-- Cinco pistas de más difícil a más fácil: región, dos entre idioma, moneda, vecinos y una
-- curiosidad, otra curiosidad y la capital. La combinación cambia cada vez que sale el país.
create or replace function games.make_mercado(p_fecha date, p_nivel_max int default 2)
returns jsonb language plpgsql volatile set search_path = ''
as $$
declare
  p games.paises;
  v_nombre text; v_cap text; v_hechos text[]; v_vecinos text; v_medio text[];
begin
  select * into p from games.paises x
   where x.nivel is not null and (case when p_nivel_max >= 3 then x.nivel >= 2 else x.nivel <= p_nivel_max end)
   order by x.ultimo_mercado nulls first, random() limit 1;
  if p.nombre is null then raise exception '¿Qué mercado es?: no hay países'; end if;
  v_nombre := games.normalize_answer(p.nombre);
  v_cap := games.normalize_answer(p.capital);
  select array_agg(h order by random()) into v_hechos from unnest(p.pistas) h;
  -- Hasta tres vecinos. Sin los que no tienen nivel (fronteras en disputa) ni los que delatan la
  -- respuesta (Guinea y Guinea-Bisáu, Sudán y Sudán del Sur…).
  select string_agg(y.nombre, ', ') into v_vecinos
    from (select x.nombre from games.paises x where x.iso = any (p.vecinos)
             and (x.nivel is not null or x.iso = 'ES')
             and position(v_nombre in games.normalize_answer(x.nombre)) = 0
             and position(games.normalize_answer(x.nombre) in v_nombre) = 0
           order by random() limit 3) y;

  select array_agg(z.txt order by z.orden) into v_medio
    from (select * from (values
            (case when p.idioma ~ '( y | e |,)' then 'Idiomas: ' else 'Idioma: ' end || p.idioma,
             -- Un idioma que se llama casi como el país (polaco, turco…) va más tarde.
             case when left(games.normalize_answer(p.idioma), 3) = left(v_nombre, 3) then 4 else 1 end),
            ('Moneda: ' || p.moneda, 2),
            (v_hechos[2], 3),
            ('Entre sus vecinos: ' || v_vecinos, 5)) m(txt, orden)
           where m.txt is not null order by random() limit 2) z;

  update games.paises set ultimo_mercado = p_fecha where nombre = p.nombre;
  return jsonb_build_object(
    'tematica', true, 'dificultad', p.nivel + 1,
    'contenido', jsonb_build_object(
      'pistas', to_jsonb(array[p.region] || v_medio || array[v_hechos[1],
        case when v_cap ~ ('\m' || v_nombre || '\M') or v_nombre ~ ('\m' || regexp_replace(v_cap, '[^A-ZÑ ]', '', 'g') || '\M')
             then 'Su capital se llama casi igual que el país, que empieza por «' || left(v_nombre, 1) || '»'
             else 'Capital: ' || p.capital end]),
      'max_intentos', 5,
      'opciones', (select jsonb_agg(x.nombre order by x.nombre) from games.paises x)),
    'solucion', jsonb_build_object('nombre', p.nombre, 'alias',
      (select jsonb_agg(distinct a) from unnest(p.alias || v_nombre) a)));
end;
$$;

-- ----------------------------------------------------------------- Memoria -----
-- Doce parejas país–capital, con p_dificiles poco conocidas. Fuera las que se resuelven solas
-- (Panamá, Túnez…) y los nombres que no caben en una carta.
create or replace function games.make_memoria(p_fecha date, p_dificiles int default 3)
returns jsonb language plpgsql volatile set search_path = ''
as $$
declare v_ids text[]; v_pares jsonb;
begin
  with validos as (
    select p.iso, p.nivel, row_number() over (partition by p.nivel = 3 order by p.ultimo_memoria nulls first, random()) as o
      from games.paises p
     where p.nivel is not null and p.capital !~ '\(' and length(p.capital) <= 18 and length(p.nombre) <= 22
       and position(games.normalize_answer(p.nombre) in games.normalize_answer(p.capital)) = 0
       and position(games.normalize_answer(p.capital) in games.normalize_answer(p.nombre)) = 0
  )
  select array_agg(v.iso) into v_ids from validos v
   where v.o <= case when v.nivel = 3 then p_dificiles else 12 - p_dificiles end;
  if coalesce(cardinality(v_ids), 0) <> 12 then raise exception 'Memoria: faltan países'; end if;

  select jsonb_agg(jsonb_build_object('id', 'pais-' || lower(p.iso), 'pais', p.nombre, 'capital', p.capital,
           -- La bandera es el código ISO en «indicadores regionales» de Unicode.
           'bandera', chr(127397 + ascii(p.iso)) || chr(127397 + ascii(substr(p.iso, 2)))) order by random())
    into v_pares from games.paises p where p.iso = any (v_ids);
  update games.paises set ultimo_memoria = p_fecha where iso = any (v_ids);
  return jsonb_build_object('tematica', true, 'dificultad', 2,
    'contenido', jsonb_build_object('pares', v_pares, 'seed', floor(random() * 2147483647)::int),
    'solucion', '{}'::jsonb);
end;
$$;

-- ------------------------------------------------------------- orquestación ----
-- Genera lo que falte de un día. Si un generador falla, ese juego sale del banco de respaldo.
create or replace function games.generate_day(p_fecha date)
returns int language plpgsql security definer set search_path = ''
as $$
declare
  v_dow int := extract(isodow from p_fecha)::int;   -- 1 = lunes: la dificultad sube con la semana
  v_numero int := p_fecha - date '2026-11-30';
  v_new int := 0;
  k games.kind;
  j jsonb;
  c jsonb;
  v_id uuid;
begin
  foreach k in array array['sedes', 'sudoku', 'crucigrama', 'mercado', 'memoria']::games.kind[] loop
    continue when exists (select 1 from games.daily_puzzles d where d.fecha = p_fecha and d.juego = k);
    begin
      j := case k
        when 'sedes' then games.make_sedes((array[8, 8, 9, 8, 9, 9, 9])[v_dow])
        when 'sudoku' then games.make_sudoku((array[27, 26, 26, 25, 25, 24, 24])[v_dow])
        when 'crucigrama' then games.make_crucigrama(p_fecha, (array[8, 8, 8, 8, 9, 9, 9])[v_dow])
        when 'mercado' then games.make_mercado(p_fecha, case when v_dow >= 6 then 3 else 2 end)
        when 'memoria' then games.make_memoria(p_fecha, case when v_dow >= 6 then 5 else 3 end)
      end;
      v_id := util.uuid_v7();
      c := j -> 'contenido';
      -- Resúmenes para comprobar en el dispositivo sin conocer la respuesta (D-040).
      if k = 'crucigrama' then
        c := c || jsonb_build_object('hashes',
          (select jsonb_agg(games.sha256(v_id::text || ':' || (o - 1) || ':' || a) order by o)
             from jsonb_array_elements_text(j -> 'solucion' -> 'answers') with ordinality x(a, o)));
      elsif k = 'mercado' then
        c := c || jsonb_build_object('hashes',
          (select jsonb_agg(games.sha256(v_id::text || ':' || a))
             from jsonb_array_elements_text(j -> 'solucion' -> 'alias') a));
      end if;
      insert into games.daily_puzzles (id, juego, fecha, numero, tematica, dificultad, contenido, solucion)
      values (v_id, k, p_fecha, v_numero, (j ->> 'tematica')::boolean, (j ->> 'dificultad')::smallint, c, j -> 'solucion')
      on conflict (juego, fecha) do nothing;
      v_new := v_new + 1;
    exception when others then
      raise warning 'Pasatiempos: no se pudo generar % para %: %', k, p_fecha, sqlerrm;
    end;
  end loop;
  -- Serpiente (semilla del día) y, del banco, lo que no se haya podido generar.
  perform games.ensure_day(p_fecha);
  return v_new;
end;
$$;

-- Lo que llama el cron: asegura el día de hoy (al momento, sin generar) y crea como mucho un
-- día nuevo, el primero que falte de los p_dias siguientes. Devuelve su fecha, o null si está todo.
create or replace function games.prepare_next(p_dias int default 7)
returns date language plpgsql security definer set search_path = ''
as $$
declare v_fecha date;
begin
  if not pg_try_advisory_xact_lock(hashtext('games.prepare_next')) then return null; end if;
  perform games.ensure_day(games.today());
  select f::date into v_fecha
    from generate_series(games.today() + 1, games.today() + p_dias, interval '1 day') f
   where (select count(*) from games.daily_puzzles d where d.fecha = f::date) < 6
   order by f limit 1;
  if v_fecha is not null then perform games.generate_day(v_fecha); end if;
  return v_fecha;
end;
$$;

revoke execute on function games.sudoku_solve(int[]), games.make_sudoku(int), games.sedes_other(int[], int, int[]),
  games.neighbours(int, int), games.region_connected(int[], int, int, int), games.make_sedes(int),
  games.make_crucigrama(date, int), games.make_mercado(date, int), games.make_memoria(date, int),
  games.generate_day(date), games.prepare_next(int) from public, anon, authenticated;
grant execute on function games.generate_day(date), games.prepare_next(int) to service_role;

-- Los días futuros que salieron del banco se vuelven a crear con los generadores.
delete from games.daily_puzzles d
 where d.fecha > games.today()
   and not exists (select 1 from games.results r where r.puzzle_id = d.id);

-- Mismo nombre: sustituye a la tarea anterior.
select cron.schedule('games-daily', '7 * * * *', $$select games.prepare_next()$$);
