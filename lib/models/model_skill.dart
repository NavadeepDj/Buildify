class ModelSkill {
  const ModelSkill(this.name, this.instructions, {this.enabled = true});

  final String name;
  final String instructions;
  final bool enabled;

  ModelSkill withEnabled(bool value) =>
      ModelSkill(name, instructions, enabled: value);

  factory ModelSkill.fromJson(Map<String, dynamic> json) => ModelSkill(
    json['name'] as String,
    json['instructions'] as String,
    enabled: json['enabled'] as bool,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'instructions': instructions,
    'enabled': enabled,
  };

  static List<Map<String, String>> messages(
    List<ModelSkill> skills,
    String prompt,
  ) {
    final instructions = skills
        .where((s) => s.enabled)
        .map((s) => s.instructions)
        .join('\n\n');
    return [
      if (instructions.isNotEmpty) {'role': 'system', 'content': instructions},
      {'role': 'user', 'content': prompt},
    ];
  }
}
