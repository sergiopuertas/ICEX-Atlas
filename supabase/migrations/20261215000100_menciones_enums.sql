-- =============================================================================
-- ICEX Atlas · Menciones en publicaciones
-- Valor nuevo del enum en su propia migración: Postgres no deja usarlo en la misma
-- transacción en la que se añade.
-- =============================================================================

-- Alguien te ha mencionado en una publicación.
alter type notifications.tipo add value if not exists 'mencion';
