-- =============================================================================
-- ICEX Atlas · pasatiempos (1/3): tipos nuevos de notificación y preferencia de juegos
-- Va en su propia migración: un valor nuevo de un enum no se puede usar en la misma
-- transacción en la que se añade.
-- =============================================================================

-- Toda interacción con el socio genera aviso (D-040):
--   compartido          alguien comparte tu publicación
--   reto                alguien te reta a un pasatiempo
--   reto_resultado      quien retaste ya ha jugado (y cómo le ha ido)
--   evento_inscripcion  alguien se apunta a un evento que organizas
--   evento_plaza        sales de la lista de espera de un evento
--   club_miembro        alguien se une a un club que organizas
alter type notifications.tipo add value if not exists 'compartido';
alter type notifications.tipo add value if not exists 'reto';
alter type notifications.tipo add value if not exists 'reto_resultado';
alter type notifications.tipo add value if not exists 'evento_inscripcion';
alter type notifications.tipo add value if not exists 'evento_plaza';
alter type notifications.tipo add value if not exists 'club_miembro';

-- Push de retos de pasatiempos (activado por defecto, como el resto de avisos sociales).
alter table notifications.preferences add column if not exists push_juegos boolean not null default true;

create schema if not exists games;
comment on schema games is 'Pasatiempos: contenido diario, resultados, rachas, retos, ranking entre seguidos y misiones.';
grant usage on schema games to authenticated, service_role;
alter default privileges in schema games revoke execute on functions from public;

create type games.kind as enum ('sedes', 'crucigrama', 'sudoku', 'mercado', 'memoria', 'serpiente');
create type games.reto_estado as enum ('pendiente', 'completado');
