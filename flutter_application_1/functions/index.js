const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getMessaging } = require("firebase-admin/messaging");
const {
  FieldValue,
  Timestamp,
  getFirestore,
} = require("firebase-admin/firestore");
const { HttpsError, onCall } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");

initializeApp();

const db = getFirestore();
const REGION = "asia-southeast1";
const HOLD_MINUTES = 30;
const CANCEL_CUTOFF_HOURS = 2;

function manilaNow(date = new Date()) {
  return new Date(date.getTime() + 8 * 60 * 60 * 1000);
}

function manilaDateKey(date = new Date()) {
  return manilaNow(date).toISOString().slice(0, 10);
}

function manilaDateTime(dateStr, hour) {
  const [y, m, d] = dateStr.split("-").map(Number);
  return new Date(Date.UTC(y, m - 1, d, hour - 8, 0, 0));
}

function formatHour(hour) {
  return `${String(hour).padStart(2, "0")}:00`;
}

async function requireAuth(request) {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Please sign in first.");
  }
  const userSnap = await db.collection("users").doc(request.auth.uid).get();
  if (!userSnap.exists) {
    throw new HttpsError("not-found", "User profile not found.");
  }
  const user = userSnap.data();
  if (user.active === false) {
    throw new HttpsError("permission-denied", "Your account is deactivated.");
  }
  return { uid: request.auth.uid, ref: userSnap.ref, data: user };
}

async function requireRole(request, roles) {
  const caller = await requireAuth(request);
  if (!roles.includes(caller.data.role)) {
    throw new HttpsError("permission-denied", "Insufficient permissions.");
  }
  return caller;
}

async function sendUserNotification({ userId, title, body, type }) {
  await db.collection("notifications").add({
    userId,
    title,
    body,
    type,
    read: false,
    createdAt: FieldValue.serverTimestamp(),
  });
  const userSnap = await db.collection("users").doc(userId).get();
  const rawTokens = userSnap.data()?.fcmTokens;
  const tokens = Array.isArray(rawTokens)
    ? [...new Set(rawTokens.filter((t) => typeof t === "string" && t))]
    : [];
  if (!tokens.length) return;
  try {
    await getMessaging().sendEachForMulticast({
      tokens: tokens.slice(0, 500),
      notification: { title, body },
      data: { type },
    });
  } catch (err) {
    console.error("Push notification error:", err);
  }
}

function computePromoDiscount(promo, subtotal, type) {
  if (!promo || promo.active === false) {
    throw new HttpsError("not-found", "Promo code is invalid or inactive.");
  }
  if (promo.expiresAt && promo.expiresAt.toDate() < new Date()) {
    throw new HttpsError("failed-precondition", "This promo code has expired.");
  }
  if (promo.usageLimit > 0 && (promo.usedCount ?? 0) >= promo.usageLimit) {
    throw new HttpsError(
      "failed-precondition",
      "This promo code has reached its usage limit.",
    );
  }
  if (promo.appliesTo !== "all" && promo.appliesTo !== type) {
    throw new HttpsError(
      "invalid-argument",
      "This promo code does not apply to this item.",
    );
  }
  const raw =
    promo.discountType === "percent"
      ? subtotal * ((promo.discountValue ?? 0) / 100)
      : (promo.discountValue ?? 0);
  const discount = Math.round(Math.min(subtotal, Math.max(0, raw)) * 100) / 100;
  return discount;
}

async function finalizePaidPayment(paymentRef, paidMethod) {
  let notifyPayload = null;

  await db.runTransaction(async (tx) => {
    const paySnap = await tx.get(paymentRef);
    if (!paySnap.exists) {
      throw new HttpsError("not-found", "Payment record not found.");
    }
    const pay = paySnap.data();
    if (pay.status === "paid") return;

    const userRef = db.collection("users").doc(pay.userId);
    const userSnap = await tx.get(userRef);
    if (!userSnap.exists) {
      throw new HttpsError("not-found", "Member account not found.");
    }
    const user = userSnap.data();
    const now = new Date();
    const payUpdate = {
      status: "paid",
      paidMethod: paidMethod || pay.method,
      paidAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    };

    let promoRef = null;
    let promoSnap = null;
    if (pay.promoCode) {
      promoRef = db.collection("promotions").doc(pay.promoCode);
      promoSnap = await tx.get(promoRef);
    }

    let planSnap = null;
    let bookingRef = null;
    let bookingSnap = null;
    if (pay.type === "membership") {
      planSnap = await tx.get(
        db.collection("membership_plans").doc(pay.referenceId),
      );
      if (!planSnap.exists) {
        throw new HttpsError("not-found", "Membership plan not found.");
      }
    } else if (
      pay.type === "service_booking" ||
      pay.type === "personal_training"
    ) {
      const col =
        pay.type === "personal_training"
          ? "personal_training_bookings"
          : "bookings";
      bookingRef = db.collection(col).doc(pay.referenceId);
      bookingSnap = await tx.get(bookingRef);
    }

    if (promoSnap && promoSnap.exists) {
      tx.update(promoRef, {
        usedCount: FieldValue.increment(1),
        updatedAt: FieldValue.serverTimestamp(),
      });
    }

    if (pay.type === "membership") {
      const plan = planSnap.data();
      const existingEnd = user.membershipEnd?.toDate();
      const base =
        user.membershipStatus === "active" && existingEnd && existingEnd > now
          ? existingEnd
          : now;
      const start = base;
      const end = new Date(
        base.getTime() + (plan.durationDays ?? 30) * 24 * 60 * 60 * 1000,
      );

      const memRef = db.collection("memberships").doc();
      const membershipCode = `MEM-${memRef.id.slice(0, 8).toUpperCase()}`;

      tx.set(memRef, {
        membershipCode,
        userId: pay.userId,
        memberName: user.fullName ?? "",
        planId: planSnap.id,
        planName: plan.name ?? pay.description,
        startDate: Timestamp.fromDate(start),
        endDate: Timestamp.fromDate(end),
        amount: pay.amount,
        status: "active",
        paymentId: paymentRef.id,
        createdAt: FieldValue.serverTimestamp(),
      });

      tx.update(userRef, {
        membershipStatus: "active",
        membershipPlanId: planSnap.id,
        membershipPlanName: plan.name ?? pay.description,
        membershipCode,
        currentMembershipId: memRef.id,
        membershipStart: Timestamp.fromDate(start),
        membershipEnd: Timestamp.fromDate(end),
        updatedAt: FieldValue.serverTimestamp(),
      });

      payUpdate.membershipId = memRef.id;
      payUpdate.membershipStart = Timestamp.fromDate(start);
      payUpdate.membershipEnd = Timestamp.fromDate(end);

      notifyPayload = {
        userId: pay.userId,
        title: "Membership Activated",
        body: `Your ${plan.name ?? "gym"} membership is active until ${end.toDateString()}.`,
        type: "membership",
      };
    } else if (
      pay.type === "service_booking" ||
      pay.type === "personal_training"
    ) {
      if (bookingSnap && bookingSnap.exists) {
        tx.update(bookingRef, {
          status: "confirmed",
          paymentId: paymentRef.id,
          updatedAt: FieldValue.serverTimestamp(),
        });
      }
      notifyPayload = {
        userId: pay.userId,
        title: "Booking Confirmed",
        body: `Payment received for ${pay.description}. Your slot is confirmed.`,
        type: "payment",
      };
    }

    tx.update(paymentRef, payUpdate);
  });

  if (notifyPayload) {
    await sendUserNotification(notifyPayload);
  }
}

exports.validatePromo = onCall({ region: REGION }, async (request) => {
  await requireAuth(request);
  const code = String(request.data?.code ?? "")
    .trim()
    .toUpperCase();
  const subtotal = Number(request.data?.subtotal ?? 0);
  const type = String(request.data?.type ?? "all");

  if (!code || !Number.isFinite(subtotal) || subtotal < 0) {
    throw new HttpsError("invalid-argument", "Invalid promo check request.");
  }

  const snap = await db.collection("promotions").doc(code).get();
  if (!snap.exists) {
    throw new HttpsError("not-found", `Promo code "${code}" not found.`);
  }
  const discount = computePromoDiscount(snap.data(), subtotal, type);
  return {
    code,
    discount,
    total: Math.round(Math.max(0, subtotal - discount) * 100) / 100,
  };
});

exports.createCheckout = onCall({ region: REGION }, async (request) => {
  const caller = await requireAuth(request);
  const type = String(request.data?.type ?? "");
  const referenceId = String(request.data?.referenceId ?? "").trim();
  const method = String(request.data?.method ?? "gcash");
  const promoCode = request.data?.promoCode
    ? String(request.data.promoCode).trim().toUpperCase()
    : null;

  if (
    !["membership", "service_booking", "personal_training"].includes(type) ||
    !referenceId
  ) {
    throw new HttpsError("invalid-argument", "Invalid checkout item.");
  }

  let subtotal = 0;
  let description = "";

  if (type === "membership") {
    const planSnap = await db
      .collection("membership_plans")
      .doc(referenceId)
      .get();
    if (!planSnap.exists || planSnap.data()?.active === false) {
      throw new HttpsError("not-found", "Membership plan is unavailable.");
    }
    subtotal = Number(planSnap.data().price ?? 0);
    description = planSnap.data().name ?? "Membership Plan";
  } else {
    const col =
      type === "personal_training" ? "personal_training_bookings" : "bookings";
    const bookingSnap = await db.collection(col).doc(referenceId).get();
    if (!bookingSnap.exists) {
      throw new HttpsError("not-found", "Booking not found.");
    }
    const booking = bookingSnap.data();
    if (booking.userId !== caller.uid) {
      throw new HttpsError("permission-denied", "Not your booking.");
    }
    if (booking.status !== "pending_payment") {
      throw new HttpsError(
        "failed-precondition",
        "This booking does not require payment.",
      );
    }
    subtotal = Number(booking.price ?? 0);
    description =
      type === "personal_training"
        ? `Personal Training • ${booking.trainingType ?? ""}`
        : booking.serviceName ?? "Gym Session";
  }

  let discount = 0;
  if (promoCode) {
    const promoSnap = await db.collection("promotions").doc(promoCode).get();
    if (!promoSnap.exists) {
      throw new HttpsError("not-found", `Promo code "${promoCode}" not found.`);
    }
    discount = computePromoDiscount(promoSnap.data(), subtotal, type);
  }

  const amount = Math.round(Math.max(0, subtotal - discount) * 100) / 100;
  const payRef = db.collection("payments").doc();
  const receiptNo = `FT-${Date.now().toString().slice(-6)}`;

  const paymongoKey = process.env.PAYMONGO_SECRET_KEY;
  if (paymongoKey && amount > 0) {
    const methodMap = {
      gcash: ["gcash"],
      paymaya: ["paymaya"],
      card: ["card"],
      bank: ["dob", "dob_ubp"],
      qrph: ["qrph"],
    };
    const authHeader = Buffer.from(`${paymongoKey}:`).toString("base64");
    const response = await fetch(
      "https://api.paymongo.com/v1/checkout_sessions",
      {
        method: "POST",
        headers: {
          Authorization: `Basic ${authHeader}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          data: {
            attributes: {
              billing: {
                name: caller.data.fullName ?? "FitTrack Member",
                email: caller.data.email ?? "",
                phone: caller.data.phone ?? "",
              },
              line_items: [
                {
                  currency: "PHP",
                  amount: Math.round(amount * 100),
                  name: description,
                  quantity: 1,
                },
              ],
              payment_method_types: methodMap[method] ?? ["gcash", "card"],
              description: `FitTrack ${description}`,
              reference_number: payRef.id,
            },
          },
        }),
      },
    );
    const json = await response.json();
    if (!response.ok) {
      throw new HttpsError(
        "internal",
        json?.errors?.[0]?.detail ?? "Failed to create PayMongo checkout.",
      );
    }
    const checkoutUrl = json.data.attributes.checkout_url;
    await payRef.set({
      userId: caller.uid,
      memberName: caller.data.fullName ?? "",
      type,
      referenceId,
      description,
      subtotal,
      discount,
      amount,
      promoCode,
      method,
      status: "pending",
      mode: paymongoKey.startsWith("sk_live_") ? "live" : "test",
      receiptNo,
      paymongoSessionId: json.data.id,
      checkoutUrl,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return { paymentId: payRef.id, status: "pending", checkoutUrl };
  }

  // Test-mode / zero-amount checkout (persists payment and activates immediately)
  await payRef.set({
    userId: caller.uid,
    memberName: caller.data.fullName ?? "",
    type,
    referenceId,
    description,
    subtotal,
    discount,
    amount,
    promoCode,
    method,
    status: "pending",
    mode: "test",
    receiptNo,
    checkoutUrl: null,
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  await finalizePaidPayment(payRef, method);
  return { paymentId: payRef.id, status: "paid", checkoutUrl: null };
});

exports.verifyPayment = onCall({ region: REGION }, async (request) => {
  const caller = await requireAuth(request);
  const paymentId = String(request.data?.paymentId ?? "").trim();
  if (!paymentId) {
    throw new HttpsError("invalid-argument", "Missing paymentId.");
  }
  const payRef = db.collection("payments").doc(paymentId);
  const snap = await payRef.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Payment not found.");
  }
  const pay = snap.data();
  if (pay.userId !== caller.uid && caller.data.role !== "owner") {
    throw new HttpsError("permission-denied", "Access denied.");
  }
  if (pay.status === "paid") {
    return { status: "paid" };
  }

  const paymongoKey = process.env.PAYMONGO_SECRET_KEY;
  if (paymongoKey && pay.paymongoSessionId) {
    const authHeader = Buffer.from(`${paymongoKey}:`).toString("base64");
    const response = await fetch(
      `https://api.paymongo.com/v1/checkout_sessions/${pay.paymongoSessionId}`,
      { headers: { Authorization: `Basic ${authHeader}` } },
    );
    if (response.ok) {
      const json = await response.json();
      const attrs = json?.data?.attributes ?? {};
      const payments = attrs.payments ?? [];
      const paidEntry = payments.find(
        (p) => p?.attributes?.status === "paid",
      );
      if (paidEntry || attrs.payment_intent?.attributes?.status === "succeeded") {
        const paidMethod =
          paidEntry?.attributes?.source?.type ?? pay.method;
        await finalizePaidPayment(payRef, paidMethod);
        return { status: "paid" };
      }
    }
  }
  return { status: pay.status };
});

exports.cancelPayment = onCall({ region: REGION }, async (request) => {
  const caller = await requireAuth(request);
  const paymentId = String(request.data?.paymentId ?? "").trim();
  if (!paymentId) {
    throw new HttpsError("invalid-argument", "Missing paymentId.");
  }
  const payRef = db.collection("payments").doc(paymentId);
  const snap = await payRef.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Payment not found.");
  }
  const pay = snap.data();
  if (pay.userId !== caller.uid && caller.data.role !== "owner") {
    throw new HttpsError("permission-denied", "Access denied.");
  }
  if (pay.status !== "pending") {
    throw new HttpsError(
      "failed-precondition",
      "Only pending payments can be cancelled.",
    );
  }
  await payRef.update({
    status: "cancelled",
    updatedAt: FieldValue.serverTimestamp(),
  });
  return { status: "cancelled" };
});

exports.bookSession = onCall({ region: REGION }, async (request) => {
  const caller = await requireRole(request, ["member"]);
  const scheduleId = String(request.data?.scheduleId ?? "").trim();
  const joinWaitlist = Boolean(request.data?.joinWaitlist);
  if (!scheduleId) {
    throw new HttpsError("invalid-argument", "Missing scheduleId.");
  }

  const now = new Date();
  let result = null;

  await db.runTransaction(async (tx) => {
    const userSnap = await tx.get(caller.ref);
    const user = userSnap.data();
    const memEnd = user.membershipEnd?.toDate();
    if (
      user.membershipStatus !== "active" ||
      (memEnd && memEnd < now)
    ) {
      throw new HttpsError(
        "failed-precondition",
        "An active membership is required to book classes.",
      );
    }

    const schedRef = db.collection("schedules").doc(scheduleId);
    const schedSnap = await tx.get(schedRef);
    if (!schedSnap.exists) {
      throw new HttpsError("not-found", "Class schedule not found.");
    }
    const sched = schedSnap.data();
    if (sched.status === "cancelled") {
      throw new HttpsError("failed-precondition", "This session was cancelled.");
    }
    if (sched.startAt && sched.startAt.toDate() <= now) {
      throw new HttpsError(
        "failed-precondition",
        "This session has already started.",
      );
    }

    const dupSnap = await tx.get(
      db
        .collection("bookings")
        .where("scheduleId", "==", scheduleId)
        .where("userId", "==", caller.uid),
    );
    const hasActive = dupSnap.docs.some((d) =>
      ["confirmed", "pending_payment", "waitlisted"].includes(d.data().status),
    );
    if (hasActive) {
      throw new HttpsError(
        "already-exists",
        "You already have a booking or waitlist entry for this session.",
      );
    }

    const bookedCount = Number(sched.bookedCount ?? 0);
    const capacity = Number(sched.capacity ?? 0);
    const price = Number(sched.price ?? 0);
    const bookingRef = db.collection("bookings").doc();

    let status;
    if (joinWaitlist) {
      if (bookedCount < capacity) {
        throw new HttpsError(
          "failed-precondition",
          "Slots are available—book directly instead of joining the waitlist.",
        );
      }
      status = "waitlisted";
      tx.update(schedRef, {
        waitlistCount: FieldValue.increment(1),
        updatedAt: FieldValue.serverTimestamp(),
      });
    } else {
      if (bookedCount >= capacity) {
        throw new HttpsError(
          "resource-exhausted",
          "This class is full. You can join the waitlist instead.",
        );
      }
      status = price > 0 ? "pending_payment" : "confirmed";
      tx.update(schedRef, {
        bookedCount: FieldValue.increment(1),
        updatedAt: FieldValue.serverTimestamp(),
      });
    }

    const holdExpiresAt =
      status === "pending_payment"
        ? Timestamp.fromDate(new Date(now.getTime() + HOLD_MINUTES * 60 * 1000))
        : null;

    tx.set(bookingRef, {
      userId: caller.uid,
      memberName: user.fullName ?? "",
      memberId: user.memberId ?? "",
      scheduleId,
      serviceId: sched.serviceId ?? "",
      serviceName: sched.serviceName ?? "",
      coachId: sched.coachId ?? "",
      coachName: sched.coachName ?? "",
      date: sched.date ?? "",
      startTime: sched.startTime ?? "",
      endTime: sched.endTime ?? "",
      startAt: sched.startAt ?? null,
      endAt: sched.endAt ?? null,
      price,
      status,
      holdExpiresAt,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });

    result = { bookingId: bookingRef.id, status, price, title: sched.serviceName };
  });

  if (result.status === "confirmed" || result.status === "waitlisted") {
    await sendUserNotification({
      userId: caller.uid,
      title:
        result.status === "waitlisted"
          ? "Added to Waitlist"
          : "Class Booking Confirmed",
      body:
        result.status === "waitlisted"
          ? `You are on the waitlist for ${result.title}.`
          : `Your slot for ${result.title} is confirmed.`,
      type: result.status === "waitlisted" ? "waitlist" : "booking",
    });
  }

  return {
    bookingId: result.bookingId,
    status: result.status,
    price: result.price,
  };
});

exports.bookTrainer = onCall({ region: REGION }, async (request) => {
  const caller = await requireRole(request, ["member"]);
  const coachId = String(request.data?.coachId ?? "").trim();
  const date = String(request.data?.date ?? "").trim();
  const hour = Number(request.data?.hour);
  const trainingType = String(request.data?.trainingType ?? "General Fitness").trim();
  const notes = String(request.data?.notes ?? "").trim();

  if (
    !coachId ||
    !/^\d{4}-\d{2}-\d{2}$/.test(date) ||
    !Number.isInteger(hour) ||
    hour < 0 ||
    hour > 23
  ) {
    throw new HttpsError("invalid-argument", "Select a valid coach, date, and hour.");
  }

  const startAtDate = manilaDateTime(date, hour);
  const endAtDate = manilaDateTime(date, hour + 1);
  if (startAtDate <= new Date()) {
    throw new HttpsError("failed-precondition", "Cannot book a past time slot.");
  }

  const slotId = `${coachId}_${date}_${hour}`;
  let result = null;

  await db.runTransaction(async (tx) => {
    const coachRef = db.collection("coaches").doc(coachId);
    const coachSnap = await tx.get(coachRef);
    if (!coachSnap.exists || coachSnap.data()?.active === false) {
      throw new HttpsError("not-found", "Trainer is unavailable.");
    }
    const coach = coachSnap.data();
    const weekday = String(new Date(`${date}T00:00:00Z`).getUTCDay());
    const allowedHours = coach.availability?.[weekday] ?? [];
    if (!allowedHours.includes(hour)) {
      throw new HttpsError(
        "failed-precondition",
        "Trainer is not available at that hour.",
      );
    }

    const slotRef = db.collection("pt_slots").doc(slotId);
    const slotSnap = await tx.get(slotRef);
    if (slotSnap.exists && slotSnap.data()?.active === true) {
      throw new HttpsError(
        "already-exists",
        "That time slot has already been booked.",
      );
    }

    const price = Number(coach.sessionPrice ?? 0);
    const status = price > 0 ? "pending_payment" : "confirmed";
    const bookingRef = db.collection("personal_training_bookings").doc();
    const holdExpiresAt =
      status === "pending_payment"
        ? Timestamp.fromDate(new Date(Date.now() + HOLD_MINUTES * 60 * 1000))
        : null;

    tx.set(slotRef, {
      coachId,
      date,
      hour,
      active: true,
      bookingId: bookingRef.id,
      userId: caller.uid,
      updatedAt: FieldValue.serverTimestamp(),
    });

    tx.set(bookingRef, {
      userId: caller.uid,
      memberName: caller.data.fullName ?? "",
      memberId: caller.data.memberId ?? "",
      coachId,
      coachName: coach.fullName ?? "",
      date,
      hour,
      startTime: formatHour(hour),
      endTime: formatHour(hour + 1),
      startAt: Timestamp.fromDate(startAtDate),
      endAt: Timestamp.fromDate(endAtDate),
      trainingType,
      notes,
      price,
      status,
      holdExpiresAt,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });

    result = { bookingId: bookingRef.id, status, price };
  });

  return result;
});

exports.cancelBooking = onCall({ region: REGION }, async (request) => {
  const caller = await requireAuth(request);
  const bookingId = String(request.data?.bookingId ?? "").trim();
  const kind = String(request.data?.kind ?? "session");
  const reason = request.data?.reason ? String(request.data.reason).trim() : null;

  if (!bookingId || !["session", "pt"].includes(kind)) {
    throw new HttpsError("invalid-argument", "Invalid booking reference.");
  }

  const col =
    kind === "pt" ? "personal_training_bookings" : "bookings";
  const bookingRef = db.collection(col).doc(bookingId);
  let promotedUser = null;

  await db.runTransaction(async (tx) => {
    const snap = await tx.get(bookingRef);
    if (!snap.exists) {
      throw new HttpsError("not-found", "Booking not found.");
    }
    const b = snap.data();
    const isAdminOrStaff = ["owner", "staff"].includes(caller.data.role);
    if (b.userId !== caller.uid && !isAdminOrStaff) {
      throw new HttpsError("permission-denied", "Cannot cancel another member's booking.");
    }
    if (!["confirmed", "pending_payment", "waitlisted"].includes(b.status)) {
      throw new HttpsError("failed-precondition", "Booking is already closed.");
    }

    if (
      !isAdminOrStaff &&
      b.status === "confirmed" &&
      b.startAt &&
      b.startAt.toDate().getTime() - Date.now() <
        CANCEL_CUTOFF_HOURS * 60 * 60 * 1000
    ) {
      throw new HttpsError(
        "failed-precondition",
        `Confirmed bookings must be cancelled at least ${CANCEL_CUTOFF_HOURS} hours before start time.`,
      );
    }

    let waitSnap = null;
    if (kind === "session" && b.scheduleId && b.status !== "waitlisted") {
      waitSnap = await tx.get(
        db
          .collection("bookings")
          .where("scheduleId", "==", b.scheduleId)
          .where("status", "==", "waitlisted"),
      );
    }

    const wasPaid = b.status === "confirmed" && Number(b.price ?? 0) > 0;
    tx.update(bookingRef, {
      status: "cancelled",
      cancelReason: reason,
      refundStatus: wasPaid ? "pending_refund" : null,
      updatedAt: FieldValue.serverTimestamp(),
    });

    if (kind === "pt" && b.coachId && b.date != null && b.hour != null) {
      const slotRef = db
        .collection("pt_slots")
        .doc(`${b.coachId}_${b.date}_${b.hour}`);
      tx.set(
        slotRef,
        { active: false, updatedAt: FieldValue.serverTimestamp() },
        { merge: true },
      );
      return;
    }

    if (kind === "session" && b.scheduleId) {
      const schedRef = db.collection("schedules").doc(b.scheduleId);
      if (b.status === "waitlisted") {
        tx.update(schedRef, {
          waitlistCount: FieldValue.increment(-1),
          updatedAt: FieldValue.serverTimestamp(),
        });
      } else {
        const waitDocs = [...(waitSnap?.docs ?? [])].sort((a, c) => {
          const aTime = a.data().createdAt?.toMillis?.() ?? 0;
          const cTime = c.data().createdAt?.toMillis?.() ?? 0;
          return aTime - cTime;
        });

        if (waitDocs.length > 0) {
          const first = waitDocs[0];
          const wData = first.data();
          const newStatus =
            Number(wData.price ?? 0) > 0 ? "pending_payment" : "confirmed";
          tx.update(first.ref, {
            status: newStatus,
            holdExpiresAt:
              newStatus === "pending_payment"
                ? Timestamp.fromDate(
                    new Date(Date.now() + HOLD_MINUTES * 60 * 1000),
                  )
                : null,
            updatedAt: FieldValue.serverTimestamp(),
          });
          tx.update(schedRef, {
            waitlistCount: FieldValue.increment(-1),
            updatedAt: FieldValue.serverTimestamp(),
          });
          promotedUser = {
            userId: wData.userId,
            serviceName: wData.serviceName ?? "class",
            newStatus,
          };
        } else {
          tx.update(schedRef, {
            bookedCount: FieldValue.increment(-1),
            updatedAt: FieldValue.serverTimestamp(),
          });
        }
      }
    }
  });

  if (promotedUser) {
    await sendUserNotification({
      userId: promotedUser.userId,
      title: "Waitlist Spot Opened!",
      body:
        promotedUser.newStatus === "pending_payment"
          ? `A spot opened in ${promotedUser.serviceName}. Pay within ${HOLD_MINUTES} minutes to confirm.`
          : `A spot opened in ${promotedUser.serviceName} and your booking is now confirmed.`,
      type: "waitlist",
    });
  }

  return { status: "cancelled" };
});

exports.updateSessionStatus = onCall({ region: REGION }, async (request) => {
  const caller = await requireRole(request, ["coach", "staff", "owner"]);
  const bookingId = String(request.data?.bookingId ?? "").trim();
  const kind = String(request.data?.kind ?? "session");
  const status = String(request.data?.status ?? "");

  if (
    !bookingId ||
    !["session", "pt"].includes(kind) ||
    !["confirmed", "completed", "no_show"].includes(status)
  ) {
    throw new HttpsError("invalid-argument", "Invalid status update.");
  }

  const col = kind === "pt" ? "personal_training_bookings" : "bookings";
  const ref = db.collection(col).doc(bookingId);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Booking not found.");
  }
  if (caller.data.role === "coach" && snap.data().coachId !== caller.uid) {
    throw new HttpsError("permission-denied", "You can only update your own sessions.");
  }

  await ref.update({
    status,
    updatedAt: FieldValue.serverTimestamp(),
  });
  return { status };
});

exports.cancelSchedule = onCall({ region: REGION }, async (request) => {
  await requireRole(request, ["owner"]);
  const scheduleId = String(request.data?.scheduleId ?? "").trim();
  if (!scheduleId) {
    throw new HttpsError("invalid-argument", "Missing scheduleId.");
  }

  const schedRef = db.collection("schedules").doc(scheduleId);
  const schedSnap = await schedRef.get();
  if (!schedSnap.exists) {
    throw new HttpsError("not-found", "Schedule not found.");
  }
  const sched = schedSnap.data();

  const bookingsSnap = await db
    .collection("bookings")
    .where("scheduleId", "==", scheduleId)
    .get();

  const batch = db.batch();
  batch.update(schedRef, {
    status: "cancelled",
    updatedAt: FieldValue.serverTimestamp(),
  });

  const affectedUsers = [];
  for (const doc of bookingsSnap.docs) {
    const b = doc.data();
    if (["confirmed", "pending_payment", "waitlisted"].includes(b.status)) {
      const wasPaid = b.status === "confirmed" && Number(b.price ?? 0) > 0;
      batch.update(doc.ref, {
        status: "cancelled",
        cancelReason: "Class cancelled by gym",
        refundStatus: wasPaid ? "pending_refund" : null,
        updatedAt: FieldValue.serverTimestamp(),
      });
      affectedUsers.push(b.userId);
    }
  }
  await batch.commit();

  for (const uid of [...new Set(affectedUsers)]) {
    await sendUserNotification({
      userId: uid,
      title: "Class Cancelled",
      body: `${sched.serviceName ?? "Your scheduled class"} on ${sched.date} was cancelled by the gym.`,
      type: "cancellation",
    });
  }

  return { status: "cancelled", notified: affectedUsers.length };
});

exports.checkIn = onCall({ region: REGION }, async (request) => {
  const staff = await requireRole(request, ["staff", "owner"]);
  const raw = String(request.data?.qrData ?? "").trim();
  const parts = raw.split(":");
  if (parts.length < 2 || parts[0] !== "FITTRACK" || !parts[1]) {
    return { result: "invalid", message: "Unrecognized FitTrack QR code." };
  }

  const uid = parts[1];
  const userSnap = await db.collection("users").doc(uid).get();
  if (!userSnap.exists || userSnap.data()?.role !== "member") {
    return { result: "invalid", message: "Member record not found." };
  }
  const member = userSnap.data();
  const memberPayload = {
    uid,
    fullName: member.fullName ?? "",
    memberId: member.memberId ?? "",
    photoUrl: member.photoUrl ?? null,
    plan: member.membershipPlanName ?? null,
    membershipEnd: member.membershipEnd?.toDate()?.toISOString() ?? null,
  };

  if (member.active === false) {
    return {
      result: "denied",
      message: "Member account is deactivated.",
      member: memberPayload,
    };
  }

  const now = new Date();
  const end = member.membershipEnd?.toDate();
  if (member.membershipStatus !== "active" || !end || end < now) {
    return {
      result: "expired",
      message: "No active membership found.",
      member: memberPayload,
    };
  }

  const today = manilaDateKey(now);
  const existing = await db
    .collection("attendance")
    .where("userId", "==", uid)
    .where("date", "==", today)
    .limit(1)
    .get();

  if (!existing.empty) {
    return {
      result: "duplicate",
      message: "Member already checked in today.",
      member: memberPayload,
    };
  }

  await db.collection("attendance").add({
    userId: uid,
    memberId: member.memberId ?? "",
    memberName: member.fullName ?? "",
    membershipPlan: member.membershipPlanName ?? "",
    date: today,
    checkInAt: FieldValue.serverTimestamp(),
    recordedByUid: staff.uid,
    recordedByName: staff.data.fullName ?? "Staff",
  });

  return {
    result: "granted",
    message: "Welcome! Check-in recorded.",
    member: memberPayload,
  };
});

exports.setUserActive = onCall({ region: REGION }, async (request) => {
  await requireRole(request, ["owner"]);
  const uid = String(request.data?.uid ?? "").trim();
  const active = Boolean(request.data?.active);
  if (!uid) {
    throw new HttpsError("invalid-argument", "Missing uid.");
  }
  await getAuth().updateUser(uid, { disabled: !active });
  await db.collection("users").doc(uid).update({
    active,
    updatedAt: FieldValue.serverTimestamp(),
  });
  return { uid, active };
});

exports.createStaffAccount = onCall({ region: REGION }, async (request) => {
  await requireRole(request, ["owner"]);

  const data = request.data ?? {};
  const role = data.role;
  const fullName =
    typeof data.fullName === "string" ? data.fullName.trim() : "";
  const email =
    typeof data.email === "string" ? data.email.trim().toLowerCase() : "";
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
    if (error instanceof HttpsError) throw error;

    console.error("Failed to create staff account", error);
    throw new HttpsError("internal", "Could not create the account.");
  }
});

exports.broadcastNotification = onCall({ region: REGION }, async (request) => {
  await requireRole(request, ["owner"]);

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
    } catch (error) {
      pushFailed += chunk.length;
      console.error("Announcement push batch failed", error);
    }
  }

  return { sent: recipients.length, pushSent, pushFailed };
});

// Daily scheduled job (8:00 AM Manila) for membership expiry & class reminders.
exports.sendDailyReminders = onSchedule(
  {
    schedule: "0 8 * * *",
    timeZone: "Asia/Manila",
    region: REGION,
  },
  async () => {
    const now = new Date();
    const inThreeDays = new Date(now.getTime() + 3 * 24 * 60 * 60 * 1000);
    const tomorrowKey = manilaDateKey(
      new Date(now.getTime() + 24 * 60 * 60 * 1000),
    );

    const members = await db
      .collection("users")
      .where("role", "==", "member")
      .where("membershipStatus", "==", "active")
      .get();

    for (const doc of members.docs) {
      const u = doc.data();
      const end = u.membershipEnd?.toDate();
      if (!u.active || !end || end <= now || end > inThreeDays) continue;
      const daysLeft = Math.ceil((end.getTime() - now.getTime()) / (24 * 60 * 60 * 1000));
      await sendUserNotification({
        userId: doc.id,
        title: "Membership Expiring Soon",
        body: `Your ${u.membershipPlanName ?? "gym"} membership expires in ${daysLeft} day(s). Renew in the Membership tab.`,
        type: "expiry",
      });
    }

    const [classSnap, ptSnap] = await Promise.all([
      db
        .collection("bookings")
        .where("date", "==", tomorrowKey)
        .where("status", "==", "confirmed")
        .get(),
      db
        .collection("personal_training_bookings")
        .where("date", "==", tomorrowKey)
        .where("status", "==", "confirmed")
        .get(),
    ]);

    for (const doc of [...classSnap.docs, ...ptSnap.docs]) {
      const b = doc.data();
      await sendUserNotification({
        userId: b.userId,
        title: "Upcoming Session Tomorrow",
        body: `${b.serviceName ?? `Personal Training (${b.trainingType ?? "PT"})`} at ${b.startTime ?? ""} tomorrow.`,
        type: "reminder",
      });
    }
  },
);
