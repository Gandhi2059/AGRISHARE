const express = require("express");

const { authenticate } = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const controller = require("../controllers/reviewController");

const router = express.Router();

router.get("/equipment/:equipmentId", controller.getEquipmentReviews);
router.post("/", authenticate, authorize("farmer"), controller.createReview);

module.exports = router;
