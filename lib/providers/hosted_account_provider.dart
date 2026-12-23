import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/hosted_account_service.dart';

final hostedClientProvider = Provider<SupabaseClient?>((ref) => null);
final hostedStartupMessageProvider = Provider<String?>((ref) => null);
final hostedSessionPersistenceProvider =
    Provider<Future<void> Function(String session)?>((ref) => null);
final hostedSessionRemovalProvider = Provider<Future<void> Function()?>(
  (ref) => null,
);
final hostedAccountServiceProvider = Provider<AccountService>(
  (ref) => HostedAccountService(
    ref.watch(hostedClientProvider),
    persistSession: ref.watch(hostedSessionPersistenceProvider),
    removeSession: ref.watch(hostedSessionRemovalProvider),
  ),
);
final hostedAccountProvider = StreamProvider<HostedAccount?>(
  (ref) => ref.watch(hostedAccountServiceProvider).accountChanges,
);
