enum MemoryCategory {
  preference('Preference', 'Communications & formatting habits'),
  person('Person', 'Colleagues, investors, partners'),
  project('Project', 'Active initiatives & milestones'),
  fact('Fact', 'Facts, constraints, and business context');

  final String label;
  final String description;
  const MemoryCategory(this.label, this.description);

  // Backward-compatible aliases
  static const MemoryCategory preferences = preference;
  static const MemoryCategory entities = person;
  static const MemoryCategory projects = project;
  static const MemoryCategory constraints = fact;

  static MemoryCategory fromString(String val) {
    final lower = val.toLowerCase();
    return MemoryCategory.values.firstWhere(
      (e) => e.name.toLowerCase() == lower ||
             e.label.toLowerCase() == lower ||
             (lower == 'preferences' && e == preference) ||
             (lower == 'entities' && e == person) ||
             (lower == 'constraints' && e == fact),
      orElse: () => MemoryCategory.fact,
    );
  }
}

class MemoryItem {
  final String id;
  final String text;
  final MemoryCategory category;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool pinned;
  final double confidence;

  const MemoryItem({
    required this.id,
    required this.text,
    required this.category,
    required this.createdAt,
    required this.updatedAt,
    this.pinned = false,
    this.confidence = 0.95,
  });

  bool get isPinned => pinned;

  String get content => text;

  String get title {
    final colonIdx = text.indexOf(': ');
    if (colonIdx > 0 && colonIdx < 50) {
      return text.substring(0, colonIdx).trim();
    }
    final firstLine = text.split('\n').first.trim();
    if (firstLine.length <= 48) return firstLine;
    return '${firstLine.substring(0, 45)}...';
  }

  MemoryItem copyWith({
    String? id,
    String? text,
    MemoryCategory? category,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? pinned,
    double? confidence,
  }) {
    return MemoryItem(
      id: id ?? this.id,
      text: text ?? this.text,
      category: category ?? this.category,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      pinned: pinned ?? this.pinned,
      confidence: confidence ?? this.confidence,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MemoryItem && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
