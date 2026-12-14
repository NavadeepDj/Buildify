import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/device_presence_agent.dart';
import '../services/management_account_service.dart';
import '../services/registered_devices_service.dart';
import '../widgets/device_enrollment_panel.dart';
import 'hosted_account_provider.dart';
import 'management_account_provider.dart';

final registeredDevicesServiceProvider = Provider<RegisteredDevicesService?>((
  ref,
) {
  final config = ref.watch(managementApiConfigProvider);
  final client = ref.watch(hostedClientProvider);
  if (config == null || client == null) return null;
  return RegisteredDevicesService(
    config: config,
    sessions: SupabaseManagementSessionSource(client),
  );
});

final registeredDevicesProvider = FutureProvider.autoDispose
    .family<List<RegisteredDevice>, String>((ref, owner) async {
      final account = ref.watch(hostedAccountProvider).asData?.value;
      if (account?.id != owner) {
        throw const DeviceListFailure(
          'Sign in to see your registered devices.',
        );
      }
      final service = ref.watch(registeredDevicesServiceProvider);
      if (service == null) {
        throw const DeviceListFailure(
          'Cloud device status is unavailable in this build.',
        );
      }
      final timer = Timer(const Duration(seconds: 20), ref.invalidateSelf);
      ref.onDispose(timer.cancel);
      return service.fetch(owner);
    });

final devicePresenceAgentProvider = Provider<void>((ref) {
  final owner = ref.watch(hostedAccountProvider).asData?.value?.id;
  final service = ref.watch(deviceEnrollmentServiceProvider);
  if (owner == null || service == null) return;
  final agent = DevicePresenceAgent(send: () => service.heartbeat(owner));
  final lifecycle = _PresenceLifecycle(agent);
  WidgetsBinding.instance.addObserver(lifecycle);
  lifecycle.didChangeAppLifecycleState(
    WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed,
  );
  ref.onDispose(() {
    WidgetsBinding.instance.removeObserver(lifecycle);
    agent.dispose();
  });
});

class _PresenceLifecycle extends WidgetsBindingObserver {
  _PresenceLifecycle(this.agent);
  final DevicePresenceAgent agent;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final desktop = !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
    agent.setActive(
      desktop
          ? state != AppLifecycleState.detached
          : state == AppLifecycleState.resumed,
    );
  }
}
