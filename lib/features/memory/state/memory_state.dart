import 'package:hitech/features/memory/models/memory_item.dart';

class MemoryState {
  final List<MemoryItem> items;
  final MemoryCategory? selectedCategory; // null = 'All'
  final String searchQuery;
  final bool isContextInjectionEnabled;
  final bool isLoading;

  const MemoryState({
    this.items = const [],
    this.selectedCategory,
    this.searchQuery = '',
    this.isContextInjectionEnabled = true,
    this.isLoading = false,
  });

  List<MemoryItem> get filteredItems {
    return items.where((item) {
      if (selectedCategory != null && item.category != selectedCategory) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        final query = searchQuery.toLowerCase();
        final matchesText = item.text.toLowerCase().contains(query);
        final matchesCategory = item.category.label.toLowerCase().contains(query);
        return matchesText || matchesCategory;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        // Pinned items first, then updated recently
        if (a.pinned && !b.pinned) return -1;
        if (!a.pinned && b.pinned) return 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });
  }

  int get pinnedCount => items.where((i) => i.pinned).length;

  /// Groups items by category for grouped display
  Map<MemoryCategory, List<MemoryItem>> get groupedItems {
    final map = <MemoryCategory, List<MemoryItem>>{};
    for (final cat in MemoryCategory.values) {
      final list = filteredItems.where((i) => i.category == cat).toList();
      if (list.isNotEmpty) {
        map[cat] = list;
      }
    }
    return map;
  }

  MemoryState copyWith({
    List<MemoryItem>? items,
    MemoryCategory? selectedCategory,
    bool clearCategory = false,
    String? searchQuery,
    bool? isContextInjectionEnabled,
    bool? isLoading,
  }) {
    return MemoryState(
      items: items ?? this.items,
      selectedCategory: clearCategory ? null : (selectedCategory ?? this.selectedCategory),
      searchQuery: searchQuery ?? this.searchQuery,
      isContextInjectionEnabled:
          isContextInjectionEnabled ?? this.isContextInjectionEnabled,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}
