import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/hosted_account_provider.dart';
import '../providers/management_account_provider.dart';
import '../services/device_enrollment_service.dart';
import '../services/management_account_service.dart';

final deviceEnrollmentServiceProvider = Provider<DeviceEnrollmentService?>((
  ref,
) {
  const environment = String.fromEnvironment(
    'BUILDIFY_ENV',
    defaultValue: 'development',
  );
  if (environment != 'development' || kIsWeb) {
    return null;
  }
  final platform = switch (defaultTargetPlatform) {
    TargetPlatform.android => DeviceEnrollmentPlatform.android,
    TargetPlatform.windows => DeviceEnrollmentPlatform.windows,
    _ => null,
  };
  if (platform == null) return null;
  final config = ref.watch(managementApiConfigProvider);
  final client = ref.watch(hostedClientProvider);
  if (config == null || client == null) return null;
  return DeviceEnrollmentService(
    config: config,
    sessions: SupabaseManagementSessionSource(client),
    platform: platform,
  );
});

class DeviceEnrollmentPanel extends ConsumerWidget {
  const DeviceEnrollmentPanel({super.key, required this.owner});
  final String owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(deviceEnrollmentServiceProvider);
    if (service == null) return const SizedBox.shrink();
    return _EnrollmentForm(
      key: ValueKey((owner, service)),
      owner: owner,
      service: service,
    );
  }
}

class _EnrollmentForm extends StatefulWidget {
  const _EnrollmentForm({
    super.key,
    required this.owner,
    required this.service,
  });
  final String owner;
  final DeviceEnrollmentService service;

  @override
  State<_EnrollmentForm> createState() => _EnrollmentFormState();
}

class _EnrollmentFormState extends State<_EnrollmentForm> {
  late final _name = TextEditingController(
    text: widget.service.platform.defaultName,
  );
  late Future<LocalDeviceEnrollment> _savedDevice = widget.service.localState(
    widget.owner,
  );
  bool _busy = false;
  bool _revoking = false;
  bool _verified = false;
  bool _failed = false;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run({required bool revoke}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _revoking = revoke;
      _message = null;
      _failed = false;
    });
    String message;
    var succeeded = false;
    try {
      if (revoke) {
        await widget.service.revoke(widget.owner);
        message = 'Device registration revoked.';
      } else {
        await widget.service.verifyOrRegister(widget.owner, _name.text);
        message = 'The server verified this device’s saved credential.';
      }
      succeeded = true;
    } on DeviceEnrollmentFailure catch (error) {
      message = error.message;
    } catch (_) {
      message = 'Device enrollment could not be completed. Try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _revoking = false;
      _message = message;
      _failed = !succeeded;
      _verified = succeeded && !revoke;
      _savedDevice = widget.service.localState(widget.owner);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LocalDeviceEnrollment>(
      future: _savedDevice,
      builder: (context, snapshot) {
        final saved = snapshot.data == LocalDeviceEnrollment.saved;
        final pending = snapshot.data == LocalDeviceEnrollment.pending;
        final enabled =
            !_busy &&
            snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            Text(
              'Device enrollment',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (snapshot.connectionState != ConnectionState.done)
              const Text('Checking saved registration…')
            else if (snapshot.hasError)
              const Text(
                'Secure credential storage is unavailable. Check this device and reopen the account screen.',
              )
            else if (saved && _verified)
              const Text(
                'Verified by the server in this session. This does not indicate whether the device is online.',
              )
            else if (saved)
              const Text(
                'A registration is saved on this device. Verify its credential with the server.',
              )
            else if (pending)
              const Text(
                'Registration is saved on this device. Retry the same request to confirm it. The device name cannot change during retry.',
              )
            else
              TextField(
                controller: _name,
                enabled: enabled,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Device name'),
              ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: enabled ? () => _run(revoke: false) : null,
                  child: Text(switch (snapshot.data) {
                    LocalDeviceEnrollment.saved =>
                      _busy && !_revoking ? 'Verifying…' : 'Verify device',
                    LocalDeviceEnrollment.pending =>
                      _busy ? 'Retrying…' : 'Retry registration',
                    _ => _busy ? 'Registering…' : 'Register this device',
                  }),
                ),
                if (saved)
                  TextButton(
                    onPressed: enabled ? () => _run(revoke: true) : null,
                    child: Text(
                      _revoking ? 'Revoking…' : 'Revoke registration',
                    ),
                  ),
              ],
            ),
            if (_message != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  _message!,
                  style:
                      _failed
                          ? TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          )
                          : null,
                ),
              ),
          ],
        );
      },
    );
  }
}
