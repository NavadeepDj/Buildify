import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/hosted_account_provider.dart';
import '../providers/management_account_provider.dart';
import '../services/device_enrollment_service.dart';
import '../services/management_account_service.dart';

final _enrollmentServiceProvider = Provider<DeviceEnrollmentService?>((ref) {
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
    final service = ref.watch(_enrollmentServiceProvider);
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
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run({required bool revoke}) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    String message;
    try {
      if (revoke) {
        await widget.service.revoke(widget.owner);
        message = 'Device registration revoked.';
      } else {
        await widget.service.verifyOrRegister(widget.owner, _name.text);
        message = 'The server verified this device’s saved credential.';
      }
    } on DeviceEnrollmentFailure catch (error) {
      message = error.message;
    } catch (_) {
      message = 'Device enrollment could not be completed. Try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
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
            !_busy && snapshot.connectionState == ConnectionState.done;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            Text(
              'Device enrollment',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (snapshot.hasError)
              const Text('Could not read the saved enrollment.')
            else if (saved)
              const Text('This device has a saved registration.')
            else if (pending)
              const Text('A registration is waiting to be confirmed.')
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
                    LocalDeviceEnrollment.saved => 'Verify device',
                    LocalDeviceEnrollment.pending => 'Retry registration',
                    _ => 'Register this device',
                  }),
                ),
                if (saved)
                  TextButton(
                    onPressed: enabled ? () => _run(revoke: true) : null,
                    child: const Text('Revoke registration'),
                  ),
              ],
            ),
            if (_message != null)
              Semantics(liveRegion: true, child: Text(_message!)),
          ],
        );
      },
    );
  }
}
