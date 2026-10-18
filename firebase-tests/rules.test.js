// Security rules unit tests for ../firestore.rules.
//
// Focus: the collections an untrusted client can write to (`feedback`, `locationReports`,
// `placeContributions`). Run with `npm test`, which boots the Firestore emulator around this file.

import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, it } from "node:test";

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import { doc, getDoc, getDocs, collection, serverTimestamp, setDoc, updateDoc } from "firebase/firestore";

const ADMIN_EMAIL = "samuelerzhansnow@gmail.com";

let testEnv;

/** Firestore handle for a signed-out submitter - the common case for both forms. */
const guestDb = () => testEnv.unauthenticatedContext().firestore();

/** Firestore handle for a signed-in account. */
const userDb = (uid = "user-uid", email = "person@example.com") =>
  testEnv.authenticatedContext(uid, { email, email_verified: true }).firestore();

const adminDb = () =>
  testEnv.authenticatedContext("admin-uid", { email: ADMIN_EMAIL, admin: true }).firestore();

/** A minimal feedback document that satisfies every rule. */
function validFeedback(id, overrides = {}) {
  return {
    id,
    deletionReasons: ["feedback.deletion_reason.bugs"],
    featuresUsed: ["feedback.feature.map_view"],
    satisfactionRating: 4,
    canContact: false,
    submittedAt: serverTimestamp(),
    ...overrides,
  };
}

/** A minimal location report that satisfies every rule. */
function validReport(id, overrides = {}) {
  return {
    id,
    locationName: "343 Sansome Street",
    locationAddressSnapshot: "343 Sansome St, San Francisco, CA",
    locationHoursSnapshot: "10am - 5pm",
    issues: { hoursIncorrect: true },
    deviceInfo: {
      platform: "iOS",
      osVersion: "18.0",
      appVersion: "2.3",
      deviceModel: "iPhone",
    },
    status: "pending",
    submittedAt: serverTimestamp(),
    reportType: "issue",
    ...overrides,
  };
}

/** A minimal place contribution that satisfies every rule (signed-in required). */
function validContribution(id, uid = "user-uid", overrides = {}) {
  return {
    id,
    locationName: "343 Sansome Street",
    locationAddressSnapshot: "343 Sansome St, San Francisco, CA",
    locationHoursSnapshot: "10am - 5pm",
    photoStoragePaths: [`contributionUploads/${uid}/${id}/0.jpg`],
    contributorUserId: uid,
    deviceInfo: {
      platform: "iOS",
      osVersion: "18.0",
      appVersion: "2.3",
      deviceModel: "iPhone",
    },
    status: "pending",
    submittedAt: serverTimestamp(),
    ...overrides,
  };
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: "sf-popos-rules-test",
    firestore: { rules: readFileSync("../firestore.rules", "utf8") },
  });
});

after(async () => {
  await testEnv?.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

describe("feedback", () => {
  it("accepts a well-formed create from a signed-out submitter", async () => {
    await assertSucceeds(
      setDoc(doc(guestDb(), "feedback/f1"), validFeedback("f1")),
    );
  });

  it("rejects a signed-out create that claims an account", async () => {
    await assertFails(
      setDoc(doc(guestDb(), "feedback/f1"), validFeedback("f1", { userId: "user-uid" })),
    );
    await assertFails(
      setDoc(doc(guestDb(), "feedback/f2"), validFeedback("f2", { email: "victim@example.com" })),
    );
  });

  it("accepts a well-formed create from a signed-in account", async () => {
    await assertSucceeds(
      setDoc(
        doc(userDb(), "feedback/f1"),
        validFeedback("f1", { userId: "user-uid", email: "person@example.com" }),
      ),
    );
  });

  it("accepts a create carrying every optional field the app can send", async () => {
    await assertSucceeds(
      setDoc(
        doc(userDb(), "feedback/f1"),
        validFeedback("f1", {
          userId: "user-uid",
          email: "Person@Example.com",
          deletionReasons: [
            "feedback.deletion_reason.bugs",
            "feedback.deletion_reason.other",
          ],
          featuresUsed: ["feedback.feature.map_view", "feedback.feature.favorites"],
          whatCouldBeBetter: "a".repeat(5000),
          featureToComeBack: "offline maps",
          satisfactionRating: 1,
          canContact: true,
          contactEmail: "someone.else@example.com",
        }),
      ),
    );
  });

  it("rejects an unexpected field", async () => {
    await assertFails(
      setDoc(doc(guestDb(), "feedback/f1"), validFeedback("f1", { payload: "x" })),
    );
  });

  it("rejects a missing required field", async () => {
    const data = validFeedback("f1");
    delete data.satisfactionRating;
    await assertFails(setDoc(doc(guestDb(), "feedback/f1"), data));
  });

  it("rejects an oversized free-text field", async () => {
    await assertFails(
      setDoc(
        doc(guestDb(), "feedback/f1"),
        validFeedback("f1", { whatCouldBeBetter: "a".repeat(5001) }),
      ),
    );
  });

  it("rejects a deletion reason outside the form's option set", async () => {
    await assertFails(
      setDoc(
        doc(guestDb(), "feedback/f1"),
        validFeedback("f1", { deletionReasons: ["https://spam.example.com"] }),
      ),
    );
  });

  it("accepts the device-clock timestamp the shipped 2.3 build writes", async () => {
    await assertSucceeds(
      setDoc(doc(guestDb(), "feedback/f1"), validFeedback("f1", { submittedAt: new Date() })),
    );
  });

  it("rejects a far-past or far-future submittedAt", async () => {
    await assertFails(
      setDoc(
        doc(guestDb(), "feedback/f1"),
        validFeedback("f1", { submittedAt: new Date("2020-01-01") }),
      ),
    );
    await assertFails(
      setDoc(
        doc(guestDb(), "feedback/f2"),
        validFeedback("f2", { submittedAt: new Date("2099-01-01") }),
      ),
    );
  });

  it("rejects a submittedAt that is not a timestamp", async () => {
    await assertFails(
      setDoc(doc(guestDb(), "feedback/f1"), validFeedback("f1", { submittedAt: "now" })),
    );
  });

  it("rejects an id that does not match the document path", async () => {
    await assertFails(
      setDoc(doc(guestDb(), "feedback/f1"), validFeedback("someone-elses-id")),
    );
  });

  it("rejects a userId belonging to someone else", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "feedback/f1"),
        validFeedback("f1", { userId: "another-uid" }),
      ),
    );
  });

  it("rejects an email that does not match the caller's token", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "feedback/f1"),
        validFeedback("f1", { email: "victim@example.com" }),
      ),
    );
  });

  it("rejects a rating outside 1-5", async () => {
    await assertFails(
      setDoc(doc(guestDb(), "feedback/f1"), validFeedback("f1", { satisfactionRating: 99 })),
    );
  });

  it("rejects reads from a signed-out caller and a signed-in non-admin", async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), "feedback/f1"), validFeedback("f1"));
    });
    await assertFails(getDoc(doc(guestDb(), "feedback/f1")));
    await assertFails(getDocs(collection(userDb(), "feedback")));
    await assertSucceeds(getDocs(collection(adminDb(), "feedback")));
  });

  it("rejects reads and updates from a non-admin", async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), "feedback/f1"), validFeedback("f1"));
    });
    await assertFails(updateDoc(doc(userDb(), "feedback/f1"), { canContact: true }));
    await assertSucceeds(updateDoc(doc(adminDb(), "feedback/f1"), { canContact: true }));
  });
});

// The exact payloads the already-shipped 2.3 build writes: a device-clock Timestamp rather than
// FieldValue.serverTimestamp(), and no client-side trimming of the free-text fields. These must
// keep working, or feedback and reporting break for every user until they update.
describe("shipped 2.3 build compatibility", () => {
  it("accepts the shipped feedback payload from a signed-out user", async () => {
    await assertSucceeds(
      setDoc(doc(guestDb(), "feedback/f1"), {
        id: "f1",
        deletionReasons: [
          "feedback.deletion_reason.not_used_enough",
          "feedback.deletion_reason.other",
        ],
        featuresUsed: ["feedback.feature.map_view", "feedback.feature.none"],
        whatCouldBeBetter: "Longer notes than the current build would trim.",
        featureToComeBack: "Offline maps",
        satisfactionRating: 3,
        canContact: true,
        contactEmail: "someone@example.com",
        submittedAt: new Date(),
      }),
    );
  });

  it("accepts the shipped report payload from a signed-out user", async () => {
    await assertSucceeds(
      setDoc(doc(guestDb(), "locationReports/r1"), {
        id: "r1",
        locationName: "343 Sansome Street",
        locationId: "0E9B1B4E-6C7E-4E6E-9C9C-2C3D4E5F6A7B",
        locationAddressSnapshot: "343 Sansome St, San Francisco, CA",
        locationHoursSnapshot: "10am - 5pm",
        issues: { closedDuringVisit: true, hoursIncorrect: false },
        notes: "Gate was locked at noon.",
        deviceInfo: {
          platform: "iOS",
          osVersion: "18.0",
          appVersion: "2.3",
          deviceModel: "iPhone",
        },
        status: "pending",
        submittedAt: new Date(),
        reportType: "issue",
      }),
    );
  });

  it("accepts the shipped confirmation payload", async () => {
    await assertSucceeds(
      setDoc(doc(guestDb(), "locationReports/r2"), {
        id: "r2",
        locationName: "343 Sansome Street",
        locationId: "0E9B1B4E-6C7E-4E6E-9C9C-2C3D4E5F6A7B",
        locationAddressSnapshot: "343 Sansome St, San Francisco, CA",
        locationHoursSnapshot: "10am - 5pm",
        issues: {},
        deviceInfo: {
          platform: "iOS",
          osVersion: "18.0",
          appVersion: "2.3",
          deviceModel: "iPhone",
        },
        status: "pending",
        submittedAt: new Date(),
        reportType: "confirmation",
        observedOpen: true,
      }),
    );
  });
});

describe("locationReports", () => {
  it("accepts a well-formed create from a signed-out submitter", async () => {
    await assertSucceeds(
      setDoc(doc(guestDb(), "locationReports/r1"), validReport("r1")),
    );
  });

  it("rejects a signed-out create that claims an account", async () => {
    await assertFails(
      setDoc(
        doc(guestDb(), "locationReports/r1"),
        validReport("r1", { reporterUserId: "user-uid" }),
      ),
    );
    await assertFails(
      setDoc(
        doc(guestDb(), "locationReports/r2"),
        validReport("r2", { reporterEmail: "victim@example.com" }),
      ),
    );
  });

  it("accepts a confirmation with no issues selected", async () => {
    await assertSucceeds(
      setDoc(
        doc(guestDb(), "locationReports/r1"),
        validReport("r1", { issues: {}, reportType: "confirmation", observedOpen: true }),
      ),
    );
  });

  it("accepts a create carrying every optional field the app can send", async () => {
    await assertSucceeds(
      setDoc(
        doc(userDb(), "locationReports/r1"),
        validReport("r1", {
          locationId: "0E9B1B4E-6C7E-4E6E-9C9C-2C3D4E5F6A7B",
          notes: "a".repeat(5000),
          reporterUserId: "user-uid",
          reporterEmail: "Person@Example.com",
          observedOpen: false,
          issues: { hoursIncorrect: true, addressIncorrect: false },
        }),
      ),
    );
  });

  it("rejects a create that pre-sets triage status", async () => {
    await assertFails(
      setDoc(doc(guestDb(), "locationReports/r1"), validReport("r1", { status: "resolved" })),
    );
  });

  it("rejects a create carrying resolvedBy", async () => {
    await assertFails(
      setDoc(
        doc(guestDb(), "locationReports/r1"),
        validReport("r1", { resolvedBy: "admin-uid" }),
      ),
    );
  });

  it("rejects a create carrying adminNotes", async () => {
    await assertFails(
      setDoc(
        doc(guestDb(), "locationReports/r1"),
        validReport("r1", { adminNotes: "already handled" }),
      ),
    );
  });

  it("rejects an unknown issue key", async () => {
    await assertFails(
      setDoc(
        doc(guestDb(), "locationReports/r1"),
        validReport("r1", { issues: { somethingElse: true } }),
      ),
    );
  });

  it("rejects an unknown report type", async () => {
    await assertFails(
      setDoc(doc(guestDb(), "locationReports/r1"), validReport("r1", { reportType: "spam" })),
    );
  });

  it("rejects oversized notes", async () => {
    await assertFails(
      setDoc(
        doc(guestDb(), "locationReports/r1"),
        validReport("r1", { notes: "a".repeat(5001) }),
      ),
    );
  });

  it("accepts the device-clock timestamp the shipped 2.3 build writes", async () => {
    await assertSucceeds(
      setDoc(doc(guestDb(), "locationReports/r1"), validReport("r1", { submittedAt: new Date() })),
    );
  });

  it("rejects a far-past or far-future submittedAt", async () => {
    await assertFails(
      setDoc(
        doc(guestDb(), "locationReports/r1"),
        validReport("r1", { submittedAt: new Date("2020-01-01") }),
      ),
    );
    await assertFails(
      setDoc(
        doc(guestDb(), "locationReports/r2"),
        validReport("r2", { submittedAt: new Date("2099-01-01") }),
      ),
    );
  });

  it("rejects a reporterUserId belonging to someone else", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "locationReports/r1"),
        validReport("r1", { reporterUserId: "another-uid" }),
      ),
    );
  });

  it("rejects a reporterEmail that does not match the caller's token", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "locationReports/r1"),
        validReport("r1", { reporterEmail: "victim@example.com" }),
      ),
    );
  });

  it("rejects unexpected device info keys", async () => {
    await assertFails(
      setDoc(
        doc(guestDb(), "locationReports/r1"),
        validReport("r1", {
          deviceInfo: { platform: "iOS", osVersion: "18.0", appVersion: "2.3", deviceModel: "iPhone", imei: "x" },
        }),
      ),
    );
  });

  it("rejects reads from a signed-out caller and a signed-in non-admin", async () => {
    await assertSucceeds(setDoc(doc(guestDb(), "locationReports/r1"), validReport("r1")));
    await assertFails(getDoc(doc(guestDb(), "locationReports/r1")));
    await assertFails(getDocs(collection(userDb(), "locationReports")));
    await assertSucceeds(getDocs(collection(adminDb(), "locationReports")));
  });

  it("lets only an admin triage a report", async () => {
    await assertSucceeds(setDoc(doc(guestDb(), "locationReports/r1"), validReport("r1")));
    await assertFails(updateDoc(doc(userDb(), "locationReports/r1"), { status: "resolved" }));
    await assertSucceeds(updateDoc(doc(adminDb(), "locationReports/r1"), { status: "resolved" }));
  });
});

describe("placeContributions", () => {
  it("rejects a signed-out create", async () => {
    await assertFails(
      setDoc(doc(guestDb(), "placeContributions/c1"), validContribution("c1")),
    );
  });

  it("accepts a well-formed create from a signed-in account", async () => {
    await assertSucceeds(
      setDoc(doc(userDb(), "placeContributions/c1"), validContribution("c1")),
    );
  });

  it("accepts optional hours, about, email, amenities, and multiple photo paths", async () => {
    await assertSucceeds(
      setDoc(
        doc(userDb(), "placeContributions/c1"),
        validContribution("c1", "user-uid", {
          locationId: "abc-123",
          suggestedHours: "Sun: Closed\nMon: 9AM-5PM\nTue: Closed\nWed: Closed\nThu: Closed\nFri: Closed\nSat: Closed",
          suggestedAmenities: ["seating", "wifi"],
          about: "Quiet plaza with seating",
          contributorEmail: "person@example.com",
          photoStoragePaths: [
            "contributionUploads/user-uid/c1/0.jpg",
            "contributionUploads/user-uid/c1/1.jpg",
          ],
        }),
      ),
    );
  });

  it("rejects unknown amenity keys", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "placeContributions/c1"),
        validContribution("c1", "user-uid", {
          suggestedAmenities: ["hotTub"],
        }),
      ),
    );
  });

  it("rejects a create that claims another user's uid", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "placeContributions/c1"),
        validContribution("c1", "other-uid"),
      ),
    );
  });

  it("rejects photo paths outside the caller's contribution folder", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "placeContributions/c1"),
        validContribution("c1", "user-uid", {
          photoStoragePaths: ["contributionUploads/other-uid/c1/0.jpg"],
        }),
      ),
    );
  });

  it("accepts an empty photo list when another contribution field is provided", async () => {
    await assertSucceeds(
      setDoc(
        doc(userDb(), "placeContributions/c1"),
        validContribution("c1", "user-uid", {
          photoStoragePaths: [],
          about: "Updated description of this POPOS.",
        }),
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(userDb(), "placeContributions/c2"),
        validContribution("c2", "user-uid", {
          photoStoragePaths: [],
          suggestedAmenities: ["wifi", "seating"],
        }),
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(userDb(), "placeContributions/c3"),
        validContribution("c3", "user-uid", {
          photoStoragePaths: [],
          suggestedHours: "Mon-Fri: 9am - 5pm",
        }),
      ),
    );
  });

  it("rejects a submission with no photos and no other changes", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "placeContributions/c1"),
        validContribution("c1", "user-uid", { photoStoragePaths: [] }),
      ),
    );
  });

  it("rejects a create with status other than pending", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "placeContributions/c1"),
        validContribution("c1", "user-uid", { status: "approved" }),
      ),
    );
  });

  it("rejects triage fields on create", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "placeContributions/c1"),
        validContribution("c1", "user-uid", { adminNotes: "nope" }),
      ),
    );
  });

  it("hides contributions from non-admins and lets an admin list them", async () => {
    await assertSucceeds(
      setDoc(doc(userDb(), "placeContributions/c1"), validContribution("c1")),
    );
    await assertFails(getDoc(doc(userDb(), "placeContributions/c1")));
    await assertFails(getDocs(collection(userDb(), "placeContributions")));
    await assertSucceeds(getDocs(collection(adminDb(), "placeContributions")));
  });

  it("lets only an admin triage a contribution", async () => {
    await assertSucceeds(
      setDoc(doc(userDb(), "placeContributions/c1"), validContribution("c1")),
    );
    await assertFails(
      updateDoc(doc(userDb(), "placeContributions/c1"), { status: "approved" }),
    );
    await assertSucceeds(
      updateDoc(doc(adminDb(), "placeContributions/c1"), { status: "approved" }),
    );
  });
});

describe("user notifications", () => {
  function validNotification(id, overrides = {}) {
    return {
      id,
      type: "contributionApproved",
      title: "Photos approved",
      body: "Your photos for 343 Sansome Street were approved.",
      contributionId: "c1",
      locationName: "343 Sansome Street",
      createdAt: serverTimestamp(),
      read: false,
      ...overrides,
    };
  }

  it("lets an admin create a notification for a user", async () => {
    await assertSucceeds(
      setDoc(
        doc(adminDb(), "users/user-uid/notifications/n1"),
        validNotification("n1"),
      ),
    );
  });

  it("rejects a non-admin create", async () => {
    await assertFails(
      setDoc(
        doc(userDb(), "users/user-uid/notifications/n1"),
        validNotification("n1"),
      ),
    );
  });

  it("lets the owner read and mark read", async () => {
    await assertSucceeds(
      setDoc(
        doc(adminDb(), "users/user-uid/notifications/n1"),
        validNotification("n1"),
      ),
    );
    await assertSucceeds(getDoc(doc(userDb(), "users/user-uid/notifications/n1")));
    await assertSucceeds(
      updateDoc(doc(userDb(), "users/user-uid/notifications/n1"), { read: true }),
    );
  });

  it("rejects another user reading someone else's notifications", async () => {
    await assertSucceeds(
      setDoc(
        doc(adminDb(), "users/user-uid/notifications/n1"),
        validNotification("n1"),
      ),
    );
    await assertFails(
      getDoc(doc(userDb("other-uid", "other@example.com"), "users/user-uid/notifications/n1")),
    );
  });

  it("rejects an owner updating fields other than read", async () => {
    await assertSucceeds(
      setDoc(
        doc(adminDb(), "users/user-uid/notifications/n1"),
        validNotification("n1"),
      ),
    );
    await assertFails(
      updateDoc(doc(userDb(), "users/user-uid/notifications/n1"), {
        title: "hacked",
      }),
    );
  });
});
