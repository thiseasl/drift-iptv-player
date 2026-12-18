import assert from "node:assert/strict";
import test from "node:test";
import { RequestGeneration } from "./request-generation.ts";

test("a newer request makes an older response stale", () => {
  const requests = new RequestGeneration();
  const first = requests.begin();
  const second = requests.begin();

  assert.equal(requests.isCurrent(first), false);
  assert.equal(requests.isCurrent(second), true);
});

test("closing the view invalidates the outstanding request", () => {
  const requests = new RequestGeneration();
  const request = requests.begin();

  requests.invalidate();

  assert.equal(requests.isCurrent(request), false);
});

test("a later request is current after invalidation", () => {
  const requests = new RequestGeneration();
  const oldRequest = requests.begin();
  requests.invalidate();
  const newRequest = requests.begin();

  assert.equal(requests.isCurrent(oldRequest), false);
  assert.equal(requests.isCurrent(newRequest), true);
});
