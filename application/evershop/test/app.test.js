const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

test("package.json pins official @evershop/evershop 2.4.0", () => {
  const pkg = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "package.json"), "utf8"));
  assert.equal(pkg.dependencies["@evershop/evershop"], "2.4.0");
});

test("Dockerfile and RDS CA bundle exist", () => {
  assert.equal(fs.existsSync(path.join(__dirname, "..", "Dockerfile")), true);
  assert.equal(fs.existsSync(path.join(__dirname, "..", "ap-south-1-bundle.pem")), true);
});
