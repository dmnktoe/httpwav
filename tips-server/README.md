# tips server

A Cloudflare Worker that takes tips for httpwav through Stripe. The website and the Mac app call it; it holds the only secret key.

| Path | Called by | Does |
| --- | --- | --- |
| `POST /payments` | website | creates the payment that Stripe's Apple Pay button confirms |
| `POST /apple-pay/session` | Mac app | gets the merchant session that Apple requires on macOS |
| `POST /apple-pay/payments` | Mac app | hands the Apple Pay token to Stripe and charges the tip |

Tips are in euros, from 1 to 500. Test it with `npm test`.

Until the steps below are done, the website and the Mac app show no tip button.

## Website

1. Deploy with `npx wrangler deploy`, then store the key with `npx wrangler secret put STRIPE_SECRET_KEY`. Start with a test key.
2. Register `httpwav.yl33ly.dev` under [payment method domains](https://dashboard.stripe.com/settings/payment_method_domains) in Stripe.
3. Put the address of the worker into `data-tip-server` and the publishable key into `data-tip-key` in `docs/index.html`.

## Mac app

Needs a paid Apple Developer account and an app signed with that team. An ad hoc signed build can't use Apple Pay.

1. Create a merchant id in the developer account.
2. Create its **payment processing certificate** with the signing request from Stripe's [Apple Pay settings](https://dashboard.stripe.com/settings/ios_certificates) and upload it there.
3. Create its **merchant identity certificate** with a signing request of your own (RSA 2048), convert it to PEM and upload it with its key: `npx wrangler mtls-certificate upload --cert merchant.pem --key merchant.key --name httpwav-merchant`.
4. Add the certificate to `wrangler.jsonc` and fill in `APPLE_MERCHANT_ID` and `APPLE_TEAM_ID`, then deploy again:

   ```json
   "mtls_certificates": [{ "binding": "MERCHANT_IDENTITY", "certificate_id": "…" }]
   ```

5. Set `TIPS_SERVER_URL` and `APPLE_PAY_MERCHANT_ID` in `Config/Mac.xcconfig`. Write the address as `https:/$()/…`, because `//` starts a comment there.

## Protection

The limit of 10 requests a minute counts for each address and Cloudflare location. Open payment forms attract people who test stolen cards, so keep Stripe Radar on.

The Mac app's payment uses the `pk_token` parameters of `/v1/tokens`, as Stripe's iOS SDK does. Stripe has no SDK for macOS and doesn't document them.
