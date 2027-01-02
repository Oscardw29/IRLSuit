const ID = /^[a-z0-9]{16}$/;
const KEY = /^[A-Za-z0-9]{32}$/;

/**
 * Lee el enlace de sesión que genera la app: #v=1&f=<ms>&r=<sala>&s=<stream>&k=<clave>.
 * Devuelve null si está incompleto. Todo va tras el # para que no llegue al servidor web.
 */
export function parseSessionLink(hash) {
  const params = new URLSearchParams(hash.trim().replace(/^#/, ''));
  const get = (name) => (params.get(name) ?? '').trim();
  const room = get('r');
  const stream = get('s');
  const key = get('k');
  if (get('v') !== '1' || !ID.test(room) || !ID.test(stream) || !KEY.test(key)) return null;
  const fade = /^\d{1,4}$/.test(get('f')) ? Number(get('f')) : 500;
  return { room, stream, key, diag: get('diag') === '1', fade };
}
