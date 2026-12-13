const express = require('express');
const router = express.Router();
const controller = require('../controllers/genres.controller');
router.get('/', controller.getAllGenres);
module.exports = router;