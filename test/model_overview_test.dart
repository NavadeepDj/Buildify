import 'package:buildify_flutter/models/ai_server_models.dart';
import 'package:buildify_flutter/pages/service_detail_page.dart';
import 'package:buildify_flutter/providers/ai_server_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:google_fonts/google_fonts.dart';

class _Host extends AiServerController {
  _Host() : super(initialize: false) {
    state = state.copyWith(
      models: [
        ModelProfile.fromJson({'id': 'demo', 'name': 'Demo'}),
      ],
      selectedModelId: 'demo',
      downloads: const {
        'demo': ModelDownload(
          status: ModelDownloadStatus.downloaded,
          progress: 1,
        ),
      },
    );
  }
}

void main() {
  testWidgets('model overview opens settings without a delete action', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [aiServerProvider.overrideWith((_) => _Host())],
        child: const MaterialApp(home: ServiceDetailPage(modelId: 'demo')),
      ),
    );
    expect(find.byTooltip('Delete model'), findsNothing);
    expect(find.byIcon(Icons.delete_forever_outlined), findsNothing);
    await tester.tap(find.byTooltip('Model settings'));
    await tester.pumpAndSettle();
    expect(find.text('api security & auth'), findsOneWidget);
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Model settings'), findsOneWidget);
  });
}
