const express = require('express');
const router = express.Router();
const controller = require('../controllers/auth.controller');
const { requireAuth } = require('../lib/auth');

router.post('/login', controller.login);
router.post('/logout', controller.logout);
router.get('/me', controller.me);
router.post('/logout-all', requireAuth, controller.logoutEverywhere);
router.put('/password', requireAuth, controller.changePassword);

module.exports = router;