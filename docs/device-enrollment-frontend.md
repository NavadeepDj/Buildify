# Device enrollment frontend handoff

Tracking [device enrollment #84](https://github.com/NavadeepDj/Buildify/issues/84)
and [remote management UI #91](https://github.com/NavadeepDj/Buildify/issues/91).

## What works today

The development management service accepts enrollment for any confirmed
development account. The Android pilot APK registered one physical phone and
saved its credential using Android Keystore-backed encryption. The development
database showed one active device. On 2026-12-09, the Android phone verified
its saved credential after a full process restart and another sign-in, without
creating a duplicate registration. Automatic account session restoration is
still being investigated. The Windows
release enrolled the PC and successfully verified its saved credential after
a full restart. Development showed one active registration per platform.

Open **Your account → Device enrollment** on an Android or Windows pilot build.
See the [Android setup](hosted-development.md#android-device-enrollment-pilot)
and the [Windows build and restart check](windows-development.md#device-enrollment-pilot).
Use a confirmed development account for live testing. UI development and automated
tests should use fake responses and test accounts. The project catalog can still
sync independently through `public.account_devices` and `public.account_projects`.
Their IDs cannot be used as management enrollment IDs.

## Where to work

- [Hosted account page](../lib/pages/hosted_account_page.dart) mounts the pilot panel.
- [Enrollment panel](../lib/widgets/device_enrollment_panel.dart) owns presentation.
  It is available on Android and Windows development builds with hosted Auth
  and management configuration.
- [Enrollment service](../lib/services/device_enrollment_service.dart) handles
  local state, requests, retry, and error mapping. Keep credentials behind this
  service. Give widgets only the state and messages they need.
- [Android credential storage](../android/app/src/main/kotlin/com/example/buildify_flutter/DeviceEnrollmentStorage.kt)
  uses Keystore-backed encrypted storage. [Windows credential storage](../windows/runner/device_enrollment_storage.cpp)
  uses Windows Credential Manager with a separate entry per project and account.
  Keep raw credentials out of UI, logs, screenshots, and regular preferences.

## Frontend work to pick up

1. Polish the current account panel. Cover loading, first registration,
   saved-but-unverified, in-progress, verified, and revoked states. Reuse the
   account page's styling. Preserve local hosting access when the backend or
   secure storage is unavailable.
2. Keep registration explicit. A pending registration already has a saved
   enrollment ID, name, and credential. Retry that exact request after a
   timeout or lost response. Explain that the name is fixed while retrying.
3. Keep **Verify device** available after restart. A locally saved registration
   means the local installation has a credential. Show verified status only after the server
   confirms that credential. Device identity verification is a point-in-time
   check. It gives no ongoing online or hosting status.
4. Surface actionable feedback for sign-in required, account ineligible, storage
   unavailable, network failure, throttling, and credential rejection. Disable
   duplicate actions while one is running. Keep the saved record on ambiguous
   failures. On acknowledged revocation, clear the local record.
5. Add widget coverage for these states. Reuse or extract a narrow presentation
   seam for fake enrollment actions if needed. Leave cryptography, token
   handling, and the native storage boundary in the existing service and bridge.

For cross-device UI #91, use clearly labeled fixtures while the real device
list, project ownership and sync, heartbeat, and command queue are being built.
Live device lists, rename, rotation, and remote start/stop are outside the
deployed pilot. [Draft contract PR #117](https://github.com/NavadeepDj/Buildify/pull/117)
describes broader proposed behavior.

## Deployed pilot API

Calls go to the configured management function on the same Supabase origin.
The existing Flutter service supplies the publishable gateway key. The pilot
routes accept native app requests.

- `POST /v1/devices` uses the confirmed owner's session. It accepts the
  enrollment ID, display name, platform (`android` or `windows`), `v1` protocol, empty capabilities
  list, and the generated secret. A successful first request or identical retry
  returns HTTP 201 and device metadata.
- `GET /v1/agent/device` verifies the saved device credential and returns the
  device ID, protocol version, and credential version.
- `POST /v1/devices/{device_id}/revoke` uses the owner's session and returns the
  revoked record. A repeated valid revocation returns the same revoked state.

The backend stores credential digests in `buildify_private.management_devices`.
Access to this table stays behind the management service. The app uses the
routes above for enrollment.

## Verification

```bash
flutter test test/device_enrollment_service_test.dart test/hosted_account_ui_test.dart test/management_account_ui_test.dart
```

For a real-device check, register once, fully close and reopen the app, and
select **Verify device**. The same device must verify without registering again.
Check a failed request can be retried without a duplicate registration. Use a
disposable registration to test revocation and report only redacted results.
