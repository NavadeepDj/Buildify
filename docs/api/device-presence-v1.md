# Registered devices and app connectivity

Tracking: [#173](https://github.com/NavadeepDj/Buildify/issues/173).
Extends the existing Android/Windows development enrollment pilot. This does not
complete all heartbeat/runtime work in #85 or remote controls in #91.

## User behavior

Sign in with the same confirmed account on both installations. In Devices,
explicitly register each installation if it is not already registered. The app
then sends a credential-authenticated heartbeat roughly every 30–35 seconds.
Windows continues reporting while its window is unfocused/minimized; Android
reports while the app is in the foreground. Sleep, termination and network loss
eventually expire presence. This feature does not keep Android alive in the
background or wake a sleeping host.

Connected devices contains fresh registered Android and Windows devices. After
90 seconds without a heartbeat a device appears offline in History; a device
that has never sent one shows Status unknown. Revoked devices stay in History.
The UI polls every 20 seconds while displayed and re-evaluates deadlines every
5 seconds. It uses server observation time and a monotonic elapsed timer, with
request latency subtracted, rather than trusting either device's wall clock.
The list refreshes at most 20 seconds after a successful new heartbeat.

The existing mobile catalog remains a separately labelled legacy project history.
Its installation IDs are not management enrollment IDs, so the app does not merge
them by display name or pretend they share project/ownership authority. Source and
model files remain local. App connectivity does not imply a healthy project/model.

## API addition

Native app routes under the existing configured management function:

- `GET /v1/devices[?after=<uuid>]`: confirmed user session, returns only that
  account's registrations. Pages have at most 100 entries in stable ID order.
  The only query field is a single `after`; owner selectors are rejected.
- `POST /v1/agent/heartbeat`: existing scoped device bearer, empty body. Uses
  server receipt time. An owner JWT cannot substitute for a device credential.

Both use the existing request envelope, matching X-Request-ID, no-store, rate
limits, deadlines, error/redaction behavior and project public gateway key.
Credentials/digests never appear in list responses. Wrong/revoked device
credentials are rejected. The new privileged SQL RPCs are service-role only;
there are no app-role grants on the private enrollment table.

List response `data` example (synthetic):

```json
{
  "server_time": "2026-12-14T10:00:00Z",
  "devices": [{
    "id": "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
    "display_name": "Windows PC",
    "platform": "windows",
    "status": "active",
    "last_heartbeat_at": "2026-12-14T09:59:40Z",
    "online_until": "2026-12-14T10:01:10Z"
  }],
  "next_cursor": null
}
```

`status` is `active` or `revoked`; it is registration status. Both heartbeat
timestamps are null before the first heartbeat. `online_until` is null for a
revoked registration. Heartbeat response `data` contains `id`, `server_time`
and `online_until`, with a 90-second lease.

The client bounds response bytes, rejects malformed/duplicate IDs and deadlines,
refreshes a rejected user token once and discards results after account changes.
Heartbeat work has one in-flight request, 60/120-second network backoff plus up
to 5 seconds jitter, and cancels timers on sign-out/disposal. Credential or missing
endpoint rejection stops that agent until app resume/restart; manual enrollment
and credential repair remain explicit.

## Backend rollout and validation

Private backend implementation belongs in `hostany-management`. Apply its new
`20261214000000_device_presence.sql` after existing enrollment migrations, then
deploy the matching management handler to the development project. Existing
enrollment routes and the public foundation contract pin remain unchanged.
The public client needs no new public configuration or secret.

Before backend deployment the app shows an explicit service-update message and
keeps legacy phone history available. Repository code/builds alone do not update
hosted Supabase. A deployment must not use production credentials or reset the
hosted database. Use an additive migration; roll back application behavior by
restoring the previous handler/build, keeping the new nullable column/RPCs until
a reviewed cleanup.

Validate with synthetic accounts: enroll Android and Windows, observe fresh
heartbeats on both, close/background the phone and confirm it expires after 90
seconds plus UI refresh, then resume and confirm reconnection. Repeat with laptop
sleep/network loss, a revoked credential and a second account. Catalog-only
records must never appear connected. Record real results separately from mock
tests; credentials, device IDs and personal account details stay out of reports.

Typical load per visible active installation is about two heartbeat requests
and three list requests per minute. The existing shared ingress/account limiter
must be sized by the backend owner for the number of active installations;
throttling is surfaced rather than weakening authorization.
