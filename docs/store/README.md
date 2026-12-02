# Store listing material

Images (made by `make_store_images.py` from `docs/screenshots`): `en/`, `ar/`, `fr/` hold 1290x2796 phone
images (the App Store 6.7-inch size; Google Play accepts it as a phone screenshot) and, for en and ar,
`macos-menubar.png` at 2560x1600 (the Mac App Store size). They are marketing images over real screens, not
captures from a device. The first three are the most important in each language.

Required links: privacy policy `https://muslimn.apps.feeef.dev/privacy/` (also `/ar/privacy/`, `/fr/privacy/`),
support and marketing `https://muslimn.apps.feeef.dev`, source `https://github.com/feeefapp/muslimn`.

## Listing text

| | English | العربية | Français |
|---|---|---|---|
| Name | Muslimn | مسلمٌ | Muslimn |
| Subtitle (30) | Quran, prayer times, qibla | القرآن والمواقيت والقبلة | Coran, prières, qibla |
| Short (Play, 80) | The Quran, prayer times and qibla, offline. No account, no tracking. | القرآن ومواقيت الصلاة والقبلة بلا إنترنت. بلا حساب ولا تتبّع. | Coran, horaires de prière et qibla, hors ligne. Sans compte ni pistage. |
| Keywords (100) | quran,prayer times,salah,qibla,adhan,hijri,islam,offline | قرآن,مواقيت,صلاة,قبلة,أذان,هجري | coran,prière,salat,qibla,adhan,hijri,islam,hors ligne |

Long description: reuse the feature cards on the website home page (`site/build.py`, `feats`).

## Answers the stores ask for

- Data collected: none. No tracking, no ads, no analytics, no third-party SDKs.
- Account: optional Feeef sign-in; no feature depends on it. (If a store asks for in-app account deletion, the
  app deletes its local tokens and profile on sign-out; the Feeef account itself is managed at feeef.org.)
- Permissions: notifications and, on Android, exact alarms and boot completed (prayer reminders). Motion and
  compass sensors for the qibla. No location permission.
- Encryption: HTTPS only, for the optional sign-in; no custom cryptography for user data.
- Content rating: religious content, no user-generated content, no ads.
- Category: Lifestyle (App Store), Lifestyle (Play); or Reference.
