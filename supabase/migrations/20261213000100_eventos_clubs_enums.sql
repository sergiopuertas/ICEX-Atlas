-- =============================================================================
-- ICEX Atlas · Eventos y ofertas con inscripción, clubs con solicitudes de entrada
-- Valores nuevos de enums en su propia migración: Postgres no deja usarlos en la misma
-- transacción en la que se añaden.
-- =============================================================================

-- Alguien pide entrar en un club que administras / te aceptan en un club.
alter type notifications.tipo add value if not exists 'club_solicitud';
alter type notifications.tipo add value if not exists 'club_aceptado';
