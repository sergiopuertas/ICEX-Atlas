-- =============================================================================
-- ICEX Atlas · pasatiempos (2/3): módulo `games`
--
--   bank            banco editorial (tableros base, crucigramas, países, parejas)
--   daily_puzzles   el pasatiempo de cada día y juego (uno por juego y día, hora de Madrid)
--   results         resultado de cada socio en cada pasatiempo (validado en el servidor)
--   players         racha y ajustes del socio (ranking, misiones, tarjeta de Inicio)
--   challenges      retos entre socios
--   missions / mission_progress   misiones semanales (discretas: nunca envían avisos)
--
-- La app solo entra por funciones de `api`. La solución de un pasatiempo nunca sale del
-- servidor antes de terminarlo: para comprobar palabras del crucigrama y respuestas de
-- «¿Qué mercado es?» sin conexión, la app recibe resúmenes SHA-256 (D-040).
-- =============================================================================

-- --------------------------------------------------------------- tablas --------
create table games.bank (
  id          uuid primary key default util.uuid_v7(),
  kind        games.kind not null,
  ref         text not null unique check (ref ~ '^[a-z0-9-]{3,80}$'),
  tematica    boolean not null default false,          -- internacionalización de la empresa española
  dificultad  smallint not null default 1 check (dificultad between 1 and 5),
  contenido   jsonb not null,
  solucion    jsonb not null default '{}'::jsonb,
  activo      boolean not null default true,
  created_at  timestamptz not null default now()
);
create index bank_kind_idx on games.bank (kind) where activo;

create table games.daily_puzzles (
  id          uuid primary key default util.uuid_v7(),
  juego       games.kind not null,
  fecha       date not null,
  numero      integer not null,
  tematica    boolean not null default false,
  dificultad  smallint not null default 1,
  contenido   jsonb not null,
  solucion    jsonb not null default '{}'::jsonb,
  bank_ref    text,
  created_at  timestamptz not null default now(),
  unique (juego, fecha)
);
create index daily_puzzles_fecha_idx on games.daily_puzzles (fecha);

create table games.results (
  user_id      uuid not null references identity.members (user_id) on delete cascade,
  puzzle_id    uuid not null references games.daily_puzzles (id) on delete cascade,
  juego        games.kind not null,
  fecha        date not null,
  completado   boolean not null,
  tiempo_ms    integer not null check (tiempo_ms between 0 and 21600000),
  movimientos  integer check (movimientos >= 0),
  pistas       smallint check (pistas >= 0),
  puntos       integer check (puntos >= 0),                 -- frutas en Serpiente
  puntuacion   integer not null default 0 check (puntuacion between 0 and 1000),
  partidas     integer not null default 1 check (partidas >= 1),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  primary key (user_id, puzzle_id)
);
create index results_puzzle_idx on games.results (puzzle_id, puntuacion desc, tiempo_ms);
create index results_user_fecha_idx on games.results (user_id, fecha desc);
create trigger results_touch before update on games.results for each row execute function util.touch_updated_at();

create table games.players (
  user_id             uuid primary key references identity.members (user_id) on delete cascade,
  racha               integer not null default 0 check (racha >= 0),
  racha_max           integer not null default 0 check (racha_max >= 0),
  ultimo_dia          date,
  mostrar_en_ranking  boolean not null default true,
  mostrar_misiones    boolean not null default true,
  mostrar_en_inicio   boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);
create trigger players_touch before update on games.players for each row execute function util.touch_updated_at();

create table games.challenges (
  id            uuid primary key default util.uuid_v7(),
  puzzle_id     uuid not null references games.daily_puzzles (id) on delete cascade,
  retador_id    uuid not null references identity.members (user_id) on delete cascade,
  retado_id     uuid not null references identity.members (user_id) on delete cascade,
  estado        games.reto_estado not null default 'pendiente',
  resultado     jsonb,
  created_at    timestamptz not null default now(),
  completed_at  timestamptz,
  unique (puzzle_id, retador_id, retado_id),
  check (retador_id <> retado_id)
);
create index challenges_retado_idx on games.challenges (retado_id, puzzle_id) where estado = 'pendiente';
create index challenges_retador_idx on games.challenges (retador_id, created_at desc);

create table games.missions (
  code         text primary key check (code ~ '^[a-z0-9_]{3,40}$'),
  titulo       text not null,
  descripcion  text not null,
  objetivo     integer not null check (objetivo between 1 and 50),
  social       boolean not null,                -- true: interacción con la red; false: pasatiempos
  icono        text not null default 'flag',
  activa       boolean not null default true
);

create table games.mission_progress (
  user_id       uuid not null references identity.members (user_id) on delete cascade,
  semana        date not null,                  -- lunes de la semana (hora de Madrid)
  code          text not null references games.missions (code) on delete cascade,
  progreso      integer not null default 0 check (progreso >= 0),
  completada_at timestamptz,
  primary key (user_id, semana, code)
);

alter table games.bank enable row level security;
alter table games.daily_puzzles enable row level security;
alter table games.results enable row level security;
alter table games.players enable row level security;
alter table games.challenges enable row level security;
alter table games.missions enable row level security;
alter table games.mission_progress enable row level security;

-- ------------------------------------------------------------ utilidades -------
-- El «día» de los pasatiempos es el de Madrid para todos (ranking común, como LinkedIn).
create or replace function games.today()
returns date language sql stable set search_path = ''
as $$ select (now() at time zone 'Europe/Madrid')::date; $$;

create or replace function games.week_start(p_fecha date default null)
returns date language sql stable set search_path = ''
as $$ select date_trunc('week', coalesce(p_fecha, games.today()))::date; $$;

create or replace function games.sha256(p text)
returns text language sql immutable set search_path = ''
as $$ select encode(extensions.digest(p, 'sha256'), 'hex'); $$;

-- Igual que `normalize` del generador y de la app: mayúsculas, sin tildes, Ñ conservada.
create or replace function games.normalize_answer(p text)
returns text language sql immutable set search_path = ''
as $$
  select upper(regexp_replace(trim(translate(coalesce(p, ''),
    'áéíóúüàèìòùâêîôûäëïöñÁÉÍÓÚÜÀÈÌÒÙÂÊÎÔÛÄËÏÖ', 'aeiouuaeiouaeiouaeioÑAEIOUUAEIOUAEIOUAEIO')), '\s+', ' ', 'g'));
$$;

-- Permutación determinista de 0..n-1 a partir de una semilla.
create or replace function games.perm(p_seed text, p_n int)
returns int[] language sql immutable set search_path = ''
as $$
  select coalesce(array_agg(i order by md5(p_seed || ':' || i)), '{}')
    from generate_series(0, p_n - 1) i;
$$;

-- Sudoku equivalente: permuta dígitos, bandas, pilas, filas dentro de banda y columnas
-- dentro de pila (y traspone si las cajas son cuadradas). La solución sigue siendo única.
create or replace function games.transform_sudoku(
  p_givens text, p_grid text, p_n int, p_br int, p_bc int, p_seed text)
returns jsonb language plpgsql immutable set search_path = ''
as $$
declare
  v_bands int[] := games.perm(p_seed || ':bands', p_n / p_br);
  v_stacks int[] := games.perm(p_seed || ':stacks', p_n / p_bc);
  v_digits int[] := games.perm(p_seed || ':digits', p_n);
  v_transpose boolean := p_br = p_bc and get_byte(decode(md5(p_seed || ':t'), 'hex'), 0) % 2 = 1;
  v_rows int[] := '{}';
  v_cols int[] := '{}';
  v_within int[];
  g text := '';
  s text := '';
  r int; c int; rr int; cc int; d int; b int;
begin
  for b in 0 .. p_n / p_br - 1 loop
    v_within := games.perm(p_seed || ':rb' || b, p_br);
    for r in 0 .. p_br - 1 loop
      v_rows := v_rows || (v_bands[b + 1] * p_br + v_within[r + 1]);
    end loop;
  end loop;
  for b in 0 .. p_n / p_bc - 1 loop
    v_within := games.perm(p_seed || ':cs' || b, p_bc);
    for c in 0 .. p_bc - 1 loop
      v_cols := v_cols || (v_stacks[b + 1] * p_bc + v_within[c + 1]);
    end loop;
  end loop;
  for r in 0 .. p_n - 1 loop
    for c in 0 .. p_n - 1 loop
      if v_transpose then rr := v_rows[c + 1]; cc := v_cols[r + 1];
      else rr := v_rows[r + 1]; cc := v_cols[c + 1]; end if;
      d := substr(p_givens, rr * p_n + cc + 1, 1)::int;
      g := g || case when d = 0 then '0' else (v_digits[d] + 1)::text end;
      d := substr(p_grid, rr * p_n + cc + 1, 1)::int;
      s := s || (v_digits[d] + 1)::text;
    end loop;
  end loop;
  return jsonb_build_object('givens', g, 'grid', s);
end;
$$;

-- Sedes equivalente: una de las 8 simetrías del cuadrado y regiones renombradas por orden
-- de aparición (la app pinta cada región con un color de la paleta según su letra).
create or replace function games.transform_sedes(p_regions text, p_queens jsonb, p_n int, p_seed text)
returns jsonb language plpgsql immutable set search_path = ''
as $$
declare
  v_sym int := get_byte(decode(md5(p_seed || ':sym'), 'hex'), 0) % 8;
  v_cells text[] := array_fill(''::text, array[p_n * p_n]);
  v_queens int[] := array_fill(0, array[p_n]);
  v_map jsonb := '{}'::jsonb;
  v_out text := '';
  v_next int := 0;
  r int; c int; nr int; nc int; ch text; m int;
begin
  for r in 0 .. p_n - 1 loop
    for c in 0 .. p_n - 1 loop
      case v_sym
        when 0 then nr := r; nc := c;
        when 1 then nr := c; nc := p_n - 1 - r;
        when 2 then nr := p_n - 1 - r; nc := p_n - 1 - c;
        when 3 then nr := p_n - 1 - c; nc := r;
        when 4 then nr := r; nc := p_n - 1 - c;
        when 5 then nr := p_n - 1 - r; nc := c;
        when 6 then nr := c; nc := r;
        else nr := p_n - 1 - c; nc := p_n - 1 - r;
      end case;
      v_cells[nr * p_n + nc + 1] := substr(p_regions, r * p_n + c + 1, 1);
      if (p_queens ->> r)::int = c then v_queens[nr + 1] := nc; end if;
    end loop;
  end loop;
  for m in 1 .. p_n * p_n loop
    ch := v_cells[m];
    if not v_map ? ch then
      v_map := v_map || jsonb_build_object(ch, chr(97 + v_next));
      v_next := v_next + 1;
    end if;
    v_out := v_out || (v_map ->> ch);
  end loop;
  return jsonb_build_object('regions', v_out, 'queens', to_jsonb(v_queens));
end;
$$;

-- Elemento del banco para un día: dentro de cada ciclo (tantos días como elementos) no
-- se repite ninguno; cada ciclo usa un orden distinto.
create or replace function games.pick_bank(p_kind games.kind, p_fecha date, p_filter text default null)
returns games.bank language plpgsql stable security definer set search_path = ''
as $$
declare
  v_count int;
  v_day int := p_fecha - date '2026-01-01';
  v games.bank;
begin
  select count(*) into v_count from games.bank b
   where b.kind = p_kind and b.activo and (p_filter is null or b.ref like p_filter);
  if v_count = 0 then return null; end if;
  select * into v from games.bank b
   where b.kind = p_kind and b.activo and (p_filter is null or b.ref like p_filter)
   order by md5(b.ref || ':' || (v_day / v_count)), b.ref
   offset (v_day % v_count) limit 1;
  return v;
end;
$$;

-- Crea (si faltan) los pasatiempos de un día. Idempotente y segura en concurrencia.
-- La llaman el cron (hoy y mañana) y api.games_today (por si el cron no ha pasado).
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

  -- Sedes: el tamaño crece a lo largo de la semana (6×6 el lunes, 8×8 el fin de semana).
  v_n := (array[6, 7, 7, 8, 7, 8, 8])[v_dow];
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

  -- Sudoku: 6×6 rápido lunes y miércoles; 9×9 de dificultad creciente el resto.
  v_filter := case when v_dow in (1, 3) then 'sudoku6-%' else 'sudoku9-%' end;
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
              'opciones', (select jsonb_agg(x.solucion ->> 'nombre' order by x.solucion ->> 'nombre')
                             from games.bank x where x.kind = 'mercado' and x.activo),
              'hashes', (select coalesce(jsonb_agg(games.sha256(v_id::text || ':' || a)), '[]')
                           from jsonb_array_elements_text(b.solucion -> 'alias') a)),
            b.solucion, b.ref)
    on conflict (juego, fecha) do nothing;
    v_new := v_new + 1;
  end if;

  -- Memoria: 8 parejas país–capital del día.
  insert into games.daily_puzzles (juego, fecha, numero, tematica, dificultad, contenido, solucion)
  select 'memoria', v_fecha, v_numero, true, 1,
         jsonb_build_object('pares', jsonb_agg(x.contenido || jsonb_build_object('id', x.ref) order by x.o),
                            'seed', abs(hashtext(v_seed || ':memoria'))),
         '{}'::jsonb
    from (select b2.ref, b2.contenido, md5(b2.ref || v_seed) as o from games.bank b2
           where b2.kind = 'memoria' and b2.activo order by md5(b2.ref || v_seed) limit 8) x
  having count(*) = 8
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
revoke execute on function games.ensure_day(date), games.pick_bank(games.kind, date, text) from public, anon;
grant execute on function games.ensure_day(date) to authenticated, service_role;

-- ¿Puedo ver los resultados de este socio? Yo mismo, o alguien a quien sigo, que no
-- se ha ocultado del ranking y con quien no hay bloqueo.
create or replace function games.can_see_player(p_user uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select p_user = (select auth.uid())
      or (exists (select 1 from social.follows f
                   where f.seguidor_id = (select auth.uid()) and f.seguido_id = p_user)
          and coalesce((select pl.mostrar_en_ranking from games.players pl where pl.user_id = p_user), true)
          and identity.is_member_id(p_user)
          and not social.is_blocked_between((select auth.uid()), p_user));
$$;

-- Puntuación (0–200) según el juego; la calcula siempre el servidor.
create or replace function games.score(
  p_juego games.kind, p_contenido jsonb, p_completado boolean, p_tiempo_ms int,
  p_movimientos int, p_pistas int, p_puntos int)
returns int language sql immutable set search_path = ''
as $$
  select case
    when not p_completado and p_juego <> 'serpiente' then 0
    when p_juego = 'sedes' then 100 + greatest(0, 100 - p_tiempo_ms / 3000)
    when p_juego = 'sudoku' then 100 + greatest(0, 100 - p_tiempo_ms /
           (case when (p_contenido ->> 'size')::int = 6 then 3000 else 9000 end))
    when p_juego = 'crucigrama' then 100 + greatest(0, 100 - p_tiempo_ms / 4000)
    when p_juego = 'mercado' then 100 + 20 * greatest(0, jsonb_array_length(p_contenido -> 'pistas') - coalesce(p_pistas, 1))
    when p_juego = 'memoria' then 100 + greatest(0, 100 - 5 * greatest(0, coalesce(p_movimientos, 0)
           - jsonb_array_length(p_contenido -> 'pares')))
    when p_juego = 'serpiente' then least(200, 5 * coalesce(p_puntos, 0))
    else 0 end;
$$;

-- Misiones de una semana: dos de red y una de pasatiempos, distintas cada semana.
create or replace function games.week_missions(p_semana date)
returns setof games.missions language sql stable security definer set search_path = ''
as $$
  (select * from games.missions m where m.activa and m.social order by md5(m.code || p_semana::text) limit 2)
  union all
  (select * from games.missions m where m.activa and not m.social order by md5(m.code || p_semana::text) limit 1);
$$;

-- Suma progreso a una misión si está entre las de esta semana. Nunca notifica.
create or replace function games.bump_mission(p_user uuid, p_code text, p_delta int default 1, p_set int default null)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  v_semana date := games.week_start();
  v_obj int;
begin
  if p_user is null then return; end if;
  select m.objetivo into v_obj from games.week_missions(v_semana) m where m.code = p_code;
  if v_obj is null then return; end if;
  insert into games.mission_progress as mp (user_id, semana, code, progreso, completada_at)
  values (p_user, v_semana, p_code, least(coalesce(p_set, p_delta), v_obj),
          case when coalesce(p_set, p_delta) >= v_obj then now() end)
  on conflict (user_id, semana, code) do update
     set progreso = least(case when p_set is null then mp.progreso + p_delta else greatest(mp.progreso, p_set) end, v_obj),
         completada_at = coalesce(mp.completada_at,
           case when (case when p_set is null then mp.progreso + p_delta else greatest(mp.progreso, p_set) end) >= v_obj
                then now() end);
end;
$$;
revoke execute on function games.bump_mission(uuid, text, int, int) from public, authenticated, anon;

-- ---------------------------------------------------------------- RLS ----------
create policy bank_admin on games.bank for all to authenticated
  using ((select identity.is_admin())) with check ((select identity.is_admin()));
-- Pasatiempos de hoy y anteriores (nunca los de mañana). La solución no se concede.
create policy daily_puzzles_read on games.daily_puzzles for select to authenticated
  using ((select identity.is_member()) and fecha <= games.today());
create policy results_read on games.results for select to authenticated
  using ((select identity.is_member()) and games.can_see_player(user_id));
create policy players_own on games.players for select to authenticated
  using ((select identity.is_member()) and user_id = (select auth.uid()));
create policy challenges_own on games.challenges for select to authenticated
  using ((select identity.is_member()) and (select auth.uid()) in (retador_id, retado_id));
create policy missions_read on games.missions for select to authenticated
  using ((select identity.is_member()));
create policy mission_progress_own on games.mission_progress for select to authenticated
  using ((select identity.is_member()) and user_id = (select auth.uid()));

grant select, insert, update, delete on games.bank to authenticated;
grant select (id, juego, fecha, numero, tematica, dificultad, contenido, created_at) on games.daily_puzzles to authenticated;
grant select on games.results, games.players, games.challenges, games.missions, games.mission_progress to authenticated;
grant all on all tables in schema games to service_role;
grant execute on function games.today(), games.week_start(date), games.sha256(text), games.normalize_answer(text),
  games.perm(text, int), games.can_see_player(uuid), games.score(games.kind, jsonb, boolean, int, int, int, int),
  games.week_missions(date) to authenticated, service_role;

-- ------------------------------------------------------------ catálogo ---------
insert into games.missions (code, titulo, descripcion, objetivo, social, icono) values
  ('seguir_3', 'Amplía tu red', 'Sigue a 3 alumni nuevos', 3, true, 'person_add'),
  ('comentar_2', 'Únete a la conversación', 'Comenta 2 publicaciones', 2, true, 'chat'),
  ('recomendar_3', 'Reconoce el trabajo de otros', 'Recomienda 3 publicaciones', 3, true, 'thumb_up'),
  ('publicar_1', 'Cuéntalo', 'Comparte una novedad en el feed', 1, true, 'edit'),
  ('evento_1', 'Nos vemos allí', 'Apúntate a un evento de un club', 1, true, 'event'),
  ('conversacion_1', 'Rompe el hielo', 'Empieza una conversación con alguien de tu red', 1, true, 'forum'),
  ('jugar_5', 'Constancia', 'Completa 5 pasatiempos esta semana', 5, false, 'extension'),
  ('retar_1', 'Reto amistoso', 'Reta a un contacto a un pasatiempo', 1, false, 'emoji_events'),
  ('racha_3', 'En racha', 'Juega 3 días seguidos', 3, false, 'local_fire_department');

insert into config.app_config (key, value, descripcion) values
  ('games.enabled', '["sedes","crucigrama","sudoku","mercado","memoria","serpiente"]',
   'Pasatiempos visibles en la app (quita uno para ocultarlo sin publicar versión)'),
  ('games.challenges_daily_limit', '20', 'Retos que puede enviar un socio al día')
on conflict (key) do nothing;

-- ---------------------------------------------------------------- API ----------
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
    'seguidos_jugado', (select count(*) from games.results r join social.follows f
                          on f.seguido_id = r.user_id and f.seguidor_id = p_uid
                         where r.puzzle_id = d.id and games.can_see_player(r.user_id)),
    'seguidos_muestra', (select coalesce(jsonb_agg(profiles.card(pr, p_uid, true)), '[]'::jsonb)
                           from (select r.user_id from games.results r join social.follows f
                                   on f.seguido_id = r.user_id and f.seguidor_id = p_uid
                                  where r.puzzle_id = d.id and games.can_see_player(r.user_id)
                                  order by r.puntuacion desc, r.tiempo_ms limit 3) x
                           join profiles.profiles pr on pr.user_id = x.user_id),
    'retos', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'de', profiles.card(pr, p_uid, true))
                       order by c.created_at), '[]'::jsonb)
                from games.challenges c join profiles.profiles pr on pr.user_id = c.retador_id
               where c.puzzle_id = d.id and c.retado_id = p_uid and c.estado = 'pendiente'
                 and not social.is_blocked_between(p_uid, c.retador_id)));
$$;
revoke execute on function games.puzzle_json(games.daily_puzzles, uuid) from public, anon;
grant execute on function games.puzzle_json(games.daily_puzzles, uuid) to authenticated, service_role;

-- Pasatiempos de hoy, racha, ajustes y misiones de la semana. Una sola llamada.
-- security definer: lee la fila completa del pasatiempo (puzzle_json decide qué sale).
create or replace function api.games_today()
returns jsonb language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_hoy date := games.today();
  v_enabled jsonb := config.get('games.enabled', '[]'::jsonb);
  v_pl games.players;
begin
  perform games.ensure_day(v_hoy);
  select * into v_pl from games.players where user_id = v_uid;
  return jsonb_build_object(
    'fecha', v_hoy,
    'juegos', (select coalesce(jsonb_agg(games.puzzle_json(d, v_uid)
                 order by array_position(array(select jsonb_array_elements_text(v_enabled)), d.juego::text)), '[]'::jsonb)
                 from games.daily_puzzles d where d.fecha = v_hoy and v_enabled ? d.juego::text),
    'racha', case when v_pl.ultimo_dia >= v_hoy - 1 then coalesce(v_pl.racha, 0) else 0 end,
    'racha_max', coalesce(v_pl.racha_max, 0),
    'jugado_hoy', coalesce(v_pl.ultimo_dia = v_hoy, false),
    'ajustes', jsonb_build_object(
      'mostrar_en_ranking', coalesce(v_pl.mostrar_en_ranking, true),
      'mostrar_misiones', coalesce(v_pl.mostrar_misiones, true),
      'mostrar_en_inicio', coalesce(v_pl.mostrar_en_inicio, true)),
    'misiones', case when coalesce(v_pl.mostrar_misiones, true) then (
      select coalesce(jsonb_agg(jsonb_build_object(
               'code', m.code, 'titulo', m.titulo, 'descripcion', m.descripcion, 'objetivo', m.objetivo,
               'social', m.social, 'icono', m.icono,
               'progreso', coalesce(mp.progreso, 0), 'completada', mp.completada_at is not null)
             order by m.social desc, m.code), '[]'::jsonb)
        from games.week_missions(games.week_start(v_hoy)) m
        left join games.mission_progress mp
          on mp.user_id = v_uid and mp.semana = games.week_start(v_hoy) and mp.code = m.code)
      else '[]'::jsonb end);
end;
$$;

-- Envía el resultado de una partida. Valida la respuesta con la solución (que nunca sale del
-- servidor), calcula la puntuación, actualiza racha, misiones y retos. Idempotente: en los
-- pasatiempos de solución única vale el primer resultado; en Memoria y Serpiente, el mejor.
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
      -- Plausible: como mucho una pieza cada 200 ms y un máximo absoluto.
      if v_puntos < 0 or v_puntos > 400 or v_puntos * 200 > p_tiempo_ms then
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
    'posicion', (select 1 + count(*) from games.results r join social.follows f
                   on f.seguido_id = r.user_id and f.seguidor_id = v_uid
                  where r.puzzle_id = d.id and games.can_see_player(r.user_id)
                    and r.puntuacion > (select r2.puntuacion from games.results r2
                                         where r2.user_id = v_uid and r2.puzzle_id = d.id)),
    'participantes', 1 + (select count(*) from games.results r join social.follows f
                            on f.seguido_id = r.user_id and f.seguidor_id = v_uid
                           where r.puzzle_id = d.id and games.can_see_player(r.user_id)));
end;
$$;

-- Ranking entre las personas que sigues (y tú). Hoy: por juego o la suma del día.
-- Semana: suma de puntuaciones desde el lunes.
-- security definer: muestra la racha de otros; el filtro de quién se ve es games.can_see_player.
create or replace function api.games_leaderboard(p_juego games.kind default null, p_periodo text default 'hoy')
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_desde date := case when p_periodo = 'semana' then games.week_start() else games.today() end;
  v_items jsonb;
begin
  if p_periodo not in ('hoy', 'semana') then
    raise exception 'Periodo no válido' using errcode = '22023';
  end if;
  with players as (
    select v_uid as user_id
    union
    select f.seguido_id from social.follows f where f.seguidor_id = v_uid
  ), agg as (
    select r.user_id, sum(r.puntuacion)::int as puntuacion, sum(r.tiempo_ms)::bigint as tiempo_ms,
           count(*)::int as juegos
      from games.results r join players p on p.user_id = r.user_id
     where r.fecha between v_desde and games.today()
       and (p_juego is null or r.juego = p_juego)
       and games.can_see_player(r.user_id)
     group by r.user_id
  ), ranked as (
    select a.*, rank() over (order by a.puntuacion desc, a.tiempo_ms) as posicion from agg a
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'posicion', x.posicion, 'puntuacion', x.puntuacion, 'tiempo_ms', x.tiempo_ms, 'juegos', x.juegos,
           'yo', x.user_id = v_uid,
           'racha', (select case when pl.ultimo_dia >= games.today() - 1 then pl.racha else 0 end
                       from games.players pl where pl.user_id = x.user_id),
           'perfil', profiles.card(pr, v_uid, true)) order by x.posicion, pr.nombre), '[]'::jsonb)
    into v_items
    from (select * from ranked order by posicion limit 100) x
    join profiles.profiles pr on pr.user_id = x.user_id;
  return jsonb_build_object('periodo', p_periodo, 'juego', p_juego, 'desde', v_desde, 'items', v_items,
    'mi_posicion', (select (i ->> 'posicion')::int from jsonb_array_elements(v_items) i where (i ->> 'yo')::boolean));
end;
$$;

-- Reta a una o varias personas de tu red al pasatiempo de hoy (tras jugarlo).
create or replace function api.games_challenge(p_puzzle uuid, p_to uuid[])
returns int language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  d games.daily_puzzles;
  v_limit int := coalesce((config.get('games.challenges_daily_limit', '20'::jsonb))::int, 20);
  v_sent int := 0;
  v_to uuid;
  v_id uuid;
begin
  select * into d from games.daily_puzzles where id = p_puzzle and fecha = games.today();
  if d.id is null then raise exception 'Solo se puede retar al pasatiempo de hoy' using errcode = '22023'; end if;
  if not exists (select 1 from games.results r where r.user_id = v_uid and r.puzzle_id = d.id) then
    raise exception 'Juega primero para poder retar' using errcode = '22023';
  end if;
  if coalesce(array_length(p_to, 1), 0) = 0 or array_length(p_to, 1) > 10 then
    raise exception 'Elige entre 1 y 10 personas' using errcode = '22023';
  end if;
  if (select count(*) from games.challenges c
       where c.retador_id = v_uid and c.created_at > now() - interval '1 day') + array_length(p_to, 1) > v_limit then
    raise exception 'Has llegado al límite de retos de hoy' using errcode = '54000';
  end if;
  foreach v_to in array p_to loop
    continue when v_to = v_uid or not identity.is_member_id(v_to) or social.is_blocked_between(v_uid, v_to);
    -- Solo a tu red (personas a las que sigues o que te siguen).
    continue when not exists (select 1 from social.follows f
                               where (f.seguidor_id = v_uid and f.seguido_id = v_to)
                                  or (f.seguidor_id = v_to and f.seguido_id = v_uid));
    continue when exists (select 1 from games.results r where r.user_id = v_to and r.puzzle_id = d.id);
    insert into games.challenges (puzzle_id, retador_id, retado_id) values (d.id, v_uid, v_to)
    on conflict do nothing returning id into v_id;
    continue when v_id is null;
    perform notifications.notify(v_to, 'reto', v_uid,
      jsonb_build_object('juego', d.juego, 'puzzle_id', d.id, 'challenge_id', v_id, 'route', '/pasatiempos/' || d.juego),
      'reto:' || d.id::text);
    v_sent := v_sent + 1;
  end loop;
  if v_sent > 0 then perform games.bump_mission(v_uid, 'retar_1'); end if;
  return v_sent;
end;
$$;

create or replace function api.games_update_settings(p_settings jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member(); v games.players;
begin
  insert into games.players (user_id) values (v_uid) on conflict do nothing;
  update games.players set
    mostrar_en_ranking = coalesce((p_settings ->> 'mostrar_en_ranking')::boolean, mostrar_en_ranking),
    mostrar_misiones = coalesce((p_settings ->> 'mostrar_misiones')::boolean, mostrar_misiones),
    mostrar_en_inicio = coalesce((p_settings ->> 'mostrar_en_inicio')::boolean, mostrar_en_inicio)
  where user_id = v_uid returning * into v;
  return jsonb_build_object('mostrar_en_ranking', v.mostrar_en_ranking, 'mostrar_misiones', v.mostrar_misiones,
                            'mostrar_en_inicio', v.mostrar_en_inicio);
end;
$$;

-- Notificación concreta (para el aviso emergente cuando la app está abierta).
create or replace function api.get_notification(p_id uuid)
returns jsonb language sql stable security invoker set search_path = ''
as $$
  select jsonb_build_object(
           'id', n.id, 'tipo', n.tipo, 'total', n.total, 'payload', n.payload, 'leido', n.leido,
           'created_at', n.created_at, 'updated_at', n.updated_at,
           'actores', (select coalesce(jsonb_agg(profiles.card(pr, n.user_id, false)), '[]'::jsonb)
                         from profiles.profiles pr where pr.user_id = any (n.actor_ids[1:3])))
    from notifications.notifications n
   where n.id = p_id and n.user_id = identity.require_member();
$$;

revoke all on function api.games_today(), api.games_submit(uuid, jsonb, int, int),
  api.games_leaderboard(games.kind, text), api.games_challenge(uuid, uuid[]),
  api.games_update_settings(jsonb), api.get_notification(uuid) from public, anon;
grant execute on function api.games_today(), api.games_submit(uuid, jsonb, int, int),
  api.games_leaderboard(games.kind, text), api.games_challenge(uuid, uuid[]),
  api.games_update_settings(jsonb), api.get_notification(uuid) to authenticated;

-- ------------------------------------------------- misiones: productores -------
-- Triggers sobre otros módulos que solo llaman a games.bump_mission (como notifications).
create or replace function games.on_follow_mission() returns trigger
language plpgsql security definer set search_path = ''
as $$ begin perform games.bump_mission(new.seguidor_id, 'seguir_3'); return null; end; $$;
create trigger follows_games_mission after insert on social.follows
  for each row execute function games.on_follow_mission();

create or replace function games.on_comment_mission() returns trigger
language plpgsql security definer set search_path = ''
as $$ begin perform games.bump_mission(new.autor_id, 'comentar_2'); return null; end; $$;
create trigger comments_games_mission after insert on feed.comments
  for each row execute function games.on_comment_mission();

create or replace function games.on_recommendation_mission() returns trigger
language plpgsql security definer set search_path = ''
as $$ begin perform games.bump_mission(new.user_id, 'recomendar_3'); return null; end; $$;
create trigger recommendations_games_mission after insert on feed.recommendations
  for each row execute function games.on_recommendation_mission();

create or replace function games.on_post_mission() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if new.tipo <> 'novedad_oficial' then perform games.bump_mission(new.autor_id, 'publicar_1'); end if;
  return null;
end;
$$;
create trigger posts_games_mission after insert on feed.posts
  for each row execute function games.on_post_mission();

create or replace function games.on_attendee_mission() returns trigger
language plpgsql security definer set search_path = ''
as $$ begin perform games.bump_mission(new.user_id, 'evento_1'); return null; end; $$;
create trigger attendees_games_mission after insert on clubs.event_attendees
  for each row execute function games.on_attendee_mission();

create or replace function games.on_conversation_mission() returns trigger
language plpgsql security definer set search_path = ''
as $$ begin perform games.bump_mission(new.creado_por, 'conversacion_1'); return null; end; $$;
create trigger conversations_games_mission after insert on messaging.conversations
  for each row execute function games.on_conversation_mission();

revoke execute on function games.on_follow_mission(), games.on_comment_mission(), games.on_recommendation_mission(),
  games.on_post_mission(), games.on_attendee_mission(), games.on_conversation_mission() from public, authenticated, anon;

-- ------------------------------------- notificaciones de toda interacción -------
-- Push por tipo: retos con su propia preferencia; compartir y clubs, como lo social.
create or replace function notifications.wants_push(p_user uuid, p_tipo notifications.tipo)
returns boolean language sql stable security definer set search_path = ''
as $$
  select coalesce((
    select case
      when p_tipo = 'mensaje' then p.push_mensajes
      when p_tipo in ('nuevo_seguidor', 'recomendacion', 'comentario', 'compartido', 'club_miembro') then p.push_social
      when p_tipo in ('evento', 'evento_inscripcion', 'evento_plaza') then p.push_eventos
      when p_tipo in ('reto', 'reto_resultado') then p.push_juegos
      when p_tipo = 'novedad' then p.push_novedades
      else true end
    from notifications.preferences p where p.user_id = p_user), true);
$$;

create or replace function api.update_notification_preferences(p_prefs jsonb)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  insert into notifications.preferences (user_id) values (v_uid) on conflict do nothing;
  update notifications.preferences set
    push_mensajes = coalesce((p_prefs ->> 'push_mensajes')::boolean, push_mensajes),
    push_social = coalesce((p_prefs ->> 'push_social')::boolean, push_social),
    push_eventos = coalesce((p_prefs ->> 'push_eventos')::boolean, push_eventos),
    push_novedades = coalesce((p_prefs ->> 'push_novedades')::boolean, push_novedades),
    push_juegos = coalesce((p_prefs ->> 'push_juegos')::boolean, push_juegos),
    email_novedades = coalesce((p_prefs ->> 'email_novedades')::boolean, email_novedades),
    email_resumen_semanal = coalesce((p_prefs ->> 'email_resumen_semanal')::boolean, email_resumen_semanal),
    consentimiento_comunicaciones = coalesce((p_prefs ->> 'consentimiento_comunicaciones')::boolean, consentimiento_comunicaciones),
    consentimiento_at = case when (p_prefs ->> 'consentimiento_comunicaciones') is not null then now() else consentimiento_at end
  where user_id = v_uid;
  update notifications.preferences set email_novedades = false, email_resumen_semanal = false
   where user_id = v_uid and not consentimiento_comunicaciones;
  return api.get_notification_preferences();
end;
$$;
grant execute on function api.update_notification_preferences(jsonb) to authenticated;

-- Alguien comparte tu publicación.
create or replace function notifications.on_share()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_autor uuid;
begin
  if new.compartido_de is null then return null; end if;
  select autor_id into v_autor from feed.posts where id = new.compartido_de;
  perform notifications.notify(v_autor, 'compartido', new.autor_id,
    jsonb_build_object('post_id', new.id, 'original_id', new.compartido_de), 'share:' || new.compartido_de::text);
  return null;
end;
$$;
create trigger posts_share_notify after insert on feed.posts
  for each row execute function notifications.on_share();

-- Alguien se apunta a tu evento / sales de la lista de espera.
create or replace function notifications.on_attendee()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare e clubs.events;
begin
  select * into e from clubs.events where id = new.event_id;
  if tg_op = 'INSERT' then
    perform notifications.notify(e.created_by, 'evento_inscripcion', new.user_id,
      jsonb_build_object('event_id', e.id, 'club_id', e.club_id, 'titulo', e.titulo,
                         'lista_espera', new.estado = 'lista_espera', 'route', '/clubs/' || e.club_id),
      'evento:' || e.id::text);
  elsif old.estado = 'lista_espera' and new.estado = 'inscrito' then
    perform notifications.notify(new.user_id, 'evento_plaza', null,
      jsonb_build_object('event_id', e.id, 'club_id', e.club_id, 'titulo', e.titulo, 'route', '/clubs/' || e.club_id));
  end if;
  return null;
end;
$$;
create trigger attendees_notify after insert or update of estado on clubs.event_attendees
  for each row execute function notifications.on_attendee();

-- Alguien se une a un club que organizas.
create or replace function notifications.on_club_member()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare o record; v_nombre text;
begin
  select nombre into v_nombre from clubs.clubs where id = new.club_id;
  for o in select cm.user_id from clubs.club_members cm
            where cm.club_id = new.club_id and cm.rol = 'organizador' and cm.user_id <> new.user_id loop
    perform notifications.notify(o.user_id, 'club_miembro', new.user_id,
      jsonb_build_object('club_id', new.club_id, 'nombre', v_nombre, 'route', '/clubs/' || new.club_id),
      'club:' || new.club_id::text);
  end loop;
  return null;
end;
$$;
create trigger club_members_notify after insert on clubs.club_members
  for each row execute function notifications.on_club_member();

-- Mensaje nuevo: aviso al canal personal de cada destinatario (no silenciado) para mostrar
-- el aviso emergente dentro de la app. El push a quien no está conectado ya lo envía
-- push-dispatcher.
create or replace function messaging.notify_incoming()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  perform realtime.send(
    jsonb_build_object('conversation_id', new.conversation_id, 'message_id', new.id,
      'remitente_id', new.remitente_id,
      'nombre', (select p.nombre from profiles.profiles p where p.user_id = new.remitente_id),
      'preview', left(new.cuerpo, 120)),
    'message.incoming', 'user:' || cm.user_id::text, true)
    from messaging.conversation_members cm
   where cm.conversation_id = new.conversation_id and cm.user_id <> new.remitente_id and not cm.silenciado;
  return null;
end;
$$;
create trigger messages_notify_incoming after insert on messaging.messages
  for each row execute function messaging.notify_incoming();

revoke execute on function notifications.on_share(), notifications.on_attendee(), notifications.on_club_member(),
  messaging.notify_incoming() from public, authenticated, anon;

-- ---------------------------------------------------------------- RGPD ---------
create or replace function api.export_my_data()
returns jsonb language plpgsql stable security invoker set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  return jsonb_build_object(
    'generado_en', now(),
    'cuenta', (select jsonb_build_object('user_id', m.user_id, 'rol', m.role, 'estado', m.status,
                 'verificado_en', m.verified_at, 'alta', m.created_at) from identity.members m where m.user_id = v_uid),
    'perfil', (select to_jsonb(p) - 'busqueda' from profiles.profiles p where p.user_id = v_uid),
    'trayectoria', (select coalesce(jsonb_agg(to_jsonb(e)), '[]') from profiles.experiences e where e.user_id = v_uid),
    'siguiendo', (select coalesce(jsonb_agg(jsonb_build_object('user_id', f.seguido_id, 'desde', f.created_at)), '[]')
                    from social.follows f where f.seguidor_id = v_uid),
    'seguidores', (select coalesce(jsonb_agg(jsonb_build_object('user_id', f.seguidor_id, 'desde', f.created_at)), '[]')
                     from social.follows f where f.seguido_id = v_uid),
    'bloqueos', (select coalesce(jsonb_agg(jsonb_build_object('user_id', b.bloqueado_id, 'desde', b.created_at)), '[]')
                   from social.blocks b where b.bloqueador_id = v_uid),
    'publicaciones', (select coalesce(jsonb_agg(to_jsonb(p)), '[]') from feed.posts p where p.autor_id = v_uid),
    'comentarios', (select coalesce(jsonb_agg(to_jsonb(c)), '[]') from feed.comments c where c.autor_id = v_uid),
    'recomendaciones', (select coalesce(jsonb_agg(to_jsonb(r)), '[]') from feed.recommendations r where r.user_id = v_uid),
    'mensajes_enviados', (select coalesce(jsonb_agg(messaging.message_json(m) order by m.id), '[]')
                            from messaging.messages m where m.remitente_id = v_uid),
    'conversaciones', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'categoria', c.categoria, 'creada', c.created_at)), '[]')
                         from messaging.conversations c where messaging.is_participant(c.id, v_uid)),
    'clubs', (select coalesce(jsonb_agg(to_jsonb(cm)), '[]') from clubs.club_members cm where cm.user_id = v_uid),
    'inscripciones', (select coalesce(jsonb_agg(to_jsonb(a)), '[]') from clubs.event_attendees a where a.user_id = v_uid),
    'notificaciones', (select coalesce(jsonb_agg(to_jsonb(n)), '[]') from notifications.notifications n where n.user_id = v_uid),
    'preferencias', (select to_jsonb(p) from notifications.preferences p where p.user_id = v_uid),
    'dispositivos_push', (select coalesce(jsonb_agg(jsonb_build_object('plataforma', t.plataforma, 'actualizado', t.updated_at)), '[]')
                            from notifications.push_tokens t where t.user_id = v_uid),
    'orientador_consultas', (select coalesce(jsonb_agg(to_jsonb(q)), '[]') from orientador.queries q where q.user_id = v_uid),
    'denuncias_presentadas', (select coalesce(jsonb_agg(jsonb_build_object('tipo', r.target_tipo, 'motivo', r.motivo,
                                'estado', r.estado, 'fecha', r.created_at)), '[]')
                                from moderation.reports r where r.reporter_id = v_uid),
    'pasatiempos', jsonb_build_object(
      'ajustes_y_racha', (select to_jsonb(p) - 'user_id' from games.players p where p.user_id = v_uid),
      'resultados', (select coalesce(jsonb_agg(to_jsonb(r) - 'user_id' order by r.fecha), '[]')
                       from games.results r where r.user_id = v_uid),
      'retos_enviados', (select coalesce(jsonb_agg(jsonb_build_object('a', c.retado_id, 'juego_id', c.puzzle_id,
                            'estado', c.estado, 'fecha', c.created_at)), '[]')
                           from games.challenges c where c.retador_id = v_uid),
      'retos_recibidos', (select coalesce(jsonb_agg(jsonb_build_object('de', c.retador_id, 'juego_id', c.puzzle_id,
                            'estado', c.estado, 'fecha', c.created_at)), '[]')
                            from games.challenges c where c.retado_id = v_uid),
      'misiones', (select coalesce(jsonb_agg(to_jsonb(m) - 'user_id'), '[]')
                     from games.mission_progress m where m.user_id = v_uid)));
end;
$$;
grant execute on function api.export_my_data() to authenticated;

-- ---------------------------------------------------------------- cron ---------
-- Cada hora: el contenido de hoy y de mañana ya existe antes de medianoche en Madrid.
select cron.schedule('games-daily', '7 * * * *',
  $$select games.ensure_day(games.today()), games.ensure_day(games.today() + 1)$$);
