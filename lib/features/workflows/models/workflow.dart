enum WorkflowTrigger {
  timeOfDay('Time of Day', 'Triggered at a specific scheduled time'),
  appOpen('App Launch', 'Triggered each time the application is opened'),
  manual('Manual / Quick Action', 'Executed on demand with a single click');

  final String label;
  final String description;
  const WorkflowTrigger(this.label, this.description);
}

enum WorkflowActionType {
  openChatWithPrompt('Open Chat with Prompt', 'Opens consultation with a strategic prompt pre-loaded'),
  showBriefing('Launch Daily Briefing', 'Directly synthesizes and presents morning executive briefing'),
  addReminder('Create Executive Reminder', 'Injects high-priority reminder fact into Cognitive Memory');

  final String label;
  final String description;
  const WorkflowActionType(this.label, this.description);
}

class Workflow {
  final String id;
  final String name;
  final String description;
  final WorkflowTrigger trigger;
  final WorkflowActionType action;
  final String payload; // e.g., Prompt text or Reminder text
  final String? timeString; // e.g. "08:30"
  final bool isEnabled;

  const Workflow({
    required this.id,
    required this.name,
    required this.description,
    required this.trigger,
    required this.action,
    required this.payload,
    this.timeString,
    this.isEnabled = false,
  });

  Workflow copyWith({
    String? id,
    String? name,
    String? description,
    WorkflowTrigger? trigger,
    WorkflowActionType? action,
    String? payload,
    String? timeString,
    bool? isEnabled,
  }) {
    return Workflow(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      trigger: trigger ?? this.trigger,
      action: action ?? this.action,
      payload: payload ?? this.payload,
      timeString: timeString ?? this.timeString,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'trigger': trigger.name,
        'action': action.name,
        'payload': payload,
        'timeString': timeString,
        'isEnabled': isEnabled,
      };

  factory Workflow.fromJson(Map<String, dynamic> json) {
    return Workflow(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      trigger: WorkflowTrigger.values.firstWhere(
        (e) => e.name == json['trigger'],
        orElse: () => WorkflowTrigger.manual,
      ),
      action: WorkflowActionType.values.firstWhere(
        (e) => e.name == json['action'],
        orElse: () => WorkflowActionType.openChatWithPrompt,
      ),
      payload: json['payload'] as String? ?? '',
      timeString: json['timeString'] as String?,
      isEnabled: json['isEnabled'] as bool? ?? false,
    );
  }
}
