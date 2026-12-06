import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/chat/presentation/widgets/gemini_sparkle.dart';

class GeminiPromptCardItem {
  final String category;
  final String title;
  final String prompt;
  final IconData icon;
  final List<Color> gradientColors;

  const GeminiPromptCardItem({
    required this.category,
    required this.title,
    required this.prompt,
    required this.icon,
    required this.gradientColors,
  });
}

/// Welcome empty state preserving the clean card layout while showcasing real
/// Hinglish starter prompts aligned with chat, coding, markets, live news, and daily tasks.
class ChatEmptyState extends StatefulWidget {
  final void Function(String text) onSuggestionTap;

  const ChatEmptyState({super.key, required this.onSuggestionTap});

  @override
  State<ChatEmptyState> createState() => _ChatEmptyStateState();
}

class _ChatEmptyStateState extends State<ChatEmptyState> {
  String _selectedCategory = 'All';

  static const List<GeminiPromptCardItem> _cards = [
    // Markets & Finance
    GeminiPromptCardItem(
      category: 'Markets',
      title: 'Aaj Gold aur USD/INR Rate',
      prompt: 'Aaj gold price aur USD to INR rate kya chal raha hai? Short summary do',
      icon: Icons.currency_exchange_rounded,
      gradientColors: [Color(0xFFFFB300), Color(0xFFFF6D00)],
    ),
    GeminiPromptCardItem(
      category: 'Markets',
      title: 'CPI Inflation Samjhao',
      prompt: 'CPI inflation kya hota hai aur RBI repo rate par iska kya asar padta hai?',
      icon: Icons.trending_up_rounded,
      gradientColors: [Color(0xFF00C853), Color(0xFF009688)],
    ),
    // Live News & Current Affairs
    GeminiPromptCardItem(
      category: 'News',
      title: 'Abhi Kya Chal Raha Hai',
      prompt: 'Abhi India aur tech duniya mein aaj ki 5 sabse badi news kya hain?',
      icon: Icons.public_rounded,
      gradientColors: [Color(0xFF4285F4), Color(0xFF00B0FF)],
    ),
    // Coding & Debugging
    GeminiPromptCardItem(
      category: 'Coding',
      title: 'FastAPI Error Fix Karo',
      prompt: 'Meri Python FastAPI POST API 422 validation error de rahi hai, runnable code ke saath fix samjhao',
      icon: Icons.code_rounded,
      gradientColors: [Color(0xFF2979FF), Color(0xFF651FFF)],
    ),
    GeminiPromptCardItem(
      category: 'Coding',
      title: 'SQL JOIN vs Table Comparison',
      prompt: 'SQL mein INNER JOIN aur LEFT JOIN ka difference ek comparison table aur example se samjhao',
      icon: Icons.table_chart_rounded,
      gradientColors: [Color(0xFF00BFA5), Color(0xFF00897B)],
    ),
    // Everyday Hinglish Writing & Explain
    GeminiPromptCardItem(
      category: 'Hinglish',
      title: 'Office Sick Leave Email',
      prompt: 'Manager ko bhejne ke liye ek polite aur crisp 1-day sick leave email likh do',
      icon: Icons.mark_email_read_rounded,
      gradientColors: [Color(0xFF7C4DFF), Color(0xFF448AFF)],
    ),
    GeminiPromptCardItem(
      category: 'Hinglish',
      title: 'Photosynthesis Easy Explain',
      prompt: 'Photosynthesis kya hota hai aur plants apna food kaise banate hain? Simple Hinglish points mein batao',
      icon: Icons.science_rounded,
      gradientColors: [Color(0xFF00E676), Color(0xFF1DE9B6)],
    ),
    GeminiPromptCardItem(
      category: 'Hinglish',
      title: 'High-Protein Veg Diet Plan',
      prompt: 'Daily ghar ke khane ke saath 70g protein wala simple veg diet plan table mein banao',
      icon: Icons.restaurant_menu_rounded,
      gradientColors: [Color(0xFFE91E63), Color(0xFFFF9800)],
    ),
  ];

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;

    final filteredCards = _selectedCategory == 'All'
        ? _cards
        : _cards.where((c) => c.category == _selectedCategory).toList();

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 1. Sparkle Star Header
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const GeminiSparkle(size: 36.0),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'HiTech AI Assistant',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 16.0,
                          fontWeight: FontWeight.w700,
                          color: appTheme.primary,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14.0),

                // 2. Main Greeting Headline
                Text(
                  '${_greeting()}! Aaj kis cheez mein help chahiye?',
                  style: GoogleFonts.inter(
                    fontSize: 28.0,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: appTheme.text,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 8.0),

                Text(
                  'Hinglish, Hindi ya English mein kuch bhi poochho — live news, markets, coding ya documents:',
                  style: GoogleFonts.inter(
                    fontSize: 14.0,
                    height: 1.5,
                    color: appTheme.mutedText,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 20.0),

                // 3. Category Filter Tabs
                Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  alignment: WrapAlignment.center,
                  children: ['All', 'Markets', 'News', 'Coding', 'Hinglish'].map((cat) {
                    final isSelected = _selectedCategory == cat;
                    final label = switch (cat) {
                      'All' => 'All',
                      'Markets' => 'Markets',
                      'News' => 'Live News',
                      'Coding' => 'Coding',
                      _ => 'Hinglish',
                    };
                    return ChoiceChip(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                      label: Text(
                        label,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? appTheme.primary : appTheme.mutedText,
                        ),
                      ),
                      selected: isSelected,
                      showCheckmark: false,
                      selectedColor: appTheme.primary.withValues(alpha: isDark ? 0.18 : 0.10),
                      backgroundColor: appTheme.surface,
                      side: BorderSide(
                        color: isSelected ? appTheme.primary : appTheme.border,
                        width: isSelected ? 1.2 : 1.0,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _selectedCategory = cat);
                      },
                    );
                  }).toList(),
                ),

                const SizedBox(height: 22.0),

                // 4. Interactive Starter Cards Grid (2 columns on wide, 1 column on narrow)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final crossAxisCount = constraints.maxWidth > 580 ? 2 : 1;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 14.0,
                        mainAxisSpacing: 14.0,
                        childAspectRatio: crossAxisCount == 2 ? 2.55 : 3.1,
                      ),
                      itemCount: filteredCards.length,
                      itemBuilder: (context, index) {
                        final card = filteredCards[index];
                        return _GeminiPromptCard(
                          key: Key('welcome_starter_card_$index'),
                          card: card,
                          isDark: isDark,
                          onTap: () => widget.onSuggestionTap(card.prompt),
                        );
                      },
                    );
                  },
                ),

                const SizedBox(height: 24.0),

                // 5. Compact Active Model Footer
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 7.0),
                  decoration: BoxDecoration(
                    color: appTheme.surfaceHigh.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: appTheme.border,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF10B981),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Powered by ${AiModelConstants.geminiChatModel} · Live Search & On-Device Privacy',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: appTheme.mutedText,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GeminiPromptCard extends StatefulWidget {
  final GeminiPromptCardItem card;
  final bool isDark;
  final VoidCallback onTap;

  const _GeminiPromptCard({
    super.key,
    required this.card,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_GeminiPromptCard> createState() => _GeminiPromptCardState();
}

class _GeminiPromptCardState extends State<_GeminiPromptCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final isDark = widget.isDark;
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14.0),
          decoration: BoxDecoration(
            color: _isHovered
                ? appTheme.primary.withValues(alpha: isDark ? 0.14 : 0.07)
                : appTheme.surface,
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(
              color: _isHovered ? widget.card.gradientColors[0] : appTheme.border,
              width: _isHovered ? 1.4 : 0.9,
            ),
            boxShadow: _isHovered
                ? [
                    BoxShadow(
                      color: widget.card.gradientColors[0].withValues(alpha: isDark ? 0.22 : 0.12),
                      blurRadius: 12.0,
                      offset: const Offset(0, 4),
                    )
                  ]
                : [],
          ),
          child: Row(
            children: [
              // Icon Badge with Gradient Background
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: widget.card.gradientColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12.0),
                ),
                child: Icon(widget.card.icon, color: Colors.white, size: 21.0),
              ),
              const SizedBox(width: 14.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      widget.card.title,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: appTheme.text,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3.0),
                    Text(
                      widget.card.prompt,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: appTheme.mutedText,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6.0),
              Icon(
                Icons.arrow_forward_rounded,
                size: 16.0,
                color: _isHovered
                    ? widget.card.gradientColors[0]
                    : appTheme.mutedText.withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
