import { test } from "node:test";
import assert from "node:assert/strict";
import { filterProducts } from "./filter.js";

const catalog = [
  { id: 1, name: "Phone Case" },
  { id: 2, name: "USB Cable" },
  { id: 3, name: "phone stand" },
];

test("empty query returns all products", () => {
  assert.deepEqual(filterProducts(catalog, ""), catalog);
});

test("whitespace-only query returns all products", () => {
  assert.deepEqual(filterProducts(catalog, "   "), catalog);
});

test("match is case-insensitive", () => {
  const hits = filterProducts(catalog, "phone");
  assert.deepEqual(
    hits.map((p) => p.id).sort(),
    [1, 3],
  );
});

test("trims the query before matching", () => {
  const hits = filterProducts(catalog, "  USB  ");
  assert.equal(hits.length, 1);
  assert.equal(hits[0].id, 2);
});

test("no match returns empty array", () => {
  assert.deepEqual(filterProducts(catalog, "zeppelin"), []);
});
