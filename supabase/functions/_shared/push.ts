// Envío de push con Firebase Cloud Messaging (API HTTP v1; APNs vía FCM en iOS).
//   PUSH_PROVIDER = mock | fcm
//   FCM_SERVICE_ACCOUNT_JSON = JSON de la cuenta de servicio (secreto de Edge Functions)
// En local `mock` registra el envío (sin contenido personal) y lo guarda en memoria para tests.

export interface PushMessage {
  token: string;
  title: string;
  body: string;
  data: Record<string, string>;
  collapseKey?: string;
}

export interface PushResult {
  ok: boolean;
  invalidToken?: boolean;
  /** Motivo del fallo tal y como lo da el proveedor (p. ej. «403 PERMISSION_DENIED SENDER_ID_MISMATCH»). */
  error?: string;
}

export interface PushSender {
  readonly name: string;
  send(m: PushMessage): Promise<PushResult>;
}

export class MockPushSender implements PushSender {
  readonly name = 'mock';
  readonly sent: PushMessage[] = [];
  send(m: PushMessage): Promise<PushResult> {
    this.sent.push(m);
    if (m.token.startsWith('invalid-')) return Promise.resolve({ ok: false, invalidToken: true });
    return Promise.resolve({ ok: true });
  }
}

const b64url = (b: Uint8Array | string) =>
  btoa(typeof b === 'string' ? b : String.fromCharCode(...b)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');

export class FcmSender implements PushSender {
  readonly name = 'fcm';
  #token: { value: string; exp: number } | null = null;
  #refreshing: Promise<string> | null = null;   // con envíos en paralelo: un único refresco a la vez
  constructor(private sa: { client_email: string; private_key: string; project_id: string }) {}

  #accessToken(): Promise<string> {
    const now = Math.floor(Date.now() / 1000);
    if (this.#token && this.#token.exp - 60 > now) return Promise.resolve(this.#token.value);
    this.#refreshing ??= this.#refresh(now).finally(() => { this.#refreshing = null; });
    return this.#refreshing;
  }

  async #refresh(now: number): Promise<string> {
    const header = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
    const claims = b64url(JSON.stringify({
      iss: this.sa.client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600,
    }));
    const pem = this.sa.private_key.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
    const key = await crypto.subtle.importKey('pkcs8', Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
      { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
    const sig = new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(`${header}.${claims}`)));
    const r = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: `grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=${header}.${claims}.${b64url(sig)}`,
    });
    if (!r.ok) throw new Error(`OAuth FCM ${r.status}`);
    const j = await r.json();
    this.#token = { value: j.access_token, exp: now + j.expires_in };
    return j.access_token;
  }

  async send(m: PushMessage): Promise<PushResult> {
    const r = await fetch(`https://fcm.googleapis.com/v1/projects/${this.sa.project_id}/messages:send`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${await this.#accessToken()}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        message: {
          token: m.token,
          notification: { title: m.title, body: m.body },
          data: m.data,
          android: { collapse_key: m.collapseKey, priority: 'high', notification: { channel_id: 'icex_atlas' } },
          apns: { headers: m.collapseKey ? { 'apns-collapse-id': m.collapseKey } : {}, payload: { aps: { sound: 'default' } } },
        },
      }),
    });
    if (r.ok) return { ok: true };
    const body = await r.json().catch(() => ({}));
    return { ok: false, invalidToken: isInvalidTokenError(r.status, body), error: describeFcmError(r.status, body) };
  }
}

/**
 * ¿El token ya no sirve? Solo entonces se borra. 404 / `UNREGISTERED` siempre; un
 * `INVALID_ARGUMENT` solo si se refiere al token: antes cualquier error de formato del
 * mensaje borraba los tokens de todos los destinatarios del lote, y dejaban de llegar avisos.
 */
export function isInvalidTokenError(httpStatus: number, body: unknown): boolean {
  const err = (body as { error?: { status?: string; message?: string; details?: unknown[] } })?.error;
  if (httpStatus === 404 || err?.status === 'UNREGISTERED') return true;
  if (err?.status !== 'INVALID_ARGUMENT') return false;
  const detailNames = JSON.stringify(err.details ?? []);
  return /registration token/i.test(err.message ?? '') || /"message\.token"|UNREGISTERED/.test(detailNames);
}

/** Resumen corto del error de FCM para el diagnóstico (sin el token ni datos personales). */
export function describeFcmError(httpStatus: number, body: unknown): string {
  const err = (body as { error?: { status?: string; message?: string; details?: { errorCode?: string }[] } })?.error;
  const code = (err?.details ?? []).map((d) => d?.errorCode).find(Boolean);
  return [String(httpStatus), err?.status, code, err?.message].filter(Boolean).join(' ').slice(0, 300);
}

export function pushFromEnv(): PushSender {
  // Con la cuenta de servicio configurada se usa FCM aunque falte PUSH_PROVIDER=fcm (antes, sin
  // esa variable, los avisos se «enviaban» al simulador en silencio).
  const provider = Deno.env.get('PUSH_PROVIDER') ?? (Deno.env.get('FCM_SERVICE_ACCOUNT_JSON') ? 'fcm' : 'mock');
  if (provider === 'fcm') {
    return new FcmSender(JSON.parse(Deno.env.get('FCM_SERVICE_ACCOUNT_JSON') ?? '{}'));
  }
  return new MockPushSender();
}

const JUEGOS: Record<string, string> = {
  sedes: 'Sedes', crucigrama: 'el crucigrama', sudoku: 'el sudoku', mercado: '¿Qué mercado es?',
  memoria: 'Memoria', serpiente: 'Serpiente',
};
const juegoNombre = (j: unknown) => JUEGOS[String(j)] ?? 'un pasatiempo';
/** «a» + nombre con la contracción del español («al sudoku», «a Sedes»). */
const aJuego = (j: unknown) => {
  const n = juegoNombre(j);
  return n.startsWith('el ') ? `al ${n.slice(3)}` : `a ${n}`;
};

/** «Ha publicado: …» con el principio del texto (o el tipo, si es un evento u oferta). */
function publicado(payload: Record<string, unknown>): string {
  const extracto = String(payload.extracto ?? '').replace(/\s+/g, ' ').trim();
  const que = payload.post_tipo === 'evento' ? 'Ha publicado un evento'
    : payload.post_tipo === 'oportunidad_laboral' ? 'Ha publicado una oportunidad laboral'
    : payload.post_tipo === 'logro' ? 'Ha compartido un logro' : 'Ha publicado';
  if (!extracto) return que;
  return `${que}: «${extracto.length > 90 ? `${extracto.slice(0, 89)}…` : extracto}»`;
}

/** «empieza hoy a las 19:00» / «es mañana a las 10:30», en hora de Madrid. */
export function cuando(inicio: unknown, now: Date = new Date()): string {
  const d = new Date(String(inicio));
  if (Number.isNaN(d.getTime())) return 'empieza pronto';
  const dia = (x: Date) => new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Madrid' }).format(x);
  const hora = new Intl.DateTimeFormat('es-ES', { timeZone: 'Europe/Madrid', hour: '2-digit', minute: '2-digit', hour12: false }).format(d);
  if (dia(d) === dia(now)) return `empieza hoy a las ${hora}`;
  if (dia(d) === dia(new Date(now.getTime() + 86_400_000))) return `es mañana a las ${hora}`;
  return `empieza el ${new Intl.DateTimeFormat('es-ES', { timeZone: 'Europe/Madrid', day: 'numeric', month: 'long' }).format(d)} a las ${hora}`;
}

/** Ruta interna a la que lleva el push al tocarlo. */
export function pushRoute(tipo: string, payload: Record<string, unknown>): string {
  if (typeof payload.route === 'string' && payload.route.startsWith('/')) return payload.route;
  if (payload.post_id) return `/post/${payload.post_id}`;
  return tipo === 'nuevo_seguidor' ? '/notificaciones' : '/';
}

/** Textos de notificación (sin el contenido de mensajes privados en la pantalla de bloqueo). */
export function renderPush(tipo: string, actorName: string | null, total: number, payload: Record<string, unknown>):
  { title: string; body: string } {
  const quien = actorName ?? 'Un alumni';
  const mas = total > 1 ? ` y ${total - 1} más` : '';
  switch (tipo) {
    case 'mensaje': return { title: quien, body: 'Te ha enviado un mensaje' };
    case 'nuevo_seguidor': return { title: 'Nuevo seguidor', body: `${quien}${mas} ${total > 1 ? 'empezaron' : 'empezó'} a seguirte` };
    case 'recomendacion': return { title: 'Recomendación', body: `${quien}${mas} ${total > 1 ? 'recomendaron' : 'recomendó'} tu publicación` };
    case 'comentario': return { title: 'Comentario', body: `${quien}${mas} ${total > 1 ? 'comentaron' : 'comentó'} tu publicación` };
    case 'evento': return { title: String(payload.nombre ?? 'Evento'), body: payload.titulo ? `Nuevo evento: ${String(payload.titulo)}` : 'Novedades de tu club' };
    case 'compartido': return { title: 'Han compartido tu publicación', body: `${quien}${mas} ${total > 1 ? 'compartieron' : 'compartió'} tu publicación` };
    case 'evento_inscripcion': return { title: String(payload.titulo ?? 'Tu evento'), body: `${quien}${mas} se ${total > 1 ? 'han apuntado' : 'ha apuntado'} a tu evento` };
    case 'evento_plaza': return { title: '¡Tienes plaza!', body: `Ya estás inscrito en «${String(payload.titulo ?? 'el evento')}»` };
    case 'club_miembro': return { title: String(payload.nombre ?? 'Tu club'), body: `${quien}${mas} se ${total > 1 ? 'han unido' : 'ha unido'} al club` };
    case 'reto': return { title: 'Te han retado', body: `${quien}${mas} te ${total > 1 ? 'retan' : 'reta'} ${aJuego(payload.juego)} de hoy` };
    case 'reto_resultado': return { title: 'Resultado de tu reto', body: payload.supera
        ? `${quien} ha superado tu marca en ${juegoNombre(payload.juego)}` : `${quien} ha jugado ${juegoNombre(payload.juego)}: sigues por delante` };
    case 'club_solicitud': return { title: String(payload.nombre ?? 'Tu club'), body: `${quien}${mas} ${total > 1 ? 'quieren' : 'quiere'} entrar en el club` };
    case 'mencion': return { title: 'Te han mencionado', body: `${quien}${mas} te ${total > 1 ? 'mencionaron' : 'mencionó'} en ${payload.en === 'comentario' ? 'un comentario' : 'una publicación'}` };
    case 'respuesta': return { title: 'Nuevos comentarios', body: `${quien}${mas} también ${total > 1 ? 'comentaron' : 'comentó'} en una publicación que comentaste` };
    case 'publicacion_red': return { title: quien, body: publicado(payload) };
    case 'club_publicacion': return { title: String(payload.nombre ?? 'Tu club'), body: `${quien}: ${publicado(payload)}` };
    case 'evento_recordatorio': return { title: 'Tu evento es pronto', body: `«${String(payload.titulo ?? 'Evento')}» ${cuando(payload.inicio)}` };
    case 'prueba': return { title: 'Notificaciones activadas', body: 'Así te avisaremos de mensajes, menciones, retos y novedades de tu red.' };
    case 'club_aceptado': return { title: String(payload.nombre ?? 'Tu club'), body: 'Ya eres miembro del club' };
    case 'novedad': return { title: 'Novedad de la asociación', body: String(payload.titulo ?? 'Nuevo comunicado') };
    default: return { title: 'ICEX Atlas', body: 'Tienes novedades' };
  }
}
