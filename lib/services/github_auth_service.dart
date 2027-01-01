import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class GithubAuthService {
  GithubAuthService({http.Client? client}) : client = client ?? http.Client();
  final http.Client client;
  // These are public GitHub App identifiers. Plain Flutter builds (including
  // IDE launches) have no defines, and CI can supply two empty strings.
  // Never pair a custom client ID with a different app's installation URL.
  static const _clientOverride = String.fromEnvironment('GITHUB_CLIENT_ID');
  static const _slugOverride = String.fromEnvironment('GITHUB_APP_SLUG');
  static const _useDefault = _clientOverride == '' && _slugOverride == '';
  static const clientId =
      _useDefault ? 'Iv23li9c3KkaFbZbf1sr' : _clientOverride;
  static const slug = _useDefault ? 'hostanyy' : _slugOverride;
  static const storage = FlutterSecureStorage();
  static const tokenKey = 'github_app_token_$clientId';
  static bool get configured =>
      clientId.isNotEmpty &&
      RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9-]*$').hasMatch(slug);
  static Uri get installationUrl =>
      Uri.https('github.com', '/apps/$slug/installations/new');

  Future<String?> session() async {
    // Never reuse a broad OAuth App credential after upgrading.
    await storage.delete(key: 'github_oauth_token');
    if (!configured) {
      throw Exception(
        'This build needs a GitHub App client ID and slug. See docs/github-oauth.md.',
      );
    }
    return storage.read(key: tokenKey);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, String> body,
  ) async {
    final response = await client
        .post(
          Uri.https('github.com', path),
          headers: {'Accept': 'application/json'},
          body: body,
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception('GitHub authorization failed (${response.statusCode}).');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> begin() async {
    if (!configured) {
      throw Exception(
        'Configure GITHUB_CLIENT_ID and enable device flow in your GitHub App.',
      );
    }
    final data = await _post('/login/device/code', {'client_id': clientId});
    if (data['error'] != null) {
      throw Exception('GitHub could not start authorization: ${data['error']}');
    }
    return data;
  }

  Future<String?> poll(
    Map<String, dynamic> device,
    bool Function() cancelled,
  ) async {
    var interval = (device['interval'] as int?) ?? 5;
    final deadline = DateTime.now().add(
      Duration(seconds: device['expires_in'] as int),
    );
    while (DateTime.now().isBefore(deadline) && !cancelled()) {
      await Future<void>.delayed(Duration(seconds: interval));
      if (cancelled()) return null;
      final data = await _post('/login/oauth/access_token', {
        'client_id': clientId,
        'device_code': device['device_code'] as String,
        'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
      });
      if (cancelled()) return null;
      if (data['access_token'] is String) {
        final token = data['access_token'] as String;
        if (token.isEmpty) {
          throw Exception('GitHub returned an empty access token.');
        }
        await storage.write(key: tokenKey, value: token);
        return token;
      }
      switch (data['error']) {
        case 'authorization_pending':
          continue;
        case 'slow_down':
          interval += 5;
          continue;
        case 'access_denied':
          throw Exception('GitHub authorization was declined.');
        case 'expired_token':
        case 'token_expired':
          throw Exception('The code expired. Please try again.');
        default:
          throw Exception('GitHub authorization failed: ${data['error']}');
      }
    }
    if (cancelled()) return null;
    throw Exception('The code expired. Please try again.');
  }

  Stream<Map<String, dynamic>> _pages(
    String token,
    String path,
    String key,
    bool Function()? cancelled,
  ) async* {
    for (var page = 1; ; page++) {
      if (cancelled?.call() == true) return;
      final request =
          http.Request(
              'GET',
              Uri.https('api.github.com', path, {
                'per_page': '100',
                'page': '$page',
              }),
            )
            ..followRedirects = false
            ..headers.addAll({
              'Authorization': 'Bearer $token',
              'Accept': 'application/vnd.github+json',
            });
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));
      if (cancelled?.call() == true) return;
      if (response.statusCode == 401) {
        await storage.delete(key: tokenKey);
        throw Exception('GitHub session expired. Connect again.');
      }
      if (response.statusCode != 200) {
        throw Exception(
          'Cannot load GitHub access (${response.statusCode}). Check app permissions or retry later.',
        );
      }
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final items = (data[key] as List).cast<Map<String, dynamic>>();
      yield* Stream.fromIterable(items);
      if (items.length < 100) break;
    }
  }

  Future<List<GithubRepository>> repositories(String token) =>
      _repositories(token, null);

  Future<List<GithubRepository>> _repositories(
    String token,
    bool Function()? cancelled,
  ) async {
    final result = <int, GithubRepository>{};
    await for (final installation in _pages(
      token,
      '/user/installations',
      'installations',
      cancelled,
    )) {
      if (installation['suspended_at'] != null ||
          installation['app_slug'] != slug) {
        continue;
      }
      if (installation['repository_selection'] != 'selected') {
        throw Exception(
          'In GitHub installation settings, change All repositories to Only select repositories, save and try again.',
        );
      }
      if (installation['permissions']?['contents'] != 'read') {
        throw Exception(
          'The GitHub App requires read-only Contents permission. Check installation settings.',
        );
      }
      final id = installation['id'] as int;
      await for (final repo in _pages(
        token,
        '/user/installations/$id/repositories',
        'repositories',
        cancelled,
      )) {
        if (repo['disabled'] == true || repo['permissions']?['pull'] == false) {
          continue;
        }
        final repository = GithubRepository.fromJson(repo);
        result[repository.id] = repository;
      }
    }
    return result.values.toList();
  }

  /// Only a change in repository IDs confirms that access was edited.
  Future<List<GithubRepository>?> waitForAccessChange(
    String token,
    List<GithubRepository> previous,
    bool Function() cancelled,
  ) async {
    final ids = previous.map((repo) => repo.id).toSet();
    var expired = false;
    bool stopped() => expired || cancelled();

    Future<List<GithubRepository>?> watch() async {
      var seconds = 3;
      while (!stopped()) {
        await Future<void>.delayed(Duration(seconds: seconds));
        if (stopped()) return null;
        final current = await _repositories(token, stopped);
        if (stopped()) return null;
        if (current.length != ids.length ||
            current.any((repo) => !ids.contains(repo.id))) {
          return current;
        }
        if (seconds < 10) seconds++;
      }
      return null;
    }

    return watch().timeout(
      const Duration(minutes: 3),
      onTimeout: () {
        expired = true;
        return null;
      },
    );
  }

  Future<String> authorizeClone(GithubRepository selected) async {
    final token = await session();
    if (token == null ||
        !(await repositories(token)).any(
          (repo) => repo.id == selected.id && repo.name == selected.name,
        )) {
      throw Exception(
        'Repository access changed. Return to GitHub and refresh access.',
      );
    }
    return token;
  }

  void close() => client.close();
}

class GithubRepository {
  const GithubRepository(
    this.id,
    this.name,
    this.branch, {
    this.language,
    this.updatedAt,
    this.pushedAt,
    this.isOrganization = false,
    this.visibility,
    this.avatarUrl,
  });

  factory GithubRepository.fromJson(Map<String, dynamic> data) {
    final avatar = Uri.tryParse(data['owner']?['avatar_url'] as String? ?? '');
    final visibility = switch (data['visibility']) {
      'private' => 'Private',
      'internal' => 'Internal',
      'public' => 'Public',
      _ => switch (data['private']) {
        true => 'Private',
        false => 'Public',
        _ => null,
      },
    };
    return GithubRepository(
      data['id'] as int,
      data['full_name'] as String,
      data['default_branch'] as String? ?? 'main',
      language: data['language'] as String?,
      updatedAt: DateTime.tryParse(data['updated_at'] as String? ?? ''),
      pushedAt: DateTime.tryParse(data['pushed_at'] as String? ?? ''),
      isOrganization: data['owner']?['type'] == 'Organization',
      visibility: visibility,
      avatarUrl:
          avatar?.scheme == 'https' &&
                  avatar?.host == 'avatars.githubusercontent.com'
              ? avatar.toString()
              : null,
    );
  }

  final int id;
  final String name;
  final String branch;
  final String? language;
  final DateTime? updatedAt;
  final DateTime? pushedAt;
  final bool isOrganization;
  final String? visibility;
  final String? avatarUrl;
  String get owner => name.split('/').first;
  String get shortName => name.split('/').last;
}
