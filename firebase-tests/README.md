# Firestore rules tests

Unit tests for `../firestore.rules`, focused on the collections any client can write to
(`feedback` and `locationReports`).

## Running

```bash
cd firebase-tests
npm install
npm test
```

`npm test` boots the Firestore emulator (requires Java 11+ and the Firebase CLI), runs the tests
with Node's built-in test runner, and shuts the emulator down again. No real Firebase project is
contacted.
