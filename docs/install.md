# Installing Lock in bb with TestFlight

With your paid Apple Developer account (the same one Mo Money uses), the `TestFlight` workflow signs every build and uploads it to TestFlight. A new build is made on every push to `main`. One is also made on the 1st of each month, so the installed build never reaches TestFlight's 90-day limit.

Until the four secrets below are set, the workflow skips the upload and only the CI checks run.

## One-time setup (signed in to Apple)

1. **App ID:** developer.apple.com → Certificates, IDs & Profiles → Identifiers → **+** → App IDs → App.
   - Description: `Lock in bb`.
   - Bundle ID: Explicit, `app.lockinbb.ios`.
   - If Apple says that ID is taken, use something unique like `com.<yourname>.lockinbb`. Then set the repository variable `BUNDLE_ID` to it: GitHub → Settings → Secrets and variables → Actions → Variables.
2. **App record:** appstoreconnect.apple.com → Apps → **+** → New App.
   - Platform: iOS.
   - Name: "Lock in bb", or a variant if Apple says it's taken (e.g. "Lock in bb Personal"). On the phone it shows as "Lock in bb".
   - Language: English (UK).
   - Bundle ID: the one from step 1.
   - SKU: `lock-in-bb`.
   - User Access: Limited.
3. **GitHub secrets:** use the same values as Mo Money. In this repo on github.com go to Settings → Secrets and variables → Actions → **New repository secret**, and add:
   - `APPLE_TEAM_ID`: your 10-character Team ID (developer.apple.com → Account → Membership details).
   - `ASC_KEY_ID`: the App Store Connect API key's Key ID.
   - `ASC_ISSUER_ID`: the Issuer ID shown above the list of keys.
   - `ASC_KEY_P8`: the whole contents of the `AuthKey_XXXXXXXXXX.p8` file.

   If you no longer have the `.p8` file, make a new key: App Store Connect → Users and Access → Integrations → App Store Connect API → Team Keys → **+**, with Access **Admin**. Remember to update Mo Money's `ASC_*` secrets too if you revoke the old key.

   From a Mac with the GitHub CLI you can instead run:
   ```sh
   gh secret set APPLE_TEAM_ID -R seetil/lock-in-bb
   gh secret set ASC_KEY_ID    -R seetil/lock-in-bb
   gh secret set ASC_ISSUER_ID -R seetil/lock-in-bb
   gh secret set ASC_KEY_P8    -R seetil/lock-in-bb < ~/Downloads/AuthKey_XXXXXXXXXX.p8
   ```
4. GitHub → Actions → **TestFlight** → **Run workflow**. When it finishes and Apple has processed the build (10–30 minutes), it appears in the **TestFlight** app on your iPhone. You're automatically an internal tester as the account holder.

## Your data

Tasks are saved on the iPhone, so installing a new TestFlight build keeps them. To move them to another phone, or to be extra safe, use **Settings (gear icon) → Save a backup to Files**, and **Restore a backup** on the other phone.
