const express = require('express');
const router = express.Router();
const paymentController = require('../controllers/paymentController');

router.get('/payfast-initiate', paymentController.payfastInitiate);
router.get('/success', paymentController.paymentSuccess);
router.get('/cancel', paymentController.paymentCancel);
router.post('/notify', (req, res) => res.status(200).send("OK")); 

module.exports = router;
