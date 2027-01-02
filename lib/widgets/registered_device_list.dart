import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/registered_devices_provider.dart';
import '../services/registered_devices_service.dart';

class RegisteredDeviceList extends ConsumerStatefulWidget {
  const RegisteredDeviceList({
    super.key,
    required this.owner,
    required this.history,
  });
  final String owner;
  final bool history;

  @override
  ConsumerState<RegisteredDeviceList> createState() =>
      _RegisteredDeviceListState();
}

class _RegisteredDeviceListState extends ConsumerState<RegisteredDeviceList> {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = registeredDevicesProvider(widget.owner);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => ref.invalidate(provider),
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh status'),
          ),
        ),
        ref
            .watch(provider)
            .when(
              skipLoadingOnRefresh: true,
              loading:
                  () => const LinearProgressIndicator(
                    semanticsLabel: 'Loading registered devices',
                  ),
              error:
                  (error, _) => Text(
                    error is DeviceListFailure
                        ? error.message
                        : 'Could not load registered devices. Refresh to retry.',
                  ),
              data: (items) {
                final visible =
                    items
                        .where(
                          (device) =>
                              widget.history
                                  ? device.presence != DevicePresence.online
                                  : device.presence == DevicePresence.online,
                        )
                        .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!widget.history)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Apps reporting a heartbeat within 90 seconds. This does not guarantee a model or project is running.',
                        ),
                      ),
                    if (visible.isEmpty)
                      Text(
                        widget.history
                            ? 'No offline or unknown registered devices.'
                            : 'No devices are currently reporting a connection. Open Buildify on an enrolled phone or Windows PC.',
                      ),
                    for (final device in visible)
                      Card(
                        child: ListTile(
                          leading: Icon(
                            device.platform == 'windows'
                                ? Icons.computer_outlined
                                : Icons.smartphone_outlined,
                          ),
                          title: Text(device.name),
                          subtitle: Text(_subtitle(context, device)),
                          trailing: Text(switch (device.presence) {
                            DevicePresence.online => 'Connected',
                            DevicePresence.offline => 'Offline',
                            DevicePresence.revoked => 'Revoked',
                            DevicePresence.unknown => 'Status unknown',
                          }),
                        ),
                      ),
                  ],
                );
              },
            ),
      ],
    );
  }

  String _subtitle(BuildContext context, RegisteredDevice device) {
    final platform = device.platform == 'windows' ? 'Windows' : 'Android';
    final last = device.lastHeartbeat?.toLocal();
    final shortId = device.id.substring(0, 13);
    if (last == null) {
      return '$platform · No heartbeat received\nDevice ID: $shortId';
    }
    final labels = MaterialLocalizations.of(context);
    return '$platform · Last seen ${labels.formatCompactDate(last)}, ${labels.formatTimeOfDay(TimeOfDay.fromDateTime(last))}\nDevice ID: $shortId';
  }
}
