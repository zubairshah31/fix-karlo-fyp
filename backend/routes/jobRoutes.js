const express = require('express');
const router = express.Router();
const jobController = require('../controllers/jobController');
const authMiddleware = require('../middleware/authMiddleware');

router.use(authMiddleware);


router.post('/', jobController.createJobPost);
router.get('/my-posts', jobController.getCustomerJobs);
router.post('/:jobId/bids/:bidId/accept', jobController.acceptBid);


router.get('/open', jobController.getOpenJobs);
router.post('/:jobId/bids', jobController.placeBid);

module.exports = router;
