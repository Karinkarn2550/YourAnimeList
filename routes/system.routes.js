const express = require('express');
const router = express.Router();
const controller = require('../controllers/system.controller');
const { requireRole } = require('../lib/auth');

router.get('/overview', requireRole('Developer'), controller.getOverview);

module.exports = router;