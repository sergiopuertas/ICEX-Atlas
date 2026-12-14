-- Código ISO del país escrito a mano («España», «EEUU», «Reino Unido»...).
create or replace function geo.pais_code(p_pais text)
returns char(2) language sql stable set search_path = ''
as $$ select pais_code from geo.paises where nombre = geo.norm(p_pais) $$;

-- Punto de la ciudad; si no se encuentra, el del país; si tampoco, null.
-- Admite «Lima», «Lima, Perú» o la ciudad sola sin país (gana la más poblada).
create or replace function geo.locate(p_ciudad text, p_pais text, p_pais_code text default null)
returns extensions.geography language plpgsql stable set search_path = ''
as $$
declare
  v_code char(2) := coalesce(upper(nullif(trim(p_pais_code), '')), geo.pais_code(p_pais));
  v_city text := geo.norm(split_part(coalesce(p_ciudad, ''), ',', 1));
  v_lat real;
  v_lng real;
begin
  if v_code is null and strpos(coalesce(p_ciudad, ''), ',') > 0 then
    v_code := geo.pais_code(split_part(p_ciudad, ',', 2));
  end if;
  if v_city is not null then
    select c.lat, c.lng into v_lat, v_lng
      from geo.ciudades c
     where c.nombre = v_city and (v_code is null or c.pais_code = v_code)
     order by c.pob desc limit 1;
  end if;
  if v_lat is null and v_code is not null then
    select c.lat, c.lng into v_lat, v_lng from geo.centro_pais c where c.pais_code = v_code;
  end if;
  if v_lat is null then
    return null;
  end if;
  return extensions.st_setsrid(extensions.st_makepoint(v_lng, v_lat), 4326)::extensions.geography;
end;
$$;

-- Al cambiar ciudad o país (sin coordenadas explícitas) se recalcula la ubicación.
create or replace function geo.profiles_locate()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_point extensions.geography;
begin
  if tg_op = 'UPDATE'
     and new.ciudad is not distinct from old.ciudad
     and new.pais is not distinct from old.pais
     and new.pais_code is not distinct from old.pais_code then
    return new;
  end if;
  if new.pais_code is null and new.pais is not null then
    new.pais_code := geo.pais_code(new.pais);
  end if;
  if tg_op = 'INSERT' and new.ubicacion is not null then
    return new;
  end if;
  if tg_op = 'UPDATE' and new.ubicacion is distinct from old.ubicacion then
    return new;   -- la app mandó coordenadas: mandan ellas
  end if;
  v_point := geo.locate(new.ciudad, new.pais, new.pais_code);
  if v_point is not null then
    new.ubicacion := v_point;
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_locate on profiles.profiles;
create trigger profiles_locate before insert or update of ciudad, pais, pais_code on profiles.profiles
  for each row execute function geo.profiles_locate();

-- Perfiles que ya existen.
update profiles.profiles p
   set pais_code = coalesce(p.pais_code, geo.pais_code(p.pais)),
       ubicacion = geo.locate(p.ciudad, p.pais, coalesce(p.pais_code, geo.pais_code(p.pais)))
 where p.ubicacion is null and (p.ciudad is not null or p.pais is not null);

-- Rehacer la rejilla del mapa si ya se estaba usando (en una base recién creada no hay nada).
select profiles.refresh_aggregates() where exists (select 1 from profiles.aggregates_meta);
