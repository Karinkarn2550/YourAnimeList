const express = require('express');
const router = express.Router();
const controller = require('../controllers/bookmarks.controller');
const { requireRole } = require('../lib/auth');

// Bookmarks belong to a logged-in Viewer (the id comes from the session, never from the request)
router.use(requireRole('Viewer'));

router.get('/', controller.getViewerBookmarks);
router.post('/toggle', controller.toggleBookmark);
router.put('/status', controller.updateWatchStatus);

module.exports = router;