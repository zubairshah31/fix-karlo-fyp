const express = require('express');
const router = express.Router();
const chatController = require('../controllers/chatController');
const authMiddleware = require('../middleware/authMiddleware');

router.use(authMiddleware);

router.post('/', chatController.sendMessage);
router.get('/:bookingId', chatController.getMessages);
router.patch('/:messageId/accept', chatController.acceptCharge);
router.patch('/:messageId/accept_time', chatController.acceptTimeOffer);
router.patch('/:messageId/accept_proposal', chatController.acceptProposal);

module.exports = router;
