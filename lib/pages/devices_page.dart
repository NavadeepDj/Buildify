import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/ai_server_provider.dart';
import '../providers/hosted_account_provider.dart';
import '../widgets/account_device_catalog.dart';
import '../widgets/device_enrollment_panel.dart';
import '../widgets/voice_overlay_visibility.dart';
import 'hosted_account_page.dart';
import 'project_detail_page.dart';

class DevicesPage extends ConsumerStatefulWidget {
  const DevicesPage({super.key});

  @override
  ConsumerState<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends ConsumerState<DevicesPage> {
  @override
  Widget build(BuildContext context) {
    final account = ref.watch(hostedAccountProvider);
    final accountId = account.asData?.value?.id;
    final projects = ref.watch(backendProjectsProvider);
    final platform = kIsWeb ? 'Browser' : defaultTargetPlatform.name;
    final bottom = VoiceOverlayInset.bottomOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Devices')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 24, 16, bottom + 32),
              children: [
                Text(
                  'This device',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  '${platform[0].toUpperCase()}${platform.substring(1)} · Local projects',
                ),
                const SizedBox(height: 12),
                Card(
                  child: projects.when(
                    loading:
                        () => const LinearProgressIndicator(
                          semanticsLabel: 'Loading local projects',
                        ),
                    error:
                        (_, _) => ListTile(
                          title: const Text('Could not load local projects'),
                          trailing: TextButton(
                            onPressed:
                                () => ref.invalidate(backendProjectsProvider),
                            child: const Text('Retry'),
                          ),
                        ),
                    data:
                        (items) =>
                            items.isEmpty
                                ? const ListTile(
                                  leading: Icon(Icons.folder_open_outlined),
                                  title: Text('No projects on this device'),
                                )
                                : Column(
                                  children: [
                                    for (final project in items)
                                      ListTile(
                                        leading: const Icon(
                                          Icons.folder_outlined,
                                        ),
                                        title: Text(project.name),
                                        subtitle: Text(
                                          project.isLive
                                              ? 'Running'
                                              : 'Stopped',
                                        ),
                                        trailing: const Icon(
                                          Icons.chevron_right,
                                        ),
                                        onTap:
                                            () => Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder:
                                                    (_) => ProjectDetailPage(
                                                      projectId: project.id,
                                                    ),
                                              ),
                                            ),
                                      ),
                                  ],
                                ),
                  ),
                ),
                const SizedBox(height: 32),
                if (accountId != null) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: DeviceEnrollmentPanel(owner: accountId),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                Text(
                  'Account devices',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (accountId != null)
                  AccountDeviceCatalog(
                    key: ValueKey(accountId),
                    accountId: accountId,
                  )
                else if (account.isLoading)
                  const LinearProgressIndicator(
                    semanticsLabel: 'Loading account',
                  )
                else if (account.hasError)
                  TextButton(
                    onPressed: () => ref.invalidate(hostedAccountProvider),
                    child: const Text('Retry account connection'),
                  )
                else if (ref.watch(hostedAccountServiceProvider).isConfigured)
                  ListTile(
                    title: const Text(
                      'Sign in to see your synced phones and projects.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap:
                        () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const HostedAccountPage(),
                          ),
                        ),
                  )
                else
                  const Text('Cloud sign-in is unavailable in this build.'),
                const SizedBox(height: 24),
                Text(
                  'Remote controls',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Remote controls are not available yet. The management service needs device status, project sync, and command support.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
