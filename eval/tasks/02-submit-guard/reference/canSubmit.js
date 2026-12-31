/**
 * Reference fix for fixture verification only.
 * Evaluators should not paste this into agent sessions.
 */
export function canSubmit({ email, password, acceptedTos }) {
  if (typeof email !== "string" || !email.includes("@")) return false;
  if (typeof password !== "string" || password.length < 8) return false;
  if (acceptedTos !== true) return false;
  return true;
}
