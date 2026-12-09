import 'dart:convert';

import 'package:buildify_flutter/providers/device_catalog_provider.dart';
import 'package:buildify_flutter/providers/hosted_account_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'catalog queries use the active account, page devices and scope projects to a host',
    () async {
      const owner = '6c909e1a-dd05-47aa-90ac-3d983e45118e';
      final expires = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
      String part(Map<String, Object> value) =>
          base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
      final token =
          '${part({'alg': 'HS256'})}.${part({'sub': owner, 'role': 'authenticated', 'exp': expires})}.test';
      var devicePages = 0;
      var projectPages = 0;
      final client = SupabaseClient(
        'https://catalog.example.test',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          final path = request.url.path;
          final params = request.url.queryParameters;
          final Object result;
          if (path == '/auth/v1/token') {
            result = {
              'access_token': token,
              'refresh_token': 'test-refresh',
              'expires_in': 3600,
              'token_type': 'bearer',
              'user': {
                'id': owner,
                'aud': 'authenticated',
                'email': 'owner@example.test',
                'created_at': '2026-01-01T00:00:00Z',
                'app_metadata': {},
                'user_metadata': {},
              },
            };
          } else {
            expect(request.headers['Authorization'], 'Bearer $token');
            expect(params['user_id'], 'eq.$owner');
            if (path == '/rest/v1/account_devices') {
              expect(params['offset'], devicePages == 0 ? '0' : '100');
              expect(params['limit'], '100');
              result = List.generate(
                devicePages++ == 0 ? 100 : 1,
                (i) => {
                  'device_id': 'device-$devicePages-$i',
                  'device_name': 'Phone $i',
                  'platform': 'android',
                  'last_seen_at': '2026-01-01T12:00:00Z',
                },
              );
            } else {
              expect(path, '/rest/v1/account_projects');
              expect(params['device_id'], 'eq.device-1-0');
              projectPages++;
              result = [
                {'project_id': 'prj', 'project_name': 'Library'},
              ];
            }
          }
          return http.Response(
            jsonEncode(result),
            200,
            request: request,
            headers: {'Content-Type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final container = ProviderContainer(
        overrides: [hostedClientProvider.overrideWithValue(client)],
      );
      addTearDown(container.dispose);
      await client.auth.signInWithPassword(
        email: 'owner@example.test',
        password: 'synthetic',
      );
      expect(
        await container.read(catalogDevicesProvider(owner).future),
        hasLength(101),
      );
      final projects = await container.read(
        catalogProjectsProvider((
          accountId: owner,
          deviceId: 'device-1-0',
        )).future,
      );
      expect(projects.single.name, 'Library');
      await expectLater(
        container.read(catalogDevicesProvider('different-owner').future),
        throwsStateError,
      );
      expect(devicePages, 2);
      expect(projectPages, 1);
    },
  );
}
