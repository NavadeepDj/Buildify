import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/device_catalog_provider.dart';

class AccountDeviceCatalog extends ConsumerStatefulWidget {
  const AccountDeviceCatalog({super.key, required this.accountId});
  final String accountId;

  @override
  ConsumerState<AccountDeviceCatalog> createState() =>
      _AccountDeviceCatalogState();
}

class _AccountDeviceCatalogState extends ConsumerState<AccountDeviceCatalog> {
  String? _selected;
  bool _history = false;

  @override
  void didUpdateWidget(covariant AccountDeviceCatalog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accountId != widget.accountId) {
      _selected = null;
      _history = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final devices = catalogDevicesProvider(widget.accountId);
    final selection = (accountId: widget.accountId, deviceId: _selected ?? '');
    final data = ref.watch(devices);
    final seenNames = <(String, String)>{};
    final duplicateNames = <(String, String)>{};
    for (final item in data.asData?.value ?? <CatalogDevice>[]) {
      final key = (item.platform, item.name);
      if (!seenNames.add(key)) duplicateNames.add(key);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              label: Text('Connected devices'),
              icon: Icon(Icons.devices_outlined),
            ),
            ButtonSegment(
              value: true,
              label: Text('History'),
              icon: Icon(Icons.history),
            ),
          ],
          selected: {_history},
          onSelectionChanged:
              (selection) => setState(() {
                _history = selection.single;
                _selected = null;
              }),
        ),
        const SizedBox(height: 16),
        if (!_history)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.wifi_find_outlined),
                  SizedBox(height: 12),
                  Text('Live connection status unavailable'),
                  SizedBox(height: 8),
                  Text(
                    'The service does not report which devices are online yet. Open History to view previously synced devices.',
                  ),
                ],
              ),
            ),
          ),
        if (_history) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh devices'),
              onPressed:
                  data.isLoading
                      ? null
                      : () {
                        ref.invalidate(devices);
                        if (_selected != null) {
                          ref.invalidate(catalogProjectsProvider(selection));
                        }
                      },
            ),
          ),
          data.when(
            skipLoadingOnRefresh: false,
            loading:
                () => const LinearProgressIndicator(
                  semanticsLabel: 'Loading devices',
                ),
            error:
                (_, _) => const Text(
                  'Could not load devices. Check your connection and refresh.',
                ),
            data:
                (items) =>
                    items.isEmpty
                        ? const Text(
                          'No synced phones yet. Open Buildify on a phone and sign in with this account.',
                        )
                        : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Previously synced phones. Last synced is the latest catalog update, not a connection or disconnection time. Windows registrations are not shown yet.',
                              ),
                            ),
                            for (final item in items)
                              Card(
                                child: Column(
                                  children: [
                                    ListTile(
                                      leading: const Icon(
                                        Icons.smartphone_outlined,
                                      ),
                                      title: Text(item.name),
                                      subtitle: Tooltip(
                                        message: 'Full device ID: ${item.id}',
                                        child: Text(
                                          _deviceSubtitle(
                                            context,
                                            item,
                                            repeated: duplicateNames.contains((
                                              item.platform,
                                              item.name,
                                            )),
                                          ),
                                        ),
                                      ),
                                      trailing: Icon(
                                        item.id == _selected
                                            ? Icons.expand_less
                                            : Icons.expand_more,
                                      ),
                                      selected: item.id == _selected,
                                      onTap:
                                          () => setState(
                                            () =>
                                                _selected =
                                                    item.id == _selected
                                                        ? null
                                                        : item.id,
                                          ),
                                    ),
                                    if (item.id == _selected)
                                      _ProjectNames(selection: selection),
                                  ],
                                ),
                              ),
                          ],
                        ),
          ),
        ],
      ],
    );
  }

  String _timestamp(BuildContext context, DateTime date) {
    final local = date.toLocal();
    final labels = MaterialLocalizations.of(context);
    return '${labels.formatCompactDate(local)}, ${labels.formatTimeOfDay(TimeOfDay.fromDateTime(local), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
  }

  String _deviceSubtitle(
    BuildContext context,
    CatalogDevice device, {
    required bool repeated,
  }) {
    final platform = switch (device.platform) {
      'android' => 'Android',
      'ios' => 'iOS',
      _ => device.platform,
    };
    final text =
        '$platform · Last synced ${_timestamp(context, device.synced)}';
    final shortId =
        device.id.length > 13 ? device.id.substring(0, 13) : device.id;
    return repeated ? '$text\nDevice ID: $shortId' : text;
  }
}

class _ProjectNames extends ConsumerWidget {
  const _ProjectNames({required this.selection});
  final DeviceSelection selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = catalogProjectsProvider(selection);
    return ref
        .watch(provider)
        .when(
          skipLoadingOnRefresh: false,
          loading:
              () => const LinearProgressIndicator(
                semanticsLabel: 'Loading projects',
              ),
          error:
              (_, _) => ListTile(
                title: const Text('Could not load projects'),
                trailing: TextButton(
                  onPressed: () => ref.invalidate(provider),
                  child: const Text('Retry'),
                ),
              ),
          data:
              (projects) =>
                  projects.isEmpty
                      ? const ListTile(
                        title: Text('No synced projects on this phone'),
                      )
                      : Column(
                        children: [
                          for (final project in projects)
                            ListTile(
                              leading: const Icon(Icons.folder_outlined),
                              title: Text(project.name),
                            ),
                        ],
                      ),
        );
  }
}
