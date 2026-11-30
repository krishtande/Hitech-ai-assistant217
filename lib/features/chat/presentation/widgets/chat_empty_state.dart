import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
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

/// Google Gemini-grade rich empty state with multi-color gradient header,
/// category tabs, and interactive prompt cards.
class ChatEmptyState extends StatefulWidget {
  final void Function(String text) onSuggestionTap;

  const ChatEmptyState({super.key, required this.onSuggestionTap});

  @override
  State<ChatEmptyState> createState() => _ChatEmptyStateState();
}

class _ChatEmptyStateState extends State<ChatEmptyState> {
  String _selectedCategory = 'All';

  static const List<GeminiPromptCardItem> _cards = [
    // Visual & Creative
    GeminiPromptCardItem(
      category: 'Creative',
      title: 'Generate Stunning AI Photo',
      prompt: 'give me a mumbai city photo at sunset',
      icon: Icons.auto_awesome_rounded,
      gradientColors: [Color(0xFF4285F4), Color(0xFF9C27B0)],
    ),
    GeminiPromptCardItem(
      category: 'Creative',
      title: 'Royal Enfield in Himalayas',
      prompt: 'royal enfield bullet bike on mountain road at sunrise',
      icon: Icons.two_wheeler_rounded,
      gradientColors: [Color(0xFFE91E63), Color(0xFFFF9800)],
    ),
    // Coding & Engineering
    GeminiPromptCardItem(
      category: 'Coding',
      title: 'Write a Python FastAPI Service',
      prompt: 'Write a production-ready Python FastAPI REST API with JWT authentication and Pydantic validation',
      icon: Icons.code_rounded,
      gradientColors: [Color(0xFF00C853), Color(0xFF00B0FF)],
    ),
    GeminiPromptCardItem(
      category: 'Coding',
      title: 'Flutter Riverpod Architecture',
      prompt: 'Explain Flutter state management with Riverpod and give an example of async notifier',
      icon: Icons.devices_rounded,
      gradientColors: [Color(0xFF2979FF), Color(0xFF651FFF)],
    ),
    // Knowledge & Science
    GeminiPromptCardItem(
      category: 'Science',
      title: 'Photosynthesis & Formulas',
      prompt: 'photosynthesis kya hai aur pani ka rasayanik formula samjhao',
      icon: Icons.science_rounded,
      gradientColors: [Color(0xFF00E676), Color(0xFF1DE9B6)],
    ),
    GeminiPromptCardItem(
      category: 'Science',
      title: 'World Capitals & Landmarks',
      prompt: 'Tell me about New York City five boroughs and Paris landmarks',
      icon: Icons.public_rounded,
      gradientColors: [Color(0xFFFFB300), Color(0xFFFF5722)],
    ),
    // Hindi & Everyday
    GeminiPromptCardItem(
      category: 'Hindi',
      title: 'Masala Chai Recipe',
      prompt: 'chai kaise banaye ekdum badhiya kadak masala chai recipe',
      icon: Icons.coffee_rounded,
      gradientColors: [Color(0xFFFF9100), Color(0xFFFF3D00)],
    ),
    GeminiPromptCardItem(
      category: 'Hindi',
      title: 'Formal Leave Application',
      prompt: 'office ke liye formal sick leave application email likho',
      icon: Icons.mark_email_read_rounded,
      gradientColors: [Color(0xFF7C4DFF), Color(0xFF448AFF)],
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
                // 1. Google Gemini Sparkle Star Header
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const GeminiSparkle(size: 38.0),
                    const SizedBox(width: 12),
                    Flexible(
                      child: ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [
                            Color(0xFF4285F4), // Google Blue
                            Color(0xFF9C27B0), // Gemini Violet
                            Color(0xFFE91E63), // Pink
                            Color(0xFFFFB300), // Gold
                          ],
                        ).createShader(bounds),
                        child: Text(
                          'HiTech Gemini Sovereign',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 16.0,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16.0),

                // 2. Main Greeting Headline
                Builder(
                  builder: (context) {
                    final appTheme = context.appTheme;
                    if (!isDark) {
                      return Text(
                        '${_greeting()}, Executive',
                        style: GoogleFonts.inter(
                          fontSize: 32.0,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                          color: appTheme.text,
                        ),
                        textAlign: TextAlign.center,
                      );
                    }
                    return ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [
                          Color(0xFFE8EAED),
                          Color(0xFFBDC1C6),
                          Color(0xFFD4AF37),
                        ],
                      ).createShader(bounds),
                      child: Text(
                        '${_greeting()}, Executive',
                        style: GoogleFonts.inter(
                          fontSize: 34.0,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    );
                  },
                ),

                const SizedBox(height: 8.0),

                Text(
                  'Where would you like to start today? Ask any question in English, Hindi or Hinglish:',
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    height: 1.5,
                    color: isDark ? const Color(0xFF9AA0A6) : const Color(0xFF64748B),
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 22.0),

                // 3. Category Filter Tabs (Wrap prevents chip label clipping on any viewport)
                Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  alignment: WrapAlignment.center,
                  children: ['All', 'Creative', 'Coding', 'Science', 'Hindi'].map((cat) {
                    final isSelected = _selectedCategory == cat;
                    final appTheme = context.appTheme;
                    return ChoiceChip(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                      label: Text(
                        cat == 'All'
                            ? '✨ All'
                            : (cat == 'Creative'
                                ? '🎨 Creative'
                                : (cat == 'Coding'
                                    ? '💻 Coding'
                                    : (cat == 'Science' ? '🔬 Science' : '🇮🇳 Hindi'))),
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? appTheme.primary : appTheme.mutedText,
                        ),
                      ),
                      selected: isSelected,
                      showCheckmark: false,
                      selectedColor: appTheme.primary.withValues(alpha: isDark ? 0.18 : 0.10),
                      backgroundColor: isDark
                          ? const Color(0xFF1B1B24).withValues(alpha: 0.6)
                          : appTheme.surface,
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

                const SizedBox(height: 24.0),

                // 4. Gemini Interactive Cards Grid (2 columns on wide, 1 column on narrow)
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
                        childAspectRatio: crossAxisCount == 2 ? 2.6 : 3.2,
                      ),
                      itemCount: filteredCards.length,
                      itemBuilder: (context, index) {
                        final card = filteredCards[index];
                        return _GeminiPromptCard(
                          card: card,
                          isDark: isDark,
                          onTap: () => widget.onSuggestionTap(card.prompt),
                        );
                      },
                    );
                  },
                ),

                const SizedBox(height: 28.0),

                // 5. Engine Status Footer
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E28) : const Color(0xFFF1F3F4),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark ? const Color(0xFF333346) : const Color(0xFFE0E0E0),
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
                          color: Color(0xFF00E676),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Multimodal Gemini Intelligence Engine · 100% Sovereign Active',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: isDark ? const Color(0xFFAAAAAA) : const Color(0xFF555555),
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
            color: isDark
                ? (_isHovered ? const Color(0xFF262638) : const Color(0xFF1A1A24))
                : (_isHovered ? const Color(0xFFE8F0FE) : const Color(0xFFF8F9FA)),
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(
              color: _isHovered
                  ? widget.card.gradientColors[0]
                  : (isDark ? const Color(0xFF2D2D3E) : const Color(0xFFE2E4E8)),
              width: _isHovered ? 1.4 : 0.9,
            ),
            boxShadow: _isHovered
                ? [
                    BoxShadow(
                      color: widget.card.gradientColors[0].withValues(alpha: isDark ? 0.25 : 0.15),
                      blurRadius: 14.0,
                      offset: const Offset(0, 4),
                    )
                  ]
                : [],
          ),
          child: Row(
            children: [
              // Icon Badge with Gradient Background
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: widget.card.gradientColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12.0),
                ),
                child: Icon(widget.card.icon, color: Colors.white, size: 22.0),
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
                        color: isDark ? Colors.white : const Color(0xFF202124),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3.0),
                    Text(
                      widget.card.prompt,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: isDark ? const Color(0xFF888899) : const Color(0xFF5F6368),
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
                    : (isDark ? const Color(0xFF444455) : const Color(0xFFCCCCCC)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
