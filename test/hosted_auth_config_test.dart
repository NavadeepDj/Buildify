import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:buildify_flutter/services/hosted_auth_config.dart';

void main() {
  HostedAuthConfig? parse(
    String key, {
    String url = 'https://test-project.supabase.co',
    String environment = 'development',
  }) => HostedAuthConfig.parse(
    environment: environment,
    url: url,
    publishableKey: key,
  );

  test(
    'Android debug startup reads validated settings without build flags',
    () async {
      final result = await HostedAuthConfig.load(
        androidDebug: true,
        readDebugAsset:
            () async => jsonEncode({
              'SUPABASE_URL': 'https://test-project.supabase.co',
              'SUPABASE_PUBLISHABLE_KEY': 'sb_publishable_test_fixture',
              'MANAGEMENT_API_URL':
                  'https://test-project.supabase.co/functions/v1/management',
            }),
      );
      expect(result.auth?.environment, 'development');
      expect(result.auth?.url, 'https://test-project.supabase.co');
      expect(result.managementUrl, endsWith('/functions/v1/management'));
      final local = await HostedAuthConfig.load(
        androidDebug: true,
        readDebugAsset: () async => '{}',
      );
      expect(local.auth, isNull);
      expect(local.managementUrl, isEmpty);
    },
  );

  test('non-debug startup never reads the development asset', () async {
    await HostedAuthConfig.load(
      androidDebug: false,
      readDebugAsset: () => throw StateError('Unexpected development settings'),
    );
  });

  test(
    'debug generator validates input and clears stale settings when removed',
    () async {
      final temp = await Directory.systemTemp.createTemp('hostany-config-');
      addTearDown(() => temp.delete(recursive: true));
      final input = File('${temp.path}/config.json');
      final output = File('${temp.path}/assets/hostany-debug.json');
      Future<ProcessResult> generate() => Process.run('dart', [
        'tool/validate_hosted_config.dart',
        input.path,
        '--debug-asset',
        output.path,
      ], runInShell: Platform.isWindows);
      final settings = {
        'BUILDIFY_ENV': 'development',
        'SUPABASE_URL': 'https://test-project.supabase.co',
        'SUPABASE_PUBLISHABLE_KEY': 'sb_publishable_test_fixture',
        'GITHUB_CLIENT_ID': 'unrelated',
      };
      await input.writeAsString(jsonEncode(settings));
      expect((await generate()).exitCode, 0);
      final asset = jsonDecode(await output.readAsString()) as Map;
      expect(
        asset.keys,
        unorderedEquals(['SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY']),
      );
      await input.writeAsString(
        jsonEncode({...settings, 'unexpected': 'private'}),
      );
      final invalid = await generate();
      expect(invalid.exitCode, isNot(0));
      expect(invalid.stderr, isNot(contains('private')));
      await input.delete();
      expect((await generate()).exitCode, 0);
      expect(jsonDecode(await output.readAsString()), isEmpty);
    },
  );

  test('no configured backend remains an explicit local-only build', () {
    expect(
      HostedAuthConfig.parse(
        environment: 'development',
        url: '',
        publishableKey: '',
      ),
      isNull,
    );
  });
  test('accepts public publishable and legacy anon keys', () {
    expect(parse('sb_publishable_test_fixture')?.environment, 'development');
    final payload = base64Url.encode(utf8.encode(jsonEncode({'role': 'anon'})));
    expect(parse('header.$payload.signature'), isNotNull);
  });
  test('rejects server credentials without reflecting their value', () {
    final payload = base64Url.encode(
      utf8.encode(jsonEncode({'role': 'service_role'})),
    );
    for (final key in [
      'sb_secret_private_fixture',
      'header.$payload.signature',
      'sb_publishable_REPLACE_ME',
      '',
      'malformed',
    ]) {
      expect(
        () => parse(key),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message.contains(key) && key.isNotEmpty,
            'does not echo the key',
            false,
          ),
        ),
      );
    }
  });
  test('rejects unsafe origins and unknown environments', () {
    for (final url in [
      'http://test.supabase.co',
      'https://user:password@test.supabase.co',
      'https://test.supabase.co/path',
      'https://test.supabase.co?token=secret',
      'not-a-url',
    ]) {
      expect(
        () => parse('sb_publishable_test_fixture', url: url),
        throwsFormatException,
      );
    }
    expect(
      () => parse('sb_publishable_test_fixture', environment: 'prod'),
      throwsFormatException,
    );
  });
}
