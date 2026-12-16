import { deepStrictEqual, ok, strictEqual } from 'node:assert/strict';
import { dispatch } from '../push-dispatcher/index.ts';
import { sync } from '../membership-sync/index.ts';
import { isInvalidTokenError, MockPushSender, pushRoute, renderPush } from '../_shared/push.ts';
import { fakeDb } from './fake_db.ts';

Deno.test('renderPush: no muestra el contenido de mensajes privados y agrupa', () => {
  deepStrictEqual(renderPush('mensaje', 'Ana', 1, {}), { title: 'Ana', body: 'Te ha enviado un mensaje' });
  strictEqual(renderPush('recomendacion', 'Ana', 3, {}).body, 'Ana y 2 más recomendaron tu publicación');
  strictEqual(renderPush('novedad', null, 1, { titulo: 'Reunión anual' }).body, 'Reunión anual');
  strictEqual(renderPush('compartido', 'Ana', 1, {}).body, 'Ana compartió tu publicación');
  strictEqual(renderPush('reto', 'Ana', 1, { juego: 'sudoku' }).body, 'Ana te reta al sudoku de hoy');
  strictEqual(renderPush('reto', 'Ana', 1, { juego: 'sedes' }).body, 'Ana te reta a Sedes de hoy');
  strictEqual(pushRoute('reto', { route: '/pasatiempos/sedes' }), '/pasatiempos/sedes');
  strictEqual(pushRoute('comentario', { post_id: 'p1' }), '/post/p1');
  strictEqual(pushRoute('nuevo_seguidor', { route: 'https://malicioso' }), '/notificaciones');
  strictEqual(renderPush('reto_resultado', 'Beto', 1, { juego: 'sedes', supera: true }).body, 'Beto ha superado tu marca en Sedes');
  strictEqual(renderPush('evento_plaza', null, 1, { titulo: 'Afterwork' }).body, 'Ya estás inscrito en «Afterwork»');
  strictEqual(renderPush('club_solicitud', 'Ana', 1, { nombre: 'Club Lisboa' }).body, 'Ana quiere entrar en el club');
  strictEqual(renderPush('club_aceptado', null, 1, { nombre: 'Club Lisboa' }).title, 'Club Lisboa');
  strictEqual(renderPush('club_miembro', 'Ana', 2, { nombre: 'Club Lima' }).body, 'Ana y 1 más se han unido al club');
  strictEqual(renderPush('mencion', 'Ana', 1, { post_id: 'p1' }).body, 'Ana te mencionó en una publicación');
  strictEqual(pushRoute('mencion', { post_id: 'p1' }), '/post/p1');
});

Deno.test('dispatch: push de mensaje a todos los destinatarios, también conectados; tokens inválidos se eliminan', async () => {
  const acked: Record<string, unknown[]> = {};
  const { db, calls } = fakeDb({
    svc_queue_read: (a) => a.p_queue === 'message_events'
      ? [{ msg_id: 1, read_ct: 1, message: { conversation_id: 'c1', remitente_id: 'ana', destinatarios: ['bea', 'carla'] } }]
      : [],
    svc_push_targets: () => [
      { user_id: 'bea', online: false, wants: true, tokens: ['tok-bea', 'invalid-viejo'] },
      { user_id: 'carla', online: true, wants: true, tokens: ['tok-carla'] },
    ],
    svc_display_names: () => ({ ana: 'Ana Ortega' }),
    svc_queue_ack: (a) => { acked[String(a.p_queue)] = a.p_ids as unknown[]; return 1; },
    svc_drop_tokens: (a) => (a.p_tokens as string[]).length,
  });
  const sender = new MockPushSender();
  const stats = await dispatch(db, sender);
  // carla tiene la app abierta: el push le llega igual (el sistema no lo muestra con la app
  // delante). Antes se omitía y, si el aviso de «salgo de la app» se perdía, no avisaba.
  deepStrictEqual(sender.sent.map((s) => s.token), ['tok-bea', 'invalid-viejo', 'tok-carla']);
  strictEqual(sender.sent[0].data.route, '/mensajes/c1');
  strictEqual(sender.sent[0].collapseKey, 'conv-c1');
  strictEqual(stats.destinatarios_online, 1);
  strictEqual(stats.enviados, 2);
  strictEqual(stats.tokens_invalidos, 1);
  deepStrictEqual(acked.message_events, [1]);
  ok(calls.some((c) => c.fn === 'svc_drop_tokens'));
});

Deno.test('dispatch: notificaciones respetan preferencias y expanden novedades', async () => {
  let reads = 0;   // como la cola real: lo leído y confirmado ya no vuelve
  const { db, calls } = fakeDb({
    svc_queue_read: (a) => a.p_queue === 'push' && reads++ === 0 ? [
      { msg_id: 7, read_ct: 1, message: { broadcast: 'novedad', post_id: 'p9', titulo: 'Reunión' } },
      { msg_id: 8, read_ct: 1, message: { user_id: 'bea', tipo: 'recomendacion', actor_id: 'ana', payload: { post_id: 'p1' } } },
      { msg_id: 9, read_ct: 1, message: { user_id: 'carla', tipo: 'recomendacion', actor_id: 'ana', payload: { post_id: 'p1' } } },
    ] : [],
    svc_expand_broadcast: () => 120,
    svc_push_targets: () => [
      { user_id: 'bea', online: true, wants: true, tokens: ['tok-bea'] },
      { user_id: 'carla', online: false, wants: false, tokens: ['tok-carla'] },
    ],
    svc_display_names: () => ({ ana: 'Ana' }),
    svc_queue_ack: () => 3,
  });
  const sender = new MockPushSender();
  await dispatch(db, sender);
  deepStrictEqual(sender.sent.map((s) => s.token), ['tok-bea'], 'carla no quiere push social');
  strictEqual(sender.sent[0].collapseKey, 'recomendacion-p1');
  ok(calls.some((c) => c.fn === 'svc_expand_broadcast' && c.args.p_post === 'p9'));
});

Deno.test('membership-sync: revoca solo "inactive", nunca "unknown"', async () => {
  const revoked: string[] = [];
  let page = 0;
  const { db } = fakeDb({
    svc_member_subjects: () => page++ === 0
      ? Array.from({ length: 40 }, (_, i) => ({ user_id: `u${i}`, wp_subject: `s${i}` }))
      : [],
    svc_revoke_member: (a) => { revoked.push(String(a.p_user)); return null; },
  });
  const r = await sync(db, (subs) => Promise.resolve(Object.fromEntries(subs.map((s) =>
    [s, s === 's3' ? 'inactive' : s === 's4' ? 'unknown' : 'active'] as const))));
  deepStrictEqual(revoked, ['u3']);
  deepStrictEqual(r, { checked: 40, revoked: 1, aborted: false });
});

Deno.test('membership-sync: freno de seguridad ante bajas masivas', async () => {
  let page = 0;
  const { db, calls } = fakeDb({
    svc_member_subjects: () => page++ === 0 ? Array.from({ length: 100 }, (_, i) => ({ user_id: `u${i}`, wp_subject: `s${i}` })) : [],
    svc_revoke_member: () => null,
  });
  const r = await sync(db, (subs) => Promise.resolve(Object.fromEntries(subs.map((s) => [s, 'inactive'] as const))));
  strictEqual(r.aborted, true);
  ok(!calls.some((c) => c.fn === 'svc_revoke_member'));
});

Deno.test('FCM: solo se borra el token si el error es del token', () => {
  strictEqual(isInvalidTokenError(404, {}), true);
  strictEqual(isInvalidTokenError(400, { error: { status: 'UNREGISTERED' } }), true);
  strictEqual(isInvalidTokenError(400, {
    error: { status: 'INVALID_ARGUMENT', message: 'The registration token is not a valid FCM registration token' },
  }), true);
  // Un error del propio mensaje (formato, datos) no debe borrar los tokens de nadie.
  strictEqual(isInvalidTokenError(400, {
    error: { status: 'INVALID_ARGUMENT', message: 'Invalid value at \'message.data\'',
      details: [{ fieldViolations: [{ field: 'message.data' }] }] },
  }), false);
  strictEqual(isInvalidTokenError(500, { error: { status: 'INTERNAL' } }), false);
  strictEqual(isInvalidTokenError(429, { error: { status: 'RESOURCE_EXHAUSTED' } }), false);
});

Deno.test('dispatch: los avisos que llevan horas en la cola se descartan sin enviar', async () => {
  let reads = 0;
  const now = Date.parse('2026-12-16T10:00:00Z');
  const { db, calls } = fakeDb({
    svc_queue_read: (a) => a.p_queue === 'push' && reads++ === 0 ? [
      { msg_id: 1, read_ct: 1, enqueued_at: '2026-12-13T10:00:00Z', message: { user_id: 'bea', tipo: 'comentario', actor_id: 'ana', payload: {} } },
      { msg_id: 2, read_ct: 1, enqueued_at: '2026-12-16T09:59:00Z', message: { user_id: 'bea', tipo: 'comentario', actor_id: 'ana', payload: {} } },
    ] : [],
    svc_push_targets: () => [{ user_id: 'bea', online: false, wants: true, tokens: ['tok-bea'] }],
    svc_display_names: () => ({ ana: 'Ana' }),
    svc_queue_ack: () => 2,
    svc_record_deliveries: () => 1,
  });
  const sender = new MockPushSender();
  const stats = await dispatch(db, sender, { now: () => now });
  strictEqual(sender.sent.length, 1, 'solo el reciente');
  strictEqual(stats.caducados, 1);
  deepStrictEqual(calls.find((c) => c.fn === 'svc_queue_ack')!.args.p_ids, [1, 2], 'los dos salen de la cola');
});
