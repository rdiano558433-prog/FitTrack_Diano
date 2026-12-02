const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getMessaging } = require("firebase-admin/messaging");
const { FieldValue, getFirestore } = require("firebase-admin/firestore");
const { HttpsError, onCall } = require("firebase-functions/v2/https");

initializeApp();

const db = getFirestore();

exports.createStaffAccount = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in as an owner first.");
    }

    const requester = await db.collection("users").doc(request.auth.uid).get();
    if (requester.data()?.role !== "owner") {
      throw new HttpsError(
        "permission-denied",
        "Only owners can create staff accounts.",
      );
    }

    const data = request.data ?? {};
    const role = data.role;
    const fullName = typeof data.fullName === "string" ? data.fullName.trim() : "";
    const email = typeof data.email === "string" ? data.email.trim().toLowerCase() : "";
    const phone = typeof data.phone === "string" ? data.phone.trim() : "";
    const password = typeof data.password === "string" ? data.password : "";

    if (!["coach", "staff", "owner"].includes(role)) {
      throw new HttpsError("invalid-argument", "Choose a valid account role.");
    }
    if (fullName.length < 3 || fullName.length > 100) {
      throw new HttpsError("invalid-argument", "Enter a valid full name.");
    }
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      throw new HttpsError("invalid-argument", "Enter a valid email address.");
    }
    if (password.length < 8 || password.length > 128) {
      throw new HttpsError(
        "invalid-argument",
        "The temporary password must be between 8 and 128 characters.",
      );
    }
    if (phone.length > 30) {
      throw new HttpsError("invalid-argument", "Enter a valid phone number.");
    }
    if (data.photoUrl != null && typeof data.photoUrl !== "string") {
      throw new HttpsError("invalid-argument", "The photo URL is invalid.");
    }

    let coachData;
    if (role === "coach") {
      const specialization =
        typeof data.specialization === "string" ? data.specialization.trim() : "";
      const bio = typeof data.bio === "string" ? data.bio.trim() : "";
      const experienceYears = data.experienceYears;
      const sessionPrice = data.sessionPrice;
      if (
        !specialization ||
        specialization.length > 120 ||
        !Number.isInteger(experienceYears) ||
        experienceYears < 0 ||
        experienceYears > 70 ||
        typeof sessionPrice !== "number" ||
        !Number.isFinite(sessionPrice) ||
        sessionPrice <= 0 ||
        bio.length > 2000
      ) {
        throw new HttpsError(
          "invalid-argument",
          "Enter valid coach profile details.",
        );
      }

      coachData = {
        fullName,
        email,
        phone,
        specialization,
        bio,
        experienceYears,
        sessionPrice,
        photoUrl: typeof data.photoUrl === "string" ? data.photoUrl : null,
        serviceIds: [],
        availability: {},
        active: true,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      };
    }

    let user;
    try {
      user = await getAuth().createUser({
        email,
        password,
        displayName: fullName,
      });

      const profile = {
        uid: user.uid,
        fullName,
        email,
        phone,
        role,
        active: true,
        photoUrl: typeof data.photoUrl === "string" ? data.photoUrl : null,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      };
      const batch = db.batch();
      batch.set(db.collection("users").doc(user.uid), profile);
      if (coachData) {
        batch.set(db.collection("coaches").doc(user.uid), coachData);
      }
      await batch.commit();

      return { uid: user.uid };
    } catch (error) {
      if (user) {
        try {
          await getAuth().deleteUser(user.uid);
        } catch (cleanupError) {
          console.error("Failed to roll back staff Auth user", cleanupError);
        }
      }

      if (error.code === "auth/email-already-exists") {
        throw new HttpsError(
          "already-exists",
          "An account already exists for this email.",
        );
      }
      if (error.code === "auth/invalid-email") {
        throw new HttpsError("invalid-argument", "Enter a valid email address.");
      }
      if (error.code === "auth/weak-password") {
        throw new HttpsError("invalid-argument", "The password is too weak.");
      }
      if (error.code === "auth/operation-not-allowed") {
        throw new HttpsError(
          "failed-precondition",
          "Enable email and password sign-in in Firebase Authentication.",
        );
      }
      if (error instanceof HttpsError) throw error;

      console.error("Failed to create staff account", error);
      throw new HttpsError("internal", "Could not create the account.");
    }
  },
);

exports.broadcastNotification = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in as an owner first.");
    }

    const requester = await db.collection("users").doc(request.auth.uid).get();
    if (requester.data()?.role !== "owner") {
      throw new HttpsError(
        "permission-denied",
        "Only owners can send announcements.",
      );
    }

    const data = request.data ?? {};
    const title = typeof data.title === "string" ? data.title.trim() : "";
    const body = typeof data.body === "string" ? data.body.trim() : "";
    if (!title || title.length > 120 || !body || body.length > 2000) {
      throw new HttpsError(
        "invalid-argument",
        "Enter a title (up to 120 characters) and message (up to 2,000 characters).",
      );
    }

    const users = await db.collection("users").where("role", "==", "member").get();
    const recipients = users.docs.filter((doc) => doc.data().active !== false);
    for (let offset = 0; offset < recipients.length; offset += 450) {
      const batch = db.batch();
      for (const recipient of recipients.slice(offset, offset + 450)) {
        batch.set(db.collection("notifications").doc(), {
          userId: recipient.id,
          title,
          body,
          type: "announcement",
          read: false,
          createdAt: FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }

    const tokens = [
      ...new Set(
        recipients.flatMap((recipient) => {
          const value = recipient.data().fcmTokens;
          return Array.isArray(value)
            ? value.filter((token) => typeof token === "string" && token)
            : [];
        }),
      ),
    ];
    let pushSent = 0;
    let pushFailed = 0;
    for (let offset = 0; offset < tokens.length; offset += 500) {
      const chunk = tokens.slice(offset, offset + 500);
      try {
        const result = await getMessaging().sendEachForMulticast({
          tokens: chunk,
          notification: { title, body },
          data: { type: "announcement" },
        });
        pushSent += result.successCount;
        pushFailed += result.failureCount;
        if (result.failureCount) {
          console.error(
            "Some announcement pushes failed",
            result.responses
              .filter((response) => !response.success)
              .map((response) => response.error?.code),
          );
        }
      } catch (error) {
        pushFailed += chunk.length;
        console.error("Announcement push batch failed", error);
      }
    }

    return { sent: recipients.length, pushSent, pushFailed };
  },
);
