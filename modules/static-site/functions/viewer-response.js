// Adds security headers. The CloudFront Free plan has no custom response headers
// policy, and CloudFront skips this function when the origin returns an error.
const CONFIG = __CONFIG__;

function handler(event) {
  const headers = event.response.headers;
  for (const name in CONFIG.headers) {
    headers[name] = { value: CONFIG.headers[name] };
  }
  return event.response;
}
