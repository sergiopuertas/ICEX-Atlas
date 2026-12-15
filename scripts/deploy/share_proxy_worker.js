// Proxy del dominio de enlaces (p. ej. https://atlas.icex-alumni.com) → Edge Function `share`.
//
// Por qué hace falta: iOS y Android buscan /.well-known/apple-app-site-association y
// /.well-known/assetlinks.json en la RAÍZ del dominio del enlace, y Supabase solo sirve
// HTML desde un dominio propio. Este Worker (Cloudflare Workers, plan gratuito) reenvía cada
// petición GET a la función y restaura el tipo de contenido que ella indica.
//
// Despliegue: ver docs/runbook.md («Enlaces para compartir»). Variable: SHARE_FUNCTION_URL =
// https://<project-ref>.supabase.co/functions/v1/share
export default {
  async fetch(request, env) {
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return new Response('Método no permitido', { status: 405 });
    }
    const url = new URL(request.url);
    const upstream = await fetch(env.SHARE_FUNCTION_URL.replace(/\/+$/, '') + url.pathname, {
      method: request.method,
      headers: { 'User-Agent': request.headers.get('User-Agent') ?? '', Accept: request.headers.get('Accept') ?? '*/*' },
    });
    const headers = new Headers(upstream.headers);
    const type = upstream.headers.get('X-Atlas-Content-Type');
    if (type) headers.set('Content-Type', type);
    headers.delete('X-Atlas-Content-Type');
    headers.set('X-Content-Type-Options', 'nosniff');
    return new Response(upstream.body, { status: upstream.status, headers });
  },
};
