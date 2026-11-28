const http = require("node:http");

const PORT = Number(process.env.PORT || 3000);

function createApp() {
  return http.createServer((req, res) => {
    if (req.url === "/health") {
      res.writeHead(200, { "Content-Type": "application/json" });
      res.end(
        JSON.stringify({
          status: "ok",
          service: "evershop-aws-app",
          dbHost: process.env.DB_HOST || "configured-via-ssm",
          iamAuth: true
        })
      );
      return;
    }

    if (req.url === "/") {
      res.writeHead(200, { "Content-Type": "application/json" });
      res.end(
        JSON.stringify({
          app: "Evershop AWS Platform",
          version: process.env.APP_VERSION || "dev"
        })
      );
      return;
    }

    res.writeHead(404, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ error: "Not Found" }));
  });
}

if (require.main === module) {
  const server = createApp();
  server.listen(PORT, "0.0.0.0", () => {
    console.log(`Evershop listening on port ${PORT}`);
  });
}

module.exports = { createApp };
