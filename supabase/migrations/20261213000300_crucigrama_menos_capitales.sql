-- =============================================================================
-- ICEX Atlas · Crucigrama: menos capitales
-- Muchas pistas eran «Capital de …» o «País cuya capital es …». Se cambian por pistas de
-- comercio exterior, cultura, gastronomía o lenguaje. Las respuestas y los tableros no
-- cambian, así que las partidas ya jugadas siguen siendo válidas.
-- =============================================================================

create temporary table pistas_nuevas (respuesta text primary key, pista text not null) on commit drop;
insert into pistas_nuevas values
  ('SIDNEY',  'Ciudad australiana de la Ópera con velas blancas'),
  ('CARACAS', 'Plural de «caraca», o ciudad del cerro Ávila'),
  ('DAKAR',   'Rally que nació en París y hoy se corre en Arabia Saudí'),
  ('SEUL',    'Ciudad de los Juegos Olímpicos de 1988 y sede de Samsung'),
  ('IRAN',    'País del azafrán y de las alfombras persas'),
  ('TOKIO',   'Ciudad de la mayor bolsa de Asia (Nikkei)'),
  ('OSLO',    'Ciudad donde se entrega el Nobel de la Paz'),
  ('KENIA',   'País de los safaris del Masái Mara y gran exportador de té'),
  ('TOGO',    'País africano del puerto de Lomé, gran centro logístico'),
  ('QUITO',   'Del verbo quitar: yo …'),
  ('ROMA',    'Amor, leído al revés'),
  ('DELHI',   'Nueva …: sede de la cumbre del G20 de 2023'),
  ('LIMA',    'Herramienta para pulir; también un cítrico verde'),
  ('LAOS',    'País del Mekong sin salida al mar, entre Tailandia y Vietnam'),
  ('HANOI',   'Ciudad vietnamita famosa por la sopa pho'),
  ('ACCRA',   'Sede de la Zona de Libre Comercio Continental Africana'),
  ('PEKIN',   'Pato a la …: plato chino con crepes y salsa hoisin'),
  ('CATAR',   'Probar un vino o un aceite para valorarlo'),
  ('LISBOA',  'Ciudad del fado y de los tranvías amarillos'),
  ('RABAT',   'Ciudad marroquí frente a Salé, al otro lado del río Bu Regreg'),
  ('BERNA',   'Convenio de …: el gran tratado internacional de derechos de autor'),
  ('DOHA',    'Ronda de negociaciones de la OMC lanzada en 2001'),
  ('LONDRES', 'Ciudad de la City, uno de los mayores centros financieros'),
  ('VIENA',   'Convención de …: compraventa internacional de mercaderías'),
  ('TUNEZ',   'País del jazmín y de las ruinas de Cartago'),
  ('ARGEL',   'Ciudad del Mediterráneo de la que sale el gasoducto Medgaz hacia Almería'),
  ('BERLIN',  'Ciudad del muro que cayó en 1989'),
  ('BOGOTA',  'Ciudad del Museo del Oro, a 2.600 metros de altitud'),
  ('BOLIVIA', 'País del salar de Uyuni, gran reserva de litio'),
  ('CUBA',    'Isla del ron y de los puros habanos'),
  ('MADRID',  'Ciudad donde está la sede central de ICEX'),
  ('MANILA',  'Galeón de …: ruta comercial entre Asia y Acapulco durante 250 años'),
  ('PARIS',   'Ciudad del Acuerdo sobre el clima de 2015');

-- Solo se cambian las pistas de capitales / «país cuya capital…», no otras pistas de la
-- misma palabra (p. ej. «Emirato del golfo Pérsico» se queda).
create or replace function pg_temp.sin_capitales(p_contenido jsonb, p_solucion jsonb)
returns jsonb language sql as $$
  select jsonb_set(p_contenido, '{words}', coalesce((
    select jsonb_agg(case
             when n.pista is not null
              and (w.value ->> 'clue' ~* '(^capital de|: capital de|cuya capital|y capital|capital del|capitales|ciudad más poblada)')
             then jsonb_set(w.value, '{clue}', to_jsonb(n.pista))
             else w.value end order by w.ord)
      from jsonb_array_elements(p_contenido -> 'words') with ordinality w(value, ord)
      left join pistas_nuevas n on n.respuesta = p_solucion -> 'answers' ->> (w.ord - 1)::int), p_contenido -> 'words'));
$$;

update games.bank set contenido = pg_temp.sin_capitales(contenido, solucion) where kind = 'crucigrama';
update games.daily_puzzles set contenido = pg_temp.sin_capitales(contenido, solucion)
 where juego = 'crucigrama' and fecha >= current_date;
