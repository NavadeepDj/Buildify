import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ai_server_models.dart';
import '../models/model_skill.dart';
import '../providers/ai_server_provider.dart';
import '../theme/app_theme.dart';

class ModelSkillsPage extends ConsumerStatefulWidget {
  const ModelSkillsPage({super.key, required this.model});
  final ModelProfile model;

  @override
  ConsumerState<ModelSkillsPage> createState() => _ModelSkillsPageState();
}

class _ModelSkillsPageState extends ConsumerState<ModelSkillsPage> {
  static const suggestions = [
    ModelSkill(
      'Code review',
      'Review shared code for bugs and edge cases. Explain each issue and suggest a minimal fix.',
    ),
    ModelSkill(
      'Tutor',
      'Teach one concept at a time using a concrete example. End with a question to check understanding.',
    ),
    ModelSkill(
      'Summarize',
      'Summarize supplied text in three short bullets. List any action items separately.',
    ),
  ];

  List<ModelSkill>? skills;
  bool busy = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    try {
      final result = await ref
          .read(aiServerProvider.notifier)
          .loadSkills(widget.model.id);
      if (mounted) setState(() => skills = result);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> save(List<ModelSkill> next) async {
    setState(() => busy = true);
    try {
      await ref
          .read(aiServerProvider.notifier)
          .saveSkills(widget.model.id, next);
      if (mounted) setState(() => skills = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save skills. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit({int? index, ModelSkill? template}) async {
    final next = [...skills!];
    final result = await showDialog<ModelSkill>(
      context: context,
      builder:
          (_) => _SkillEditor(
            initial: index == null ? template : next[index],
            existingNames: {
              for (final (i, skill) in next.indexed)
                if (i != index) skill.name.toLowerCase(),
            },
            editing: index != null,
          ),
    );
    if (!mounted || result == null) return;
    if (index == null) {
      next.add(result);
    } else {
      next[index] = result;
    }
    await save(next);
  }

  Future<void> remove(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('Remove "${skills![index].name}"?'),
            content: Text('This deletes the skill from ${widget.model.name}.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Remove'),
              ),
            ],
          ),
    );
    if (mounted && confirmed == true) await save([...skills!]..removeAt(index));
  }

  @override
  Widget build(BuildContext context) {
    final items = skills;
    return Theme(
      data: AppTheme.dark,
      child: Scaffold(
        appBar: AppBar(title: const Text('Skills')),
        body: SafeArea(
          child:
              failed
                  ? Center(
                    child: TextButton(
                      onPressed: load,
                      child: const Text('Could not load skills. Retry'),
                    ),
                  )
                  : items == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        widget.model.name,
                        style: AppTheme.dark.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Enabled skills guide the next Self Test reply on this device. External API requests are unchanged.',
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: busy ? null : () => edit(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add skill'),
                      ),
                      const SizedBox(height: 16),
                      for (final (i, skill) in items.indexed)
                        Card(
                          child: ListTile(
                            enabled: !busy,
                            onTap: () => edit(index: i),
                            title: Text(skill.name),
                            subtitle: Text(
                              skill.instructions,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            leading: Switch(
                              value: skill.enabled,
                              onChanged:
                                  busy
                                      ? null
                                      : (value) => save(
                                        [...items]
                                          ..[i] = skill.withEnabled(value),
                                      ),
                            ),
                            trailing: IconButton(
                              tooltip: 'Remove ${skill.name}',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: busy ? null : () => remove(i),
                            ),
                          ),
                        ),
                      if (items.isEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Start from a template',
                          style: AppTheme.dark.textTheme.titleMedium,
                        ),
                        for (final skill in suggestions)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(skill.name),
                            subtitle: Text(skill.instructions),
                            trailing: const Icon(Icons.add),
                            onTap: busy ? null : () => edit(template: skill),
                          ),
                      ],
                    ],
                  ),
        ),
      ),
    );
  }
}

class _SkillEditor extends StatefulWidget {
  const _SkillEditor({
    required this.initial,
    required this.existingNames,
    required this.editing,
  });
  final ModelSkill? initial;
  final Set<String> existingNames;
  final bool editing;

  @override
  State<_SkillEditor> createState() => _SkillEditorState();
}

class _SkillEditorState extends State<_SkillEditor> {
  final form = GlobalKey<FormState>();
  late String name = widget.initial?.name ?? '';
  late String instructions = widget.initial?.instructions ?? '';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.editing ? 'Edit skill' : 'Add skill'),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: name,
              decoration: const InputDecoration(labelText: 'Name'),
              maxLength: 60,
              onChanged: (value) => name = value,
              validator: (_) {
                if (name.trim().isEmpty) return 'Enter a name';
                if (widget.existingNames.contains(name.trim().toLowerCase())) {
                  return 'Choose a different name';
                }
                return null;
              },
            ),
            TextFormField(
              initialValue: instructions,
              decoration: const InputDecoration(
                labelText: 'Instructions',
                hintText: 'Explain each step in plain language.',
              ),
              minLines: 3,
              maxLines: 7,
              maxLength: 2000,
              onChanged: (value) => instructions = value,
              validator:
                  (_) =>
                      instructions.trim().isEmpty ? 'Enter instructions' : null,
            ),
            const Text(
              'Use trusted instructions only. Never include passwords or API keys.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(
                context,
                ModelSkill(
                  name.trim(),
                  instructions.trim(),
                  enabled: widget.initial?.enabled ?? true,
                ),
              );
            }
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
