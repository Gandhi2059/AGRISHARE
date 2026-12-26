const express = require("express");
const { authenticate } = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const controller = require("../controllers/maintenanceController");

const router = express.Router();

router.use(authenticate, authorize("owner", "admin"));
router.get("/equipment/:equipmentId", controller.getEquipmentMaintenance);
router.post("/", controller.createMaintenanceRecord);
router.delete("/:id", controller.deleteMaintenanceRecord);

module.exports = router;
