import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:buildify_flutter/pages/host_project_wizard.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:buildify_flutter/services/github_auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final width in [360.0, 1334.0]) {
    testWidgets(
      'repository picker at width $width filters by owner and search',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final now = DateTime.now();
        var refreshed = false;
        await tester.pumpWidget(
          MaterialApp(
            home: HostProjectSelectPage(
              repositories: [
                GithubRepository(
                  1,
                  'alice/site',
                  'dev',
                  language: 'HTML',
                  visibility: 'Public',
                  updatedAt: now.subtract(const Duration(days: 730)),
                ),
                GithubRepository(
                  2,
                  'alice/mobile',
                  'main',
                  language: 'Dart',
                  visibility: 'Private',
                  updatedAt: now,
                ),
                const GithubRepository(
                  3,
                  'team/tools',
                  'stable',
                  isOrganization: true,
                ),
              ],
              onRefresh: () => refreshed = true,
              onManage: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Public'), findsOneWidget);
        expect(find.text('Private'), findsOneWidget);
        expect(find.text('2 years ago'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('mobile')).dy,
          lessThan(tester.getTopLeft(find.text('site')).dy),
        );
        expect(find.text('tools'), findsNothing);
        await tester.enterText(find.byType(TextField), 'SITE');
        await tester.pump();
        expect(find.text('mobile'), findsNothing);
        expect(find.text('HTML'), findsOneWidget);
        if (width < 850) {
          await tester.tap(find.text('alice'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(CheckedPopupMenuItem<String>, 'team'),
          );
          await tester.pumpAndSettle();
        } else {
          expect(find.text('ORGANIZATIONS'), findsOneWidget);
          await tester.tap(find.text('team'));
          await tester.pumpAndSettle();
        }
        expect(find.text('tools'), findsOneWidget);
        expect(find.text('site'), findsNothing);
        if (width < 850) await tester.tap(find.text('team'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Refresh repositories'));
        await tester.pumpAndSettle();
        expect(refreshed, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'import opens setup with selected repository and branch on a phone',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: HostProjectSelectPage(
              repositories: const [
                GithubRepository(1, 'alice/portfolio', 'production'),
              ],
              onManage: () {},
              onRefresh: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Import'));
      await tester.pumpAndSettle();
      expect(find.text('Set up portfolio'), findsOneWidget);
      expect(find.text('production'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Save and import'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Save and import').hitTestable(), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, 1000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Change').first);
      await tester.pumpAndSettle();
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pumpAndSettle();
      expect(find.text('Project name'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Branch to deploy'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('production'), findsOneWidget);
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'GitHub connection explains repository selection before authorization',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      await tester.pumpWidget(const MaterialApp(home: GithubConnectPage()));
      await tester.pumpAndSettle();
      expect(find.textContaining('Only select repositories'), findsOneWidget);
      const client = String.fromEnvironment('GITHUB_CLIENT_ID');
      const slug = String.fromEnvironment('GITHUB_APP_SLUG');
      if (client.isEmpty && slug.isEmpty) {
        expect(GithubAuthService.clientId, 'Iv23li9c3KkaFbZbf1sr');
        expect(
          GithubAuthService.installationUrl.toString(),
          'https://github.com/apps/hostanyy/installations/new',
        );
      } else if (client.isEmpty || slug.isEmpty) {
        expect(GithubAuthService.configured, isFalse);
        expect(
          find.textContaining('require a configured GitHub App'),
          findsOneWidget,
        );
        return;
      } else {
        expect(GithubAuthService.clientId, client);
        expect(GithubAuthService.slug, slug);
      }
      expect(find.text('Import from Git'), findsOneWidget);
      expect(find.text('Continue with GitHub').hitTestable(), findsOneWidget);
    },
  );
  if (GithubAuthService.configured) {
    testWidgets(
      'Android opens both GitHub steps in a tab and copies only the user code',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        const channel = MethodChannel('buildify.ai/github-tab');
        final messenger = tester.binding.defaultBinaryMessenger;
        final events = <String>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          events.add(
            call.method == 'close' ? 'close' : call.arguments as String,
          );
          return true;
        });
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            events.add(call.arguments['text'] as String);
          }
          return null;
        });
        await http.runWithClient(
          () async {
            await tester.pumpWidget(
              const MaterialApp(home: GithubConnectPage()),
            );
            await tester.pumpAndSettle();
            await tester.pump();
            await tester.tap(find.text('Continue with GitHub'));
            await tester.pump();
            await tester.pump();
            await tester.tap(find.text('Copy code and open GitHub'));
            await tester.pump();
            expect(
              find.text('Approve on GitHub to return to HostAny.'),
              findsOneWidget,
            );
            expect(events, ['ABCD-EFGH', 'https://github.com/login/device']);
            await tester.pump(const Duration(seconds: 5));
            await tester.pumpAndSettle();
            expect(events.last, 'close');
            expect(find.text('Choose a repository'), findsOneWidget);
            await tester.tap(find.text('Choose repositories on GitHub'));
            await tester.pump();
            expect(events.last, GithubAuthService.installationUrl.toString());
            await tester.pump(const Duration(seconds: 3));
            await tester.pumpAndSettle();
            expect(events.last, 'close');
            expect(find.text('new-site'), findsOneWidget);
            expect(find.text('Import'), findsOneWidget);
          },
          () => MockClient((request) async {
            final path = request.url.path;
            if (path == '/login/device/code') {
              return http.Response(
                '{"user_code":"ABCD-EFGH","device_code":"private","expires_in":900}',
                200,
              );
            }
            if (path == '/login/oauth/access_token')
              return http.Response('{"access_token":"test"}', 200);
            if (path == '/user/installations') {
              return http.Response(
                jsonEncode({
                  'installations': [
                    if (events.contains(
                      GithubAuthService.installationUrl.toString(),
                    ))
                      {
                        'id': 1,
                        'app_slug': GithubAuthService.slug,
                        'repository_selection': 'selected',
                        'permissions': {'contents': 'read'},
                      },
                  ],
                }),
                200,
              );
            }
            expect(path, '/user/installations/1/repositories');
            return http.Response(
              '{"repositories":[{"id":8,"full_name":"org/new-site"}]}',
              200,
            );
          }),
        );
      },
    );
  }

  testWidgets(
    'access watcher ignores unchanged membership and stops after cancellation',
    (tester) async {
      var calls = 0;
      var cancelled = false;
      final service = GithubAuthService(
        client: MockClient((request) async {
          if (request.url.path == '/user/installations') {
            return http.Response(
              jsonEncode({
                'installations': [
                  {
                    'id': 1,
                    'app_slug': GithubAuthService.slug,
                    'repository_selection': 'selected',
                    'permissions': {'contents': 'read'},
                  },
                ],
              }),
              200,
            );
          }
          calls++;
          return http.Response(
            jsonEncode({
              'repositories': [
                {'id': calls, 'full_name': 'owner/site'},
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);
      final result = service.waitForAccessChange('token', const [
        GithubRepository(1, 'owner/site', 'main'),
      ], () => cancelled);
      await tester.pump(const Duration(seconds: 3));
      expect(calls, 1);
      await tester.pump(const Duration(seconds: 4));
      expect((await result)!.single.id, 2);
      final next = service.waitForAccessChange(
        'token',
        const [],
        () => cancelled,
      );
      cancelled = true;
      await tester.pump(const Duration(seconds: 3));
      expect(await next, isNull);
      expect(calls, 2);
    },
  );
  testWidgets('access watcher detects revocation of the last repository', (
    tester,
  ) async {
    final service = GithubAuthService(
      client: MockClient(
        (_) async => http.Response('{"installations":[]}', 200),
      ),
    );
    addTearDown(service.close);
    final result = service.waitForAccessChange('token', const [
      GithubRepository(7, 'team/project', 'main'),
    ], () => false);
    await tester.pump(const Duration(seconds: 3));
    expect(await result, isEmpty);
  });

  testWidgets('unchanged access times out without further requests', (
    tester,
  ) async {
    var requests = 0;
    final service = GithubAuthService(
      client: MockClient((_) async {
        requests++;
        return http.Response('{"installations":[]}', 200);
      }),
    );
    addTearDown(service.close);
    final result = service.waitForAccessChange('token', const [], () => false);
    await tester.pump(const Duration(minutes: 3));
    expect(await result, isNull);
    final count = requests;
    expect(count, greaterThan(0));
    await tester.pump(const Duration(seconds: 15));
    expect(requests, count);
  });

  for (final selection in ['all', 'selected']) {
    test(
      'refuses $selection installation with excessive permissions',
      () async {
        final auth = GithubAuthService(
          client: MockClient((request) async {
            expect(request.url.path, '/user/installations');
            return http.Response(
              jsonEncode({
                'installations': [
                  {
                    'id': 1,
                    'app_slug': GithubAuthService.slug,
                    'repository_selection': selection,
                    'permissions': {
                      'contents': selection == 'all' ? 'read' : 'write',
                    },
                  },
                ],
              }),
              200,
            );
          }),
        );
        addTearDown(auth.close);
        await expectLater(auth.repositories('token'), throwsException);
      },
    );
  }
  if (GithubAuthService.configured) {
    test(
      'device flow uses no OAuth scope and a removed repo cannot be cloned',
      () async {
        FlutterSecureStorage.setMockInitialValues({
          GithubAuthService.tokenKey: 'current',
          'github_oauth_token': 'old',
        });
        final auth = GithubAuthService(
          client: MockClient((request) async {
            if (request.method == 'POST') {
              expect(request.bodyFields, {
                'client_id': GithubAuthService.clientId,
              });
              return http.Response('{}', 200);
            }
            expect(request.url.path, '/user/installations');
            return http.Response('{"installations":[]}', 200);
          }),
        );
        addTearDown(auth.close);
        await auth.begin();
        await expectLater(
          auth.authorizeClone(const GithubRepository(1, 'org/site', 'main')),
          throwsException,
        );
        expect(
          await GithubAuthService.storage.read(key: 'github_oauth_token'),
          isNull,
        );
      },
    );
  }
  test('expired authorization clears the invalid session', () async {
    FlutterSecureStorage.setMockInitialValues({
      GithubAuthService.tokenKey: 'expired',
    });
    final auth = GithubAuthService(
      client: MockClient((_) async => http.Response('{}', 401)),
    );
    addTearDown(auth.close);
    await expectLater(auth.repositories('expired'), throwsException);
    expect(
      await GithubAuthService.storage.read(key: GithubAuthService.tokenKey),
      isNull,
    );
  });

  test(
    'loads all pages with authentication, including private repositories',
    () async {
      final pages = <int>[];
      final service = GithubAuthService(
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer test-token');
          if (request.url.path == '/user/installations') {
            return http.Response(
              jsonEncode({
                'installations': [
                  {
                    'id': 42,
                    'app_slug': GithubAuthService.slug,
                    'repository_selection': 'selected',
                    'permissions': {'contents': 'read'},
                  },
                  {
                    'id': 43,
                    'app_slug': GithubAuthService.slug,
                    'suspended_at': 'today',
                  },
                  {'id': 44, 'app_slug': 'other-app'},
                ],
              }),
              200,
            );
          }
          expect(request.url.path, '/user/installations/42/repositories');
          final page = int.parse(request.url.queryParameters['page']!);
          pages.add(page);
          return http.Response(
            jsonEncode({
              'repositories':
                  page == 1
                      ? List.generate(
                        100,
                        (i) => {
                          'id': i,
                          'full_name': 'owner/repo$i',
                          'private': true,
                        },
                      )
                      : [
                        {
                          'id': 100,
                          'default_branch': 'dev',
                          'full_name': 'owner/last',
                          'language': 'Python',
                          'updated_at': '2026-01-16T12:00:00Z',
                          'pushed_at': '2026-01-15T10:00:00Z',
                          'owner': {
                            'type': 'Organization',
                            'avatar_url':
                                'https://avatars.githubusercontent.com/u/123',
                          },
                          'private': false,
                        },
                      ],
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);
      final repos = await service.repositories('test-token');
      expect(repos.length, 101);
      expect(pages, [1, 2]);
      expect(repos.first.name, 'owner/repo0');
      expect(repos.last.branch, 'dev');
      expect(repos.last.name, 'owner/last');
      expect(repos.first.visibility, 'Private');
      expect(repos.last.visibility, 'Public');
      expect(repos.last.language, 'Python');
      expect(repos.last.updatedAt, DateTime.utc(2026, 1, 16, 12));
      expect(repos.last.pushedAt, DateTime.utc(2026, 1, 15, 10));
      expect(repos.last.isOrganization, isTrue);
      expect(repos.first.pushedAt, isNull);
      expect(repos.first.isOrganization, isFalse);
      expect(
        repos.last.avatarUrl,
        'https://avatars.githubusercontent.com/u/123',
      );
    },
  );

  test(
    'surfaces permission and rate limit failures instead of showing an empty list',
    () async {
      final service = GithubAuthService(
        client: MockClient((_) async => http.Response('{}', 403)),
      );
      addTearDown(service.close);
      await expectLater(service.repositories('token'), throwsException);
    },
  );

  test('cancelled authorization does not make a token request', () async {
    final service = GithubAuthService(
      client: MockClient((_) async {
        fail('Cancelled authorization must not contact GitHub');
      }),
    );
    addTearDown(service.close);
    expect(await service.poll({'expires_in': 900}, () => true), isNull);
  });
}
