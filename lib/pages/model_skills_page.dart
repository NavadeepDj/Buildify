import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ai_server_models.dart';
import '../models/model_skill.dart';
import '../providers/ai_server_provider.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialog.dart';

const _dim = Color(0xff8e9192);
const _line = Color(0x1affffff);
const _glass = Color(0x0dffffff);
const _headline = TextStyle(
  fontSize: 18,
  height: 24 / 18,
  letterSpacing: -0.36,
  fontWeight: FontWeight.bold,
  color: Colors.white,
);
const _body = TextStyle(
  fontSize: 14,
  height: 20 / 14,
  letterSpacing: 0,
  fontWeight: FontWeight.w400,
  color: AppPalette.teal,
);
const _label = TextStyle(
  fontSize: 10,
  height: 1.2,
  letterSpacing: 1,
  fontWeight: FontWeight.bold,
  color: _dim,
);
const _small = TextStyle(
  fontSize: 8,
  height: 1.25,
  letterSpacing: 0.8,
  fontWeight: FontWeight.bold,
  color: _dim,
);
const _cardShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(12)),
  side: BorderSide(color: Color(0x14ffffff)),
);

Widget _badge(String label, {bool active = false}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
  decoration: BoxDecoration(
    color: active ? const Color(0x40003924) : _glass,
    border: Border.all(color: active ? const Color(0x80003924) : _line),
    borderRadius: BorderRadius.circular(50),
  ),
  child: Text(
    label,
    style: _small.copyWith(color: active ? AppPalette.text : AppPalette.teal),
  ),
);

Widget _square(IconData icon, {double size = 40}) => Container(
  height: size,
  width: size,
  decoration: BoxDecoration(
    color: _glass,
    border: Border.all(color: _line),
    borderRadius: BorderRadius.circular(8),
  ),
  child: Icon(icon, size: size / 2, color: Colors.white),
);

Widget _heading(String title, String count) => Row(
  children: [
    Expanded(child: Text(title, style: _label)),
    const SizedBox(width: 8),
    Text(count, style: _small),
  ],
);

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

  Future<bool> save(List<ModelSkill> next, {bool notify = true}) async {
    setState(() => busy = true);
    try {
      await ref
          .read(aiServerProvider.notifier)
          .saveSkills(widget.model.id, next);
      if (mounted) setState(() => skills = next);
      return true;
    } catch (_) {
      if (mounted && notify) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save skills. Please try again.'),
          ),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit({int? index, ModelSkill? template}) async {
    final next = [...skills!];
    await showAppDialog<void>(
      context: context,
      builder:
          (_) => _SkillEditor(
            modelName: widget.model.name,
            initial: index == null ? template : next[index],
            existingNames: {
              for (final (i, skill) in next.indexed)
                if (i != index) skill.name.toLowerCase(),
            },
            editing: index != null,
            onSave:
                (result) => save(
                  index == null
                      ? [...next, result]
                      : ([...next]..[index] = result),
                  notify: false,
                ),
          ),
    );
  }

  Future<void> remove(int index) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder:
          (context) => AppDialog(
            icon: Icons.delete_outline,
            destructive: true,
            title: 'Remove "${skills![index].name}"?',
            content: Text('This deletes the skill from ${widget.model.name}.'),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('CANCEL'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('REMOVE'),
              ),
            ],
          ),
    );
    if (mounted && confirmed == true) await save([...skills!]..removeAt(index));
  }

  @override
  Widget build(BuildContext context) {
    final items = skills;
    final model = widget.model.name.toLowerCase();
    final tag = model.replaceAll(RegExp(r'\s+'), '_');
    return Theme(
      data: AppTheme.dark,
      child: Scaffold(
        appBar: AppBar(
          leadingWidth: 64,
          leading: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.maybePop(context),
              icon: _square(Icons.arrow_back, size: 36),
            ),
          ),
          titleSpacing: 0,
          title: const Text('skills', style: _headline),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: _badge('ON-DEVICE'),
            ),
          ],
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.3),
              radius: 1,
              colors: [Color(0xff181817), AppPalette.bg],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 576),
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
                          padding: const EdgeInsets.fromLTRB(16, 32, 16, 64),
                          children: [
                            Text(
                              'engine_select / $tag / skills',
                              style: _label,
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                Text(
                                  model,
                                  style: _headline.copyWith(
                                    fontSize: 24,
                                    height: 32 / 24,
                                    letterSpacing: -0.48,
                                  ),
                                ),
                                _badge('LOCAL INFERENCE', active: true),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Enabled skills guide the next Self Test reply on this device. External API requests are unchanged.',
                              style: _body.copyWith(height: 1.625),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                textStyle: AppTheme.dark.textTheme.labelLarge
                                    ?.merge(_label),
                              ),
                              onPressed: busy ? null : () => edit(),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('ADD SKILL'),
                            ),
                            if (items.isNotEmpty) ...[
                              const SizedBox(height: 24),
                              _heading(
                                'ENABLED SKILLS',
                                '${items.where((s) => s.enabled).length} ACTIVE',
                              ),
                              for (final (i, skill) in items.indexed) ...[
                                const SizedBox(height: 12),
                                _skillCard(skill, index: i),
                              ],
                            ],
                            const SizedBox(height: 24),
                            _heading(
                              'START FROM A TEMPLATE',
                              '${suggestions.length} PRESETS',
                            ),
                            const SizedBox(height: 4),
                            for (final (i, skill) in suggestions.indexed) ...[
                              const SizedBox(height: 12),
                              _skillCard(
                                skill,
                                icon:
                                    const [
                                      Icons.code,
                                      Icons.school_outlined,
                                      Icons.summarize_outlined,
                                    ][i],
                              ),
                            ],
                          ],
                        ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _skillCard(ModelSkill skill, {int? index, IconData? icon}) {
    final template = index == null;
    final open =
        busy
            ? null
            : () => template ? edit(template: skill) : edit(index: index);
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(skill.name.toLowerCase(), style: _headline),
        const SizedBox(height: 6),
        Text(
          skill.instructions,
          style: _body,
          maxLines: template ? null : 4,
          overflow: template ? null : TextOverflow.ellipsis,
        ),
      ],
    );
    return Material(
      color: const Color(0x6620201f),
      shape: _cardShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        hoverColor: const Color(0x162a2a29),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: LayoutBuilder(
            builder: (context, box) {
              if (index != null) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    copy,
                    const SizedBox(height: 8),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        _badge(
                          skill.enabled ? 'ACTIVE' : 'OFF',
                          active: skill.enabled,
                        ),
                        Semantics(
                          label: 'Enable ${skill.name}',
                          child: Switch(
                            value: skill.enabled,
                            onChanged:
                                busy
                                    ? null
                                    : (v) => save(
                                      [...skills!]
                                        ..[index] = skill.withEnabled(v),
                                    ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit ${skill.name}',
                          onPressed: open,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                        ),
                        IconButton(
                          tooltip: 'Remove ${skill.name}',
                          onPressed: busy ? null : () => remove(index),
                          icon: const Icon(Icons.delete_outline, size: 19),
                        ),
                      ],
                    ),
                  ],
                );
              }
              final add = IconButton(
                tooltip: 'Add ${skill.name} skill',
                onPressed: open,
                padding: EdgeInsets.zero,
                icon: _square(Icons.add),
              );
              if (box.maxWidth <
                  MediaQuery.textScalerOf(context).scale(14) * 18) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [_square(icon!), add],
                    ),
                    const SizedBox(height: 10),
                    copy,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _square(icon!),
                  const SizedBox(width: 14),
                  Expanded(child: copy),
                  const SizedBox(width: 12),
                  add,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SkillEditor extends StatefulWidget {
  const _SkillEditor({
    required this.modelName,
    required this.initial,
    required this.existingNames,
    required this.editing,
    required this.onSave,
  });
  final String modelName;
  final ModelSkill? initial;
  final Set<String> existingNames;
  final bool editing;
  final Future<bool> Function(ModelSkill) onSave;

  @override
  State<_SkillEditor> createState() => _SkillEditorState();
}

class _SkillEditorState extends State<_SkillEditor> {
  final form = GlobalKey<FormState>();
  late String name = widget.initial?.name ?? '';
  late String instructions = widget.initial?.instructions ?? '';
  bool saving = false;
  bool failed = false;

  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      failed = false;
    });
    final ok = await widget.onSave(
      ModelSkill(
        name.trim(),
        instructions.trim(),
        enabled: widget.initial?.enabled ?? true,
      ),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() {
        saving = false;
        failed = true;
      });
    }
  }

  Widget field({required bool isName}) {
    final label = isName ? 'NAME' : 'INSTRUCTIONS';
    return DialogField(
      label: label,
      child: TextFormField(
        initialValue: isName ? name : instructions,
        readOnly: saving,
        maxLength: isName ? 60 : 2000,
        minLines: isName ? 1 : 4,
        maxLines: isName ? 1 : 4,
        textInputAction:
            isName ? TextInputAction.next : TextInputAction.newline,
        style: _body.copyWith(color: Colors.white),
        decoration: InputDecoration(
          hintText:
              isName
                  ? 'e.g. code review'
                  : 'Describe how the model should guide the next reply...',
          hintStyle: _body.copyWith(color: _dim),
          hintMaxLines: 4,
          errorMaxLines: 3,
        ),
        buildCounter: DialogField.counter,
        onChanged: (value) {
          if (isName) {
            name = value;
          } else {
            instructions = value;
          }
        },
        validator: (value) {
          final trimmed = value?.trim() ?? '';
          if (trimmed.isEmpty) {
            return isName ? 'Enter a name' : 'Enter instructions';
          }
          if (isName && widget.existingNames.contains(trimmed.toLowerCase())) {
            return 'Choose a different name';
          }
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !saving,
      child: AppDialog(
        title: widget.editing ? 'edit skill' : 'add skill',
        icon: Icons.tune,
        caption: widget.modelName,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              field(isName: true),
              const SizedBox(height: 16),
              field(isName: false),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0x08ffffff),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _line),
                ),
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.shield_outlined, size: 16, color: _dim),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Use trusted instructions only. Never include passwords or API keys.',
                        style: _body.copyWith(fontSize: 12, height: 1.625),
                      ),
                    ),
                  ],
                ),
              ),
              if (failed)
                const Text(
                  'Could not save skills. Please try again.',
                  style: TextStyle(color: AppPalette.error),
                ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: saving ? null : () => Navigator.pop(context),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: saving ? null : submit,
            child: Text(saving ? 'SAVING...' : 'SAVE'),
          ),
        ],
      ),
    );
  }
}
