-- =============================================================================
-- ICEX Atlas · Tipos de aviso nuevos (rework de notificaciones)
-- Valores nuevos del enum en su propia migración: Postgres no deja usarlos en la misma
-- transacción en la que se añaden.
-- =============================================================================

-- Alguien a quien sigues ha publicado.
alter type notifications.tipo add value if not exists 'publicacion_red';
-- Publicación nueva en un club del que eres miembro.
alter type notifications.tipo add value if not exists 'club_publicacion';
-- Alguien ha comentado en una publicación en la que tú también comentaste.
alter type notifications.tipo add value if not exists 'respuesta';
-- Un evento al que vas empieza mañana.
alter type notifications.tipo add value if not exists 'evento_recordatorio';
-- Aviso de prueba que pide el propio socio desde Ajustes (no va al centro de notificaciones).
alter type notifications.tipo add value if not exists 'prueba';
