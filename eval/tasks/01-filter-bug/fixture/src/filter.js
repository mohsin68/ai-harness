/**
 * Return products whose name contains `query`.
 * Empty / whitespace-only query should return all products.
 * Matching should be case-insensitive.
 *
 * SEEDED BUG: case-sensitive match; whitespace-only query not treated as empty.
 */
export function filterProducts(products, query) {
  return products.filter((p) => p.name.includes(query));
}
