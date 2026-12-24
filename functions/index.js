const {onRequest} = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const axios = require("axios");
const crypto = require("crypto");

admin.initializeApp();

const db = admin.firestore();

const REGION = "asia-south1";
const MSG91_AUTHKEY = process.env.MSG91_AUTHKEY;

// ============================================================
// CORS
// ============================================================

function setCors(req, res) {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");

  if (req.method === "OPTIONS") {
    res.status(204).send("");
    return true;
  }

  return false;
}

// ============================================================
// PHONE NORMALIZATION
// ============================================================

function normalizePhone(value) {
  if (value === null || value === undefined) {
    return null;
  }

  let phone = String(value).trim();

  if (!phone) {
    return null;
  }

  phone = phone.replace(/[^\d+]/g, "");

  if (phone.startsWith("+91")) {
    phone = phone.substring(3);
  } else if (phone.startsWith("91") && phone.length === 12) {
    phone = phone.substring(2);
  }

  if (phone.length === 10) {
    return `+91${phone}`;
  }

  return null;
}

// ============================================================
// USERNAME
// ============================================================

function normalizeUsername(value) {
  if (value === null || value === undefined) {
    return "";
  }

  return String(value).trim().toLowerCase();
}

function usernameToEmail(username) {
  return `${normalizeUsername(username)}@lucknowifashion.app`;
}

// ============================================================
// ACCESS TOKEN HASH
// ============================================================

function hashAccessToken(accessToken) {
  return crypto
      .createHash("sha256")
      .update(String(accessToken))
      .digest("hex");
}

// ============================================================
// JWT DECODER
// ============================================================

function decodeJwtPayload(token) {
  try {
    const parts = String(token).split(".");

    if (parts.length !== 3) {
      return null;
    }

    const payload = parts[1];

    const normalized = payload
        .replace(/-/g, "+")
        .replace(/_/g, "/");

    const padded =
      normalized + "=".repeat((4 - (normalized.length % 4)) % 4);

    return JSON.parse(
        Buffer.from(padded, "base64").toString("utf8"),
    );
  } catch (error) {
    console.error("JWT decode failed:", error);
    return null;
  }
}

// ============================================================
// PHONE EXTRACTION
// ============================================================

function extractPhoneFromResponse(responseData) {
  if (!responseData) {
    return null;
  }

  // ----------------------------------------------------------
  // Direct fields
  // ----------------------------------------------------------

  const directFields = [
    responseData.phone,
    responseData.phoneNumber,
    responseData.mobile,
    responseData.mobileNumber,
    responseData.identifier,
  ];

  for (const value of directFields) {
    const phone = normalizePhone(value);

    if (phone) {
      return phone;
    }
  }

  // ----------------------------------------------------------
  // data object
  // ----------------------------------------------------------

  if (responseData.data && typeof responseData.data === "object") {
    const data = responseData.data;

    const dataFields = [
      data.phone,
      data.phoneNumber,
      data.mobile,
      data.mobileNumber,
      data.identifier,
    ];

    for (const value of dataFields) {
      const phone = normalizePhone(value);

      if (phone) {
        return phone;
      }
    }

    if (typeof data.message === "string") {
      const phone = normalizePhone(data.message);

      if (phone) {
        return phone;
      }
    }

    if (data.message && typeof data.message === "object") {
      const message = data.message;

      const messageFields = [
        message.phone,
        message.phoneNumber,
        message.mobile,
        message.mobileNumber,
        message.identifier,
      ];

      for (const value of messageFields) {
        const phone = normalizePhone(value);

        if (phone) {
          return phone;
        }
      }
    }

    if (data.result && typeof data.result === "object") {
      const result = data.result;

      const resultFields = [
        result.phone,
        result.phoneNumber,
        result.mobile,
        result.mobileNumber,
        result.identifier,
      ];

      for (const value of resultFields) {
        const phone = normalizePhone(value);

        if (phone) {
          return phone;
        }
      }
    }
  }

  // ----------------------------------------------------------
  // top-level message
  // ----------------------------------------------------------

  if (typeof responseData.message === "string") {
    const phone = normalizePhone(responseData.message);

    if (phone) {
      return phone;
    }
  }

  if (
    responseData.message &&
    typeof responseData.message === "object"
  ) {
    const message = responseData.message;

    const messageFields = [
      message.phone,
      message.phoneNumber,
      message.mobile,
      message.mobileNumber,
      message.identifier,
    ];

    for (const value of messageFields) {
      const phone = normalizePhone(value);

      if (phone) {
        return phone;
      }
    }
  }

  // ----------------------------------------------------------
  // JWT fallback
  // ----------------------------------------------------------

  const possibleTokens = [
    responseData["access-token"],
    responseData.accessToken,
    responseData.token,
    responseData.message,
  ];

  for (const token of possibleTokens) {
    if (
      typeof token === "string" &&
      token.split(".").length === 3
    ) {
      const payload = decodeJwtPayload(token);

      if (payload) {
        const jwtFields = [
          payload.phone,
          payload.phoneNumber,
          payload.mobile,
          payload.mobileNumber,
          payload.identifier,
          payload.sub,
        ];

        for (const value of jwtFields) {
          const phone = normalizePhone(value);

          if (phone) {
            return phone;
          }
        }
      }
    }
  }

  return null;
}

// ============================================================
// VERIFY MSG91 ACCESS TOKEN
// ============================================================

async function verifyMsg91Token(accessToken) {
  if (!accessToken) {
    throw new Error("MSG91 access token is required.");
  }

  if (!MSG91_AUTHKEY) {
    throw new Error("MSG91_AUTHKEY secret is not configured.");
  }

  const response = await axios.post(
      "https://control.msg91.com/api/v5/widget/verifyAccessToken",
      {
        "authkey": MSG91_AUTHKEY,
        "access-token": accessToken,
      },
      {
        headers: {
          "authkey": MSG91_AUTHKEY,
          "Content-Type": "application/json",
        },
        timeout: 15000,
      },
  );

  console.log("MSG91 response:", response.data);

  const phoneNumber = extractPhoneFromResponse(response.data);

  if (!phoneNumber) {
    throw new Error(
        "Could not determine the verified mobile number from MSG91.",
    );
  }

  return {
    phoneNumber,
    rawResponse: response.data,
  };
}

// ============================================================
// FIND FIREBASE USER BY PHONE
// ============================================================

async function findFirebaseUserByVerifiedPhone(phoneNumber) {
  const normalizedPhone = normalizePhone(phoneNumber);

  if (!normalizedPhone) {
    return null;
  }

  // ----------------------------------------------------------
  // 1. Firebase Auth phone lookup
  // ----------------------------------------------------------

  try {
    const user = await admin.auth().getUserByPhoneNumber(
        normalizedPhone,
    );

    if (user) {
      return user;
    }
  } catch (error) {
    if (error.code !== "auth/user-not-found") {
      console.error(
          "Firebase Auth phone lookup error:",
          error,
      );
    }
  }

  // ----------------------------------------------------------
  // 2. Firestore users collection fallback
  // ----------------------------------------------------------

  try {
    const snapshot = await db
        .collection("users")
        .where("phone", "==", normalizedPhone)
        .limit(1)
        .get();

    if (!snapshot.empty) {
      const doc = snapshot.docs[0];

      const uid = doc.id;

      try {
        return await admin.auth().getUser(uid);
      } catch (error) {
        console.error(
            "Firestore user found but Auth user missing:",
            error,
        );
      }
    }
  } catch (error) {
    console.error(
        "Firestore phone lookup error:",
        error,
    );
  }

  return null;
}

// ============================================================
// HEALTH
// ============================================================

exports.health = onRequest(
    {
      region: REGION,
      secrets: ["MSG91_AUTHKEY"],
    },
    (req, res) => {
      if (setCors(req, res)) {
        return;
      }

      res.status(200).json({
        success: true,
        message: "Lucknowi Fashion POS backend is running.",
        region: REGION,
        timestamp: new Date().toISOString(),
      });
    },
);

// ============================================================
// NORMAL LOGIN
// ============================================================

exports.verifyMsg91AccessToken = onRequest(
    {
      region: REGION,
      secrets: ["MSG91_AUTHKEY"],
    },
    async (req, res) => {
      if (setCors(req, res)) {
        return;
      }

      try {
        if (req.method !== "POST") {
          return res.status(405).json({
            success: false,
            message: "POST method required.",
          });
        }

        const accessToken =
          req.body && req.body.accessToken;

        if (!accessToken) {
          return res.status(400).json({
            success: false,
            message: "accessToken is required.",
          });
        }

        const verification = await verifyMsg91Token(
            accessToken,
        );

        const phoneNumber = verification.phoneNumber;

        console.log(
            "Normal login verified phone:",
            phoneNumber,
        );

        const firebaseUser =
          await findFirebaseUserByVerifiedPhone(
              phoneNumber,
          );

        if (!firebaseUser) {
          return res.status(404).json({
            success: false,
            message:
              "No registered account found for this mobile number.",
            phoneNumber,
          });
        }

        const customToken =
          await admin.auth().createCustomToken(
              firebaseUser.uid,
          );

        return res.status(200).json({
          success: true,
          verified: true,
          registered: true,
          phoneNumber,
          uid: firebaseUser.uid,
          customToken,
        });
      } catch (error) {
        console.error(
            "verifyMsg91AccessToken error:",
            error,
        );

        return res.status(500).json({
          success: false,
          message:
            (error && error.message) ||
            "Unable to verify MSG91 access token.",
        });
      }
    },
);

// ============================================================
// REGISTRATION OTP VERIFICATION
//
// IMPORTANT:
// This endpoint verifies MSG91 ONCE and creates a server-side
// registration ticket.
//
// createOwnerAccount will NOT call MSG91 again.
// ============================================================

exports.verifyMsg91RegistrationAccessToken = onRequest(
    {
      region: REGION,
      secrets: ["MSG91_AUTHKEY"],
    },
    async (req, res) => {
      if (setCors(req, res)) {
        return;
      }

      try {
        if (req.method !== "POST") {
          return res.status(405).json({
            success: false,
            message: "POST method required.",
          });
        }

        const accessToken =
          req.body && req.body.accessToken;

        if (!accessToken) {
          return res.status(400).json({
            success: false,
            message: "accessToken is required.",
          });
        }

        const verification = await verifyMsg91Token(
            accessToken,
        );

        const phoneNumber = normalizePhone(
            verification.phoneNumber,
        );

        if (!phoneNumber) {
          return res.status(400).json({
            success: false,
            message:
              "Could not determine the verified mobile number from MSG91.",
          });
        }

        console.log(
            "Registration verified phone:",
            phoneNumber,
        );

        const existingUser =
          await findFirebaseUserByVerifiedPhone(
              phoneNumber,
          );

        if (existingUser) {
          console.log(
              "Registration rejected. Phone already registered:",
              phoneNumber,
          );

          return res.status(409).json({
            success: false,
            verified: true,
            canRegister: false,
            alreadyRegistered: true,
            phoneNumber,
            message:
              "This mobile number is already registered.",
          });
        }

        const tokenHash = hashAccessToken(accessToken);

        const verificationRef = db
            .collection("registrationVerifications")
            .doc(tokenHash);

        const now = Date.now();

        const expiresAt = new Date(
            now + 10 * 60 * 1000,
        );

        await verificationRef.set({
          phoneNumber,
          verified: true,
          status: "verified",
          used: false,
          createdAt:
            admin.firestore.FieldValue.serverTimestamp(),
          expiresAt:
            admin.firestore.Timestamp.fromDate(expiresAt),
        });

        console.log(
            "Registration verification ticket created:",
            tokenHash,
        );

        return res.status(200).json({
          success: true,
          verified: true,
          canRegister: true,
          alreadyRegistered: false,
          phoneNumber,
        });
      } catch (error) {
        console.error(
            "verifyMsg91RegistrationAccessToken error:",
            error,
        );

        return res.status(500).json({
          success: false,
          message:
            (error && error.message) ||
            "Unable to verify registration OTP.",
        });
      }
    },
);

// ============================================================
// CREATE OWNER ACCOUNT
//
// IMPORTANT:
// MSG91 IS NOT VERIFIED AGAIN HERE.
//
// We use the server-side registration verification ticket
// created by verifyMsg91RegistrationAccessToken.
// ============================================================

exports.createOwnerAccount = onRequest(
    {
      region: REGION,
      secrets: ["MSG91_AUTHKEY"],
    },
    async (req, res) => {
      let createdAuthUser = null;
      let verificationRef = null;

      try {
        if (setCors(req, res)) {
          return;
        }

        if (req.method !== "POST") {
          return res.status(405).json({
            success: false,
            message: "POST method required.",
          });
        }

        const {
          accessToken,
          name,
          shopName,
          username,
          password,
        } = req.body || {};

        // ------------------------------------------------------
        // Basic validation
        // ------------------------------------------------------

        if (!accessToken) {
          return res.status(400).json({
            success: false,
            message: "accessToken is required.",
          });
        }

        const cleanName = String(name || "").trim();
        const cleanShopName = String(shopName || "").trim();
        const cleanUsername = normalizeUsername(username);
        const cleanPassword = String(password || "");

        if (!cleanName) {
          return res.status(400).json({
            success: false,
            message: "Name is required.",
          });
        }

        if (!cleanShopName) {
          return res.status(400).json({
            success: false,
            message: "Shop name is required.",
          });
        }

        if (!cleanUsername) {
          return res.status(400).json({
            success: false,
            message: "Username is required.",
          });
        }

        if (!/^[a-z0-9._-]{3,30}$/.test(cleanUsername)) {
          return res.status(400).json({
            success: false,
            message:
              "Username must be 3-30 characters and contain only letters, numbers, dot, underscore or hyphen.",
          });
        }

        if (cleanPassword.length < 6) {
          return res.status(400).json({
            success: false,
            message:
              "Password must be at least 6 characters.",
          });
        }

        // ------------------------------------------------------
        // Get registration verification ticket
        // ------------------------------------------------------

        const tokenHash = hashAccessToken(accessToken);

        verificationRef = db
            .collection("registrationVerifications")
            .doc(tokenHash);

        const verificationSnap =
          await verificationRef.get();

        if (!verificationSnap.exists) {
          return res.status(403).json({
            success: false,
            message:
              "Registration verification expired or invalid. Please verify OTP again.",
          });
        }

        const verificationData =
          verificationSnap.data();

        if (verificationData.verified !== true) {
          return res.status(403).json({
            success: false,
            message:
              "Mobile verification is not valid.",
          });
        }

        if (verificationData.used === true) {
          return res.status(409).json({
            success: false,
            message:
              "This registration verification has already been used.",
          });
        }

        if (verificationData.status !== "verified") {
          return res.status(409).json({
            success: false,
            message:
              "This registration verification is already being used.",
          });
        }

        if (verificationData.expiresAt) {
          const expiresAt =
            verificationData.expiresAt.toDate();

          if (expiresAt.getTime() < Date.now()) {
            return res.status(410).json({
              success: false,
              message:
                "Registration verification has expired. Please verify OTP again.",
            });
          }
        }

        const phoneNumber = normalizePhone(
            verificationData.phoneNumber,
        );

        if (!phoneNumber) {
          return res.status(400).json({
            success: false,
            message:
              "Verified mobile number is invalid.",
          });
        }

        console.log("====================================");
        console.log("CREATING OWNER ACCOUNT");
        console.log("Phone:", phoneNumber);
        console.log("Username:", cleanUsername);
        console.log("====================================");

        // ------------------------------------------------------
        // Atomically reserve registration ticket
        // ------------------------------------------------------

        await db.runTransaction(async (transaction) => {
          const snap =
            await transaction.get(verificationRef);

          if (!snap.exists) {
            throw new Error(
                "Registration verification not found.",
            );
          }

          const data = snap.data();

          if (data.used === true) {
            throw new Error(
                "This registration verification has already been used.",
            );
          }

          if (data.status !== "verified") {
            throw new Error(
                "This registration verification is already being used.",
            );
          }

          if (data.expiresAt) {
            const expiresAt =
              data.expiresAt.toDate();

            if (expiresAt.getTime() < Date.now()) {
              throw new Error(
                  "Registration verification has expired.",
              );
            }
          }

          transaction.update(verificationRef, {
            status: "creating",
            creatingAt:
              admin.firestore.FieldValue.serverTimestamp(),
          });
        });

        // ------------------------------------------------------
        // Double-check phone uniqueness
        // ------------------------------------------------------

        const existingPhoneUser =
          await findFirebaseUserByVerifiedPhone(
              phoneNumber,
          );

        if (existingPhoneUser) {
          await verificationRef.update({
            status: "verified",
            creatingAt:
              admin.firestore.FieldValue.delete(),
          });

          return res.status(409).json({
            success: false,
            message:
              "This mobile number is already registered.",
          });
        }

        // ------------------------------------------------------
        // Email from username
        // ------------------------------------------------------

        const email =
          usernameToEmail(cleanUsername);

        // ------------------------------------------------------
        // Check email/username uniqueness
        // ------------------------------------------------------

        try {
          await admin.auth().getUserByEmail(email);

          await verificationRef.update({
            status: "verified",
            creatingAt:
              admin.firestore.FieldValue.delete(),
          });

          return res.status(409).json({
            success: false,
            message:
              "This username is already registered.",
          });
        } catch (error) {
          if (error.code !== "auth/user-not-found") {
            throw error;
          }
        }

        // ------------------------------------------------------
        // Create ONE Firebase Auth user
        // ------------------------------------------------------

        createdAuthUser =
          await admin.auth().createUser({
            email,
            password: cleanPassword,
            phoneNumber,
            displayName: cleanName,
            disabled: false,
          });

        console.log(
            "Firebase Auth owner created:",
            createdAuthUser.uid,
        );

        // ------------------------------------------------------
        // Create shop ID
        // ------------------------------------------------------

        const shopRef = db
            .collection("shops")
            .doc();

        const userRef = db
            .collection("users")
            .doc(createdAuthUser.uid);

        // ------------------------------------------------------
        // Firestore batch
        // ------------------------------------------------------

        const batch = db.batch();

        batch.set(userRef, {
          uid: createdAuthUser.uid,
          name: cleanName,
          username: cleanUsername,
          email,
          phone: phoneNumber,
          role: "owner",
          shopId: shopRef.id,
          shopName: cleanShopName,
          active: true,
          isActive: true,
          createdAt:
            admin.firestore.FieldValue.serverTimestamp(),
        });

        batch.set(shopRef, {
          shopId: shopRef.id,
          name: cleanShopName,
          ownerUid: createdAuthUser.uid,
          ownerName: cleanName,
          ownerUsername: cleanUsername,
          ownerPhone: phoneNumber,
          active: true,
          isActive: true,
          createdAt:
            admin.firestore.FieldValue.serverTimestamp(),
        });

        await batch.commit();

        console.log(
            "User and shop Firestore records created.",
        );

        // ------------------------------------------------------
        // Mark registration ticket USED
        // ------------------------------------------------------

        await verificationRef.update({
          status: "used",
          used: true,
          usedAt:
            admin.firestore.FieldValue.serverTimestamp(),
          creatingAt:
            admin.firestore.FieldValue.delete(),
        });

        // ------------------------------------------------------
        // Create custom token
        // ------------------------------------------------------

        const customToken =
          await admin.auth().createCustomToken(
              createdAuthUser.uid,
          );

        console.log(
            "Owner account creation successful:",
            createdAuthUser.uid,
        );

        return res.status(200).json({
          success: true,
          message:
            "Owner account created successfully.",
          uid: createdAuthUser.uid,
          shopId: shopRef.id,
          phoneNumber,
          username: cleanUsername,
          email,
          customToken,
        });
      } catch (error) {
        console.error(
            "createOwnerAccount error:",
            error,
        );

        // ------------------------------------------------------
        // Rollback Firebase Auth user if Firestore failed
        // ------------------------------------------------------

        if (createdAuthUser && createdAuthUser.uid) {
          try {
            await admin.auth().deleteUser(
                createdAuthUser.uid,
            );

            console.log(
                "Rolled back Firebase Auth user:",
                createdAuthUser.uid,
            );
          } catch (rollbackError) {
            console.error(
                "Firebase Auth rollback failed:",
                rollbackError,
            );
          }
        }

        // ------------------------------------------------------
        // Release registration ticket
        // ------------------------------------------------------

        if (verificationRef) {
          try {
            await verificationRef.update({
              status: "verified",
              creatingAt:
                admin.firestore.FieldValue.delete(),
            });
          } catch (ticketError) {
            console.error(
                "Registration ticket rollback failed:",
                ticketError,
            );
          }
        }

        // ------------------------------------------------------
        // Friendly Firebase Auth errors
        // ------------------------------------------------------

        let message =
          error.message ||
          "Unable to create owner account.";

        if (error && error.code === "auth/email-already-exists") {
          message =
            "This username is already registered.";
        }

        if (
          error &&
          error.code === "auth/phone-number-already-exists"
        ) {
          message =
            "This mobile number is already registered.";
        }

        if (error && error.code === "auth/invalid-password") {
          message =
            "Password is invalid. Please use a stronger password.";
        }

        return res.status(500).json({
          success: false,
          message,
        });
      }
    },
);

// ============================================================
// UPDATE STAFF ACCOUNT
//
// Owner can update Staff Firebase Auth email/username and
// Staff Firestore profile.
//
// IMPORTANT:
// - Owner's current Firebase session is NOT changed.
// - Staff password remains unchanged.
// - Old username stops working after email update.
// - New username becomes the Firebase login username.
// ============================================================

exports.updateStaffAccount = onRequest(
    {
      region: REGION,
    },
    async (req, res) => {
      try {
        if (setCors(req, res)) {
          return;
        }

        if (req.method !== "POST") {
          return res.status(405).json({
            success: false,
            message: "POST method required.",
          });
        }

        // ------------------------------------------------------
        // VERIFY OWNER AUTHENTICATION
        // ------------------------------------------------------

        const authorization =
          req.headers.authorization || "";

        if (!authorization.startsWith("Bearer ")) {
          return res.status(401).json({
            success: false,
            message: "Authentication required.",
          });
        }

        const idToken =
          authorization.substring("Bearer ".length).trim();

        if (!idToken) {
          return res.status(401).json({
            success: false,
            message: "Authentication token is missing.",
          });
        }

        let decodedToken;

        try {
          decodedToken =
            await admin.auth().verifyIdToken(idToken);
        } catch (error) {
          console.error(
              "Owner token verification failed:",
              error,
          );

          return res.status(401).json({
            success: false,
            message:
              "Firebase session expired. Please login again.",
          });
        }

        const ownerUid =
          decodedToken.uid;

        // ------------------------------------------------------
        // LOAD OWNER FIRESTORE USER
        // ------------------------------------------------------

        const ownerRef =
          db.collection("users").doc(ownerUid);

        const ownerSnap =
          await ownerRef.get();

        if (!ownerSnap.exists) {
          return res.status(403).json({
            success: false,
            message:
              "Owner profile was not found.",
          });
        }

        const ownerData =
          ownerSnap.data() || {};

        const ownerRole =
          String(
              ownerData.role || "",
          )
              .trim()
              .toLowerCase();

        if (ownerRole !== "owner") {
          return res.status(403).json({
            success: false,
            message:
              "Only the Owner can update staff accounts.",
          });
        }

        const ownerShopId =
          String(
              ownerData.shopId || "",
          ).trim();

        if (!ownerShopId) {
          return res.status(403).json({
            success: false,
            message:
              "Owner shop ID is missing.",
          });
        }

        // ------------------------------------------------------
        // REQUEST DATA
        // ------------------------------------------------------

        const {
          staffUid,
          username,
          name,
          phoneNumber,
          role,
          isActive,
        } = req.body || {};

        const cleanStaffUid =
          String(staffUid || "").trim();

        const cleanUsername =
          normalizeUsername(username);

        const cleanName =
          String(name || "").trim();

        const cleanPhone =
          normalizePhone(phoneNumber);

        const cleanRole =
          String(role || "").trim();

        // ------------------------------------------------------
        // VALIDATION
        // ------------------------------------------------------

        if (!cleanStaffUid) {
          return res.status(400).json({
            success: false,
            message:
              "Staff Firebase UID is required.",
          });
        }

        if (!cleanUsername) {
          return res.status(400).json({
            success: false,
            message:
              "Staff username is required.",
          });
        }

        if (
          !/^[a-z0-9._-]{3,30}$/.test(
              cleanUsername,
          )
        ) {
          return res.status(400).json({
            success: false,
            message:
              "Username must be 3-30 characters and contain only letters, numbers, dot, underscore or hyphen.",
          });
        }

        if (!cleanName) {
          return res.status(400).json({
            success: false,
            message:
              "Staff name is required.",
          });
        }

        if (!cleanRole) {
          return res.status(400).json({
            success: false,
            message:
              "Staff role is required.",
          });
        }

        if (
          cleanRole.toLowerCase() ===
          "owner"
        ) {
          return res.status(400).json({
            success: false,
            message:
              "Staff role cannot be Owner.",
          });
        }

        // ------------------------------------------------------
        // LOAD TARGET STAFF FIRESTORE USER
        // ------------------------------------------------------

        const staffRef =
          db.collection("users").doc(
              cleanStaffUid,
          );

        const staffSnap =
          await staffRef.get();

        if (!staffSnap.exists) {
          return res.status(404).json({
            success: false,
            message:
              "Staff account was not found.",
          });
        }

        const staffData =
          staffSnap.data() || {};

        const staffShopId =
          String(
              staffData.shopId || "",
          ).trim();

        if (
          !staffShopId ||
          staffShopId !== ownerShopId
        ) {
          return res.status(403).json({
            success: false,
            message:
              "You cannot update staff from another shop.",
          });
        }

        const staffRole =
          String(
              staffData.role || "",
          )
              .trim()
              .toLowerCase();

        if (staffRole === "owner") {
          return res.status(403).json({
            success: false,
            message:
              "Owner account cannot be modified from Staff Management.",
          });
        }

        // ------------------------------------------------------
        // GET ACTUAL FIREBASE AUTH USER
        // ------------------------------------------------------

        let firebaseStaffUser;

        try {
          firebaseStaffUser =
            await admin.auth().getUser(
                cleanStaffUid,
            );
        } catch (error) {
          console.error(
              "Target Staff Firebase Auth lookup failed:",
              error,
          );

          if (
            error.code ===
            "auth/user-not-found"
          ) {
            return res.status(404).json({
              success: false,
              message:
                "Staff Firebase account was not found.",
            });
          }

          throw error;
        }

        // ------------------------------------------------------
        // NEW EMAIL FROM NEW USERNAME
        // ------------------------------------------------------

        const newEmail =
          usernameToEmail(
              cleanUsername,
          );

        const oldEmail =
          String(
              firebaseStaffUser.email || "",
          )
              .trim()
              .toLowerCase();

        // ------------------------------------------------------
        // CHECK USERNAME / EMAIL UNIQUENESS
        // ------------------------------------------------------

        if (newEmail !== oldEmail) {
          try {
            const existingUser =
              await admin.auth().getUserByEmail(
                  newEmail,
              );

            if (
              existingUser &&
              existingUser.uid !== cleanStaffUid
            ) {
              return res.status(409).json({
                success: false,
                message:
                  "This Staff ID already exists. Please use another username.",
              });
            }
          } catch (error) {
            if (
              error.code !==
              "auth/user-not-found"
            ) {
              throw error;
            }
          }
        }

        // ------------------------------------------------------
        // UPDATE FIREBASE AUTH
        //
        // Password is NOT changed.
        // ------------------------------------------------------

        const authUpdate = {
          email: newEmail,
          displayName: cleanName,
        };

        if (isActive !== undefined) {
          authUpdate.disabled =
            isActive !== true;
        }

        const updatedAuthUser =
          await admin.auth().updateUser(
              cleanStaffUid,
              authUpdate,
          );

        // ------------------------------------------------------
        // UPDATE FIRESTORE USER
        // ------------------------------------------------------

        const firestoreUpdate = {
          uid: cleanStaffUid,
          firebaseUid: cleanStaffUid,
          shopId: ownerShopId,
          name: cleanName,
          username: cleanUsername,
          email: newEmail,
          phoneNumber: cleanPhone || "",
          role: cleanRole,
          isActive:
            isActive !== false,
          updatedAt:
            admin.firestore.FieldValue.serverTimestamp(),
        };

        await staffRef.set(
            firestoreUpdate,
            {
              merge: true,
            },
        );

        // ------------------------------------------------------
        // SUCCESS
        // ------------------------------------------------------

        console.log(
            "Staff account updated:",
            cleanStaffUid,
            "oldEmail:",
            oldEmail,
            "newEmail:",
            newEmail,
        );

        return res.status(200).json({
          success: true,
          message:
            "Staff account updated successfully.",
          uid: updatedAuthUser.uid,
          username: cleanUsername,
          email: newEmail,
          name: cleanName,
          phoneNumber: cleanPhone || "",
          role: cleanRole,
          shopId: ownerShopId,
          isActive:
            isActive !== false,
        });
      } catch (error) {
        console.error(
            "updateStaffAccount error:",
            error,
        );

        let message =
          error &&
          error.message
            ? error.message
            : "Unable to update staff account.";

        if (
          error &&
          error.code ===
          "auth/email-already-exists"
        ) {
          message =
            "This Staff ID already exists. Please use another username.";
        }

        if (
          error &&
          error.code ===
          "auth/invalid-email"
        ) {
          message =
            "Invalid Staff username.";
        }

        return res.status(500).json({
          success: false,
          message,
        });
      }
    },
);