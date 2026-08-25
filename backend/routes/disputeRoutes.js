const express = require('express');
const router = express.Router();
const disputeController = require('../controllers/disputeController');
const authMiddleware = require('../middleware/authMiddleware');


router.post('/', authMiddleware, disputeController.createDispute);


router.get('/', disputeController.getAllDisputes);


router.patch('/:id/resolve', disputeController.resolveDispute);

module.exports = router;
