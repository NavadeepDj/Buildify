import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/github_auth_service.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../backend/embedded_backend.dart';
import '../providers/ai_server_provider.dart';
import '../services/guided_tour_service.dart';
import '../widgets/guided_tour_overlay.dart';
import '../services/git_service.dart';
import 'package:archive/archive_io.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

class _WizardPalette {
  static const surfaceBody = AppPalette.bg; // Matches dashboard
  static const primary = AppPalette.primary;
  static const textDim = AppPalette.muted;
  static const outline = Color(0xFF333333);
  static const hoverCard = Color(0x6620201F);
}

// ==========================================
// STEP 1: Host Source Picker
// ==========================================
class HostProjectSourcePage extends ConsumerStatefulWidget {
  const HostProjectSourcePage({super.key});

  @override
  ConsumerState<HostProjectSourcePage> createState() =>
      _HostProjectSourcePageState();
}

class _HostProjectSourcePageState extends ConsumerState<HostProjectSourcePage> {
  bool _isHoveringGit = false;
  bool _extracting = false;
  final _gitRepoKey = GlobalKey();
  final _localUploadKey = GlobalKey();
  final _urlController = TextEditingController();

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final steps = [
        GuidedTourStep(
          title: 'Import Git Repository',
          description:
              'Connect your GitHub account to import your source code.',
          targetKey: _gitRepoKey,
          tooltipPosition: TooltipPosition.bottom,
        ),
        GuidedTourStep(
          title: 'Upload Local Folder / Zip',
          description:
              'Drag & drop a local project directory or .zip file for instant offline hosting.',
          targetKey: _localUploadKey,
          tooltipPosition: TooltipPosition.top,
        ),
      ];
      ref
          .read(guidedTourNotifierProvider.notifier)
          .checkAndAutoStartTour(steps, tourKey: 'buildify_tour_wizard_source');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.dark,
      child: GuidedTourOverlay(
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 32,
                ),
                children: [
                  Text(
                    'Let\'s build something new.',
                    style: GoogleFonts.spaceMono(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.0,
                      color: _WizardPalette.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'To deploy a new Project, import an existing Git Repository or upload local files.',
                    style: GoogleFonts.spaceMono(
                      fontSize: 14,
                      color: _WizardPalette.textDim,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 56),

                  // --- Git Section ---
                  Text(
                    'Import a Git repository',
                    style: GoogleFonts.spaceMono(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: _WizardPalette.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  MouseRegion(
                    onEnter: (_) => setState(() => _isHoveringGit = true),
                    onExit: (_) => setState(() => _isHoveringGit = false),
                    child: InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const GithubConnectPage(),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        key: _gitRepoKey,
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        decoration: BoxDecoration(
                          color:
                              _isHoveringGit
                                  ? _WizardPalette.hoverCard
                                  : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                                _isHoveringGit
                                    ? Colors.white54
                                    : _WizardPalette.outline,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const _GitHubLogo(
                              size: 20,
                              color: _WizardPalette.primary,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'GitHub',
                              style: GoogleFonts.spaceMono(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _WizardPalette.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Expanded(
                        child: Divider(color: _WizardPalette.outline),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'OR',
                          style: GoogleFonts.spaceMono(
                            fontSize: 12,
                            color: _WizardPalette.textDim,
                          ),
                        ),
                      ),
                      const Expanded(
                        child: Divider(color: _WizardPalette.outline),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Paste Repo URL Input
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _WizardPalette.outline),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.link,
                          color: _WizardPalette.textDim,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _urlController,
                            style: GoogleFonts.spaceMono(
                              fontSize: 14,
                              color: _WizardPalette.primary,
                            ),
                            decoration: InputDecoration(
                              hintText: 'https://github.com/owner/repo',
                              hintStyle: GoogleFonts.spaceMono(
                                color: _WizardPalette.textDim,
                              ),
                              border: InputBorder.none,
                            ),
                            onSubmitted:
                                (val) => _handleUrlSubmit(val, context),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.arrow_forward,
                            color: _WizardPalette.primary,
                          ),
                          onPressed:
                              () => _handleUrlSubmit(
                                _urlController.text,
                                context,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 56),

                  // --- Upload Section ---
                  Text(
                    'Upload your project files',
                    style: GoogleFonts.spaceMono(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: _WizardPalette.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  CustomPaint(
                    key: _localUploadKey,
                    painter: _DashedBorderPainter(
                      color: _WizardPalette.outline,
                      radius: 8,
                      dashWidth: 6,
                      dashSpace: 6,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 56,
                        horizontal: 24,
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        children: [
                          Text(
                            'Drag and drop your project folder',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.spaceMono(
                              fontSize: 16,
                              color: _WizardPalette.primary.withValues(
                                alpha: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              Text(
                                'Or ',
                                style: GoogleFonts.spaceMono(
                                  color: _WizardPalette.textDim,
                                  fontSize: 13,
                                ),
                              ),
                              InkWell(
                                onTap: _extracting ? null : _handleZipUpload,
                                child: Text(
                                  'upload a .zip file',
                                  style: GoogleFonts.spaceMono(
                                    color: _WizardPalette.textDim,
                                    fontSize: 13,
                                    decoration: TextDecoration.underline,
                                    decorationColor: _WizardPalette.textDim,
                                  ),
                                ),
                              ),
                              Text(
                                ' or ',
                                style: GoogleFonts.spaceMono(
                                  color: _WizardPalette.textDim,
                                  fontSize: 13,
                                ),
                              ),
                              InkWell(
                                onTap: _extracting ? null : _handleFolderPick,
                                child: Text(
                                  'choose a folder.',
                                  style: GoogleFonts.spaceMono(
                                    color: _WizardPalette.textDim,
                                    fontSize: 13,
                                    decoration: TextDecoration.underline,
                                    decorationColor: _WizardPalette.textDim,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleFolderPick() async {
    final result = await FilePicker.platform.getDirectoryPath();
    if (result == null || !mounted) return;
    final folderName = p.basename(result);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => HostProjectSettingsPage(
              repoName: folderName.isNotEmpty ? folderName : 'local-project',
              existingLocalPath: result,
            ),
      ),
    );
  }

  Future<void> _handleZipUpload() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (result == null || result.files.isEmpty || !mounted) return;
    final zipPath = result.files.single.path;
    if (zipPath == null) return;

    setState(() => _extracting = true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => const PopScope(
            canPop: false,
            child: AlertDialog(
              backgroundColor: AppPalette.surfaceAlt,
              content: Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(width: 20),
                    Text(
                      'Extracting zip…',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );

    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final destPath = p.join(docsDir.path, 'projects', const Uuid().v4());
      await Directory(destPath).create(recursive: true);

      final inputStream = InputFileStream(zipPath);
      final archive = ZipDecoder().decodeStream(inputStream);
      extractArchiveToDisk(archive, destPath);
      await inputStream.close();

      // If zip had a single top-level directory, use that as the project root
      final entries = Directory(destPath).listSync();
      final localPath =
          entries.length == 1 && entries.first is Directory
              ? entries.first.path
              : destPath;

      final zipName = result.files.single.name.replaceAll('.zip', '');
      if (!mounted) return;
      Navigator.pop(context); // dismiss loading dialog
      Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (context) => HostProjectSettingsPage(
                repoName: zipName.isEmpty ? 'local-project' : zipName,
                existingLocalPath: localPath,
              ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // dismiss loading dialog
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to extract zip: $e')));
    } finally {
      if (mounted) setState(() => _extracting = false);
    }
  }

  void _handleUrlSubmit(String url, BuildContext context) {
    url = url.trim();
    if (url.isEmpty) return;

    // Very basic parsing to get a repo name
    String repoName = 'my-project';
    try {
      final uri = Uri.parse(url);
      if (uri.pathSegments.isNotEmpty) {
        repoName = uri.pathSegments.last.replaceAll('.git', '');
      }
    } catch (_) {}

    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) =>
                HostProjectSettingsPage(repoName: repoName, repoUrl: url),
      ),
    );
  }
}

// ==========================================
// DASHED BORDER PAINTER
// ==========================================
class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({
    required this.color,
    this.dashWidth = 5.0,
    this.dashSpace = 5.0,
    this.radius = 8.0,
  });

  final Color color;
  final double dashWidth;
  final double dashSpace;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke;

    final path =
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(0, 0, size.width, size.height),
            Radius.circular(radius),
          ),
        );

    final PathMetrics pathMetrics = path.computeMetrics();
    final Path dashedPath = Path();

    for (final PathMetric metric in pathMetrics) {
      double distance = 0.0;
      bool draw = true;
      while (distance < metric.length) {
        final double length = draw ? dashWidth : dashSpace;
        if (draw) {
          dashedPath.addPath(
            metric.extractPath(distance, distance + length),
            Offset.zero,
          );
        }
        distance += length;
        draw = !draw;
      }
    }

    canvas.drawPath(dashedPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ==========================================
// GITHUB LOGO SVG WIDGET
// ==========================================
class _GitHubLogo extends StatelessWidget {
  const _GitHubLogo({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/github.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}

// ==========================================
// GitHub device authorization and repository loading.
class GithubConnectPage extends StatefulWidget {
  const GithubConnectPage({super.key});
  @override
  State<GithubConnectPage> createState() => _GithubConnectPageState();
}

class _GithubConnectPageState extends State<GithubConnectPage>
    with WidgetsBindingObserver {
  static const _tab = MethodChannel('buildify.ai/github-tab');
  final _auth = GithubAuthService();
  Map<String, dynamic>? _device;
  String? _error;
  bool _busy = false;
  bool _opening = false;
  bool _managing = false;
  bool _tabOpen = false;
  int _generation = 0;
  List<GithubRepository>? _repos;
  String? _preferredOwner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (GithubAuthService.configured) _connect(restoreOnly: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    _auth.close();
    super.dispose();
  }

  bool _active(int generation) => mounted && generation == _generation;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_tabOpen) return;
    _tabOpen = false;
    // A manually dismissed tab is never proof of authorization.
    if (_managing) _connect(restoreOnly: true);
  }

  Future<void> _closeTab() async {
    if (!_tabOpen) return;
    _tabOpen = false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _tab.invokeMethod<bool>('close');
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        await closeInAppWebView();
      }
    } on PlatformException {
      // The user can still close the browser tab manually.
    } on MissingPluginException {
      // The tab may no longer exist.
    }
  }

  Future<bool> _openGitHub(Uri url, {String? code}) async {
    if (_opening) return false;
    _opening = true;
    setState(() => _error = null);
    try {
      if (code != null) {
        try {
          await Clipboard.setData(ClipboardData(text: code));
        } on PlatformException {
          // Keep manual entry available if the device blocks clipboard access.
        }
        if (!mounted || _device?['user_code'] != code) return false;
      }
      final opened = switch (defaultTargetPlatform) {
        TargetPlatform.android => await _tab.invokeMethod<bool>(
          'open',
          url.toString(),
        ),
        TargetPlatform.iOS => await launchUrl(
          url,
          mode: LaunchMode.inAppBrowserView,
        ),
        _ => await launchUrl(url, mode: LaunchMode.externalApplication),
      };
      if (opened == true) {
        _tabOpen = true;
        return true;
      }
    } catch (_) {
      // Leave the destination available for manual use on unsupported devices.
    } finally {
      _opening = false;
    }
    if (mounted) {
      setState(
        () =>
            _error =
                'Could not open GitHub. Enable a compatible browser or open $url manually.',
      );
    }
    return false;
  }

  Future<void> _manage() async {
    if (_busy || _managing) return;
    final generation = ++_generation;
    final previous = _repos ?? const <GithubRepository>[];
    setState(() {
      _managing = true;
      _error = null;
    });
    try {
      final token = await _auth.session();
      if (!_active(generation)) return;
      if (token == null) {
        await _connect();
        return;
      }
      if (!await _openGitHub(GithubAuthService.installationUrl) ||
          !_active(generation)) {
        return;
      }
      final updated = await _auth.waitForAccessChange(
        token,
        previous,
        () => !_active(generation),
      );
      if (!_active(generation)) return;
      if (updated == null) {
        setState(
          () =>
              _error =
                  'Still waiting for GitHub. Refresh after saving or after your organization approves access.',
        );
        return;
      }
      await _closeTab();
      if (!_active(generation)) return;
      final oldIds = previous.map((r) => r.id).toSet();
      setState(() {
        _preferredOwner =
            updated.where((r) => !oldIds.contains(r.id)).firstOrNull?.owner;
        _repos = updated;
      });
    } catch (e) {
      if (_active(generation)) setState(() => _error = e.toString());
    } finally {
      if (_active(generation)) setState(() => _managing = false);
    }
  }

  Future<void> _connect({bool restoreOnly = false}) async {
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _managing = false;
      _error = null;
      _device = null;
      _repos = null;
    });
    try {
      var token = await _auth.session();
      if (!_active(generation)) return;
      if (token == null) {
        if (restoreOnly) return;
        final device = await _auth.begin();
        if (!_active(generation)) return;
        setState(() => _device = device);
        token = await _auth.poll(device, () => !_active(generation));
        if (!_active(generation) || token == null) return;
        await _closeTab();
        if (!_active(generation)) return;
        setState(() => _device = null);
      }
      final repos = await _auth.repositories(token);
      if (!_active(generation)) return;
      setState(() => _repos = repos);
    } catch (e) {
      if (_active(generation)) {
        setState(() {
          _error = e.toString();
          _device = null;
        });
      }
    } finally {
      if (_active(generation)) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_repos != null && !_managing && _error == null) {
      return HostProjectSelectPage(
        key: ValueKey(_preferredOwner),
        initialOwner: _preferredOwner,
        repositories: _repos!,
        onRefresh: _connect,
        onManage: _manage,
      );
    }
    return Theme(
      data: ThemeData.dark(useMaterial3: true),
      child: Scaffold(
        backgroundColor: const Color(0xff100f0e),
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                const _ImportSteps(0),
                const SizedBox(height: 30),
                const Text(
                  'Import from Git',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Connect GitHub, then choose “Only select repositories” to share the projects you want to import.',
                  style: TextStyle(color: Color(0xffb7b3ac), fontSize: 16),
                ),
                const SizedBox(height: 28),
                if (!GithubAuthService.configured)
                  const Text(
                    'GitHub imports require a configured GitHub App. See docs/github-oauth.md.',
                  )
                else if (_managing) ...[
                  const Text(
                    'Waiting for GitHub to save repository access\u2026',
                  ),
                  TextButton(
                    onPressed: _connect,
                    child: const Text('Refresh repositories'),
                  ),
                ] else if (!_busy) ...[
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: Color(0xff3b3834)),
                    ),
                    contentPadding: const EdgeInsets.all(16),
                    leading: const _GitHubLogo(size: 30, color: Colors.white),
                    title: const Text(
                      'GitHub',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text('Continue with GitHub'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _connect,
                  ),
                  if (_error != null)
                    TextButton(
                      onPressed: _manage,
                      child: const Text('Manage repository access'),
                    ),
                ],
                if (_device != null) ...[
                  const Text(
                    'Paste this code into GitHub\u2019s first code box:',
                  ),
                  SelectableText(
                    _device!['user_code'] as String,
                    style: const TextStyle(fontSize: 30),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed:
                        () => _openGitHub(
                          Uri.https('github.com', '/login/device'),
                          code: _device!['user_code'] as String,
                        ),
                    child: const Text('Copy code and open GitHub'),
                  ),
                  const Text('Approve on GitHub to return to Buildify.'),
                ],
                if (_busy || _managing)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_error != null)
                  SelectableText(
                    _error!,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImportSteps extends StatelessWidget {
  const _ImportSteps(this.current, {this.repository});
  final int current;
  final String? repository;
  @override
  Widget build(BuildContext context) {
    final labels = ['GitHub', repository ?? 'Repository', 'Set up'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(width: 12, child: Divider()),
            ),
          Icon(
            i > current ? Icons.circle_outlined : Icons.circle,
            size: 9,
            color:
                i < current
                    ? const Color(0xff42c27b)
                    : i == current
                    ? Colors.white
                    : Colors.white38,
          ),
          const SizedBox(width: 5),
          Flexible(
            flex: i == 1 ? 3 : 2,
            child: Text(
              labels[i],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: i == current ? FontWeight.bold : FontWeight.normal,
                color: i == current ? Colors.white : Colors.white70,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ==========================================
// PAGE 4: Select Repository
// ==========================================
class HostProjectSelectPage extends StatefulWidget {
  const HostProjectSelectPage({
    super.key,
    required this.repositories,
    required this.onRefresh,
    required this.onManage,
    this.initialOwner,
  });
  final List<GithubRepository> repositories;
  final VoidCallback onRefresh;
  final VoidCallback onManage;
  final String? initialOwner;

  @override
  State<HostProjectSelectPage> createState() => _HostProjectSelectPageState();
}

class _HostProjectSelectPageState extends State<HostProjectSelectPage> {
  static const _muted = Color(0xffb7b3ac);
  static const _background = Color(0xff100f0e);
  static const _hover = Color(0xff262422);
  final _search = TextEditingController();
  String? _owner;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _select(GithubRepository repo) {
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => HostProjectSettingsPage(
              repoName: repo.shortName,
              repoUrl: 'https://github.com/${repo.name}',
              repository: repo,
              defaultBranch: repo.branch,
            ),
      ),
    );
  }

  String _age(DateTime updated) {
    final elapsed = DateTime.now().difference(updated);
    String ago(int n, String unit) => "$n $unit${n == 1 ? '' : 's'} ago";
    if (elapsed.inDays >= 365) return ago(elapsed.inDays ~/ 365, 'year');
    if (elapsed.inDays >= 30) return ago(elapsed.inDays ~/ 30, 'month');
    if (elapsed.inDays >= 1) return ago(elapsed.inDays, 'day');
    if (elapsed.inHours >= 1) return ago(elapsed.inHours, 'hour');
    if (elapsed.inMinutes >= 1) return ago(elapsed.inMinutes, 'minute');
    return 'Just now';
  }

  Widget _account(
    Map<String, GithubRepository> owners,
    String owner,
    bool compact,
  ) {
    final avatar = owners[owner]!.avatarUrl;
    return Container(
      alignment: Alignment.centerLeft,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xff34312e))),
      ),
      child: PopupMenuButton<String>(
        tooltip: 'Switch account or manage repositories',
        position: PopupMenuPosition.under,
        color: _hover,
        itemBuilder:
            (_) => [
              for (final name in owners.keys)
                CheckedPopupMenuItem(
                  value: name,
                  checked: owner == name,
                  child: Text(name, overflow: TextOverflow.ellipsis),
                ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: '/refresh',
                child: Text('Refresh repositories'),
              ),
              const PopupMenuItem(
                value: '/manage',
                child: Text('Manage repository access'),
              ),
            ],
        onSelected: (value) {
          if (value == '/refresh') return widget.onRefresh();
          if (value == '/manage') return widget.onManage();
          setState(() {
            _owner = value;
            _search.clear();
          });
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: compact ? 17 : 20,
                backgroundColor: const Color(0xff504c47),
                foregroundImage: avatar == null ? null : NetworkImage(avatar),
                onForegroundImageError: avatar == null ? null : (_, __) {},
                child: Text(
                  owner.substring(0, 1).toUpperCase(),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  owner,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 19 : 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 21),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchBar() {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(32)),
      borderSide: BorderSide(color: Color(0xff948e85)),
    );
    return TextField(
      controller: _search,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      autocorrect: false,
      enableSuggestions: false,
      style: const TextStyle(fontSize: 17),
      decoration: InputDecoration(
        hintText: 'Search repositories',
        hintStyle: const TextStyle(color: _muted),
        filled: true,
        fillColor: const Color(0xff191917),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        prefixIcon: const Icon(Icons.search, size: 22, color: _muted),
        suffixIcon:
            _search.text.isEmpty
                ? null
                : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close, size: 19),
                  onPressed: () => setState(_search.clear),
                ),
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: Colors.white),
        ),
      ),
    );
  }

  Widget _repository(GithubRepository repo, bool compact) {
    final date = repo.pushedAt ?? repo.updatedAt;
    final age = date == null ? null : _age(date);
    return InkWell(
      onTap: () => _select(repo),
      hoverColor: _hover,
      focusColor: _hover,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 20,
          vertical: 18,
        ),
        child: Row(
          children: [
            Tooltip(
              message: repo.visibility ?? 'Repository',
              child: Icon(
                repo.visibility == 'Private'
                    ? Icons.lock_outline
                    : repo.visibility == 'Internal'
                    ? Icons.business_outlined
                    : Icons.public,
                size: 20,
                color: _muted,
              ),
            ),
            SizedBox(width: compact ? 10 : 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    repo.shortName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (repo.language != null)
                        Text(
                          repo.language!,
                          style: const TextStyle(color: _muted),
                        ),
                      if (age != null)
                        Text(
                          repo.pushedAt == null ? age : 'Pushed $age',
                          style: const TextStyle(color: _muted),
                        ),
                      if (repo.visibility != null)
                        Text(
                          repo.visibility!,
                          style: const TextStyle(color: _muted, fontSize: 12),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 18),
              ),
              onPressed: () => _select(repo),
              child: const Text('Import'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _owners(Map<String, GithubRepository> owners, String? selected) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final org in [false, true])
          if (owners.values.any((repo) => repo.isOrganization == org)) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 0, 10),
              child: Text(
                org ? 'ORGANIZATIONS' : 'PERSONAL',
                style: const TextStyle(
                  color: _muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            for (final repo in owners.values.where(
              (item) => item.isOrganization == org,
            ))
              ListTile(
                tileColor: repo.owner == selected ? _hover : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: CircleAvatar(
                  radius: 16,
                  child: Text(repo.owner[0].toUpperCase()),
                ),
                title: Text(repo.owner, overflow: TextOverflow.ellipsis),
                onTap:
                    () => setState(() {
                      _owner = repo.owner;
                      _search.clear();
                    }),
              ),
          ],
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: widget.onManage,
          icon: const Icon(Icons.add),
          label: const Text('Add an organization or repos'),
        ),
        TextButton.icon(
          onPressed: widget.onRefresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh repositories'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final owners = {for (final repo in widget.repositories) repo.owner: repo};
    final preferred = _owner ?? widget.initialOwner;
    final owner =
        owners.containsKey(preferred) ? preferred : owners.keys.firstOrNull;
    final query = _search.text.trim().toLowerCase();
    final repos =
        widget.repositories
            .where(
              (repo) =>
                  repo.owner == owner &&
                  repo.shortName.toLowerCase().contains(query),
            )
            .toList()
          ..sort(
            (a, b) => ((b.pushedAt ?? b.updatedAt)?.millisecondsSinceEpoch ?? 0)
                .compareTo(
                  (a.pushedAt ?? a.updatedAt)?.millisecondsSinceEpoch ?? 0,
                ),
          );
    return Theme(
      data: ThemeData.dark(useMaterial3: true),
      child: Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1400),
              child: LayoutBuilder(
                builder: (context, box) {
                  final compact =
                      box.maxWidth < 850 ||
                      MediaQuery.textScalerOf(context).scale(16) > 21;
                  final side = compact ? 0.0 : 290.0;
                  return CustomScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 16 : 36,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  if (Navigator.canPop(context))
                                    const BackButton(),
                                  const Expanded(child: _ImportSteps(1)),
                                ],
                              ),
                              const SizedBox(height: 22),
                              Text(
                                'Choose a repository',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: compact ? 26 : 34,
                                  letterSpacing: -0.7,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Choose an account to see the repositories shared with Buildify.',
                                style: TextStyle(color: _muted, fontSize: 16),
                              ),
                              SizedBox(height: compact ? 16 : 32),
                            ],
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 16 : 36,
                        ),
                        sliver: SliverMainAxisGroup(
                          slivers: [
                            if (!compact)
                              SliverCrossAxisGroup(
                                slivers: [
                                  SliverConstrainedCrossAxis(
                                    maxExtent: side,
                                    sliver: SliverToBoxAdapter(
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          right: 22,
                                        ),
                                        child: _owners(owners, owner),
                                      ),
                                    ),
                                  ),
                                  SliverCrossAxisExpanded(
                                    flex: 1,
                                    sliver: _results(
                                      repos,
                                      compact,
                                      owner,
                                      query,
                                    ),
                                  ),
                                ],
                              )
                            else ...[
                              if (owner != null)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 16),
                                    child: _account(owners, owner, true),
                                  ),
                                ),
                              _results(repos, compact, owner, query),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _results(
    List<GithubRepository> repos,
    bool compact,
    String? owner,
    String query,
  ) {
    return SliverMainAxisGroup(
      slivers: [
        if (owner != null)
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _searchBar(),
                if (query.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${repos.length} in $owner',
                      style: const TextStyle(color: _muted),
                    ),
                  ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        if (repos.isNotEmpty)
          DecoratedSliver(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xff373431)),
              borderRadius: BorderRadius.circular(16),
            ),
            sliver: SliverList.separated(
              itemCount: repos.length,
              itemBuilder: (_, index) => _repository(repos[index], compact),
              separatorBuilder:
                  (_, __) => const Divider(height: 1, color: Color(0xff373431)),
            ),
          )
        else
          SliverToBoxAdapter(
            child: Text(
              owner == null
                  ? 'GitHub connected. Select repositories on GitHub to get started.'
                  : 'No matching repositories.',
              style: const TextStyle(fontSize: 16),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (owner != null)
                  const Text(
                    'Missing a repository?',
                    style: TextStyle(color: _muted),
                  ),
                TextButton.icon(
                  onPressed: widget.onManage,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(
                    owner == null
                        ? 'Choose repositories on GitHub'
                        : 'Give it access on GitHub',
                  ),
                ),
                if (owner == null)
                  TextButton(
                    onPressed: widget.onRefresh,
                    child: const Text('Refresh repositories'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ==========================================
// PAGE 5: Build Settings & Configuration
// ==========================================
class HostProjectSettingsPage extends ConsumerStatefulWidget {
  const HostProjectSettingsPage({
    super.key,
    required this.repoName,
    this.repoUrl,
    this.repository,
    this.existingLocalPath,
    this.defaultBranch = 'main',
  });
  final String repoName;
  final String? repoUrl;
  final GithubRepository? repository;
  final String? existingLocalPath;
  final String defaultBranch;

  @override
  ConsumerState<HostProjectSettingsPage> createState() =>
      _HostProjectSettingsPageState();
}

class _HostProjectSettingsPageState
    extends ConsumerState<HostProjectSettingsPage> {
  late final TextEditingController _nameController;
  final _branchController = TextEditingController(text: 'main');
  final _baseDirController = TextEditingController();
  final _buildCommandController = TextEditingController();
  final _publishDirController = TextEditingController();

  final List<MapEntry<TextEditingController, TextEditingController>> _envVars =
      [];

  final _nameKey = GlobalKey();
  final _branchKey = GlobalKey();
  final _deployKey = GlobalKey();

  bool _isDeploying = false;
  bool _editing = false;
  String _deployProgress = '';
  String _selectedFramework = 'Static HTML';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.repoName);
    _branchController.text = widget.defaultBranch;
    _nameController.addListener(() => setState(() {}));
    if (widget.repository != null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final steps = [
        GuidedTourStep(
          title: 'Project Name & Subdomain',
          description:
              'Specify your project name to generate your custom local hosting URL.',
          targetKey: _nameKey,
          tooltipPosition: TooltipPosition.bottom,
        ),
        GuidedTourStep(
          title: 'Target Branch',
          description:
              'Choose which branch to compile and serve (e.g. main or release).',
          targetKey: _branchKey,
          tooltipPosition: TooltipPosition.bottom,
        ),
        GuidedTourStep(
          title: 'Deploy Application',
          description:
              'Tap Deploy to start building and hosting your application session.',
          targetKey: _deployKey,
          tooltipPosition: TooltipPosition.top,
        ),
      ];
      ref
          .read(guidedTourNotifierProvider.notifier)
          .checkAndAutoStartTour(steps, tourKey: 'buildify_tour_wizard_config');
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _branchController.dispose();
    _baseDirController.dispose();
    _buildCommandController.dispose();
    _publishDirController.dispose();
    for (final pair in _envVars) {
      pair.key.dispose();
      pair.value.dispose();
    }
    super.dispose();
  }

  void _addEnvVar() {
    setState(() {
      _envVars.add(MapEntry(TextEditingController(), TextEditingController()));
    });
  }

  void _removeEnvVar(int index) {
    setState(() {
      final pair = _envVars.removeAt(index);
      pair.key.dispose();
      pair.value.dispose();
    });
  }

  Widget _setupSummary(String address) {
    final branch = _branchController.text.trim();
    final command = _buildCommandController.text.trim();
    final directory = _publishDirController.text.trim();
    final rows = [
      (
        'Builds with',
        '$_selectedFramework · ${command.isEmpty ? "No build command" : command} · ${directory.isEmpty ? "/" : directory}',
      ),
      ('Address preview', address),
      ('Branch', branch.isEmpty ? widget.defaultBranch : branch),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Set up ${widget.repoName}',
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        const Text(
          'Review the settings for this import. After saving, you can start the server from Projects.',
          style: TextStyle(fontSize: 16, color: Colors.white70),
        ),
        const SizedBox(height: 24),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white24),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              for (final row in rows) ...[
                if (row != rows.first) const Divider(height: 1),
                ListTile(
                  title: Text(
                    row.$1,
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                  subtitle: Text(
                    row.$2,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: TextButton(
                    onPressed:
                        _isDeploying
                            ? null
                            : () => setState(() => _editing = true),
                    child: const Text('Change'),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 28),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final projName =
        _nameController.text.trim().isEmpty
            ? 'project'
            : _nameController.text.trim().toLowerCase().replaceAll(' ', '-');
    final previewUrl = 'https://$projName.buildify.app';
    final github = widget.repository != null;

    return Theme(
      data: github ? ThemeData.dark(useMaterial3: true) : AppTheme.dark,
      child: GuidedTourOverlay(
        child: Scaffold(
          backgroundColor: github ? const Color(0xff100f0e) : null,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
            title:
                github
                    ? _ImportSteps(2, repository: widget.repository!.name)
                    : Text(
                      'build - ${widget.repoName}',
                      style: GoogleFonts.spaceMono(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _WizardPalette.primary,
                      ),
                    ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20,
                ),
                children: [
                  // Source info card for local deployments
                  if (widget.existingLocalPath != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: AppPalette.text.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppPalette.text.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.folder_open,
                            color: AppPalette.text,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.existingLocalPath!,
                              style: GoogleFonts.spaceMono(
                                fontSize: 11,
                                color: AppPalette.text,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (github && !_editing) _setupSummary(previewUrl),
                  if (!github || _editing) ...[
                    // Project Name Input
                    Text(
                      'Project name',
                      style: GoogleFonts.spaceMono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _WizardPalette.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: _nameKey,
                      controller: _nameController,
                      style: GoogleFonts.spaceMono(
                        color: _WizardPalette.primary,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.outline,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      previewUrl,
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        color: _WizardPalette.textDim,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Build Settings Header
                    Text(
                      'Build settings',
                      style: GoogleFonts.spaceMono(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _WizardPalette.primary,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Framework / runtime selector
                    Text(
                      'Framework',
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        color: _WizardPalette.textDim,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value:
                          _selectedFramework, // ignore: deprecated_member_use
                      dropdownColor: _WizardPalette.surfaceBody,
                      style: GoogleFonts.spaceMono(
                        color: _WizardPalette.primary,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.outline,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.primary,
                          ),
                        ),
                      ),
                      items:
                          ['Static HTML', 'Node.js', 'Python FastAPI', 'Flask']
                              .map(
                                (r) =>
                                    DropdownMenuItem(value: r, child: Text(r)),
                              )
                              .toList(),
                      onChanged:
                          (val) => setState(() => _selectedFramework = val!),
                    ),
                    const SizedBox(height: 16),

                    // Branch to deploy
                    Text(
                      'Branch to deploy',
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        color: _WizardPalette.textDim,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: _branchKey,
                      controller: _branchController,
                      style: GoogleFonts.spaceMono(
                        color: _WizardPalette.primary,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.outline,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Base directory
                    Text(
                      'Base directory',
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        color: _WizardPalette.textDim,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _baseDirController,
                      style: GoogleFonts.spaceMono(
                        color: _WizardPalette.primary,
                      ),
                      decoration: InputDecoration(
                        hintText: '/',
                        hintStyle: GoogleFonts.spaceMono(color: Colors.white30),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.outline,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'The directory where HostAny installs dependencies and runs your build command.',
                      style: GoogleFonts.spaceMono(
                        fontSize: 10,
                        color: _WizardPalette.textDim,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Build command
                    Text(
                      'Build command',
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        color: _WizardPalette.textDim,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _buildCommandController,
                      style: GoogleFonts.spaceMono(
                        color: _WizardPalette.primary,
                      ),
                      decoration: InputDecoration(
                        hintText:
                            'Examples: jekyll build, gulp build, make all',
                        hintStyle: GoogleFonts.spaceMono(
                          color: Colors.white30,
                          fontSize: 12,
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.outline,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Publish directory
                    Text(
                      'Publish directory',
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        color: _WizardPalette.textDim,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _publishDirController,
                      style: GoogleFonts.spaceMono(
                        color: _WizardPalette.primary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Examples: _site, dist, public',
                        hintStyle: GoogleFonts.spaceMono(
                          color: Colors.white30,
                          fontSize: 12,
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.outline,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: _WizardPalette.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    if (github) ...[
                      OutlinedButton(
                        onPressed:
                            _nameController.text.trim().isEmpty
                                ? null
                                : () => setState(() => _editing = false),
                        child: const Text('Done editing'),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ],
                  // Environment Variables Header
                  Text(
                    github
                        ? 'Environment variables · optional'
                        : 'Environment variables',
                    style: GoogleFonts.spaceMono(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _WizardPalette.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Define environment variables for more control and flexibility over your build.',
                    style: GoogleFonts.spaceMono(
                      fontSize: 12,
                      color: _WizardPalette.textDim,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Environment Variable List
                  ...List.generate(_envVars.length, (index) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _envVars[index].key,
                              style: GoogleFonts.spaceMono(
                                color: _WizardPalette.primary,
                                fontSize: 12,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Key',
                                hintStyle: GoogleFonts.spaceMono(
                                  color: Colors.white30,
                                  fontSize: 12,
                                ),
                                filled: true,
                                fillColor: Colors.white.withValues(alpha: 0.05),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _envVars[index].value,
                              obscureText: github,
                              autocorrect: false,
                              enableSuggestions: false,
                              style: GoogleFonts.spaceMono(
                                color: _WizardPalette.primary,
                                fontSize: 12,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Value',
                                hintStyle: GoogleFonts.spaceMono(
                                  color: Colors.white30,
                                  fontSize: 12,
                                ),
                                filled: true,
                                fillColor: Colors.white.withValues(alpha: 0.05),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                            onPressed: () => _removeEnvVar(index),
                          ),
                        ],
                      ),
                    );
                  }),

                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: _WizardPalette.primary,
                      ),
                      onPressed: _addEnvVar,
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(
                        github ? 'Add a variable' : 'Add environment variables',
                        style: GoogleFonts.spaceMono(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 48),

                  // Deploy Button
                  ElevatedButton(
                    key: _deployKey,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _WizardPalette.primary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed:
                        _isDeploying || _nameController.text.trim().isEmpty
                            ? null
                            : () async {
                              final name = _nameController.text.trim();
                              if (name.isEmpty) return;

                              setState(() {
                                _isDeploying = true;
                                _deployProgress = 'Initializing...';
                              });

                              try {
                                final envMap = <String, String>{};
                                for (final entry in _envVars) {
                                  final k = entry.key.text.trim();
                                  final v = entry.value.text.trim();
                                  if (k.isNotEmpty) {
                                    envMap[k] = v;
                                  }
                                }

                                final repository = widget.repository;
                                final branch =
                                    _branchController.text.trim().isEmpty
                                        ? widget.defaultBranch
                                        : _branchController.text.trim();
                                final url = widget.repoUrl;
                                Future<void> prepare(String path) async {
                                  void progress(String text) {
                                    if (mounted) {
                                      setState(() => _deployProgress = text);
                                    }
                                  }

                                  if (repository != null) {
                                    progress('Checking access...');
                                    final auth = GithubAuthService();
                                    try {
                                      final token = await auth.authorizeClone(
                                        repository,
                                      );
                                      progress('Cloning repository...');
                                      await GitService.cloneSelected(
                                        repository: repository.name,
                                        token: token,
                                        branch: branch,
                                        localPath: path,
                                      );
                                    } finally {
                                      auth.close();
                                    }
                                  } else {
                                    await GitService.cloneRepository(
                                      repoUrl: url!,
                                      localPath: path,
                                      branch: branch,
                                      onProgress: progress,
                                    );
                                  }
                                }

                                await ref
                                    .read(embeddedBackendProvider)
                                    .createProject(
                                      name: name,
                                      sourceType: _selectedFramework,
                                      customUrl: previewUrl,
                                      customLocalPath: widget.existingLocalPath,
                                      hostingMode: HostingMode.persistent,
                                      prepareSource:
                                          url != null &&
                                                  url.isNotEmpty &&
                                                  widget.existingLocalPath ==
                                                      null
                                              ? prepare
                                              : null,
                                      branch: branch,
                                      buildCommand:
                                          _buildCommandController.text.trim(),
                                      publishDir:
                                          _publishDirController.text.trim(),
                                      baseDir: _baseDirController.text.trim(),
                                      envVars: envMap,
                                    );

                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Created $name',
                                        style: GoogleFonts.spaceMono(),
                                      ),
                                    ),
                                  );
                                  // Go back to projects home page dashboard
                                  Navigator.popUntil(
                                    context,
                                    (route) => route.isFirst,
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Failed to deploy project: $e',
                                      ),
                                    ),
                                  );
                                }
                              } finally {
                                if (context.mounted) {
                                  setState(() {
                                    _isDeploying = false;
                                  });
                                }
                              }
                            },
                    child:
                        _isDeploying
                            ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.black,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Flexible(
                                  child: Text(
                                    _deployProgress,
                                    style: GoogleFonts.spaceMono(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            )
                            : Text(
                              github ? 'Save and import' : 'Deploy $projName',
                              style: GoogleFonts.spaceMono(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
