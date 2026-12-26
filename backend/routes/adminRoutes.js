const express = require("express");

const { authenticate } = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const controller = require("../controllers/adminController");

const router = express.Router();

router.use(authenticate, authorize("admin"));

router.get("/dashboard", controller.getDashboard);
router.get("/users", controller.getUsers);
router.put("/users/:id/status", controller.updateUserStatus);
router.get("/equipment", controller.getAllEquipment);
router.put("/equipment/:id/approve", controller.approveEquipment);
router.put("/equipment/:id/reject", controller.rejectEquipment);
router.get("/bookings", controller.getAllBookings);
router.get("/payments", controller.getAllPayments);
router.get("/reviews", controller.getReviews);
router.delete("/reviews/:id", controller.deleteReview);
router.get("/reports", controller.getReports);
router.put("/reports/:id/status", controller.updateReportStatus);
router.get("/verifications/:id/document-url", controller.getVerificationDocumentUrl);
router.put("/verifications/:id", controller.updateVerificationStatus);
router.get("/audit-logs", controller.getAuditLogs);

module.exports = router;
