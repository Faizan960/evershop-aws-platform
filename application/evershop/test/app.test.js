const test = require("node:test");
const assert = require("node:assert/strict");
const { createApp } = require("../src/server");

test("GET /health returns 200 ok", async () => {
  const server = createApp();
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const { port } = server.address();

  try {
    const res = await fetch(`http://127.0.0.1:${port}/health`);
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(body.status, "ok");
    assert.equal(body.iamAuth, true);
  } finally {
    server.close();
  }
});

test("GET /unknown returns 404", async () => {
  const server = createApp();
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const { port } = server.address();

  try {
    const res = await fetch(`http://127.0.0.1:${port}/unknown`);
    assert.equal(res.status, 404);
  } finally {
    server.close();
  }
});
