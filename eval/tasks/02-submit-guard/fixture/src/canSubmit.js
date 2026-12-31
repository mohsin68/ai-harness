/**
 * Return true when the signup form may be submitted.
 *
 * Rules (intended):
 * - email must contain "@"
 * - password length >= 8
 * - acceptedTos must be true
 *
 * SEEDED BUGS: only checks that email and password are non-empty strings;
 * skips "@", length, and ToS checks.
 */
export function canSubmit({ email, password, acceptedTos }) {
  return typeof email === "string" && email.length > 0
    && typeof password === "string" && password.length > 0;
}
