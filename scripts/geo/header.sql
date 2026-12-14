-- Situar a cada socio en el mapa a partir de la ciudad y el país de su perfil.
--
-- Antes la ubicación solo se guardaba si la app mandaba coordenadas, y la app nunca lo hacía:
-- nadie salía en el mapa. Ahora se deduce en la base de datos (al nivel de ciudad, nunca más
-- preciso) con un diccionario de ciudades y países.
--
-- Datos de ciudades: GeoNames (https://www.geonames.org), licencia CC BY 4.0. Nombres de países
-- en español: iso-codes (pycountry). Generado con scripts/geo/build_cities_migration.py.

create schema if not exists geo;
revoke all on schema geo from public, anon, authenticated;

create or replace function geo.norm(p text)
returns text language sql immutable parallel safe set search_path = ''
as $$ select nullif(trim(regexp_replace(lower(util.f_unaccent(coalesce(p, ''))), '[^a-z0-9]+', ' ', 'g')), '') $$;

create table if not exists geo.ciudades (
  nombre    text not null,
  pais_code char(2) not null,
  lat       real not null,
  lng       real not null,
  pob       int not null,          -- miles de habitantes: desempata ciudades homónimas
  primary key (nombre, pais_code)
);

create table if not exists geo.paises (
  nombre    text primary key,       -- normalizado: «espana», «estados unidos», «es»...
  pais_code char(2) not null
);

create table if not exists geo.centro_pais (
  pais_code char(2) primary key,    -- capital (o ciudad mayor): si solo se conoce el país
  lat       real not null,
  lng       real not null
);

alter table geo.ciudades enable row level security;
alter table geo.paises enable row level security;
alter table geo.centro_pais enable row level security;
revoke all on geo.ciudades, geo.paises, geo.centro_pais from public, anon, authenticated;

