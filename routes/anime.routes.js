const express = require('express');
const router = express.Router();
const controller = require('../controllers/anime.controller');
const { requireRole } = require('../lib/auth');

router.get('/', controller.getActiveAnime);
router.get('/search', controller.searchAnime);
router.get('/admin/all', requireRole('Admin', 'Developer'), controller.getAllAnimeAdmin);
router.get('/:id', controller.getAnimeById);
router.post('/', requireRole('Admin', 'Developer'), controller.createAnime);
router.put('/:id', requireRole('Admin'), controller.updateAnime);
router.delete('/:id', requireRole('Admin', 'Developer'), controller.softDeleteAnime);
router.put('/:id/restore', requireRole('Admin', 'Developer'), controller.restoreAnime);

module.exports = router;