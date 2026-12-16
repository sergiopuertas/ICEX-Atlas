// Avisos push de punta a punta contra la base de datos real (Supabase local tras `db reset`):
// socios de verdad hacen cosas (mensajes, respuestas, menciones, comentarios, retos, publicar,
// eventos, prueba), los triggers crean los avisos y encolan el push, y el repartidor real
// (`dispatch` de push-dispatcher) los manda a un emisor que los graba. Comprueba que a cada
// persona le llega el aviso que toca, con su texto y su ruta, y que queda apuntado en el
// diagnóstico (notifications.push_deliveries).
//
// Todo pasa dentro de una transacción que se deshace al final: no deja datos.
//   PUSH_E2E_DB_URL=postgresql://postgres:postgres@127.0.0.1:54322/postgres \
//     deno test --no-lock --allow-env --allow-net --allow-read=. tests_db/
import { deepStrictEqual, ok, strictEqual } from 'node:assert/strict';
import type { Db } from '../_shared/supabase.ts';
import type { PushMessage, PushResult, PushSender } from '../_shared/push.ts';
import { dispatch } from '../push-dispatcher/index.ts';

const DB_URL = Deno.env.get('PUSH_E2E_DB_URL');

type Sql = {
  unsafe: (q: string) => Promise<Record<string, unknown>[]>;
};

/** Literal SQL sin tipo: Postgres lo convierte al tipo del parámetro de la función. */
function lit(v: unknown): string {
  if (v === null || v === undefined) return 'null';
  if (typeof v === 'number' || typeof v === 'boolean') return String(v);
  const q = (s: string) => `'${s.replace(/'/g, "''")}'`;
  if (Array.isArray(v) && !v.some((x) => typeof x === 'object' && x !== null)) {
    return q(`{${v.map((x) => typeof x === 'number' ? String(x) : `"${String(x).replace(/["\\]/g, '\\$&')}"`).join(',')}}`);
  }
  if (typeof v === 'object') return q(JSON.stringify(v));
  return q(String(v));
}

/** `Db` (lo que usa el repartidor) sobre una conexión directa, como service_role (sin JWT). */
function directDb(sql: Sql): Db {
  return {
    async rpc(fn: string, args: Record<string, unknown> = {}) {
      const named = Object.entries(args).map(([k, v]) => `${k} => ${lit(v)}`).join(', ');
      // Punto de guardado: un error (como en PostgREST) no tumba el resto de la transacción.
      await sql.unsafe('savepoint rpc; select tests.clear_authentication()');
      try {
        const rows = await sql.unsafe(`select to_jsonb(api.${fn}(${named})) as r`);
        await sql.unsafe('release savepoint rpc');
        return { data: rows[0]?.r ?? null, error: null };
      } catch (e) {
        await sql.unsafe('rollback to savepoint rpc');
        const err = e as { code?: string; message?: string };
        console.error(`rpc ${fn}: ${err.message}`);
        return { data: null, error: { code: err.code ?? 'XX000', message: err.message } };
      }
    },
  } as unknown as Db;
}

class RecordingSender implements PushSender {
  readonly name = 'fcm';
  readonly sent: PushMessage[] = [];
  send(m: PushMessage): Promise<PushResult> {
    this.sent.push(m);
    if (m.token.startsWith('roto-')) {
      return Promise.resolve({ ok: false, error: '403 PERMISSION_DENIED SENDER_ID_MISMATCH' });
    }
    return Promise.resolve({ ok: true });
  }
}

const uuid7 = () => {
  const b = crypto.getRandomValues(new Uint8Array(16));
  const ms = BigInt(Date.now());
  for (let i = 0; i < 6; i++) b[i] = Number((ms >> BigInt(8 * (5 - i))) & 0xffn);
  b[6] = (b[6] & 0x0f) | 0x70;
  b[8] = (b[8] & 0x3f) | 0x80;
  const h = [...b].map((x) => x.toString(16).padStart(2, '0')).join('');
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
};

Deno.test({
  name: 'push de punta a punta: cada acción avisa a quien toca, con texto y ruta',
  ignore: !DB_URL,
  sanitizeOps: false,
  sanitizeResources: false,
  async fn() {
    const { default: postgres } = await import('npm:postgres@3.4.7');
    const conn = postgres(DB_URL!, { max: 1, onnotice: () => {} });
    const helpers = await Deno.readTextFile(new URL('../../tests/helpers.inc', import.meta.url));
    try {
      await conn.begin(async (raw: Sql) => {
        // Con la consulta en el mensaje de error: así se ve qué paso ha fallado.
        const tx: Sql = {
          unsafe: (q: string) => raw.unsafe(q).catch((e: Error) => {
            throw new Error(`${e.message}\n  en: ${q.slice(0, 300)}`);
          }),
        };
        await tx.unsafe(helpers);
        const one = async (q: string) => Object.values((await tx.unsafe(q))[0] ?? {})[0];
        const as = (u: string) => tx.unsafe(`select tests.authenticate_as(${lit(u)})`);
        const postgresRole = () => tx.unsafe('select tests.clear_authentication()');

        // Colas limpias: solo cuenta lo que genera esta prueba.
        await tx.unsafe(`select pgmq.purge_queue('push'); select pgmq.purge_queue('message_events')`);

        const ana = String(await one(`select tests.create_member('Ana Push')`));
        const beto = String(await one(`select tests.create_member('Beto Push')`));
        const carla = String(await one(`select tests.create_member('Carla Push')`));
        const dani = String(await one(`select tests.create_member('Dani Push')`));
        const eva = String(await one(`select tests.create_member('Eva SinPush')`));
        const tok = { [ana]: 'tok-ana', [beto]: 'tok-beto', [carla]: 'tok-carla', [dani]: 'tok-dani', [eva]: 'roto-eva' };
        for (const [u, t] of Object.entries(tok)) {
          await as(u);
          await tx.unsafe(`select api.register_push_token(${lit(t + '-' + u.slice(0, 8))}, 'android')`);
        }
        const tokenOf = (u: string) => `${tok[u]}-${u.slice(0, 8)}`;

        // Red: Beto, Carla y Eva siguen a Ana. Dani está en el club de Ana.
        for (const u of [beto, carla, eva]) {
          await as(u);
          await tx.unsafe(`select api.follow(${lit(ana)})`);
        }
        const club = uuid7();
        await as(ana);
        await tx.unsafe(`select api.create_club(${lit(club)}, 'Club Push', 'Lima', 'Perú', -12.05, -77.04, null, false)`);
        await as(dani);
        await tx.unsafe(`select api.join_club(${lit(club)})`);

        // Lo anterior también avisa (nuevo seguidor, miembro de club): se reparte y se olvida.
        await postgresRole();
        const sender0 = new RecordingSender();
        await dispatch(directDb(tx), sender0, { budgetMs: 20_000 });
        ok(sender0.sent.some((m) => m.token === tokenOf(ana) && m.data.tipo === 'nuevo_seguidor'),
          'Ana: aviso de nuevo seguidor');

        // 1) Mensaje privado y respuesta citando.
        await as(ana);
        const m1 = uuid7();
        const conv = String(await one(
          `select (api.send_message(${lit(m1)}, 'Hola Beto', null, ${lit(beto)})) ->> 'conversation_id'`,
        ));
        await as(beto);
        const reply = await one(
          `select api.send_message(${lit(uuid7())}, 'Hola Ana', ${lit(conv)}, null, null, ${lit(m1)})`,
        ) as Record<string, Record<string, string>>;
        strictEqual(reply.respuesta.id, m1, 'La respuesta lleva el mensaje citado');
        strictEqual(reply.respuesta.cuerpo, 'Hola Beto');

        // 2) Publicación de Ana mencionando a Dani → mención a Dani; red (Beto, Carla) → publicación.
        await as(ana);
        const post = uuid7();
        await tx.unsafe(`select api.create_post(${lit(post)}, ${lit(`Arrancamos en Lima con @[Dani](u:${dani})`)})`);

        // 3) Beto comenta mencionando a Carla; luego Carla comenta → respuesta a Beto.
        await as(beto);
        await tx.unsafe(`select api.add_comment(${lit(uuid7())}, ${lit(post)}, ${lit(`Genial @[Carla](u:${carla})`)})`);
        await as(carla);
        await tx.unsafe(`select api.add_comment(${lit(uuid7())}, ${lit(post)}, 'Allí estaré')`);

        // 4) Publicación en el club → Dani (miembro).
        await as(ana);
        await tx.unsafe(`select api.create_post(${lit(uuid7())}, 'Quedada el jueves', 'general', '{}', 'socios', ${lit(club)})`);

        // 5) Reto: Ana juega el sudoku de hoy y reta a Beto.
        await postgresRole();
        await tx.unsafe('select games.ensure_day(games.today())');
        const [sudoku] = await tx.unsafe(
          `select id, solucion ->> 'grid' as grid from games.daily_puzzles where fecha = games.today() and juego = 'sudoku'`,
        );
        await as(ana);
        await tx.unsafe(`select api.games_submit(${lit(sudoku.id)}, ${lit({ grid: sudoku.grid })}, 300000)`);
        strictEqual(Number(await one(`select api.games_challenge(${lit(sudoku.id)}, array[${lit(beto)}]::uuid[])`)), 1);

        // 6) Evento del club dentro de 3 h: aviso a Dani al crearlo y recordatorio al inscribirse.
        const ev = uuid7();
        await tx.unsafe(`select api.create_event(${lit(ev)}, ${lit(club)}, 'Cena de bienvenida', now() + interval '3 hours')`);
        await as(dani);
        await tx.unsafe(`select api.register_event(${lit(ev)})`);
        await postgresRole();
        ok(Number(await one('select notifications.remind_events()')) >= 1, 'Recordatorio creado');
        strictEqual(Number(await one('select notifications.remind_events()')), 0, 'El recordatorio no se repite');

        // 7) Prueba desde Ajustes (Dani) y de quien tiene un token que FCM rechaza (Eva).
        await as(dani);
        await tx.unsafe('select api.send_test_push()');
        await as(eva);
        await tx.unsafe('select api.send_test_push()');

        // ------------------------------------------------------------- reparto --
        await postgresRole();
        const sender = new RecordingSender();
        const stats = await dispatch(directDb(tx), sender, { budgetMs: 20_000 });
        const to = (u: string) => sender.sent.filter((m) => m.token === tokenOf(u));
        const kinds = (u: string) => to(u).map((m) => m.data.tipo).sort();

        // Dos comentarios en su publicación (Beto y luego Carla: se agrupan, pero cada persona nueva
        // avisa), la respuesta en el chat y la inscripción de Dani a su evento.
        deepStrictEqual(kinds(ana), ['comentario', 'comentario', 'evento_inscripcion', 'mensaje'], 'Ana');
        strictEqual(to(ana).find((m) => m.data.tipo === 'mensaje')!.body, 'Ha respondido a tu mensaje');
        strictEqual(to(ana).find((m) => m.data.tipo === 'mensaje')!.data.route, `/mensajes/${conv}`);

        deepStrictEqual(kinds(beto), ['mensaje', 'publicacion_red', 'respuesta', 'reto'], 'Beto');
        strictEqual(to(beto).find((m) => m.data.tipo === 'mensaje')!.body, 'Te ha enviado un mensaje');
        const red = to(beto).find((m) => m.data.tipo === 'publicacion_red')!;
        strictEqual(red.title, 'Ana Push');
        ok(red.body.startsWith('Ha publicado: «Arrancamos en Lima con @Dani'), red.body);
        strictEqual(red.data.route, `/post/${post}`);
        strictEqual(to(beto).find((m) => m.data.tipo === 'reto')!.data.route, '/pasatiempos/sudoku');
        ok(to(beto).find((m) => m.data.tipo === 'respuesta')!.body.includes('Carla Push también comentó'));

        deepStrictEqual(kinds(carla), ['mencion', 'publicacion_red'], 'Carla: mención en comentario y publicación de su red');
        ok(to(carla).find((m) => m.data.tipo === 'mencion')!.body.endsWith('en un comentario'));

        deepStrictEqual(kinds(dani), ['club_publicacion', 'evento', 'evento_recordatorio', 'mencion', 'prueba'], 'Dani');
        ok(to(dani).find((m) => m.data.tipo === 'evento_recordatorio')!.body.startsWith('«Cena de bienvenida» empieza'));
        strictEqual(to(dani).find((m) => m.data.tipo === 'club_publicacion')!.title, 'Club Push');

        deepStrictEqual(kinds(eva), ['prueba', 'publicacion_red'], 'Eva (su token falla, pero se intenta)');

        ok(stats.publicaciones_expandidas >= 2, 'Se han repartido las dos publicaciones');
        ok(stats.enviados >= 13, `enviados: ${stats.enviados}`);

        // ------------------------------------------------------- diagnóstico --
        await as(dani);
        const st = await one('select api.push_status()') as {
          dispositivos: unknown[];
          envios: { tipo: string; ok: boolean }[];
        };
        strictEqual(st.dispositivos.length, 1);
        ok(st.envios.some((e) => e.tipo === 'prueba' && e.ok), 'Dani ve su prueba entregada');
        await as(eva);
        const ste = await one('select api.push_status()') as { envios: { tipo: string; ok: boolean; error: string }[] };
        const fallo = ste.envios.find((e) => e.tipo === 'prueba')!;
        strictEqual(fallo.ok, false);
        strictEqual(fallo.error, '403 PERMISSION_DENIED SENDER_ID_MISMATCH', 'Eva ve el error exacto de FCM');

        // Nada se queda en la cola.
        await postgresRole();
        strictEqual(Number(await one(`select queue_length from pgmq.metrics('push')`)), 0);
        strictEqual(Number(await one(`select queue_length from pgmq.metrics('message_events')`)), 0);

        throw new Rollback();
      }).catch((e: unknown) => {
        if (!(e instanceof Rollback)) throw e;
      });
    } finally {
      await conn.end();
    }
  },
});

class Rollback extends Error {}
