# MONOVA merchant verification

The optional worker is a separate process from the voice gateway. It uses the existing firebase-admin dependency. Only deploy for an owner who has authorised this merchant and has Razorpay single-use UPI QR access. The default app retains manual UPI reconciliation until provisioning.

## Provision a merchant

1. On an approved private Node 22 host install the locked dependencies in voice-gateway with npm ci. Set up Application Default Credentials for the intended Firebase project using the host's service identity. Restrict host access to trusted administrators. The Admin SDK bypasses client security rules.
2. Supply MERCHANT_OWNER (verified owner Firebase UID), RAZORPAY_KEY_ID and RAZORPAY_KEY_SECRET from a server secret manager. Never set these in Flutter, the repository, client configuration or logs. Use one worker per merchant. Verify the actual account beneficiary before enabling collection.
3. Run node --test payments.test.js, then launch node merchant.js as a supervised service. It sends a Firestore heartbeat every ten seconds and polls pending requests. This consumes database and provider quotas. Live use requires merchant approval and may incur charges.
4. Open a shared restaurant order, save it without a tip and reopen it. Choose UPI. A fixed-amount provider QR is issued for that order. After capture, check the payment ID and save the bill. Client access allows order requests but cannot write provider results. Do not treat a manually entered RRN or a client ledger row as independent payment proof.

## Reconciliation

If a QR times out, do not collect twice. Check the original QR, amount and payment ID in the provider dashboard. An interrupted creation stays in creating for manual investigation. A closed unpaid request can enter review. Confirm provider status before choosing a different payment method. If the service is disabled, reconcile outstanding requests before removing the settings/provider document. This worker checks payment capture at checkout, not eventual settlement, chargebacks or subsequent refunds. Credit notes record an already issued refund. They do not move money.

## Reference

[Razorpay QR creation](https://razorpay.com/docs/api/qr-codes/create/) and [payment lookup](https://razorpay.com/docs/api/qr-codes/fetch-payments/).
