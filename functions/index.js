const {onRequest} = require("firebase-functions/v2/https");
const {setGlobalOptions} = require("firebase-functions");
const admin = require("firebase-admin");
const axios = require("axios");

admin.initializeApp();

setGlobalOptions({
  maxInstances: 10,
  region: "asia-south1",
});

// ============================================================
// CORS
// ============================================================

/**
 * Sets the CORS headers for HTTP responses.
 *
 * @param {Object} res HTTP response object.
 */
function setCors(res) {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  res.set(
      "Access-Control-Allow-Headers",
      "Content-Type, Authorization",
  );
}

// ============================================================
// HEALTH CHECK
// ============================================================

exports.health = onRequest(
    {
      region: "asia-south1",
    },
    (req, res) => {
      setCors(res);

      if (req.method === "OPTIONS") {
        res.status(204).send("");
        return;
      }

      res.status(200).json({
        success: true,
        service: "Lucknowi Fashion POS Backend",
        status: "online",
      });
    },
);

// ============================================================
// MSG91 ACCESS TOKEN VERIFICATION
// ============================================================

exports.verifyMsg91AccessToken = onRequest(
    {
      region: "asia-south1",
    },
    async (req, res) => {
      setCors(res);

      if (req.method === "OPTIONS") {
        res.status(204).send("");
        return;
      }

      if (req.method !== "POST") {
        res.status(405).json({
          success: false,
          message: "Only POST requests are allowed.",
        });
        return;
      }

      try {
        const authKey = process.env.MSG91_AUTHKEY;

        if (!authKey || authKey.trim().isEmpty) {
          console.error("MSG91_AUTHKEY is missing.");

          res.status(500).json({
            success: false,
            message: "MSG91 backend configuration is missing.",
          });
          return;
        }

        const accessToken =
          req.body && req.body.accessToken ?
            String(req.body.accessToken).trim() :
            "";

        if (!accessToken) {
          res.status(400).json({
            success: false,
            message: "MSG91 access token is required.",
          });
          return;
        }

        const response = await axios.post(
            "https://control.msg91.com/api/v5/widget/verifyAccessToken",
            {
              "authkey": authKey,
              "access-token": accessToken,
            },
            {
              headers: {
                "Content-Type": "application/json",
                "Accept": "application/json",
              },
              timeout: 15000,
            },
        );

        console.log(
            "MSG91 access-token verification completed.",
        );

        res.status(200).json({
          success: true,
          verified: true,
          data: response.data,
        });
      } catch (error) {
        const statusCode =
          error.response && error.response.status ?
            error.response.status :
            401;

        const responseData =
          error.response && error.response.data ?
            error.response.data :
            null;

        console.error(
            "MSG91 access-token verification failed:",
            statusCode,
        );

        res.status(statusCode).json({
          success: false,
          verified: false,
          message: "MSG91 access-token verification failed.",
          data: responseData,
        });
      }
    },
);
