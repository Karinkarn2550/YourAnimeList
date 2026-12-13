const express = require('express');
const router = express.Router();
const controller = require('../controllers/account.controller');
const { requireAuth, requireRole } = require('../lib/auth');

router.get('/', requireRole('Admin'), controller.listAccounts);
router.post('/register', controller.registerAccount);          // sign-up is public; the controller checks the rest
router.get('/:id', requireAuth, controller.getAccountById);     // yourself, or any account if you are an Admin
router.put('/:id', requireAuth, controller.updateViewerProfile); // yourself only
router.put('/:id/status', requireRole('Admin'), controller.updateAccountStatus);

module.exports = router;