function handler(event) {
  var response = event.response;
  var headers = response.headers;

  headers["strict-transport-security"] = { value: "max-age=31536000; includeSubDomains" };
  headers["x-content-type-options"] = { value: "nosniff" };
  if (!headers["cache-control"]) {
    headers["cache-control"] = { value: "public, max-age=86400" };
  }

  return response;
}
