import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/security/presentation/widgets/security_pin_dialog.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/luxury_text_field.dart';

class VaultWorkspaceView extends ConsumerStatefulWidget {
  const VaultWorkspaceView({super.key});

  @override
  ConsumerState<VaultWorkspaceView> createState() => _VaultWorkspaceViewState();
}

class _VaultWorkspaceViewState extends ConsumerState<VaultWorkspaceView> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleSend() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();
    ref.read(vaultControllerProvider.notifier).sendMessage(text);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(vaultControllerProvider);
    final notifier = ref.read(vaultControllerProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final isDesktop = MediaQuery.of(context).size.width >= 860;

    return Column(
      children: [
        // Top Security Control Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          decoration: BoxDecoration(
            color: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
            border: Border(
              bottom: BorderSide(
                color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                width: 1.0,
              ),
            ),
          ),
          child: isDesktop
              ? Row(
                  children: [
                    Container(
                      width: 32.0,
                      height: 32.0,
                      decoration: BoxDecoration(
                        color: gold.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.shield_rounded, color: gold, size: 18.0),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'CONFIDENTIAL VAULT ACTIVE',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.0,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.1,
                                    color: gold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8.0),
                              Container(
                                width: 6.0,
                                height: 6.0,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF10B981),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'All sessions encrypted at rest via AES-256-GCM on this device · Zero cloud upload.',
                            style: GoogleFonts.inter(
                              fontSize: 12.0,
                              color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        GoldButton(
                          text: 'New Session',
                          icon: Icons.add_rounded,
                          height: 36.0,
                          onPressed: () => notifier.newVaultChat(),
                        ),
                        GhostButton(
                          text: 'Change PIN',
                          icon: Icons.password_rounded,
                          height: 36.0,
                          onPressed: () => SecurityPinDialog.show(
                            context,
                            mode: PinDialogMode.change,
                          ),
                        ),
                        GhostButton(
                          text: 'Lock Vault',
                          icon: Icons.lock_rounded,
                          height: 36.0,
                          onPressed: () => notifier.lock(),
                        ),
                      ],
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 30.0,
                          height: 30.0,
                          decoration: BoxDecoration(
                            color: gold.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.shield_rounded, color: gold, size: 16.0),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      'CONFIDENTIAL VAULT ACTIVE',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.0,
                                        color: gold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6.0),
                                  Container(
                                    width: 6.0,
                                    height: 6.0,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF10B981),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                'Encrypted on-device via AES-256-GCM · Local only',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        GoldButton(
                          text: 'New Session',
                          icon: Icons.add_rounded,
                          height: 34.0,
                          onPressed: () => notifier.newVaultChat(),
                        ),
                        GhostButton(
                          text: 'Change PIN',
                          icon: Icons.password_rounded,
                          height: 34.0,
                          onPressed: () => SecurityPinDialog.show(
                            context,
                            mode: PinDialogMode.change,
                          ),
                        ),
                        GhostButton(
                          text: 'Lock Vault',
                          icon: Icons.lock_rounded,
                          height: 34.0,
                          onPressed: () => notifier.lock(),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
        if (state.errorMessage != null && state.errorMessage!.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            color: const Color(0xFFF43F5E).withValues(alpha: 0.12),
            child: Text(
              state.errorMessage!,
              style: GoogleFonts.inter(fontSize: 12.0, color: const Color(0xFFF43F5E)),
            ),
          ),

        // Main Body (Split View or Single View)
        Expanded(
          child: isDesktop
              ? Row(
                  children: [
                    // Left drawer: Vault sessions
                    SizedBox(
                      width: 280.0,
                      child: _buildVaultSessionsList(context, state, notifier, isDark, gold),
                    ),
                    VerticalDivider(
                      width: 1.0,
                      color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                    ),
                    // Right area: Active conversation
                    Expanded(
                      child: _buildChatArea(context, state, isDark, gold, textColor),
                    ),
                  ],
                )
              : _buildChatArea(context, state, isDark, gold, textColor),
        ),
      ],
    );
  }

  Widget _buildVaultSessionsList(
    BuildContext context,
    dynamic state,
    VaultController notifier,
    bool isDark,
    Color gold,
  ) {
    final convs = state.conversations;

    return Container(
      color: isDark ? AppColors.onyxBackground : AppColors.pearlBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'ENCRYPTED SESSIONS',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: gold,
                  ),
                ),
                Text(
                  '${convs.length}',
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w600,
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1.0),
          Expanded(
            child: convs.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        'No confidential chats yet. Start a new session or move chats to the vault.',
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    itemCount: convs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 4.0),
                    itemBuilder: (context, index) {
                      final c = convs[index];
                      final isSelected = c.id == state.activeConversationId;
                      final dateStr = DateFormat('MMM d, h:mm a').format(c.updatedAt);

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => notifier.selectConversation(c.id),
                          borderRadius: AppRadius.smBorderRadius,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? gold.withValues(alpha: isDark ? 0.15 : 0.10)
                                  : Colors.transparent,
                              borderRadius: AppRadius.smBorderRadius,
                              border: Border.all(
                                color: isSelected
                                    ? gold.withValues(alpha: 0.4)
                                    : Colors.transparent,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.lock_rounded, size: 14.0, color: gold),
                                const SizedBox(width: 8.0),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.title,
                                        style: GoogleFonts.inter(
                                          fontSize: 13.0,
                                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                          color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        dateStr,
                                        style: GoogleFonts.inter(
                                          fontSize: 11.0,
                                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  icon: Icon(
                                    Icons.more_vert_rounded,
                                    size: 16.0,
                                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                  ),
                                  onSelected: (val) {
                                    if (val == 'restore') {
                                      notifier.restoreFromVault(c.id);
                                    } else if (val == 'delete') {
                                      notifier.deleteVaultConversation(c.id);
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'restore',
                                      child: Row(
                                        children: [
                                          Icon(Icons.unarchive_outlined, size: 16.0),
                                          SizedBox(width: 8.0),
                                          Text('Move to Main Chat'),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(Icons.delete_outline_rounded, size: 16.0, color: Color(0xFFF43F5E)),
                                          SizedBox(width: 8.0),
                                          Text('Delete Session', style: TextStyle(color: Color(0xFFF43F5E))),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatArea(
    BuildContext context,
    dynamic state,
    bool isDark,
    Color gold,
    Color textColor,
  ) {
    final msgs = state.messages;

    return Column(
      children: [
        // Messages list
        Expanded(
          child: msgs.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56.0,
                        height: 56.0,
                        decoration: BoxDecoration(
                          color: gold.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                          border: Border.all(color: gold.withValues(alpha: 0.3)),
                        ),
                        child: Icon(Icons.shield_outlined, color: gold, size: 28.0),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Secure Confidential Channel',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 20.0,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Encrypted locally. Zero cloud transmission.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 13.0,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: msgs.length,
                  itemBuilder: (context, index) {
                    final msg = msgs[index];
                    final isUser = msg.role == MessageRole.user;

                    return Align(
                      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        constraints: const BoxConstraints(maxWidth: 620.0),
                        child: GlassCard(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_rounded,
                                    size: 11.0,
                                    color: gold,
                                  ),
                                  const SizedBox(width: 4.0),
                                  Text(
                                    isUser ? 'YOU (ENCRYPTED)' : 'HITECH LOCAL VAULT (ON-DEVICE)',
                                    style: GoogleFonts.inter(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                      color: gold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6.0),
                              Text(
                                msg.text.isEmpty && msg.status == MessageStatus.streaming
                                    ? 'Synthesizing encrypted response...'
                                    : msg.text,
                                style: GoogleFonts.inter(
                                  fontSize: 14.0,
                                  color: textColor,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),

        // Bottom text field
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
            border: Border(
              top: BorderSide(
                color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                width: 1.0,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: LuxuryTextField(
                  controller: _textController,
                  hintText: 'Type confidential query (encrypted with AES-256-GCM)...',
                  onChanged: (_) {},
                  textInputAction: TextInputAction.send,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              GoldButton(
                text: 'Send',
                icon: Icons.send_rounded,
                onPressed: _handleSend,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
