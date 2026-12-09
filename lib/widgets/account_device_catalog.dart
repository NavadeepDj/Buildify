import 'package:flutter/material.dart';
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

  @override
  Widget build(BuildContext context) {
    final devices = catalogDevicesProvider(widget.accountId);
    final selection = (accountId: widget.accountId, deviceId: _selected ?? '');
    final data = ref.watch(devices);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                        children: [
                          for (final item in items)
                            Card(
                              child: Column(
                                children: [
                                  ListTile(
                                    leading: const Icon(
                                      Icons.smartphone_outlined,
                                    ),
                                    title: Text(item.name),
                                    subtitle: Text(
                                      '${item.platform == 'ios' ? 'iOS' : 'Android'} · Last synced ${_timestamp(context, item.synced)}',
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
    );
  }

  String _timestamp(BuildContext context, DateTime date) {
    final local = date.toLocal();
    final labels = MaterialLocalizations.of(context);
    return '${labels.formatCompactDate(local)}, ${labels.formatTimeOfDay(TimeOfDay.fromDateTime(local), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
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
