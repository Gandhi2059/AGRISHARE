const express = require("express");

const { authenticate } = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const controller = require("../controllers/paymentController");

const router = express.Router();

// Owner payment configuration (editable by owner)
router.get(
    "/owner-details",
    authenticate,
    authorize("owner", "admin"),
    controller.getOwnerPaymentDetails
);
router.put(
    "/owner-details",
    authenticate,
    authorize("owner", "admin"),
    controller.upsertOwnerPaymentDetails
);

// Direct owner QR generation & P2P confirmation flow (0% commission)
router.get(
    "/booking/:bookingId/qr",
    authenticate,
    controller.getBookingPaymentQr
);
router.post(
    "/booking/:bookingId/submit",
    authenticate,
    authorize("farmer"),
    controller.submitBookingPayment
);
router.put(
    "/:paymentId/confirm",
    authenticate,
    authorize("owner", "admin"),
    controller.confirmOwnerPayment
);

router.get("/my", authenticate, controller.getMyPayments);

module.exports = router;
