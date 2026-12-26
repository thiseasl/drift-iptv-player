const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");

const websiteDir = __dirname;

function read(name) {
  return fs.readFileSync(path.join(websiteDir, name), "utf8");
}

function ids(html) {
  return [...html.matchAll(/\bid="([^"]+)"/g)].map((match) => match[1]);
}

test("home and activation pages expose the required commercial IDs", () => {
  for (const file of ["index.html", "activation.html"]) {
    const html = read(file);
    const found = ids(html);
    assert.equal(new Set(found).size, found.length, `${file} has duplicate ids`);
    for (const required of ["device-form", "plans", "checkout-disabled", "success", "manage-subscription-plans"]) {
      assert.ok(found.includes(required), `${file} is missing #${required}`);
    }
    assert.match(html, /€9\.99/);
    assert.match(html, /€24\.99/);
    assert.match(html, /Device ID/);
  }
});

test("website checkout stays disabled in the default public config", () => {
  const config = read("config.js");
  assert.match(config, /websiteCheckoutEnabled:\s*false/);
  assert.doesNotMatch(config, /sk_live_[A-Za-z0-9]+|sk_test_[A-Za-z0-9]+|eyJ[A-Za-z0-9_-]{20,}/);
});

test("upload and activation keep Device ID licensing and accept a displayed MAC", () => {
  assert.match(read("upload.js"), /DRFT-\[A-F0-9\]\{4\}/);
  assert.match(read("activate.js"), /DRFT-\[A-F0-9\]\{4\}/);
  for (const file of ["activation.html", "upload.html", "index.html"]) {
    const html = read(file);
    assert.match(html, /id="device-mac"/);
    assert.match(html, /xx:xx:xx:xx:xx:xx/);
    assert.match(html, /id="device-mac-display"/);
  }
  assert.match(read("activation.html"), /stable app MAC/);
  assert.match(read("upload.html"), /stable app MAC/);
  assert.doesNotMatch(read("activation.html"), /Hardware MAC addresses are not used/);
  assert.doesNotMatch(read("upload.html"), /Hardware MAC addresses are not used/);
});
