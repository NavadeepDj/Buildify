import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'pages/ai_model_select_page.dart';
import 'pages/hosted_account_page.dart';
import 'pages/projects_home_page.dart';
import 'pages/verification_page.dart';
import 'screens/ai_server_shell.dart';
import 'theme/app_theme.dart';
import 'services/app_route_observer.dart';
import 'providers/hosted_account_provider.dart';
import 'providers/ai_server_provider.dart';
import 'providers/management_account_provider.dart';
import 'services/hosted_auth_config.dart';
import 'services/management_api_config.dart';
import 'services/mobile_catalog_sync.dart';
import 'services/secure_auth_storage.dart';
import 'services/windows_app_storage.dart';
import 'assistant/status_probe_provider.dart';
import 'screens/assistant_setup_screen.dart';
import 'assistant/voice_tool_runtime.dart';
import 'screens/voice_actions_screen.dart';
import 'screens/android_voice_screen.dart';
import 'widgets/voice_overlay_visibility.dart';
import 'pages/host_project_wizard.dart';
import 'pages/project_detail_page.dart';
import 'pages/env_management_page.dart';

final _appNavigatorKey = GlobalKey<NavigatorState>();
final _voiceOverlayObserver = VoiceOverlayRouteObserver();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  await GoogleFonts.pendingFonts([
    GoogleFonts.spaceMono(),
    GoogleFonts.spaceMono(fontWeight: FontWeight.w700),
  ]);
  await configureWindowsAppStorage();
  SupabaseClient? client;
  HostedAuthConfig? authConfig;
  var managementUrl = '';
  SecureAuthStorage? authStorage;
  String? startupMessage;
  try {
    final settings = await HostedAuthConfig.load(
      androidDebug: kDebugMode && Platform.isAndroid,
      readDebugAsset: () => rootBundle.loadString('hostany-debug.json'),
    );
    final config = settings.auth;
    managementUrl = settings.managementUrl;
    authConfig = config;
    if (config != null) {
      authStorage = SecureAuthStorage(projectHost: Uri.parse(config.url).host);
      final supabase = await Supabase.initialize(
        url: config.url,
        publishableKey: config.publishableKey,
        debug: false,
        authOptions: FlutterAuthClientOptions(
          localStorage: authStorage,
          pkceAsyncStorage: SecurePkceStorage(
            projectHost: Uri.parse(config.url).host,
          ),
          // Initial hosted flow uses email codes; callback support is separate.
          detectSessionInUri: false,
        ),
      );
      client = supabase.client;
    }
  } on FormatException {
    startupMessage =
        'Account configuration is invalid in this build. Local hosting is still available.';
  } catch (_) {
    startupMessage =
        'Account sign-in could not start. Restart the app to retry, or continue locally.';
  }
  ManagementApiConfig? managementConfig;
  String? managementMessage;
  try {
    managementConfig = ManagementApiConfig.parse(managementUrl, authConfig);
  } on FormatException {
    managementMessage =
        'Cloud profile settings are invalid in this build. Local hosting is still available.';
  }
  runApp(
    ProviderScope(
      overrides: [
        hostedClientProvider.overrideWithValue(client),
        hostedStartupMessageProvider.overrideWithValue(startupMessage),
        hostedSessionPersistenceProvider.overrideWithValue(
          authStorage?.persistSession,
        ),
        hostedSessionRemovalProvider.overrideWithValue(
          authStorage?.removePersistedSession,
        ),
        managementApiConfigProvider.overrideWithValue(managementConfig),
        managementStartupMessageProvider.overrideWithValue(managementMessage),
      ],
      child: const BuildifyApp(),
    ),
  );
}

final _mobileCatalogSyncProvider = Provider<void>((ref) {
  final client = ref.watch(hostedClientProvider);
  if (client == null || !(Platform.isAndroid || Platform.isIOS)) return;
  final sync = MobileCatalogSync(
    client,
    () => ref.read(embeddedBackendProvider),
  );
  ref.onDispose(sync.dispose);
});

class BuildifyApp extends ConsumerWidget {
  const BuildifyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(_mobileCatalogSyncProvider);
    final signedIn = ref.watch(hostedAccountProvider).asData?.value != null;
    final voiceBridge = ref.watch(statusProbeProvider);
    final pendingVoiceRequests = ref.watch(pendingVoiceRequestsProvider);
    ref.listen(voiceSetupRequestsProvider, (previous, next) {
      if (previous == next) return;
      _appNavigatorKey.currentState?.pushNamed('/voice-setup');
    });
    ref.listen(voiceNavigationProvider, (previous, next) {
      if (next == null || previous == next) return;
      Widget page;
      switch (next.page) {
        case 'wizard':
          page = const HostProjectSourcePage();
        case 'project':
          page = ProjectDetailPage(projectId: next.projectId!);
        case 'environment':
          page = EnvManagementPage(projectId: next.projectId!);
        default:
          page = const VoiceActionsScreen();
      }
      _appNavigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          settings:
              page is VoiceActionsScreen
                  ? const RouteSettings(name: '/voice-actions')
                  : null,
          builder: (_) => page,
        ),
      );
    });

    return MaterialApp(
      navigatorKey: _appNavigatorKey,
      navigatorObservers: [_voiceOverlayObserver, appRouteObserver],
      debugShowCheckedModeBanner: false,
      title: 'HostAny',
      builder: (context, child) {
        final showCall =
            signedIn &&
            !kIsWeb &&
            Theme.of(context).platform == TargetPlatform.android;
        final showRequests = voiceBridge.asData?.value != null;
        const shortcutBottom = 76.0;
        const shortcutHeight = 56.0;
        const shortcutGap = 8.0;
        final callBottom =
            showRequests
                ? shortcutBottom + shortcutHeight + shortcutGap
                : shortcutBottom;
        final clearance =
            showCall || showRequests
                ? (showCall ? callBottom : shortcutBottom) +
                    shortcutHeight +
                    12.0
                : 0.0;
        return ValueListenableBuilder<bool>(
          valueListenable: voiceOverlaysVisible,
          builder:
              (context, showVoiceOverlays, _) => Stack(
                children: [
                  // Keep the list position stable when a dialog hides the shortcuts.
                  VoiceOverlayInset(
                    bottom: clearance,
                    child: child ?? const SizedBox.shrink(),
                  ),
                  if (showVoiceOverlays && showCall)
                    Positioned(
                      right: 16,
                      bottom: callBottom,
                      child: FloatingActionButton.extended(
                        heroTag: 'android-voice-call',
                        onPressed:
                            () => _appNavigatorKey.currentState?.push(
                              MaterialPageRoute<void>(
                                settings: const RouteSettings(
                                  name: '/voice-call',
                                ),
                                builder: (_) => const AndroidVoiceScreen(),
                              ),
                            ),
                        icon: const Icon(Icons.call_outlined),
                        label: const Text('Call HostAny'),
                      ),
                    ),
                  if (showVoiceOverlays && showRequests)
                    Positioned(
                      right: 16,
                      bottom: shortcutBottom,
                      child: FloatingActionButton.extended(
                        heroTag: null,
                        onPressed:
                            () => _appNavigatorKey.currentState?.push(
                              MaterialPageRoute<void>(
                                settings: const RouteSettings(
                                  name: '/voice-actions',
                                ),
                                builder: (_) => const VoiceActionsScreen(),
                              ),
                            ),
                        icon: Badge(
                          label: Text('$pendingVoiceRequests'),
                          child: const Icon(Icons.record_voice_over_outlined),
                        ),
                        label: const Text('Voice requests'),
                      ),
                    ),
                ],
              ),
        );
      },
      theme: AppTheme.dark,
      initialRoute: '/',
      onGenerateRoute: (settings) {
        final uri = Uri.tryParse(settings.name ?? '') ?? Uri();
        if (uri.path == '/voice-setup') {
          return MaterialPageRoute<void>(
            builder: (_) => const AssistantSetupScreen(),
            settings: settings,
          );
        }
        if (uri.path == '/verify') {
          final token = uri.queryParameters['token'];
          return MaterialPageRoute<void>(
            builder: (_) => VerificationPage(initialToken: token),
            settings: settings,
          );
        }
        if (uri.path == '/ai-server' || uri.path == '/ai-assistant') {
          return MaterialPageRoute<void>(
            builder: (_) => const AiServerShell(),
            settings: settings,
          );
        }
        if (uri.path == '/projects') {
          return MaterialPageRoute<void>(
            builder:
                (ctx) => ProjectsHomePage(
                  onRunAiModel:
                      () => Navigator.of(ctx).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AiModelSelectPage(),
                        ),
                      ),
                  onOpenAiServer:
                      () => Navigator.of(ctx).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AiServerShell(),
                        ),
                      ),
                ),
            settings: settings,
          );
        }
        return MaterialPageRoute<void>(
          builder:
              (_) => HostedAccountGate(
                signedInBuilder:
                    (ctx) => ProjectsHomePage(
                      onRunAiModel:
                          () => Navigator.of(ctx).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const AiModelSelectPage(),
                            ),
                          ),
                      onOpenAiServer:
                          () => Navigator.of(ctx).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const AiServerShell(),
                            ),
                          ),
                    ),
              ),
          settings: settings,
        );
      },
    );
  }
}
