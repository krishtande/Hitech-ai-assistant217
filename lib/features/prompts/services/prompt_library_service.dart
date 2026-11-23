import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/features/prompts/models/prompt_template.dart';

final promptLibraryServiceProvider = Provider<PromptLibraryService>((ref) {
  return PromptLibraryService();
});

/// Service managing prompt templates, JSON import/export, and persistence
class PromptLibraryService {
  static const String _storageKey = 'hitech_prompt_templates_v1';
  static const _uuid = Uuid();

  /// Default pre-loaded executive templates
  static final List<PromptTemplate> defaultTemplates = [
    PromptTemplate(
      id: 'default-bluf-briefing',
      title: 'BLUF Executive Briefing',
      description: 'Bottom Line Up Front strategic memo with immediate implications and recommended decision',
      category: 'Leadership',
      templateText: 'Generate a high-impact Bottom Line Up Front (BLUF) executive briefing on {topic}. Audience: {audience}. Required tone: {tone}. Structure: 1. Core Decision Required, 2. Immediate Strategic Context, 3. Trade-off Matrix, 4. Action Recommendation.',
      isPinned: true,
      createdAt: DateTime(2026, 1, 1),
    ),
    PromptTemplate(
      id: 'default-risk-matrix',
      title: 'Strategic Risk & Mitigation Matrix',
      description: 'Categorizes operational, financial, and counterparty risks with dual mitigation pathways',
      category: 'Strategy',
      templateText: 'Develop a comprehensive Strategic Risk Matrix for {initiative} over a {horizon} horizon. Detail probability, severity (1-5), primary counterparty exposure, and two non-overlapping mitigation contingencies.',
      isPinned: true,
      createdAt: DateTime(2026, 1, 2),
    ),
    PromptTemplate(
      id: 'default-investment-memo',
      title: 'Investment Committee Memo',
      description: 'Venture / private equity committee one-pager covering market size, moat, and terms',
      category: 'Finance',
      templateText: 'Draft an executive Investment Committee memorandum for {company}. Investment ask: {ask}. Detail the defensible economic moat ({moat}), unit economics, key diligence milestones, and downside protection covenants.',
      isPinned: false,
      createdAt: DateTime(2026, 1, 3),
    ),
    PromptTemplate(
      id: 'default-okr-synthesis',
      title: 'Quarterly OKR Synthesis',
      description: 'Translates high-level corporate strategy into measurable executive objectives and key results',
      category: 'Operations',
      templateText: 'Synthesize quarterly Objectives and Key Results (OKRs) for {department} for {quarter}. Define 3 ambitious objectives with 3 strictly measurable, mathematically quantifiable key results each.',
      isPinned: false,
      createdAt: DateTime(2026, 1, 4),
    ),
    PromptTemplate(
      id: 'default-competitive-teardown',
      title: 'Competitive Intelligence Teardown',
      description: 'Rigorous analysis of competitor positioning, pricing moats, and vulnerabilities',
      category: 'Strategy',
      templateText: 'Conduct an executive competitive teardown of {competitor} targeting their {product}. Identify their margin vulnerability, customer switching barriers, and our counter-positioning wedge.',
      isPinned: false,
      createdAt: DateTime(2026, 1, 5),
    ),
  ];

  Future<List<PromptTemplate>> getTemplates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.trim().isEmpty) {
        // Return default set and store
        await _saveList(defaultTemplates);
        return defaultTemplates;
      }

      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded.map((item) => PromptTemplate.fromJson(item as Map<String, dynamic>)).toList();
      // Sort pinned first, then by date descending
      list.sort((a, b) {
        if (a.isPinned != b.isPinned) {
          return a.isPinned ? -1 : 1;
        }
        return b.createdAt.compareTo(a.createdAt);
      });
      return list;
    } catch (_) {
      return defaultTemplates;
    }
  }

  Future<void> saveTemplate(PromptTemplate template) async {
    final list = await getTemplates();
    final index = list.indexWhere((t) => t.id == template.id);
    if (index >= 0) {
      list[index] = template;
    } else {
      list.insert(0, template);
    }
    await _saveList(list);
  }

  Future<void> createTemplate({
    required String title,
    required String description,
    required String templateText,
    String category = 'Custom',
    bool isPinned = false,
  }) async {
    final template = PromptTemplate(
      id: _uuid.v4(),
      title: title,
      description: description,
      templateText: templateText,
      category: category,
      isPinned: isPinned,
      createdAt: DateTime.now(),
    );
    await saveTemplate(template);
  }

  Future<void> deleteTemplate(String id) async {
    final list = await getTemplates();
    list.removeWhere((t) => t.id == id);
    await _saveList(list);
  }

  Future<void> togglePin(String id) async {
    final list = await getTemplates();
    final index = list.indexWhere((t) => t.id == id);
    if (index >= 0) {
      final current = list[index];
      list[index] = current.copyWith(isPinned: !current.isPinned);
      await _saveList(list);
    }
  }

  Future<String> exportToJson() async {
    final list = await getTemplates();
    final data = list.map((t) => t.toJson()).toList();
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(data);
  }

  Future<int> importFromJson(String jsonString) async {
    try {
      final dynamic decoded = jsonDecode(jsonString);
      if (decoded is! List) return 0;

      final existing = await getTemplates();
      final existingIds = existing.map((t) => t.id).toSet();

      int count = 0;
      for (final item in decoded) {
        if (item is Map) {
          final template = PromptTemplate.fromJson(Map<String, dynamic>.from(item));
          if (!existingIds.contains(template.id)) {
            existing.insert(0, template);
            existingIds.add(template.id);
            count++;
          }
        }
      }

      if (count > 0) {
        await _saveList(existing);
      }
      return count;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _saveList(List<PromptTemplate> list) async {
    final prefs = await SharedPreferences.getInstance();
    final data = list.map((t) => t.toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(data));
  }
}
