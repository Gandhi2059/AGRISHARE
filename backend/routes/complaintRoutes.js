const express = require("express");
const { authenticate } = require("../middleware/authenticate");
const controller = require("../controllers/complaintController");

const router = express.Router();

router.use(authenticate);
router.post("/", controller.createComplaint);
router.get("/my", controller.getMyComplaints);

module.exports = router;
