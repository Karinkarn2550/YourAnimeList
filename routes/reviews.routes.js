const express = require('express');
const router = express.Router();
const controller = require('../controllers/reviews.controller');
const { requireRole } = require('../lib/auth');

router.post('/', requireRole('Viewer'), controller.addReview);
router.delete('/', requireRole('Viewer'), controller.deleteReview);

module.exports = router;