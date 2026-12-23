import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'hosted_account_provider.dart';

typedef CatalogDevice =
    ({String id, String name, String platform, DateTime synced});
typedef CatalogProject = ({String id, String name});
typedef DeviceSelection = ({String accountId, String deviceId});

// Use the authenticated client and the existing owner-scoped catalog policies.
// Stable primary-key ordering keeps page boundaries independent of renames.
Future<List<T>> _readPages<T>(
  SupabaseClient? client,
  String owner,
  PostgrestFilterBuilder<List<Map<String, dynamic>>> Function(SupabaseClient)
  query,
  String idColumn,
  T Function(Map<String, dynamic>) parse,
) async {
  if (client == null) throw StateError('Cloud access is unavailable.');
  final result = <T>[];
  const size = 100;
  for (var start = 0; ; start += size) {
    if (client.auth.currentUser?.id != owner) {
      throw StateError('Account changed.');
    }
    final rows = await query(client)
        .eq('user_id', owner)
        .order(idColumn)
        .range(start, start + size - 1)
        .timeout(const Duration(seconds: 12));
    if (client.auth.currentUser?.id != owner) {
      throw StateError('Account changed.');
    }
    result.addAll(rows.map(parse));
    if (rows.length < size) return result;
  }
}

final catalogDevicesProvider = FutureProvider.autoDispose
    .family<List<CatalogDevice>, String>((ref, owner) async {
      final devices = await _readPages<CatalogDevice>(
        ref.watch(hostedClientProvider),
        owner,
        (client) => client
            .from('account_devices')
            .select('device_id, device_name, platform, last_seen_at'),
        'device_id',
        (row) => (
          id: row['device_id'] as String,
          name: row['device_name'] as String,
          platform: row['platform'] as String,
          synced: DateTime.parse(row['last_seen_at'] as String),
        ),
      );
      return devices..sort((a, b) => b.synced.compareTo(a.synced));
    });

final catalogProjectsProvider = FutureProvider.autoDispose
    .family<List<CatalogProject>, DeviceSelection>((ref, selection) async {
      final projects = await _readPages<CatalogProject>(
        ref.watch(hostedClientProvider),
        selection.accountId,
        (client) => client
            .from('account_projects')
            .select('project_id, project_name')
            .eq('device_id', selection.deviceId),
        'project_id',
        (row) => (
          id: row['project_id'] as String,
          name: row['project_name'] as String,
        ),
      );
      return projects..sort((a, b) => a.name.compareTo(b.name));
    });
