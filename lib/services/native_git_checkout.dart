import 'dart:io';
import 'dart:isolate';
import 'package:git2dart/git2dart.dart' as git;
import 'package:path/path.dart' as p;

class NativeGitCheckout {
  static Future<void> run(
    String remote,
    String localPath,
    String branch,
    String token,
  ) async {
    await git.PlatformSpecific.initialize();
    await Isolate.run(() => checkout(remote, localPath, branch, token));
  }

  // Only call with a trusted remote and a fresh app-owned destination.
  static void checkout(
    String remote,
    String localPath,
    String branch,
    String token,
  ) {
    try {
      final repo = git.Repository.clone(
        url: remote,
        localPath: localPath,
        checkoutBranch: branch,
        callbacks: git.Callbacks(
          credentials: git.UserPass(
            username: 'x-access-token',
            password: token,
          ),
        ),
      );
      repo.free();
    } catch (_) {
      throw Exception(
        'Git clone failed. Check your connection, repository access and branch.',
      );
    }
    // Keep private history and symlinks out of the hosted tree.
    Directory(p.join(localPath, '.git')).deleteSync(recursive: true);
    for (final entry in Directory(
      localPath,
    ).listSync(recursive: true, followLinks: false)) {
      if (entry is Link) {
        throw Exception(
          'Hosting repositories with symbolic links is unsupported.',
        );
      }
    }
  }
}
