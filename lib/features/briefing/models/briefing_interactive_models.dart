/// Interactive Executive Task stored locally via SharedPreferences.
class ExecutiveTask {
  final String id;
  final String title;
  final String priority; // 'High' | 'Medium' | 'Low'
  final String dueTime;
  final bool isCompleted;
  final DateTime createdAt;

  const ExecutiveTask({
    required this.id,
    required this.title,
    this.priority = 'High',
    this.dueTime = 'Today',
    this.isCompleted = false,
    required this.createdAt,
  });

  ExecutiveTask copyWith({
    String? id,
    String? title,
    String? priority,
    String? dueTime,
    bool? isCompleted,
    DateTime? createdAt,
  }) {
    return ExecutiveTask(
      id: id ?? this.id,
      title: title ?? this.title,
      priority: priority ?? this.priority,
      dueTime: dueTime ?? this.dueTime,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'priority': priority,
        'dueTime': dueTime,
        'isCompleted': isCompleted,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ExecutiveTask.fromJson(Map<String, dynamic> json) {
    return ExecutiveTask(
      id: json['id'] as String? ?? 'task-0',
      title: json['title'] as String? ?? '',
      priority: json['priority'] as String? ?? 'Medium',
      dueTime: json['dueTime'] as String? ?? 'Today',
      isCompleted: json['isCompleted'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// Executive Notification entry supporting read/unread tracking and deep navigation.
class BriefingNotificationItem {
  final String id;
  final String title;
  final String body;
  final String category; // 'Signal' | 'Task' | 'Vault' | 'System'
  final String timeAgo;
  final bool isRead;
  final String? routeTarget;

  const BriefingNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.timeAgo,
    this.isRead = false,
    this.routeTarget,
  });

  BriefingNotificationItem copyWith({
    String? id,
    String? title,
    String? body,
    String? category,
    String? timeAgo,
    bool? isRead,
    String? routeTarget,
  }) {
    return BriefingNotificationItem(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      category: category ?? this.category,
      timeAgo: timeAgo ?? this.timeAgo,
      isRead: isRead ?? this.isRead,
      routeTarget: routeTarget ?? this.routeTarget,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'category': category,
        'timeAgo': timeAgo,
        'isRead': isRead,
        'routeTarget': routeTarget,
      };

  factory BriefingNotificationItem.fromJson(Map<String, dynamic> json) {
    return BriefingNotificationItem(
      id: json['id'] as String? ?? 'notif-0',
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      category: json['category'] as String? ?? 'System',
      timeAgo: json['timeAgo'] as String? ?? 'Just now',
      isRead: json['isRead'] as bool? ?? false,
      routeTarget: json['routeTarget'] as String?,
    );
  }
}

/// Identifiers for reorderable / toggleable Smart Widgets on Executive Briefing.
enum BriefingWidgetId {
  commandOverview,
  dailyAiBriefing,
  todaysMeetings,
  marketPulse,
  sovereignVault,
  prioritySignals,
  macroMarkets,
  strategicAgenda,
  executiveSynthesis,
  recommendedActions;

  static BriefingWidgetId fromName(String name) {
    return BriefingWidgetId.values.firstWhere(
      (e) => e.name == name,
      orElse: () => BriefingWidgetId.commandOverview,
    );
  }
}

class BriefingWidgetConfig {
  final BriefingWidgetId id;
  final String title;
  final String subtitle;
  final bool isVisible;

  const BriefingWidgetConfig({
    required this.id,
    required this.title,
    required this.subtitle,
    this.isVisible = true,
  });

  BriefingWidgetConfig copyWith({
    BriefingWidgetId? id,
    String? title,
    String? subtitle,
    bool? isVisible,
  }) {
    return BriefingWidgetConfig(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      isVisible: isVisible ?? this.isVisible,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id.name,
        'title': title,
        'subtitle': subtitle,
        'isVisible': isVisible,
      };

  factory BriefingWidgetConfig.fromJson(Map<String, dynamic> json) {
    return BriefingWidgetConfig(
      id: BriefingWidgetId.fromName(json['id'] as String? ?? ''),
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      isVisible: json['isVisible'] as bool? ?? true,
    );
  }

  static List<BriefingWidgetConfig> defaultLayout() => const [
        BriefingWidgetConfig(
          id: BriefingWidgetId.commandOverview,
          title: 'Executive Command Center',
          subtitle: 'Live metrics capsule, tasks counter & quick assistant trigger',
          isVisible: true,
        ),
        BriefingWidgetConfig(
          id: BriefingWidgetId.dailyAiBriefing,
          title: 'Daily AI Briefing & Voice Player',
          subtitle: 'Morning synthesis across Tasks, Signals & Vault with TTS playback',
          isVisible: true,
        ),
        BriefingWidgetConfig(
          id: BriefingWidgetId.todaysMeetings,
          title: 'Aaj Ki Meetings (Calendar)',
          subtitle: "Today's device calendar events & in-app tasks/reminders schedule",
          isVisible: true,
        ),
        BriefingWidgetConfig(
          id: BriefingWidgetId.marketPulse,
          title: 'Market Pulse Analytics',
          subtitle: 'Dual-curve macro trend chart (7D / Jan–Dec) with dynamic scaling',
          isVisible: true,
        ),
        BriefingWidgetConfig(
          id: BriefingWidgetId.sovereignVault,
          title: 'Sovereign Vault Snapshot',
          subtitle: 'Encrypted asset valuation & zero-knowledge security health',
          isVisible: true,
        ),
        BriefingWidgetConfig(
          id: BriefingWidgetId.prioritySignals,
          title: 'Priority Intelligence Signals',
          subtitle: 'Interactive filter, search, pin/save & signal detail drawer',
          isVisible: true,
        ),
        BriefingWidgetConfig(
          id: BriefingWidgetId.executiveSynthesis,
          title: 'Executive Digest',
          subtitle: 'Strategic synthesis, key takeaways & deep dive shortcuts',
          isVisible: true,
        ),
        BriefingWidgetConfig(
          id: BriefingWidgetId.macroMarkets,
          title: 'Macro Ticker Strip',
          subtitle: 'Real-time tickers across crypto, equities, commodities & yields',
          isVisible: true,
        ),
        BriefingWidgetConfig(
          id: BriefingWidgetId.strategicAgenda,
          title: 'Strategic Engagements',
          subtitle: 'Schedule timeline with interactive completion tracking',
          isVisible: true,
        ),
        BriefingWidgetConfig(
          id: BriefingWidgetId.recommendedActions,
          title: 'Action Playbooks',
          subtitle: 'Direct execution playbooks & daily planner launch',
          isVisible: true,
        ),
      ];
}

