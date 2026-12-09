# Remote start and stop pilot

The first queue slice is for one approved persistent project on an enrolled
Windows host. An authenticated owner on a second device can request `start`
or `stop`. The Windows agent checks for a command and reports the observed
outcome. The backend implementation is development-only and the feature flag
defaults off. There is no deployed two-device app flow yet.

Tracking [queue #87](https://github.com/NavadeepDj/Buildify/issues/87),
[host execution #88](https://github.com/NavadeepDj/Buildify/issues/88),
and [remote UI #91](https://github.com/NavadeepDj/Buildify/issues/91).

## Authentication and routes

Use the same Supabase project and native management endpoint as enrollment.
Send the publishable project key in `apikey` and use the appropriate
`Authorization: Bearer …`. Owner routes take a verified user session.
Agent routes take the credential from that Windows installation's enrollment.
The backend checks both the enrolled device and the approved project binding
when claiming a command. The owner UI sees the binding's target ID and device
name. The local project ID is returned only to the claimed host.

- `GET /v1/remote-pilot/target` returns `{ "target": null }` or a target
  with `id` and `device_name` under `data`.
- `POST /v1/remote-pilot/commands` takes the target ID, a client-generated
  request UUID, and the operation. An accepted request returns HTTP 202.
- `GET /v1/remote-pilot/commands/{id}` reads that command's current outcome.
- `POST /v1/remote-pilot/agent/claim` takes an empty body. Its `data.command`
  is null when idle. A claim adds `local_project_id`, `lease_id`, and
  `lease_until` to the command.
- `POST /v1/remote-pilot/agent/commands/{id}/result` takes `lease_id`
  and a `result` of `running`, `stopped`, `failed`, or `unknown`.

For example, an owner submits this JSON using the target ID the service returned
and a UUID generated for this button press:

```json
{
  "target_id": "11111111-1111-4111-8111-111111111111",
  "request_id": "22222222-2222-4222-8222-222222222222",
  "operation": "start"
}
```

The command representation under `data` contains `id`, `target_id`,
`operation`, `state`, `expires_at`, and nullable `result_code`.
The response envelope also carries the server's `request_id`. The UI should
reuse its original client request ID and payload after an ambiguous submit
failure. Reusing an ID with changed inputs returns HTTP 409. Another open
command for the target also returns HTTP 409.

## Outcomes and host behavior

- `queued` means the server accepted the request. `claimed` means the host
  took it. Show success only on `succeeded`, with `running` or `stopped`
  matching the requested operation.
- An unclaimed request becomes `expired` after 90 seconds. A claim's lease
  lasts up to 30 seconds and ends no later than the original expiry.
- A claim that loses its lease becomes `unknown`. The backend never returns
  it to the queue. A lost lease or explicit `unknown` report blocks new
  commands on that binding. Check the host before retiring the binding and
  provisioning a replacement.
- A revoked device cannot claim or report results. Revocation or retiring a
  binding prevents future claims. A request already delivered to an agent
  may finish before the agent observes the change.

The host adapter must require explicit local approval of the **exact** Windows
device and project before polling. The first runtime integration should use a
disposable persistent static-site project with a local listener and no build
command. Before starting, check that the project still matches the approved
configuration. Serialize remote and manual lifecycle changes so remote start
cannot replace an unrelated active session. Remote stop must match the active
project and must never delete it. The existing runtime can automatically stop
another project, publish a tunnel, and delete ephemeral projects. The adapter
needs explicit guards for these behaviors before any real command is enabled.

## Frontend and verification handoff

Build around the target lookup, submit, and status calls above. Keep queued,
claimed, succeeded, failed, expired, and unknown visually distinct. No target
means this account has no approved host project. A completed command proves
the outcome reported for that operation. Device presence is a separate feature.

The local backend integration test exercises the API and PostgreSQL using
synthetic identities and starts and stops a real loopback HTTP fixture. The
next field test needs an explicitly approved persistent Windows project and
the Android controller. Record the same command ID in the owner UI and host
outcome, verify the local listener responds after start, then verify the
listener stops while the project remains saved.
