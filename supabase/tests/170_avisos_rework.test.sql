-- Rework de avisos: publicaciones de tu red y de tus clubs, menciones y respuestas en
-- comentarios, eventos y recordatorios, preferencia push_red, diagnóstico y respuestas en el chat.
begin;
\ir helpers.inc
select plan(32);

select tests.create_member('Autora Red') as autora \gset
select tests.create_member('Seguidor Red') as seguidor \gset
select tests.create_member('Seguidora Sin Push Red') as sinred \gset
select tests.create_member('Bloqueador Red') as bloq \gset
select tests.create_member('Miembro Club') as miembro \gset
select tests.create_member('Comentarista') as coment \gset

-- Red: seguidor, sinred y bloq siguen a la autora; bloq además la bloquea después.
select tests.authenticate_as(:'seguidor');
select api.follow(:'autora');
select tests.authenticate_as(:'sinred');
select api.follow(:'autora');
select api.update_notification_preferences('{"push_red": false}');
select tests.authenticate_as(:'bloq');
select api.follow(:'autora');
select api.block(:'autora');

select tests.authenticate_as(:'autora');
select api.create_club('01900000-0000-7000-8000-00000000c170', 'Club Avisos', 'Lima', 'Perú', -12.05, -77.04, null, false);
select tests.authenticate_as(:'miembro');
select api.join_club('01900000-0000-7000-8000-00000000c170');

-- ---------------------------------------------------- publicaciones de tu red --
select tests.clear_authentication();
select pgmq.purge_queue('push');
select tests.authenticate_as(:'autora');
select api.create_post('01900000-0000-7000-8000-000000017001',
  format('Hola red, saludos a @[Seguidor](u:%s)', :'seguidor'));
select tests.clear_authentication();
select is((select count(*)::int from pgmq.q_push where message ->> 'broadcast' = 'post'
            and message ->> 'post_id' = '01900000-0000-7000-8000-000000017001'), 1,
  'Publicar encola un único trabajo de reparto (no avisa dentro de la transacción)');
select is((select count(*)::int from notifications.notifications where tipo = 'publicacion_red'), 0,
  'Todavía no hay avisos de red: los crea el repartidor');

select is(api.svc_expand_post('01900000-0000-7000-8000-000000017001'), 1,
  'Reparto: un aviso (sinred lo recibe en la campana; seguidor y bloq no)');
select is((select count(*)::int from notifications.notifications where user_id = :'seguidor' and tipo = 'publicacion_red'), 0,
  'Al mencionado no se le avisa dos veces (ya tiene la mención)');
select is((select count(*)::int from notifications.notifications where user_id = :'seguidor' and tipo = 'mencion'), 1,
  'El mencionado recibe la mención');
select is((select count(*)::int from notifications.notifications where user_id = :'bloq'), 0,
  'Con un bloqueo de por medio no hay aviso');
select is((select count(*)::int from notifications.notifications where user_id = :'sinred' and tipo = 'publicacion_red'), 1,
  'Sin push de red, el aviso sigue en la campana');
select ok(not notifications.wants_push(:'sinred', 'publicacion_red'), 'push_red = false: sin push de red');
select ok(notifications.wants_push(:'seguidor', 'publicacion_red'), 'push_red por defecto: sí');
select is((select payload ->> 'extracto' from notifications.notifications where user_id = :'sinred' and tipo = 'publicacion_red'),
  'Hola red, saludos a @Seguidor', 'El extracto va sin el marcado de las menciones');

select tests.authenticate_as(:'autora');
select api.create_post('01900000-0000-7000-8000-000000017002', 'Segunda publicación del día');
select tests.clear_authentication();
select is(api.svc_expand_post('01900000-0000-7000-8000-000000017002'), 1,
  'Seguidor: aviso de la segunda publicación');
select tests.authenticate_as(:'autora');
select api.create_post('01900000-0000-7000-8000-000000017003', 'Tercera publicación del día');
select tests.clear_authentication();
select is(api.svc_expand_post('01900000-0000-7000-8000-000000017003'), 0,
  'Mientras no lo lee, no se repite el aviso del mismo autor (sin spam)');

-- Compartir y novedades oficiales no se reparten a la red.
select tests.authenticate_as(:'seguidor');
select api.create_post('01900000-0000-7000-8000-000000017004', 'Mirad esto', 'general', '{}', 'socios', null,
  '01900000-0000-7000-8000-000000017002');
select tests.clear_authentication();
select is((select count(*)::int from pgmq.q_push where message ->> 'post_id' = '01900000-0000-7000-8000-000000017004'
            and message ->> 'broadcast' = 'post'), 0, 'Compartir no se reparte como publicación nueva');

-- -------------------------------------------------------- publicación de club --
select tests.authenticate_as(:'autora');
select api.create_post('01900000-0000-7000-8000-000000017005', 'Quedada del club', 'general', '{}', 'socios',
  '01900000-0000-7000-8000-00000000c170');
select tests.clear_authentication();
select is(api.svc_expand_post('01900000-0000-7000-8000-000000017005'), 1, 'Publicación de club: a sus miembros');
select is((select payload ->> 'nombre' from notifications.notifications where user_id = :'miembro' and tipo = 'club_publicacion'),
  'Club Avisos', 'El aviso lleva el nombre del club');
select is((select count(*)::int from notifications.notifications where user_id = :'seguidor'
            and payload ->> 'post_id' = '01900000-0000-7000-8000-000000017005'), 0,
  'Una publicación de club no se reparte a los seguidores');

-- ----------------------------------------------- menciones y respuestas en hilos --
select tests.authenticate_as(:'coment');
select api.add_comment('01900000-0000-7000-8000-000000017101', '01900000-0000-7000-8000-000000017001', 'Primero');
select tests.authenticate_as(:'seguidor');
select api.add_comment('01900000-0000-7000-8000-000000017102', '01900000-0000-7000-8000-000000017001',
  format('Gracias @[Miembro](u:%s) y @[Autora](u:%s)', :'miembro', :'autora'));
select tests.clear_authentication();
select is((select count(*)::int from notifications.notifications where user_id = :'miembro' and tipo = 'mencion'
            and payload ->> 'en' = 'comentario'), 1, 'Mención en un comentario: aviso al mencionado');
select is((select payload ->> 'comment_id' from notifications.notifications where user_id = :'miembro' and tipo = 'mencion'),
  '01900000-0000-7000-8000-000000017102', 'El aviso lleva al comentario');
select is((select count(*)::int from notifications.notifications where user_id = :'autora' and tipo = 'mencion'), 0,
  'A la autora de la publicación no se le avisa dos veces (ya recibe «comentario»)');
select set_eq($$select target_id from feed.comment_mentions where comment_id = '01900000-0000-7000-8000-000000017102'$$,
  format($$values (%L::uuid), (%L::uuid)$$, :'miembro', :'autora'), 'Se guardan las menciones del comentario');
select is((select count(*)::int from notifications.notifications where user_id = :'coment' and tipo = 'respuesta'), 1,
  'Quien comentó antes recibe «respuesta»');
select is((select count(*)::int from notifications.notifications where user_id = :'seguidor' and tipo = 'respuesta'), 0,
  'Quien comenta no se avisa a sí mismo');

-- ------------------------------------------------------- eventos y recordatorio --
select tests.authenticate_as(:'autora');
select api.create_event('01900000-0000-7000-8000-000000017201', '01900000-0000-7000-8000-00000000c170',
  'Cena del club', now() + interval '5 hours');
select tests.clear_authentication();
select is((select count(*)::int from notifications.notifications where user_id = :'miembro' and tipo = 'evento'), 1,
  'Evento nuevo: aviso a los miembros del club');
select tests.authenticate_as(:'miembro');
select api.register_event('01900000-0000-7000-8000-000000017201');
select tests.clear_authentication();
select ok(notifications.remind_events() >= 1, 'Recordatorio de un evento en menos de 24 h');
select is(notifications.remind_events(), 0, 'El recordatorio no se repite');
select is((select count(*)::int from notifications.notifications where user_id = :'miembro' and tipo = 'evento_recordatorio'), 1,
  'Un único recordatorio para el inscrito');

-- ------------------------------------------------------------------ diagnóstico --
select tests.authenticate_as(:'miembro');
select api.register_push_token('token-de-prueba-170', 'android');
select is((api.send_test_push()) ->> 'dispositivos', '1', 'Prueba: cuenta los dispositivos del socio');
select tests.clear_authentication();
select api.svc_record_deliveries(jsonb_build_array(jsonb_build_object('user_id', :'miembro', 'tipo', 'prueba',
  'token', 'token-de-prueba-170', 'proveedor', 'fcm', 'ok', false, 'error', '403 SENDER_ID_MISMATCH')));
select tests.authenticate_as(:'miembro');
select is((api.push_status()) -> 'envios' -> 0 ->> 'error', '403 SENDER_ID_MISMATCH', 'El socio ve el error exacto de su envío');
select throws_ok($$select api.send_test_push()$$, '54000', null, 'Como mucho una prueba cada 10 s');
select tests.authenticate_as(:'seguidor');
select is(jsonb_array_length((api.push_status()) -> 'envios'), 0, 'Cada socio ve solo sus envíos');

-- ------------------------------------------------------- respuestas en el chat --
select tests.authenticate_as(:'autora');
select api.send_message('01900000-0000-7000-8000-000000017301', 'Hola, ¿vienes?', null, :'miembro');
select tests.authenticate_as(:'miembro');
select is((api.send_message('01900000-0000-7000-8000-000000017302', '¡Claro!',
  (select conversation_id from messaging.messages where id = '01900000-0000-7000-8000-000000017301'), null, null,
  '01900000-0000-7000-8000-000000017301')) -> 'respuesta' ->> 'cuerpo', 'Hola, ¿vienes?',
  'La respuesta lleva la cita del mensaje');
select api.send_message('01900000-0000-7000-8000-000000017303', 'Otro chat', null, :'seguidor');
select throws_ok(format($$select api.send_message('01900000-0000-7000-8000-000000017304', 'x', %L, null, null,
  '01900000-0000-7000-8000-000000017303')$$,
  (select conversation_id from messaging.messages where id = '01900000-0000-7000-8000-000000017301')),
  '22023', null, 'No se puede citar un mensaje de otra conversación');

select * from finish();
rollback;
