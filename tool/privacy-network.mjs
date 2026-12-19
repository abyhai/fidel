// Renderer-target request classification only. Never retain URL paths, query
// strings, headers or bodies in privacy evidence.
export function privacyRequest(url, method, allowedOrigins) {
  let parsed;
  try { parsed = new URL(url); }
  catch { return { origin: 'invalid', method: String(method), external: true, write: true }; }
  if (['data:', 'blob:', 'about:'].includes(parsed.protocol)) return null;
  method = String(method).toUpperCase();
  return { origin: parsed.origin, method,
    external: !['http:', 'https:'].includes(parsed.protocol) || !allowedOrigins.has(parsed.origin),
    write: !['GET', 'HEAD'].includes(method) };
}
