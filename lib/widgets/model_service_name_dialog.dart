import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ai_server_models.dart';
import '../providers/ai_server_provider.dart';
import '../theme/app_theme.dart';

class ModelServiceNameDialog extends ConsumerStatefulWidget {
  const ModelServiceNameDialog({super.key, required this.model});
  final ModelProfile model;

  @override
  ConsumerState<ModelServiceNameDialog> createState() =>
      _ModelServiceNameDialogState();
}

class _ModelServiceNameDialogState
    extends ConsumerState<ModelServiceNameDialog> {
  String? _draft;
  String? _error;
  bool _saving = false;

  Future<void> _submit(String name) async {
    if (_saving || name.trim().isEmpty) return;
    final id = widget.model.id;
    final server = ref.read(aiServerProvider);
    if (server.status != ServerStatus.stopped && server.selectedModelId != id) {
      setState(
        () => _error = 'Stop the current server before switching models.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(aiServerProvider.notifier).saveServiceName(id, name);
      if (!mounted) return;
      ref.invalidate(modelServiceNameProvider(id));
      Navigator.of(context).pop(true);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save the name. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = modelServiceNameProvider(widget.model.id);
    final saved = ref.watch(provider);
    final name = _draft ?? saved.valueOrNull ?? '';
    return Theme(
      data: AppTheme.dark,
      child: PopScope(
        canPop: !_saving,
        child: AlertDialog(
          scrollable: true,
          title: const Text('Name your service'),
          content: SizedBox(
            width: 380,
            child: saved.when(
              skipLoadingOnRefresh: false,
              loading: () => const LinearProgressIndicator(),
              error:
                  (_, _) =>
                      const Text('Could not load the saved name. Try again.'),
              data:
                  (initial) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(widget.model.name),
                      const SizedBox(height: 20),
                      TextFormField(
                        initialValue: initial,
                        autofocus: true,
                        readOnly: _saving,
                        maxLength: 48,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: 'Service name',
                          hintText: 'My assistant',
                          errorText: _error,
                          errorMaxLines: 5,
                        ),
                        onChanged:
                            (value) => setState(() {
                              _draft = value;
                              _error = null;
                            }),
                        onFieldSubmitted: _submit,
                      ),
                    ],
                  ),
            ),
          ),
          actions: [
            TextButton(
              onPressed:
                  _saving ? null : () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            if (saved.hasError)
              FilledButton(
                onPressed: () => ref.invalidate(provider),
                child: const Text('Retry'),
              )
            else
              FilledButton(
                onPressed:
                    _saving || saved.isLoading || name.trim().isEmpty
                        ? null
                        : () => _submit(name),
                child: Text(_saving ? 'Saving...' : 'Continue'),
              ),
          ],
        ),
      ),
    );
  }
}
