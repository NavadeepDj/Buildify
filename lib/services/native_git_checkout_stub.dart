class NativeGitCheckout {
  static Future<void> run(
    String remote,
    String localPath,
    String branch,
    String token,
  ) async {
    throw UnsupportedError('Git checkout requires the native Buildify app.');
  }
}
