# Backend security notes

How the Firebase backend is locked down, and what has to be true in the Firebase console for the
rules in this repo to behave as written.

## Authorization model

| Data | Read | Write |
| --- | --- | --- |
| `users/{uid}` and subcollections (favorites, visited, collections) | Owner, plus admin on the profile document | Owner only; `uid`, `email`, `createdAt`, and `role` are immutable after create |
| `feedback/{id}` | Admin only | Anyone may create one well-formed document; admin only for update/delete |
| `locationReports/{id}` | Admin only | Anyone may create one well-formed report; admin only for triage and delete |
| `placeContributions/{id}` | Admin only | Signed-in users may create one well-formed pending contribution; admin only for triage and delete |
| `popoImages`, `locationOverrides`, `placeLinks`, `placeRatings` | Public (the app browses POPOS before sign-in) | Admin only |
| Storage `popos/**` | Public | Admin only, images under 12 MB |
| Storage `contributionUploads/{uid}/{contributionId}/**` | Owner or admin | Owner create (images under 12 MB); owner or admin delete |
| Storage `profilePictures/{uid}` | Signed-in | Owner only, images under 5 MB |
| `users/{uid}/notifications/{id}` | Owner or admin | Admin create; owner may mark `read`; owner or admin delete |

Admin is a custom claim (`{ "admin": true }`, set with the Admin SDK), with the owner's email
address as a fallback. Both are read with `request.auth.token.get(...)` defaults rather than dotted
access: a claim absent from a token raises an evaluation error, and an error is not `false` — it
poisons any comparison it lands in.

## Open submissions

Feedback and location reports are open to everyone, signed in or not. Both forms are reachable
without an account — feedback from the Home Screen quick action, reports from any location detail —
so `create` does not require authentication. Anonymous Firebase sign-in is deliberately not used.

Place contributions (photos / suggested hours / about for locations missing imagery) **do** require
a signed-in account: photo bytes are written to Storage under `contributionUploads/{uid}/…`, and
the Firestore create binds `contributorUserId` (and optional `contributorEmail`) to the caller's
token. Creates are always `status: "pending"`; triage fields are admin-only.

What a submission may *contain* is tightly constrained instead. Create rules:

- allowlist every field (`keys().hasOnly(...)`) and require the mandatory ones,
- bound every string and restrict the option sets (deletion reasons, features, issue keys,
  report types) to the exact values the app's forms can produce,
- require the document ID to equal the payload's `id`,
- require `submittedAt` to be a real timestamp within a window around `request.time` (14 days
  back, 1 hour forward), so it cannot be forged far enough to pin spam to the top of the admin's
  `submittedAt`-ordered list or bury it at the bottom,
- bind `userId` / `reporterUserId` to `request.auth.uid` and `email` / `reporterEmail` to the
  caller's own token claim. A signed-out submitter cannot set them at all, so a submission can
  never be attributed to somebody else's account,
- reject triage fields on create: a report is always `status: "pending"`, and `resolvedAt`,
  `resolvedBy`, and `adminNotes` are not writable by a client at all.

`FeedbackManager` and `LocationReportManager` trim free text to 2000 characters before writing, so
an oversized value is shortened rather than rejected after the user taps Submit.

### Compatibility with shipped builds

Rules are enforced against every version of the app that is still installed, not just the one in
this working tree. Two limits are deliberately looser than the current app needs:

| Rule | Current build writes | Why the rule is looser |
| --- | --- | --- |
| `submittedAt` within a window of `request.time` | `FieldValue.serverTimestamp()`, which lands exactly on `request.time` | Builds already on the App Store write the device clock. An exact match rejects every submission from them until users update. |
| Free text up to 5000 characters | Trimmed to 2000 | Shipped builds do not trim at all. |

`firebase-tests/rules.test.js` has a `shipped 2.3 build compatibility` block that asserts the exact
payloads the App Store build sends are still accepted. **Keep it passing, or update it deliberately
once the older build is no longer in use** — that is the point at which `submittedAt` can be
tightened to `== request.time`.

### Still open: submission volume

The rules above stop a direct Firebase client from writing *malformed, forged, or oversized*
documents. They do not cap *how many* well-formed documents it can write, so the spam and
Firestore-cost vector from the security review is reduced but not closed.

Closing it without asking users for an account means attesting the **app** rather than the user:

1. Add the `FirebaseAppCheck` product to the `SF POPOS` target (the `app-check` package is already
   in the resolved dependency graph as a transitive dependency).
2. Install the App Attest provider at launch, before `FirebaseApp.configure()` returns.
3. Register the app under *App Check* in the Firebase console and turn on enforcement for Firestore.
4. Add `request.app != null` to both `create` rules, so only genuine builds of the app can submit.

That is the intended follow-up. It needs no Cloud Functions, no Blaze plan, and no anonymous
sign-in.

## Push notification tokens

APNs device tokens are never logged in release builds. Debug builds log only a short redacted
prefix (`CustomAppDelegate.application(_:didRegisterForRemoteNotificationsWithDeviceToken:)`);
read the full token from the debugger when you need it for Apple's Push Notification Console.

## Deploying to the right project

`.firebaserc` sets the default project to `sf-popos-mobile-app`, but the Firebase CLI's
per-directory `activeProjects` overrides in `~/.config/configstore/firebase-tools.json` take
precedence over it. A catch-all `"/"` entry there will silently redirect every deploy from every
repo. Check the target before deploying:

```bash
firebase use          # must print sf-popos-mobile-app
```

## Testing and deploying rules

```bash
cd firebase-tests
npm install
npm test
```

The tests boot the Firestore emulator, exercise `firestore.rules` directly, and shut it down
again. Run them before deploying:

```bash
firebase deploy --only firestore:rules,storage
```

Note: denied creates on `feedback` and `locationReports` are logged by Firestore as a rule
evaluation error rather than a plain `false`. That is an artifact of evaluating a rule against a
write that carries a server-timestamp transform; the allow/deny outcome itself is correct and
covered by the tests.
