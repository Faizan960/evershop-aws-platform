function handler(event) {
  var request = event.request;
  var uri = request.uri || "/";

  // Malicious request filtering: block path traversal & common scanner probes
  if (uri.indexOf("..") !== -1 || uri.indexOf(".env") !== -1 || uri.indexOf("wp-admin") !== -1) {
    return {
      statusCode: 403,
      statusDescription: "Forbidden",
      body: { encoding: "text", data: "Forbidden" }
    };
  }

  return request;
}
