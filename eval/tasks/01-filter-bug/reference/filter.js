/**
 * Reference fix for fixture verification only.
 * Evaluators should not paste this into agent sessions.
 */
export function filterProducts(products, query) {
  const q = String(query ?? "").trim().toLowerCase();
  if (!q) return products;
  return products.filter((p) => p.name.toLowerCase().includes(q));
}
