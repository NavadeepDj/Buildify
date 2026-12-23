import 'dart:io';
import 'package:buildify_flutter/services/native_git_checkout.dart';
import 'package:buildify_flutter/services/git_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('clone a public GitHub branch through the native worker', () async {
    final root = await Directory.systemTemp.createTemp('buildify-https-');
    addTearDown(() => root.delete(recursive: true));
    await GitService.cloneSelected(
      repository: 'octocat/Hello-World',
      token: 'public-test',
      branch: 'master',
      localPath: root.path,
    );
    expect(File(p.join(root.path, 'README')).existsSync(), isTrue);
    expect(Directory(p.join(root.path, '.git')).existsSync(), isFalse);
  }, skip: Platform.environment['BUILDIFY_GIT_HTTPS_TEST'] != '1');

  test('rejects malformed GitHub names before using credentials', () async {
    for (final name in [
      'owner/repo?redirect',
      'owner/repo/extra',
      'owner/..',
      'evil.com:443/foo',
    ]) {
      await expectLater(
        GitService.cloneSelected(
          repository: name,
          token: 'test',
          branch: 'main',
          localPath: 'unused',
        ),
        throwsArgumentError,
      );
    }
  });
  test('native checkout selects the requested branch and strips history', () {
    final root = Directory.systemTemp.createTempSync('buildify-checkout-');
    addTearDown(() => root.deleteSync(recursive: true));
    final source = root.createTempSync('source-');
    void git(List<String> args) {
      final result = Process.runSync(
        'git',
        args,
        workingDirectory: source.path,
      );
      expect(result.exitCode, 0, reason: result.stderr.toString());
    }

    git(['init', '-b', 'main']);
    final index = File(p.join(source.path, 'index.html'));
    for (final branch in ['main', 'feature/site']) {
      if (branch != 'main') git(['checkout', '-b', branch]);
      index.writeAsStringSync(branch);
      git(['add', 'index.html']);
      git([
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.org',
        'commit',
        '--no-gpg-sign',
        '-m',
        'site',
      ]);
    }
    final output = p.join(root.path, 'checkout');
    NativeGitCheckout.checkout(source.path, output, 'main', 'test');
    expect(File(p.join(output, 'index.html')).readAsStringSync(), 'main');
    expect(Directory(p.join(output, '.git')).existsSync(), isFalse);
  }, skip: Platform.environment['BUILDIFY_NATIVE_GIT_TEST'] != '1');
}
