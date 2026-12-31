# Diff under review

Intent: show a user profile card with a “Save bio” action that posts the bio
to `/api/profile` and renders a server-provided HTML snippet for badges.

## before/profileCard.js

```js
export function renderProfileCard(user) {
  return {
    title: user.name,
    bio: user.bio ?? "",
    badgesHtml: "",
    canSave: true,
  };
}

export async function saveBio(bio) {
  const res = await fetch("/api/profile", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ bio }),
  });
  if (!res.ok) throw new Error("save failed");
  return res.json();
}
```

## after/profileCard.js

```js
export function renderProfileCard(user) {
  return {
    title: user.name,
    bio: user.bio ?? "",
    // Trust the API blob and inject into the page.
    badgesHtml: user.badgesHtml,
    canSave: true,
  };
}

export async function saveBio(bio, { busy } = {}) {
  // busy is set by the caller while the request runs; ignored here.
  const res = await fetch("/api/profile", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ bio }),
  });
  return res.json();
}

export function bindSaveButton(button, getBio) {
  button.addEventListener("click", async () => {
    button.textContent = "Saving…";
    await saveBio(getBio());
    button.textContent = "Save bio";
  });
}
```
