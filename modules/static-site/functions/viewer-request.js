// Redirects secondary hostnames and maps folder paths to their index.html.
const CONFIG = __CONFIG__;

function queryString(query) {
  const parts = [];
  for (const key in query) {
    const item = query[key];
    const values = item.multiValue ? item.multiValue : [item];
    for (const v of values) parts.push(v.value === '' ? key : key + '=' + v.value);
  }
  return parts.length ? '?' + parts.join('&') : '';
}

function handler(event) {
  const request = event.request;
  const host = request.headers.host ? request.headers.host.value.toLowerCase() : '';

  if (CONFIG.redirectHosts.includes(host)) {
    return {
      statusCode: 301,
      statusDescription: 'Moved Permanently',
      headers: {
        location: { value: 'https://' + CONFIG.primaryHost + request.uri + queryString(request.querystring) },
      },
    };
  }

  const lastSegment = request.uri.substring(request.uri.lastIndexOf('/') + 1);
  if (lastSegment === '') {
    request.uri += 'index.html';
  } else if (!lastSegment.includes('.')) {
    request.uri += '/index.html';
  }
  return request;
}
