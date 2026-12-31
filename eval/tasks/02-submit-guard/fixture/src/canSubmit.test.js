import { test } from "node:test";
import assert from "node:assert/strict";
import { canSubmit } from "./canSubmit.js";

const valid = {
  email: "dev@example.com",
  password: "password1",
  acceptedTos: true,
};

test("accepts a valid payload", () => {
  assert.equal(canSubmit(valid), true);
});

test("rejects email without @", () => {
  assert.equal(canSubmit({ ...valid, email: "dev.example.com" }), false);
});

test("rejects short password", () => {
  assert.equal(canSubmit({ ...valid, password: "short" }), false);
});

test("rejects when ToS not accepted", () => {
  assert.equal(canSubmit({ ...valid, acceptedTos: false }), false);
});

test("rejects empty email", () => {
  assert.equal(canSubmit({ ...valid, email: "" }), false);
});
