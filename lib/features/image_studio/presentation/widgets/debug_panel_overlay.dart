import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hitech/core/theme/app_colors.dart';

class DebugPanelOverlay extends StatefulWidget {
  final String provider;
  final String model;
  final int seed;
  final int latencyMs;
  final String originalPrompt;
  final String finalPrompt;
  final String negativePrompt;
  final bool isMock;
  final VoidCallback? onClose;

  const DebugPanelOverlay({
    super.key,
    required this.provider,
    required this.model,
    required this.seed,
    required this.latencyMs,
    required this.originalPrompt,
    required this.finalPrompt,
    required this.negativePrompt,
    required this.isMock,
    this.onClose,
  });

  @override
  State<DebugPanelOverlay> createState() => _DebugPanelOverlayState();
}

class _DebugPanelOverlayState extends State<DebugPanelOverlay> {
  bool _isCollapsed = false;

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard'),
        duration: const Duration(seconds: 2),
        backgroundColor: AppColors.onyxBackground,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isCollapsed) {
      return Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: ActionChip(
            avatar: const Icon(Icons.bug_report_rounded, size: 14, color: AppColors.champagneGold),
            label: const Text('DEBUG', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            backgroundColor: AppColors.onyxBackground.withValues(alpha: 0.9),
            side: const BorderSide(color: AppColors.champagneGold, width: 0.8),
            onPressed: () => setState(() => _isCollapsed = false),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.topRight,
      child: Container(
        margin: const EdgeInsets.all(12),
        width: 320,
        decoration: BoxDecoration(
          color: const Color(0xE6121218),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: widget.isMock ? const Color(0xFFE53935) : AppColors.champagneGold.withValues(alpha: 0.5),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.6),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: widget.isMock ? const Color(0x33E53935) : AppColors.champagneGold.withValues(alpha: 0.12),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
              ),
              child: Row(
                children: [
                  Icon(
                    widget.isMock ? Icons.warning_amber_rounded : Icons.terminal_rounded,
                    size: 16,
                    color: widget.isMock ? const Color(0xFFFF6B6B) : AppColors.champagneGold,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.isMock ? 'DEBUG: MOCK ACTIVE' : 'AI GENERATION TELEMETRY',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.1,
                      color: widget.isMock ? const Color(0xFFFF6B6B) : AppColors.champagneGold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.remove_rounded, size: 16, color: Colors.white70),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    onPressed: () => setState(() => _isCollapsed = true),
                    tooltip: 'Minimize',
                  ),
                  if (widget.onClose != null)
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white70),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      onPressed: widget.onClose,
                      tooltip: 'Hide',
                    ),
                ],
              ),
            ),

            // Content rows
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildRow('Provider', widget.provider),
                  _buildRow('Model', widget.model),
                  _buildRow('Seed', widget.seed.toString()),
                  _buildRow('Latency', '${widget.latencyMs} ms'),
                  if (widget.isMock)
                    Container(
                      margin: const EdgeInsets.only(top: 6, bottom: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0x26FF5252),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0x66FF5252)),
                      ),
                      child: const Text(
                        'MOCK - images are not generated from your prompt',
                        style: TextStyle(color: Color(0xFFFF8A80), fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                  const Divider(color: Colors.white12, height: 16),
                  _buildExpandableText('Original Prompt', widget.originalPrompt),
                  const SizedBox(height: 6),
                  _buildExpandableText('Final Expanded Prompt', widget.finalPrompt),
                  if (widget.negativePrompt.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _buildExpandableText('Negative Prompt', widget.negativePrompt),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600, fontFamily: 'monospace'),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableText(String label, String text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10, fontWeight: FontWeight.w500)),
            InkWell(
              onTap: () => _copyToClipboard(text, label),
              child: const Row(
                children: [
                  Icon(Icons.copy_rounded, size: 11, color: AppColors.champagneGold),
                  SizedBox(width: 3),
                  Text('Copy', style: TextStyle(color: AppColors.champagneGold, fontSize: 10)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.white10),
          ),
          child: Text(
            text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 10, height: 1.3),
          ),
        ),
      ],
    );
  }
}
