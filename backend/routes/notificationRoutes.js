const express = require("express");

const { authenticate } = require("../middleware/authenticate");
const controller = require("../controllers/notificationController");

const router = express.Router();

router.get("/", authenticate, controller.getNotifications);
router.get("/unread", authenticate, controller.getUnreadNotifications);
router.put("/read-all", authenticate, controller.markAllRead);
router.put("/:id/read", authenticate, controller.markNotificationRead);

module.exports = router;
