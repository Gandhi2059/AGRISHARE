const express = require("express");

const { authenticate } = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const controller = require("../controllers/bookingController");

const router = express.Router();

router.post("/", authenticate, authorize("farmer"), controller.createBooking);
router.get("/my", authenticate, authorize("farmer"), controller.getMyBookings);
router.get(
    "/owner",
    authenticate,
    authorize("owner", "admin"),
    controller.getOwnerBookings
);
router.put("/:id/status", authenticate, controller.updateBookingStatus);

module.exports = router;
