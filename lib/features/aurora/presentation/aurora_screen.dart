import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

// ─── State Providers ────────────────────────────────────────────────────────

final _auroraTabProvider = StateProvider<int>((ref) => 0);
final _plannerTasksProvider =
    StateNotifierProvider<_TasksNotifier, List<_Task>>((ref) => _TasksNotifier());
final _explainModeProvider = StateProvider<int>((ref) => 0); // 0=kid,1=teen,2=pro,3=expert
final _writerTextProvider = StateProvider<String>((ref) => '');
final _writerOutputProvider = StateProvider<String>((ref) => '');
final _writerOutputLabelProvider = StateProvider<String>((ref) => '');
final _ideasProvider = StateProvider<List<_Idea>>((ref) => []);
final _moodProvider = StateProvider<String?>((ref) => null);
final _quoteIdxProvider = StateProvider<int>((ref) => 0);
final _explainResultProvider = StateProvider<_ExplainResult?>((ref) => null);

// ─── Models ──────────────────────────────────────────────────────────────────

class _Task {
  final int id;
  final String name;
  final String start;
  final String end;
  final String tag;
  bool done;

  _Task({
    required this.id,
    required this.name,
    required this.start,
    required this.end,
    required this.tag,
    this.done = false,
  });

  _Task copyWith({bool? done}) =>
      _Task(id: id, name: name, start: start, end: end, tag: tag, done: done ?? this.done);
}

class _TasksNotifier extends StateNotifier<List<_Task>> {
  int _nextId = 8;

  _TasksNotifier()
      : super([
          _Task(id: 1, name: 'Morning Review', start: '08:00', end: '08:30', tag: 'work'),
          _Task(id: 2, name: 'Deep Work Session', start: '09:00', end: '11:00', tag: 'work'),
          _Task(id: 3, name: 'Workout / Walk', start: '11:30', end: '12:30', tag: 'health'),
          _Task(id: 4, name: 'Lunch + Break', start: '13:00', end: '14:00', tag: 'personal'),
          _Task(id: 5, name: 'Read / Learn', start: '14:00', end: '15:00', tag: 'learn'),
          _Task(id: 6, name: 'Project Work', start: '15:30', end: '17:30', tag: 'work'),
          _Task(id: 7, name: 'Evening Wind-down', start: '20:00', end: '21:00', tag: 'personal'),
        ]);

  void toggle(int id) {
    state = [
      for (final t in state)
        if (t.id == id) t.copyWith(done: !t.done) else t
    ];
  }

  void delete(int id) => state = state.where((t) => t.id != id).toList();

  void add(String name, String start, String end, String tag) {
    state = [
      ...state,
      _Task(id: _nextId++, name: name, start: start, end: end, tag: tag),
    ];
  }
}

class _Idea {
  final String title;
  final String body;
  final int colorIdx;
  _Idea({required this.title, required this.body, required this.colorIdx});
}

class _ExplainResult {
  final String heading;
  final String body;
  final String analogy;
  final List<String> keys;
  _ExplainResult({
    required this.heading,
    required this.body,
    required this.analogy,
    required this.keys,
  });
}

// ─── Constants ───────────────────────────────────────────────────────────────

const _kQuotes = [
  '"The secret of getting ahead is getting started." — Mark Twain',
  '"It always seems impossible until it is done." — Nelson Mandela',
  '"Focus on being productive instead of busy." — Tim Ferriss',
  '"Do something today that your future self will thank you for."',
  '"The only way to do great work is to love what you do." — Steve Jobs',
  '"Small steps every day lead to big changes."',
  '"Either you run the day or the day runs you." — Jim Rohn',
];

const _kModes = ['🧒 5-Year-Old', '🧑 Teenager', '🎓 Professional', '🔬 Expert'];

const _kTagColors = {
  'work': Color(0xFF8B5CF6),
  'health': Color(0xFF10B981),
  'learn': Color(0xFF06B6D4),
  'personal': Color(0xFFF59E0B),
};

const _kTagEmoji = {
  'work': '💼',
  'health': '🏃',
  'learn': '📚',
  'personal': '✨',
};

final _kIdeaColors = [
  [const Color(0xFF8B5CF6), const Color(0xFF6D28D9)],
  [const Color(0xFF06B6D4), const Color(0xFF0E7490)],
  [const Color(0xFFEC4899), const Color(0xFFBE185D)],
  [const Color(0xFFF59E0B), const Color(0xFFB45309)],
  [const Color(0xFF10B981), const Color(0xFF065F46)],
  [const Color(0xFFF97316), const Color(0xFFC2410C)],
];

const _kTemplates = {
  'Email':
      'Subject: [Your Subject]\n\nDear [Name],\n\nI hope this message finds you well.\n\n[State your purpose clearly.]\n\n[Provide context or details.]\n\n[State your ask or next steps.]\n\nThank you for your time.\n\nBest regards,\n[Your Name]',
  'Blog Post':
      '# [Your Title]\n\n## Introduction\n[Hook the reader. State the problem you\'re solving.]\n\n## The Main Idea\n[Explain your core concept with examples.]\n\n## Why It Matters\n[Connect to the reader\'s challenges.]\n\n## Practical Steps\n• Step 1: ...\n• Step 2: ...\n\n## Conclusion\n[Summary + call to action]',
  'Startup Pitch':
      '🎯 Problem\n[Painful problem you solve]\n\n💡 Solution\n[What you do. How it\'s different.]\n\n📊 Market\n[Size, target customer, growth rate]\n\n💰 Business Model\n[How you make money]\n\n🚀 Traction\n[Users, revenue, growth proof]\n\n🙌 The Ask\n[What you need]',
  'Apology':
      'Dear [Name],\n\nI sincerely apologize for [situation].\n\nI understand my actions caused [impact] and I take full responsibility.\n\nI am committed to [specific change] to ensure this does not happen again.\n\nI value our relationship greatly.\n\nSincerely,\n[Your Name]',
  'Resume':
      'Professional Summary\n\nDynamic [Profession] with [X] years in [Industry]. Proven record of [Achievement 1].\n\nKey Skills:\n• [Skill 1]\n• [Skill 2]\n• [Skill 3]\n\nAchievements:\n• Achieved [result] by [action]',
};

// ─── Explain Data ─────────────────────────────────────────────────────────────

final _kExplainDB = <String, Map<String, _ExplainResult>>{
  'internet': {
    'kid': _ExplainResult(
      heading: '🌐 How the Internet Works',
      body:
          'Imagine a giant spider web connecting millions of computers around the world. When you want to see a video, your computer sends a tiny letter through the web. The other computer sends it back in tiny pieces, your computer puts them together — and tada!',
      analogy:
          'It\'s like ordering pizza 🍕 — you call the shop (send a request), they make your pizza, and deliver it to your door!',
      keys: [
        'Every computer has an address (IP address) like a home address',
        'Data travels in tiny packets, like puzzle pieces',
        'Wi-Fi, cables, and satellites carry the signals',
        'The Internet is millions of computers talking to each other',
      ],
    ),
    'teen': _ExplainResult(
      heading: '🌐 How the Internet Works',
      body:
          'The internet is a massive global network. When you visit a website, your browser sends a request to a server using HTTP/HTTPS. The server responds with data. This travels via routers that find the fastest path.',
      analogy:
          'Like sending a letter across cities — routers are like post offices finding the best route.',
      keys: [
        'IP addresses uniquely identify every device',
        'DNS translates website names to IP addresses',
        'Packets travel different routes and reassemble at destination',
        'HTTPS encrypts your data for security',
      ],
    ),
    'pro': _ExplainResult(
      heading: '🌐 How the Internet Works',
      body:
          'The internet uses the TCP/IP protocol suite. Clients resolve domain names via DNS, establish TCP connections, and communicate over HTTP/HTTPS. Data is broken into IP packets, routed via BGP, and reassembled. TLS encrypts the transport layer.',
      analogy:
          'A postal system with cryptography — numbered packets travel independently and reassemble at the destination.',
      keys: [
        'TCP/IP: Transmission Control / Internet Protocol stack',
        'DNS maps domain names to IP addresses',
        'BGP routes between autonomous systems',
        'TLS 1.3 encrypts data in transit with 0-RTT support',
      ],
    ),
    'expert': _ExplainResult(
      heading: '🌐 How the Internet Works',
      body:
          'Internet architecture: Physical/Data-link (Ethernet, Wi-Fi, fiber), Network (IPv4/IPv6, BGP), Transport (TCP reliable / UDP low-latency), Application (HTTP/2, HTTP/3 over QUIC). CDNs, Anycast routing, TLS 1.3.',
      analogy:
          'BGP is like a global airline network — each AS is an airport deciding optimal forwarding paths.',
      keys: [
        'HTTP/3 runs over QUIC (UDP-based, multiplexed streams)',
        'CDNs cache content at edge PoPs to reduce latency',
        'IPv6 expands the address space to 340 undecillion',
        'BGP hijacking remains a significant security threat',
      ],
    ),
  },
  'machine learning': {
    'kid': _ExplainResult(
      heading: '🤖 What is Machine Learning?',
      body:
          'Teaching a dog tricks with treats — except the dog is a computer and the treats are math! You show it lots of examples and it learns the pattern on its own. No one writes every rule!',
      analogy:
          'Like teaching a child to recognize cats 🐱 — show 1000 cat pictures and soon they can spot any cat!',
      keys: [
        'Computers learn from examples (data)',
        'They find patterns automatically',
        'No need to write every rule by hand',
        'Used in: Netflix, face recognition, spam filters',
      ],
    ),
    'teen': _ExplainResult(
      heading: '🤖 What is Machine Learning?',
      body:
          'Machine learning lets computers learn from data without explicit programming. Feed it training examples, it adjusts weights to minimize errors, then predicts outcomes on new data.',
      analogy:
          'Like studying flashcards — the more practice rounds (training), the better the performance.',
      keys: [
        'Training data: examples the model learns from',
        'Features: the inputs (age, height, color)',
        'Labels: the answers the model learns to predict',
        'Loss function measures how wrong the model is',
      ],
    ),
    'pro': _ExplainResult(
      heading: '🤖 What is Machine Learning?',
      body:
          'ML builds statistical models from training data. Paradigms: supervised (labeled, gradient descent), unsupervised (clustering, dimensionality reduction), reinforcement (reward-based). Core: regression, SVM, trees, neural nets.',
      analogy:
          'Optimization finds the lowest point in a multi-dimensional loss landscape — like a ball rolling downhill in a thousand dimensions.',
      keys: [
        'Bias-variance tradeoff: underfitting vs overfitting',
        'Cross-validation for honest model evaluation',
        'L1/L2 regularization prevents overfitting',
        'Adam optimizer: adaptive per-parameter learning rates',
      ],
    ),
    'expert': _ExplainResult(
      heading: '🤖 What is Machine Learning?',
      body:
          'Deep learning: ANNs trained via backprop (chain rule on computational graphs). Transformers: scaled dot-product attention O(n²). LLMs: autoregressive next-token, RLHF alignment. Key challenges: distribution shift, calibration, hallucination.',
      analogy:
          'Attention is a soft, differentiable key-value lookup — a fuzzy database query that learns which memories to retrieve.',
      keys: [
        'Attention: Q·Kᵀ/√d with softmax over V',
        'RLHF aligns LLMs using human preference data via PPO',
        'MoE: conditional compute for efficient scaling',
        'Emergent capabilities appear at scale thresholds',
      ],
    ),
  },
};

const _kQuickTopics = [
  {'icon': '🌐', 'label': 'Internet', 'key': 'internet'},
  {'icon': '🤖', 'label': 'Machine Learning', 'key': 'machine learning'},
  {'icon': '⛓', 'label': 'Blockchain', 'key': 'blockchain'},
  {'icon': '🧬', 'label': 'DNA', 'key': 'dna'},
  {'icon': '💰', 'label': 'Inflation', 'key': 'inflation'},
  {'icon': '🔮', 'label': 'Quantum Computing', 'key': 'quantum computing'},
];

const _kIdeaPool = <String, List<String>>{
  'app': [
    'Student Habit Tracker — gamified daily study streaks',
    'AI Meal Planner — personalized weekly menus + shopping list',
    'Local Skills Exchange — trade skills with neighbors',
    'Focus Timer with music integration for deep work',
    'Sleep Optimizer — science-backed advice from sleep data',
    'Career Compass — AI roadmap for career switches',
    'Voice-to-Task — speak your todos, AI organizes them',
    'Peer Tutoring Marketplace — students teaching students',
    'Mental Health Journal with AI mood insights',
    'Neighbourhood Safety Map — real-time community reports',
  ],
  'marketing': [
    'Micro-influencer seeding in niche communities',
    'Educational content series — share industry secrets',
    'Referral program with tiered rewards',
    'Behind-the-scenes brand storytelling on Reels',
    'Launch a free tool your target audience wants',
    'Community-led growth: Discord/Slack before the product',
    'Case studies spotlighting real customer transformations',
    'Email sequence with genuine value, zero hard sells',
    'SEO long-tail blog strategy for specific pain points',
    'Podcast guest appearances on industry shows',
  ],
  'productivity': [
    'Time-blocking before checking messages each morning',
    '"Eat the frog" — hardest task first',
    'Weekly review every Sunday: plan, reflect, reset',
    'Single-priority day: one major goal only',
    'Two-minute rule: if under 2 min, do it now',
    'Digital sunset: no screens 1 hour before bed',
    'Energy management over time management',
    'Batch similar tasks to cut context switching',
    '"Done list" alongside to-do for motivation',
    'Pomodoro: 25 min focus + 5 min break',
  ],
  'startup': [
    'EdTech for vernacular language learners',
    'AI legal assistant for small businesses',
    'Carbon offset marketplace for everyday purchases',
    'Mental health platform for teenagers',
    'AI-powered resume tailoring for every application',
    'Peer-to-peer learning platform for professionals',
    'Voice-first app designed for elderly users',
    'Smart farming advisory for smallholder farmers',
    'B2B SaaS for compliance documentation automation',
    'Subscription box for regional artisan products',
  ],
};

// ─── Main Screen ──────────────────────────────────────────────────────────────

/// AURORA — AI Productivity Suite integrated into HiTech
class AuroraScreen extends ConsumerWidget {
  const AuroraScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(_auroraTabProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    return Column(
      children: [
        // ── Tab Bar ──────────────────────────────────────────────────────────
        _AuroraTabBar(activeTab: tab, gold: gold, isDark: isDark),

        // ── Content ──────────────────────────────────────────────────────────
        Expanded(
          child: IndexedStack(
            index: tab,
            children: const [
              _PlannerPanel(),
              _ExplainerPanel(),
              _WriterPanel(),
              _BrainstormPanel(),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Tab Bar ─────────────────────────────────────────────────────────────────

class _AuroraTabBar extends ConsumerWidget {
  final int activeTab;
  final Color gold;
  final bool isDark;

  const _AuroraTabBar({
    required this.activeTab,
    required this.gold,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const tabs = [
      ('📅', 'Day Planner'),
      ('💡', 'Explain'),
      ('✍️', 'Write & Edit'),
      ('🧠', 'Brainstorm'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final isActive = activeTab == i;
          return Expanded(
            child: GestureDetector(
              onTap: () => ref.read(_auroraTabProvider.notifier).state = i,
              child: AnimatedContainer(
                duration: AppDurations.fast,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: isActive
                      ? gold.withValues(alpha: isDark ? 0.15 : 0.10)
                      : Colors.transparent,
                  borderRadius: AppRadius.smBorderRadius,
                  border: Border.all(
                    color: isActive ? gold.withValues(alpha: 0.5) : Colors.transparent,
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tabs[i].$1, style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(
                      tabs[i].$2,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                        color: isActive
                            ? gold
                            : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                        letterSpacing: 0.3,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PANEL 1: DAY PLANNER
// ─────────────────────────────────────────────────────────────────────────────

class _PlannerPanel extends ConsumerStatefulWidget {
  const _PlannerPanel();

  @override
  ConsumerState<_PlannerPanel> createState() => _PlannerPanelState();
}

class _PlannerPanelState extends ConsumerState<_PlannerPanel> {
  final _nameCtrl = TextEditingController();
  final _startCtrl = TextEditingController(text: '09:00');
  final _endCtrl = TextEditingController(text: '10:00');
  String _newTag = 'work';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(_plannerTasksProvider);
    final notifier = ref.read(_plannerTasksProvider.notifier);
    final mood = ref.watch(_moodProvider);
    final quoteIdx = ref.watch(_quoteIdxProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final sorted = [...tasks]..sort((a, b) => a.start.compareTo(b.start));
    final done = tasks.where((t) => t.done).length;
    final total = tasks.length;
    final pct = total > 0 ? done / total : 0.0;
    final next = sorted.where((t) => !t.done).firstOrNull;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: LayoutBuilder(
            builder: (ctx, cons) {
              final isWide = cons.maxWidth >= 600;
              return isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildTimeline(sorted, notifier, isDark, gold)),
                        const SizedBox(width: AppSpacing.lg),
                        SizedBox(
                          width: 280,
                          child: _buildSidebar(next, pct, done, total, mood, quoteIdx, isDark, gold),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        _buildSidebar(next, pct, done, total, mood, quoteIdx, isDark, gold),
                        const SizedBox(height: AppSpacing.lg),
                        _buildTimeline(sorted, notifier, isDark, gold),
                      ],
                    );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTimeline(List<_Task> sorted, _TasksNotifier notifier, bool isDark, Color gold) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel('📋 Today\'s Schedule', isDark),
        if (sorted.isEmpty)
          _emptyState('📭', 'No tasks yet. Add one below!', isDark)
        else
          ...sorted.asMap().entries.map((e) => _TaskTile(
                task: e.value,
                isLast: e.key == sorted.length - 1,
                notifier: notifier,
                isDark: isDark,
                gold: gold,
              )),
        const SizedBox(height: AppSpacing.lg),
        _buildAddForm(notifier, isDark, gold),
      ],
    );
  }

  Widget _buildAddForm(_TasksNotifier notifier, bool isDark, Color gold) {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('➕ Add New Task', isDark),
          _htField(_nameCtrl, 'Task name…', isDark),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(child: _htField(_startCtrl, 'Start (HH:MM)', isDark)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _htField(_endCtrl, 'End (HH:MM)', isDark)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            children: ['work', 'health', 'learn', 'personal'].map((tag) {
              final sel = _newTag == tag;
              return ChoiceChip(
                label: Text('${_kTagEmoji[tag]} $tag'),
                selected: sel,
                onSelected: (_) => setState(() => _newTag = tag),
                selectedColor: (_kTagColors[tag] ?? gold).withValues(alpha: 0.25),
                labelStyle: GoogleFonts.inter(
                  fontSize: 12,
                  color: sel ? (_kTagColors[tag] ?? gold) : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                ),
                backgroundColor: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.smBorderRadius,
                  side: BorderSide(
                    color: sel ? (_kTagColors[tag] ?? gold).withValues(alpha: 0.5) : Colors.transparent,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              _htButton('Add Task', gold, () {
                final name = _nameCtrl.text.trim();
                if (name.isEmpty) return;
                notifier.add(name, _startCtrl.text, _endCtrl.text, _newTag);
                _nameCtrl.clear();
              }),
              const SizedBox(width: AppSpacing.sm),
              TextButton(
                onPressed: () {
                  _nameCtrl.clear();
                  setState(() {});
                },
                child: Text('Clear', style: GoogleFonts.inter(color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText, fontSize: 13)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar(_Task? next, double pct, int done, int total, String? mood, int quoteIdx, bool isDark, Color gold) {
    return Column(
      children: [
        // Focus card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [gold, gold.withValues(alpha: 0.6)],
            ),
            borderRadius: AppRadius.mdBorderRadius,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('🎯 Next Up',
                  style: GoogleFonts.inter(
                      fontSize: 11, fontWeight: FontWeight.w700, color: Colors.black54, letterSpacing: 1.5)),
              const SizedBox(height: 6),
              Text(
                next != null ? '${_kTagEmoji[next.tag]} ${next.name}' : (total > 0 ? '🎉 All Done!' : '—'),
                style: GoogleFonts.playfairDisplay(
                    fontSize: 16, fontWeight: FontWeight.w700, color: Colors.black87),
              ),
              if (next != null)
                Text('${next.start} – ${next.end}',
                    style: GoogleFonts.inter(fontSize: 12, color: Colors.black54)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Progress
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionLabel('⚡ Progress', isDark),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: AppRadius.pillBorderRadius,
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 8,
                  backgroundColor: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
                  valueColor: AlwaysStoppedAnimation<Color>(gold),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('$done done', style: GoogleFonts.inter(fontSize: 12, color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
                  Text('$total total', style: GoogleFonts.inter(fontSize: 12, color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Mood
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionLabel('😊 Mood Check', isDark),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: ['😔', '😐', '🙂', '😄', '🚀'].map((e) {
                  final sel = mood == e;
                  return GestureDetector(
                    onTap: () => ref.read(_moodProvider.notifier).state = e,
                    child: AnimatedContainer(
                      duration: AppDurations.fast,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.smBorderRadius,
                        border: Border.all(color: sel ? gold : Colors.transparent, width: 1.5),
                        color: sel ? gold.withValues(alpha: 0.15) : Colors.transparent,
                      ),
                      child: Text(e, style: const TextStyle(fontSize: 22)),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Quote
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionLabel('💬 Daily Spark', isDark),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _kQuotes[quoteIdx % _kQuotes.length],
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton.icon(
                onPressed: () => ref.read(_quoteIdxProvider.notifier).state = quoteIdx + 1,
                icon: const Icon(Icons.refresh_rounded, size: 14),
                label: const Text('New Quote'),
                style: TextButton.styleFrom(
                  foregroundColor: gold,
                  textStyle: GoogleFonts.inter(fontSize: 12),
                  padding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TaskTile extends ConsumerWidget {
  final _Task task;
  final bool isLast;
  final _TasksNotifier notifier;
  final bool isDark;
  final Color gold;

  const _TaskTile({
    required this.task,
    required this.isLast,
    required this.notifier,
    required this.isDark,
    required this.gold,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tagColor = _kTagColors[task.tag] ?? gold;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Time label
        SizedBox(
          width: 52,
          child: Padding(
            padding: const EdgeInsets.only(top: 14, right: 8),
            child: Text(
              task.start,
              textAlign: TextAlign.right,
              style: GoogleFonts.inter(
                  fontSize: 11,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
            ),
          ),
        ),
        // Line + dot
        Column(
          children: [
            const SizedBox(height: 14),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: task.done ? tagColor : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
              ),
            ),
            if (!isLast)
              Container(width: 1, height: 48, color: isDark ? AppColors.goldBorderDark.withValues(alpha: 0.3) : AppColors.goldBorderLight.withValues(alpha: 0.3)),
          ],
        ),
        const SizedBox(width: 10),
        // Task card
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: AnimatedOpacity(
              duration: AppDurations.fast,
              opacity: task.done ? 0.5 : 1.0,
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
                  borderRadius: AppRadius.smBorderRadius,
                  border: Border(
                    left: BorderSide(color: tagColor, width: 3),
                    top: BorderSide(color: isDark ? AppColors.goldBorderDark.withValues(alpha: 0.3) : AppColors.goldBorderLight.withValues(alpha: 0.3)),
                    right: BorderSide(color: isDark ? AppColors.goldBorderDark.withValues(alpha: 0.3) : AppColors.goldBorderLight.withValues(alpha: 0.3)),
                    bottom: BorderSide(color: isDark ? AppColors.goldBorderDark.withValues(alpha: 0.3) : AppColors.goldBorderLight.withValues(alpha: 0.3)),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    // Check
                    GestureDetector(
                      onTap: () => notifier.toggle(task.id),
                      child: AnimatedContainer(
                        duration: AppDurations.fast,
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: task.done ? tagColor : Colors.transparent,
                          border: Border.all(
                              color: task.done ? tagColor : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                              width: 1.5),
                        ),
                        child: task.done
                            ? const Icon(Icons.check, size: 12, color: Colors.white)
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_kTagEmoji[task.tag]} ${task.name}',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                              decoration: task.done ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          Text(
                            '${task.start} – ${task.end}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Tag chip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: tagColor.withValues(alpha: 0.15),
                        borderRadius: AppRadius.pillBorderRadius,
                      ),
                      child: Text(
                        task.tag,
                        style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: tagColor),
                      ),
                    ),
                    const SizedBox(width: 4),
                    // Delete
                    GestureDetector(
                      onTap: () => notifier.delete(task.id),
                      child: Icon(Icons.close_rounded,
                          size: 16,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PANEL 2: EXPLAINER
// ─────────────────────────────────────────────────────────────────────────────

class _ExplainerPanel extends ConsumerStatefulWidget {
  const _ExplainerPanel();

  @override
  ConsumerState<_ExplainerPanel> createState() => _ExplainerPanelState();
}

class _ExplainerPanelState extends ConsumerState<_ExplainerPanel> {
  final _ctrl = TextEditingController();
  bool _loading = false;

  final _modeKeys = ['kid', 'teen', 'pro', 'expert'];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _explain() async {
    final raw = _ctrl.text.trim().toLowerCase();
    if (raw.isEmpty) return;
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;

    final mode = ref.read(_explainModeProvider);
    final modeKey = _modeKeys[mode];

    _ExplainResult? result;
    for (final entry in _kExplainDB.entries) {
      if (raw.contains(entry.key) || entry.key.contains(raw.split(' ').first)) {
        result = entry.value[modeKey];
        break;
      }
    }
    result ??= _genericExplain(_ctrl.text.trim(), modeKey);

    ref.read(_explainResultProvider.notifier).state = result;
    setState(() => _loading = false);
  }

  _ExplainResult _genericExplain(String topic, String mode) {
    final bodies = {
      'kid': '$topic is something really cool that helps people solve a problem! Scientists thought hard and came up with this to make life better. It takes something complicated and makes it work simply.',
      'teen': '$topic is a concept that has become important today. At its core, it involves principles that allow us to achieve things previously difficult or impossible.',
      'pro': '$topic refers to a domain with specific technical underpinnings operating through defined mechanisms. Professionals work with it by understanding core abstractions, performance, and failure modes.',
      'expert': 'At expert level, $topic involves deep understanding of theoretical foundations, practical constraints, and systemic trade-offs. Research frontiers push boundaries on performance, scalability, and correctness.',
    };
    return _ExplainResult(
      heading: '💡 $topic',
      body: bodies[mode] ?? bodies['kid']!,
      analogy: "It's like any well-engineered system — once you understand the inputs and outputs, the middle part becomes clear.",
      keys: [
        'Created to solve a real, painful problem',
        'Has evolved significantly over time',
        'Knowing the basics unlocks the advanced concepts',
        'Engage with primary sources to go deeper',
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(_explainModeProvider);
    final result = ref.watch(_explainResultProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    const teal = Color(0xFF06B6D4);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(builder: (ctx, cons) {
                final isWide = cons.maxWidth >= 560;
                final inputCard = GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionLabel('🔍 What do you want explained?', isDark),
                      _htField(_ctrl, 'e.g. How does the internet work? What is inflation?', isDark, maxLines: 4),
                      const SizedBox(height: AppSpacing.sm),
                      Text('Explain like I\'m a…',
                          style: GoogleFonts.inter(fontSize: 12, color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: List.generate(_kModes.length, (i) {
                          final sel = mode == i;
                          return GestureDetector(
                            onTap: () => ref.read(_explainModeProvider.notifier).state = i,
                            child: AnimatedContainer(
                              duration: AppDurations.fast,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: sel ? teal.withValues(alpha: 0.15) : Colors.transparent,
                                borderRadius: AppRadius.pillBorderRadius,
                                border: Border.all(
                                  color: sel ? teal : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                                ),
                              ),
                              child: Text(
                                _kModes[i],
                                style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: sel ? teal : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          _loading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, valueColor: AlwaysStoppedAnimation(teal)))
                              : _htButton('💡 Explain It!', teal, _explain),
                          const SizedBox(width: AppSpacing.sm),
                          TextButton(
                            onPressed: () {
                              _ctrl.clear();
                              ref.read(_explainResultProvider.notifier).state = null;
                            },
                            child: Text('Clear',
                                style: GoogleFonts.inter(color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText, fontSize: 13)),
                          ),
                        ],
                      ),
                    ],
                  ),
                );

                final resultCard = result != null
                    ? _ExplainResultCard(result: result, isDark: isDark, gold: gold, teal: teal, ref: ref)
                    : GlassCard(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('💡', style: TextStyle(fontSize: 40)),
                              const SizedBox(height: AppSpacing.sm),
                              Text('Type a topic and hit Explain It!',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                      color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                      fontSize: 14)),
                            ],
                          ),
                        ),
                      );

                return isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: inputCard),
                          const SizedBox(width: AppSpacing.lg),
                          Expanded(child: resultCard),
                        ],
                      )
                    : Column(children: [inputCard, const SizedBox(height: AppSpacing.lg), resultCard]);
              }),

              const SizedBox(height: AppSpacing.xl),

              // Quick explains
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionLabel('✨ Quick Explains', isDark),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: _kQuickTopics.map((t) {
                        return GestureDetector(
                          onTap: () {
                            _ctrl.text = t['label']!;
                            _explain();
                          },
                          child: Container(
                            width: 130,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
                              borderRadius: AppRadius.smBorderRadius,
                              border: Border.all(
                                  color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t['icon']!, style: const TextStyle(fontSize: 20)),
                                const SizedBox(height: 4),
                                Text(t['label']!,
                                    style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExplainResultCard extends StatelessWidget {
  final _ExplainResult result;
  final bool isDark;
  final Color gold;
  final Color teal;
  final WidgetRef ref;

  const _ExplainResultCard({
    required this.result,
    required this.isDark,
    required this.gold,
    required this.teal,
    required this.ref,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.onyxSurface.withValues(alpha: 0.5)
            : AppColors.pearlSurface.withValues(alpha: 0.5),
        borderRadius: AppRadius.mdBorderRadius,
        border: Border.all(color: teal.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: teal.withValues(alpha: 0.15),
              borderRadius: AppRadius.pillBorderRadius,
            ),
            child: Text('✦ Explained',
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: teal, letterSpacing: 1)),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(result.heading,
              style: GoogleFonts.playfairDisplay(
                  fontSize: 18, fontWeight: FontWeight.w700, color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText)),
          const SizedBox(height: AppSpacing.sm),
          Text(result.body,
              style: GoogleFonts.inter(
                  fontSize: 14,
                  height: 1.7,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
              borderRadius: AppRadius.smBorderRadius,
              border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('🎯 Analogy',
                    style: GoogleFonts.inter(
                        fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFFF59E0B))),
                const SizedBox(height: 4),
                Text(result.analogy,
                    style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFFFCD34D), height: 1.5)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...result.keys.map((k) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('✦ ',
                        style: GoogleFonts.inter(fontSize: 12, color: gold)),
                    Expanded(
                        child: Text(k,
                            style: GoogleFonts.inter(
                                fontSize: 13,
                                height: 1.5,
                                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText))),
                  ],
                ),
              )),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '${result.heading}\n\n${result.body}'));
                },
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copy'),
                style: TextButton.styleFrom(foregroundColor: gold, textStyle: GoogleFonts.inter(fontSize: 12)),
              ),
              TextButton.icon(
                onPressed: () {
                  ref.read(_writerTextProvider.notifier).state =
                      '${result.heading}\n\n${result.body}';
                  ref.read(_auroraTabProvider.notifier).state = 2;
                },
                icon: const Icon(Icons.edit_rounded, size: 14),
                label: const Text('Send to Writer'),
                style: TextButton.styleFrom(foregroundColor: gold, textStyle: GoogleFonts.inter(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PANEL 3: WRITER
// ─────────────────────────────────────────────────────────────────────────────

class _WriterPanel extends ConsumerStatefulWidget {
  const _WriterPanel();

  @override
  ConsumerState<_WriterPanel> createState() => _WriterPanelState();
}

class _WriterPanelState extends ConsumerState<_WriterPanel> {
  final _ctrl = TextEditingController();
  String _tone = 'Professional';
  bool _outputVisible = false;

  final _tones = ['Professional', 'Friendly & Casual', 'Persuasive', 'Creative', 'Formal', 'Concise'];

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() {
      ref.read(_writerTextProvider.notifier).state = _ctrl.text;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stored = ref.read(_writerTextProvider);
    if (stored.isNotEmpty && _ctrl.text.isEmpty) {
      _ctrl.text = stored;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  int get _wordCount {
    final t = _ctrl.text.trim();
    return t.isEmpty ? 0 : t.split(RegExp(r'\s+')).length;
  }

  void _runAction(String type) {
    final t = _ctrl.text.trim();
    if (t.isEmpty) return;
    String label, output;
    switch (type) {
      case 'improve':
        label = '✨ Improved Version';
        output = '[Improved]\n\n${t.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).map((s) => s[0].toUpperCase() + s.substring(1)).join('\n\n')}\n\n[Grammar, clarity, and flow enhanced. Active voice applied.]';
      case 'expand':
        label = '📈 Expanded';
        output = '$t\n\nFurthermore, this topic warrants deeper exploration. The underlying principles, historical context, and real-world applications each deserve dedicated attention. Additional examples strengthen the overall message.\n\nTo conclude, these points form the foundation of a richer discussion.';
      case 'shorten':
        label = '✂️ Shortened';
        final sentences = t.split('. ');
        output = '[Concise]\n\n${sentences.take(3).join('. ')}.';
      case 'tone':
        label = '🎭 $_tone Tone';
        output = '[$_tone Tone]\n\n$t\n\n[Rewritten with a $_tone tone — word choice, sentence structure, and register adjusted accordingly.]';
      case 'outline':
        label = '📋 Outline';
        final preview = t.split(' ').take(5).join(' ');
        output = '[Outline]\n\n1. Introduction\n   • Hook and context\n   • Thesis statement\n\n2. Main Point A: $preview…\n   • Supporting evidence\n   • Examples\n\n3. Main Point B: Development\n   • Key arguments\n   • Counter-arguments\n\n4. Implications & Conclusion\n   • Summary\n   • Call to action';
      case 'intro':
        label = '🚀 Introduction';
        final preview = t.split(' ').take(8).join(' ');
        output = '[Introduction]\n\nIn a world where $preview… matters more than ever, understanding the nuances of this topic isn\'t optional — it\'s essential. Whether you\'re a seasoned professional or just starting out, what follows will challenge your thinking.\n\nLet\'s dive in.';
      default:
        return;
    }
    ref.read(_writerOutputLabelProvider.notifier).state = label;
    ref.read(_writerOutputProvider.notifier).state = output;
    setState(() => _outputVisible = true);
  }

  @override
  Widget build(BuildContext context) {
    final outputText = ref.watch(_writerOutputProvider);
    final outputLabel = ref.watch(_writerOutputLabelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: LayoutBuilder(builder: (ctx, cons) {
            final isWide = cons.maxWidth >= 700;
            final editor = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionLabel('✍️ Writing Canvas', isDark),
                // Toolbar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
                    borderRadius: AppRadius.smBorderRadius,
                    border: Border.all(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                  ),
                  child: Row(
                    children: [
                      _toolbarBtn('B', isDark, () {
                        final sel = _ctrl.selection;
                        if (sel.isValid) {
                          final txt = _ctrl.text;
                          _ctrl.text = '${txt.substring(0, sel.start)}**${txt.substring(sel.start, sel.end)}**${txt.substring(sel.end)}';
                        }
                      }, bold: true),
                      _toolbarBtn('• List', isDark, () {
                        final pos = _ctrl.selection.baseOffset.clamp(0, _ctrl.text.length);
                        _ctrl.text = '${_ctrl.text.substring(0, pos)}• ${_ctrl.text.substring(pos)}';
                      }),
                      _toolbarBtn('H1', isDark, () {
                        final pos = _ctrl.selection.baseOffset.clamp(0, _ctrl.text.length);
                        _ctrl.text = '${_ctrl.text.substring(0, pos)}# ${_ctrl.text.substring(pos)}';
                      }),
                      _toolbarBtn('🗑 Clear', isDark, () => _ctrl.clear()),
                      _toolbarBtn('📋 Copy', isDark, () {
                        if (_ctrl.text.isNotEmpty) Clipboard.setData(ClipboardData(text: _ctrl.text));
                      }),
                      const Spacer(),
                      Text('$_wordCount words',
                          style: GoogleFonts.inter(fontSize: 11, color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                // Editor
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
                    borderRadius: AppRadius.mdBorderRadius,
                    border: Border.all(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                  ),
                  child: TextField(
                    controller: _ctrl,
                    maxLines: 14,
                    style: GoogleFonts.spaceGrotesk(
                        fontSize: 14,
                        height: 1.8,
                        color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText),
                    decoration: InputDecoration(
                      hintText: 'Start writing here… or paste your text to improve. Use AI tools to enhance, rewrite, or expand.',
                      hintStyle: GoogleFonts.spaceGrotesk(
                          fontSize: 13,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                      contentPadding: const EdgeInsets.all(AppSpacing.md),
                      border: InputBorder.none,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                // Output
                if (_outputVisible && outputText.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: gold.withValues(alpha: 0.05),
                      borderRadius: AppRadius.mdBorderRadius,
                      border: Border.all(color: gold.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(outputLabel,
                            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: gold, letterSpacing: 1)),
                        const SizedBox(height: AppSpacing.sm),
                        Text(outputText,
                            style: GoogleFonts.spaceGrotesk(
                                fontSize: 13,
                                height: 1.7,
                                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
                        const SizedBox(height: AppSpacing.sm),
                        Row(children: [
                          _htButton('✓ Apply', gold, () {
                            _ctrl.text = outputText;
                            setState(() => _outputVisible = false);
                          }),
                          const SizedBox(width: AppSpacing.sm),
                          TextButton(
                            onPressed: () => setState(() => _outputVisible = false),
                            child: Text('Discard',
                                style: GoogleFonts.inter(color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText, fontSize: 13)),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ],
              ],
            );

            final sidebar = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tone
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionLabel('🎭 Tone', isDark),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _tones.map((t) {
                          final sel = _tone == t;
                          return GestureDetector(
                            onTap: () => setState(() => _tone = t),
                            child: AnimatedContainer(
                              duration: AppDurations.fast,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: sel ? gold.withValues(alpha: 0.15) : Colors.transparent,
                                borderRadius: AppRadius.pillBorderRadius,
                                border: Border.all(
                                    color: sel ? gold : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight)),
                              ),
                              child: Text(t,
                                  style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: sel ? gold : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText))),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // AI Actions
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionLabel('🤖 AI Actions', isDark),
                      ...[
                        ('✨', 'Improve Writing', 'Fix grammar & flow', 'improve'),
                        ('📈', 'Expand', 'Make it longer', 'expand'),
                        ('✂️', 'Shorten', 'Cut to essentials', 'shorten'),
                        ('🎭', 'Change Tone', 'Apply selected tone', 'tone'),
                        ('📋', 'Outline', 'Structure your topic', 'outline'),
                        ('🚀', 'Write Intro', 'Compelling opening', 'intro'),
                      ].map((a) => _ActionTile(
                            icon: a.$1,
                            label: a.$2,
                            desc: a.$3,
                            isDark: isDark,
                            gold: gold,
                            onTap: () => _runAction(a.$4),
                          )),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Templates
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionLabel('📄 Templates', isDark),
                      ..._kTemplates.entries.map((e) => GestureDetector(
                            onTap: () {
                              _ctrl.text = e.value;
                              setState(() {});
                            },
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                              margin: const EdgeInsets.only(bottom: 6),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
                                borderRadius: AppRadius.smBorderRadius,
                                border: Border.all(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                              ),
                              child: Text(e.key,
                                  style: GoogleFonts.inter(
                                      fontSize: 13,
                                      color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText)),
                            ),
                          )),
                    ],
                  ),
                ),
              ],
            );

            return isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: editor),
                      const SizedBox(width: AppSpacing.lg),
                      SizedBox(width: 240, child: sidebar),
                    ],
                  )
                : Column(children: [editor, const SizedBox(height: AppSpacing.lg), sidebar]);
          }),
        ),
      ),
    );
  }

  Widget _toolbarBtn(String label, bool isDark, VoidCallback onTap, {bool bold = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(label,
            style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w500,
                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final String icon;
  final String label;
  final String desc;
  final bool isDark;
  final Color gold;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.desc,
    required this.isDark,
    required this.gold,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
          borderRadius: AppRadius.smBorderRadius,
          border: Border.all(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
        ),
        child: Row(
          children: [
            Text(icon, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText)),
                  Text(desc,
                      style: GoogleFonts.inter(
                          fontSize: 11,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PANEL 4: BRAINSTORM
// ─────────────────────────────────────────────────────────────────────────────

class _BrainstormPanel extends ConsumerStatefulWidget {
  const _BrainstormPanel();

  @override
  ConsumerState<_BrainstormPanel> createState() => _BrainstormPanelState();
}

class _BrainstormPanelState extends ConsumerState<_BrainstormPanel> {
  final _ctrl = TextEditingController();
  int _count = 6;
  bool _loading = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  List<String> _matchIdeas(String input) {
    final lower = input.toLowerCase();
    for (final entry in _kIdeaPool.entries) {
      if (lower.contains(entry.key) || entry.key.contains(lower.split(' ').first)) {
        return [...entry.value]..shuffle();
      }
    }
    return _genericIdeas(input);
  }

  List<String> _genericIdeas(String topic) => [
        '$topic + AI integration for smarter automation',
        'Community-driven $topic platform with gamification',
        '$topic subscription / service model',
        'Mobile-first $topic tool for Gen Z',
        '$topic analytics dashboard for data-driven decisions',
        'Offline-first $topic for low-connectivity areas',
        '$topic as B2B SaaS with freemium model',
        'Peer-to-peer $topic marketplace',
        '$topic + AR/VR immersive experience',
        'Daily micro-habit app centered on $topic',
        '$topic designed for seniors & accessibility',
        'Open-source $topic with premium tier',
      ];

  void _generate() async {
    if (_ctrl.text.trim().isEmpty) return;
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final pool = _matchIdeas(_ctrl.text.trim());
    pool.shuffle();
    final ideas = pool.take(_count).toList().asMap().entries.map((e) {
      final parts = e.value.split(' — ');
      return _Idea(
        title: parts.first,
        body: parts.length > 1 ? parts.skip(1).join(' — ') : 'Tap to explore this idea further.',
        colorIdx: e.key % _kIdeaColors.length,
      );
    }).toList();
    ref.read(_ideasProvider.notifier).state = ideas;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final ideas = ref.watch(_ideasProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    const amber = Color(0xFFF59E0B);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Input row
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('What do you want to brainstorm?',
                              style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
                          const SizedBox(height: 6),
                          _htField(_ctrl, 'e.g. App ideas for students, Marketing strategies, Study techniques…', isDark,
                              onSubmit: (_) => _generate()),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Wrap(
                          spacing: 6,
                          children: [6, 9, 12].map((n) {
                            final sel = _count == n;
                            return GestureDetector(
                              onTap: () => setState(() => _count = n),
                              child: AnimatedContainer(
                                duration: AppDurations.fast,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: sel ? amber.withValues(alpha: 0.15) : Colors.transparent,
                                  borderRadius: AppRadius.pillBorderRadius,
                                  border: Border.all(color: sel ? amber : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight)),
                                ),
                                child: Text('$n ideas',
                                    style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: sel ? amber : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText))),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 8),
                        _loading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(amber)))
                            : _htButton('🧠 Generate!', amber, _generate),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.md),

              // Tools row
              if (ideas.isNotEmpty)
                Row(children: [
                  TextButton.icon(
                    onPressed: () {
                      final shuffled = [...ideas];
                      shuffled.shuffle();
                      final recolored = shuffled
                          .asMap()
                          .entries
                          .map((e) => _Idea(title: e.value.title, body: e.value.body, colorIdx: e.key % _kIdeaColors.length))
                          .toList();
                      ref.read(_ideasProvider.notifier).state = recolored;
                    },
                    icon: const Icon(Icons.shuffle_rounded, size: 14),
                    label: const Text('Shuffle Colors'),
                    style: TextButton.styleFrom(foregroundColor: gold, textStyle: GoogleFonts.inter(fontSize: 12)),
                  ),
                  TextButton.icon(
                    onPressed: () => ref.read(_ideasProvider.notifier).state = [],
                    icon: const Icon(Icons.clear_all_rounded, size: 14),
                    label: const Text('Clear All'),
                    style: TextButton.styleFrom(
                        foregroundColor: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                        textStyle: GoogleFonts.inter(fontSize: 12)),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final text = 'Brainstorm: ${_ctrl.text}\n\n${ideas.asMap().entries.map((e) => '${e.key + 1}. ${e.value.title}').join('\n')}';
                      Clipboard.setData(ClipboardData(text: text));
                    },
                    icon: const Icon(Icons.copy_rounded, size: 14),
                    label: const Text('Copy All'),
                    style: TextButton.styleFrom(foregroundColor: gold, textStyle: GoogleFonts.inter(fontSize: 12)),
                  ),
                  const Spacer(),
                  Text('${ideas.length} ideas generated',
                      style: GoogleFonts.inter(
                          fontSize: 12,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
                ]),

              const SizedBox(height: AppSpacing.sm),

              // Ideas grid / empty
              if (ideas.isEmpty)
                _emptyState('🧠', 'Enter a topic and generate ideas!\nTry: "Side hustle ideas", "App features", "Study techniques"', isDark)
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: ideas.map((idea) => _IdeaCard(
                        idea: idea,
                        isDark: isDark,
                        onWritePressed: () {
                          ref.read(_writerTextProvider.notifier).state =
                              'Idea: ${idea.title}\n\n${idea.body}\n\n[Develop this idea here…]';
                          ref.read(_auroraTabProvider.notifier).state = 2;
                        },
                        onExplorePressed: () {
                          _ctrl.text = idea.title;
                          _generate();
                        },
                      )).toList(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IdeaCard extends StatelessWidget {
  final _Idea idea;
  final bool isDark;
  final VoidCallback onWritePressed;
  final VoidCallback onExplorePressed;

  const _IdeaCard({
    required this.idea,
    required this.isDark,
    required this.onWritePressed,
    required this.onExplorePressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _kIdeaColors[idea.colorIdx];
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 200, maxWidth: 260),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          borderRadius: AppRadius.mdBorderRadius,
          boxShadow: [
            BoxShadow(color: colors.first.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 8)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(idea.title,
                style: GoogleFonts.playfairDisplay(
                    fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white, height: 1.3)),
            if (idea.body.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(idea.body,
                  style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withValues(alpha: 0.8), height: 1.5),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                _ideaBtn('✍️ Write', onWritePressed),
                const SizedBox(width: 6),
                _ideaBtn('🔍 Explore', onExplorePressed),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _ideaBtn(String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: AppRadius.pillBorderRadius,
        ),
        child: Text(label, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
      ),
    );
  }
}

// ─── Shared Helpers ───────────────────────────────────────────────────────────

Widget _sectionLabel(String text, bool isDark) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
        ),
      ),
    );

Widget _emptyState(String emoji, String message, bool isDark) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
      child: Center(
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 48)),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                  fontSize: 14,
                  height: 1.6,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
            ),
          ],
        ),
      ),
    );

Widget _htField(TextEditingController ctrl, String hint, bool isDark,
    {int maxLines = 1, void Function(String)? onSubmit}) {
  return TextField(
    controller: ctrl,
    maxLines: maxLines,
    onSubmitted: onSubmit,
    style: GoogleFonts.inter(
        fontSize: 14,
        color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(
          fontSize: 13,
          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
      filled: true,
      fillColor: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: AppRadius.smBorderRadius,
        borderSide: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadius.smBorderRadius,
        borderSide: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: AppRadius.smBorderRadius,
        borderSide: BorderSide(color: AppColors.champagneGold, width: 1.5),
      ),
    ),
  );
}

Widget _htButton(String label, Color color, VoidCallback onTap) {
  return ElevatedButton(
    onPressed: onTap,
    style: ElevatedButton.styleFrom(
      backgroundColor: color,
      foregroundColor: Colors.black87,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillBorderRadius),
      elevation: 4,
      shadowColor: color.withValues(alpha: 0.4),
    ),
    child: Text(label,
        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700)),
  );
}
