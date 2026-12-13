const express = require('express');
const router = express.Router();
const controller = require('../controllers/studios.controller');

router.get('/', controller.getAllStudios);
// /overview must come BEFORE /:id, otherwise "overview" is read as a studio id
router.get('/overview', controller.getStudiosOverview);
router.get('/:id', controller.getStudioById);

module.exports = router;