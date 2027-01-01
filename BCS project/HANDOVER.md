# Business Card Scanner for Android

This source package is ready for a company-owned Android setup. Start with a fresh private repository. Keep the existing developer build and Git history separate. The ZIP contains source, tests, the logo, build files and a database reference. It excludes Firebase project configuration, signing keys, user data and compiled apps.

## First build

1. Install Flutter and Android Studio with the Android SDK. The development build used Flutter 3.50.3 and Dart 3.14.3. Run `flutter doctor -v` and resolve Android toolchain errors. On Windows, extract into a short folder such as `C:\src\BusinessCardScanner`.
2. Use a company-managed [Firebase project](https://firebase.google.com/docs/android/setup). Register the Android package `in.co.opennetwork.businesscardscanner`. Download its **google-services.json** to **android/app/google-services.json**. The Google Services plugin supplies the Android settings. No Firebase CLI, firebase_options.dart or personal account from the developer is required.
3. Enable [Email/Password](https://firebase.google.com/docs/auth/flutter/password-auth) in Firebase Authentication. Check the verification and reset emails with a company test account. Login needs Firebase and a verified email address.
4. The app initializes Firebase App Check. Configure [Play Integrity](https://firebase.google.com/docs/app-check/flutter/default-providers) for the company release. Verify sign-in before enforcing App Check. For enforced services in development, register the company test device's [debug token](https://firebase.google.com/docs/app-check/flutter/debug-provider) privately. Keep tokens out of source control and shared builds.
5. From the folder containing pubspec.yaml run the following commands. On macOS or Linux run `chmod +x android/gradlew` first if needed.

```sh
flutter pub get
flutter test
flutter build apk --debug
```

The test APK is at `build/app/outputs/flutter-apk/app-debug.apk`. Use a fresh test device or emulator to avoid mixing users from different projects. Uninstalling a previous build can erase local records.

## Card processing

The camera and gallery paths use ML Kit Latin text recognition on the device, followed by the local Dart parser. The default build makes no Gemini requests and needs no Gemini key. Authentication and other network features still need connectivity. Review extracted fields before saving.

Optional cloud mode is disabled by default. The company should review data handling, current [Gemini terms](https://ai.google.dev/gemini-api/terms), model availability, costs and permissions before enabling it. Use synthetic data for evaluation. Configure [Firebase AI Logic](https://firebase.google.com/docs/ai-logic/get-started) in the company project if approved.

```sh
flutter test --dart-define=ENABLE_GEMINI=true test/widget_test.dart
flutter run --dart-define=ENABLE_GEMINI=true --dart-define=GEMINI_MODEL=MODEL_ID
```

Replace MODEL_ID with a supported model. Tests use a fake extractor. The optional **Check Gemini** button tests a synthetic example against the live service. **Send to Gemini** sends the recognized card text for that scan. **Keep on device** or closing the dialog uses local processing. A failed request falls back to the local parser. Do not send real contact data to a service whose terms prohibit it.

## Data and integrations

- SQLite database `business_contacts.db`, version 6, is created on the phone. See [schema.sql](docs/schema.sql) and migrations in `lib/features/contacts/contacts_database.dart`. The SQL file is for a fresh reference database only.
- Contacts, history, scan associations and profile details use Firebase user IDs. The phone address book is separate. Changing Firebase projects does not migrate accounts or local records. Agree on an authorized migration before upgrading any existing users.
- WhatsApp and email actions open the user's messaging apps. Automated sending and a shared server database are separate pending integrations. Keep future provider credentials on a company-controlled backend.

## Android release

1. Confirm company ownership of the Firebase project, repository, Play Console entry and signing material. For an existing listing use its authorized upload key. Follow [Flutter signing instructions](https://docs.flutter.dev/deployment/android) for a new listing.
2. Copy `android/key.properties.example` to `android/key.properties`. Fill in the Firebase **project ID**, absolute keystore path, alias and passwords. Keep this file and the keystore private. The release build checks the project ID against google-services.json and uses the company signing configuration. Debug signing is for testing only.
3. Increment the build number in pubspec.yaml when necessary. Run `flutter build appbundle --release` for Play or `flutter build apk --release` for an APK. Verify the signed build on a test device before distribution.

## Acceptance checks

- Register, verify email, sign in, reset password and log out under the company project. Check the new test user in Firebase Authentication.
- After login, scan a synthetic card with connectivity off. Confirm **Local scan · On device** and editable details. Test camera, gallery, crop and rotation.
- Check two people with individual emails and phone numbers. Switch people, edit each and save separately. Test two mobiles, country codes, landline and duplicate merging.
- Check contacts, history, profile photo and the WhatsApp and email drafts. Verify that another account cannot see the first account's in-app history.
- To create a new clean source archive later, run `python tool/company_zip.py CompanySource.zip` with Python 3.10+ and a new filename. Review the contents before sharing.
