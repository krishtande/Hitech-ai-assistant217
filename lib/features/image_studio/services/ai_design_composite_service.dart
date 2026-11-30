import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';

/// Preset AI design elements that can be added onto an uploaded image.
enum AiDesignElement {
  goldenZariBorder('Golden Zari Border', 'शाही ज़री बॉर्डर', Icons.border_outer_rounded),
  peacockMotif('Royal Peacock Motif', 'राजसी मयूर कलाकृति', Icons.nature_people_rounded),
  floralEmbroidery('Floral Zari Vines', 'फ्लोरल रेशम कढ़ाई', Icons.local_florist_rounded),
  silkButiPattern('Traditional Silk Buti', 'पारंपरिक बूटी पैटर्न', Icons.grain_rounded),
  diamondSparkle('Jeweled Sparkle & Glint', 'रत्न व डायमंड चमक', Icons.auto_awesome_rounded),
  techUiHud('AI Tech HUD & UI Cards', 'टेक HUD व UI कार्ड्स', Icons.dashboard_customize_rounded),
  cyberpunkNeonGlow('Cyberpunk Neon Glow Frame', 'साइबरपंक नियॉन फ्रेम', Icons.flash_on_rounded),
  sacredMandala('Sacred Mandala Centerpiece', 'मंडला चक्र कलाकृति', Icons.camera_rounded),
  designerCrest('Luxury Brand Watermark', 'डिज़ाइनर लोगो / मोहर', Icons.diamond_rounded),
  goldenSunlightGlow('Warm Golden Sunlight', 'गोल्डन सनलाइट वार्म शेड', Icons.wb_sunny_rounded),
  royalEmeraldTint('Royal Emerald Hue', 'एमराल्ड ग्रीन शेड', Icons.palette_rounded),
  rubyCrimsonTint('Ruby Crimson Hue', 'रूबी क्रिम्सन शेड', Icons.color_lens_rounded),
  sapphireBlueTint('Sapphire Blue Hue', 'रॉयल सफायर ब्लू', Icons.water_drop_rounded);

  final String label;
  final String hindiLabel;
  final IconData icon;
  const AiDesignElement(this.label, this.hindiLabel, this.icon);
}

/// High-performance Canvas Composite Engine for AI Design Customization.
/// Overlays prompt-driven decorative patterns, embroidery, zari lace borders,
/// peacock motifs, and jewelry sparkles directly onto user-uploaded images.
class AiDesignCompositeService {
  /// Parses a natural language design prompt (English or Hindi/Hinglish)
  /// and returns the detected set of design elements to apply.
  static Set<AiDesignElement> parsePromptToElements(String prompt) {
    final lower = prompt.toLowerCase();
    final detected = <AiDesignElement>{};

    // 1. Golden Zari Border
    if (lower.contains('border') ||
        lower.contains('zari') ||
        lower.contains('kinari') ||
        lower.contains('lace') ||
        lower.contains('gotta') ||
        lower.contains('patti') ||
        lower.contains('frame') ||
        lower.contains('frame banao')) {
      detected.add(AiDesignElement.goldenZariBorder);
    }

    // 2. Peacock Motif
    if (lower.contains('peacock') ||
        lower.contains('mor') ||
        lower.contains('mayur') ||
        lower.contains('pakshi') ||
        lower.contains('feather') ||
        lower.contains('pankh') ||
        lower.contains('kalgi')) {
      detected.add(AiDesignElement.peacockMotif);
    }

    // 3. Floral Embroidery
    if (lower.contains('floral') ||
        lower.contains('flower') ||
        lower.contains('phool') ||
        lower.contains('embroidery') ||
        lower.contains('kadhai') ||
        lower.contains('rose') ||
        lower.contains('petal') ||
        lower.contains('vine') ||
        lower.contains('bel') ||
        lower.contains('resham')) {
      detected.add(AiDesignElement.floralEmbroidery);
    }

    // 4. Silk Buti Pattern
    if (lower.contains('buti') ||
        lower.contains('booti') ||
        lower.contains('pattern') ||
        lower.contains('print') ||
        lower.contains('polka') ||
        lower.contains('dots') ||
        lower.contains('paisley') ||
        lower.contains('kalka')) {
      detected.add(AiDesignElement.silkButiPattern);
    }

    // 5. Diamond Sparkle & Glint
    if (lower.contains('sparkle') ||
        lower.contains('glitter') ||
        lower.contains('shine') ||
        lower.contains('shimmer') ||
        lower.contains('diamond') ||
        lower.contains('heera') ||
        lower.contains('chamko') ||
        lower.contains('glow') ||
        lower.contains('chamak') ||
        lower.contains('sitara') ||
        lower.contains('jewel')) {
      detected.add(AiDesignElement.diamondSparkle);
    }

    // 6. AI Tech HUD & UI Cards
    if (lower.contains('ui') ||
        lower.contains('ux') ||
        lower.contains('website') ||
        lower.contains('dashboard') ||
        lower.contains('hud') ||
        lower.contains('interface') ||
        lower.contains('tech') ||
        lower.contains('graph') ||
        lower.contains('card') ||
        lower.contains('widget') ||
        lower.contains('assistant')) {
      detected.add(AiDesignElement.techUiHud);
    }

    // 7. Cyberpunk Neon Glow
    if (lower.contains('neon') ||
        lower.contains('cyber') ||
        lower.contains('cyberpunk') ||
        lower.contains('electric') ||
        lower.contains('blue glow') ||
        lower.contains('cyan') ||
        lower.contains('futuristic')) {
      detected.add(AiDesignElement.cyberpunkNeonGlow);
    }

    // 8. Sacred Mandala
    if (lower.contains('mandala') ||
        lower.contains('chakra') ||
        lower.contains('circle art') ||
        lower.contains('medallion') ||
        lower.contains('gol design') ||
        lower.contains('center')) {
      detected.add(AiDesignElement.sacredMandala);
    }

    // 9. Brand Crest / Logo
    if (lower.contains('brand') ||
        lower.contains('logo') ||
        lower.contains('crest') ||
        lower.contains('watermark') ||
        lower.contains('seal') ||
        lower.contains('naam') ||
        lower.contains('tag') ||
        lower.contains('title') ||
        lower.contains('signature')) {
      detected.add(AiDesignElement.designerCrest);
    }

    // 10. Warm Golden Sunlight Glow
    if (lower.contains('sunlight') ||
        lower.contains('sun') ||
        lower.contains('dhoop') ||
        lower.contains('warm') ||
        lower.contains('golden glow') ||
        lower.contains('peela')) {
      detected.add(AiDesignElement.goldenSunlightGlow);
    }

    // 11. Color Tints
    if (lower.contains('emerald') || lower.contains('green') || lower.contains('hara')) {
      detected.add(AiDesignElement.royalEmeraldTint);
    } else if (lower.contains('crimson') || lower.contains('red') || lower.contains('lal') || lower.contains('maroon')) {
      detected.add(AiDesignElement.rubyCrimsonTint);
    } else if (lower.contains('sapphire') || lower.contains('blue') || lower.contains('neela')) {
      detected.add(AiDesignElement.sapphireBlueTint);
    }

    // If user typed general saree instructions
    if (detected.isEmpty) {
      if (lower.contains('saree') || lower.contains('sari') || lower.contains('dress')) {
        detected.add(AiDesignElement.goldenZariBorder);
        detected.add(AiDesignElement.floralEmbroidery);
        detected.add(AiDesignElement.diamondSparkle);
      } else {
        detected.add(AiDesignElement.goldenZariBorder);
        detected.add(AiDesignElement.diamondSparkle);
      }
    }

    return detected;
  }

  /// Decodes image bytes asynchronously into a [ui.Image].
  static Future<ui.Image> decodeImage(Uint8List bytes) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, (img) => completer.complete(img));
    return completer.future;
  }

  /// Composites the specified design elements directly onto the uploaded image.
  static Future<Uint8List> applyDesignElements({
    required Uint8List sourceBytes,
    required Set<AiDesignElement> elements,
    String? customBrandText,
  }) async {
    final srcImage = await decodeImage(sourceBytes);
    final width = srcImage.width;
    final height = srcImage.height;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));

    // 1. Paint original image
    final srcRect = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    canvas.drawImage(srcImage, Offset.zero, Paint()..filterQuality = FilterQuality.high);

    // 2. Color Hue Tints (if selected)
    if (elements.contains(AiDesignElement.royalEmeraldTint)) {
      _applyColorOverlay(canvas, srcRect, const Color(0xFF0F5132), 0.20);
    } else if (elements.contains(AiDesignElement.rubyCrimsonTint)) {
      _applyColorOverlay(canvas, srcRect, const Color(0xFF842029), 0.20);
    } else if (elements.contains(AiDesignElement.sapphireBlueTint)) {
      _applyColorOverlay(canvas, srcRect, const Color(0xFF084298), 0.20);
    }

    // 3. Warm Golden Sunlight Glow
    if (elements.contains(AiDesignElement.goldenSunlightGlow)) {
      _drawGoldenSunlightGlow(canvas, width.toDouble(), height.toDouble());
    }

    // 4. Traditional Silk Buti Pattern (Repeating delicate gold droplet/paisley motifs)
    if (elements.contains(AiDesignElement.silkButiPattern)) {
      _drawSilkButiGrid(canvas, width.toDouble(), height.toDouble());
    }

    // 5. Sacred Mandala Centerpiece
    if (elements.contains(AiDesignElement.sacredMandala)) {
      _drawSacredMandala(canvas, width.toDouble(), height.toDouble());
    }

    // 6. Floral Zari Vines & Motifs
    if (elements.contains(AiDesignElement.floralEmbroidery)) {
      _drawFloralZariVines(canvas, width.toDouble(), height.toDouble());
    }

    // 7. Royal Peacock Motif
    if (elements.contains(AiDesignElement.peacockMotif)) {
      _drawRoyalPeacockMotif(canvas, width.toDouble(), height.toDouble());
    }

    // 8. Golden Zari Border (Ornate multi-layered lace & scalloped edge)
    if (elements.contains(AiDesignElement.goldenZariBorder)) {
      _drawGoldenZariBorder(canvas, width.toDouble(), height.toDouble());
    }

    // 9. Cyberpunk Neon Glow Frame
    if (elements.contains(AiDesignElement.cyberpunkNeonGlow)) {
      _drawCyberpunkNeonFrame(canvas, width.toDouble(), height.toDouble());
    }

    // 10. AI Tech HUD & UI Cards (for Website UI/UX layouts)
    if (elements.contains(AiDesignElement.techUiHud)) {
      _drawTechUiHud(canvas, width.toDouble(), height.toDouble());
    }

    // 11. Jeweled Diamond Sparkles & Light Glints
    if (elements.contains(AiDesignElement.diamondSparkle)) {
      _drawDiamondSparkles(canvas, width.toDouble(), height.toDouble());
    }

    // 12. Luxury Brand Crest / Watermark
    if (elements.contains(AiDesignElement.designerCrest)) {
      _drawBrandCrest(canvas, width.toDouble(), height.toDouble(), customBrandText ?? 'HiTech Royal Couture');
    }

    final picture = recorder.endRecording();
    final renderedImage = await picture.toImage(width, height);
    final byteData = await renderedImage.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  // ─── Drawing Helpers ───

  static void _applyColorOverlay(Canvas canvas, Rect rect, Color color, double opacity) {
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..blendMode = BlendMode.color;
    canvas.drawRect(rect, paint);
  }

  static void _drawGoldenSunlightGlow(Canvas canvas, double w, double h) {
    final sunGlow = Paint()
      ..shader = ui.Gradient.radial(
        Offset(w * 0.15, h * 0.15),
        w * 0.65,
        [
          const Color(0xFFFFE082).withValues(alpha: 0.35),
          const Color(0xFFFFA000).withValues(alpha: 0.15),
          Colors.transparent,
        ],
        [0.0, 0.45, 1.0],
      )
      ..blendMode = BlendMode.screen;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), sunGlow);
  }

  static void _drawCyberpunkNeonFrame(Canvas canvas, double w, double h) {
    final inset = min(w, h) * 0.04;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, w - 2 * inset, h - 2 * inset),
      const Radius.circular(16),
    );

    // Outer cyan neon glow
    final glowPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(w, h),
        [const Color(0xFF00FFFF), const Color(0xFFFF007F), const Color(0xFF00FF88)],
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 8.0);
    canvas.drawRRect(rrect, glowPaint);

    // Inner sharp hairline
    final sharpPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawRRect(rrect, sharpPaint);

    // Tech corner ticks
    final tickPaint = Paint()
      ..color = const Color(0xFF00FFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    const tickLen = 28.0;
    // Top-left
    canvas.drawLine(Offset(inset - 4, inset + 20), Offset(inset - 4, inset + 20 + tickLen), tickPaint);
    canvas.drawLine(Offset(inset + 20, inset - 4), Offset(inset + 20 + tickLen, inset - 4), tickPaint);
    // Bottom-right
    canvas.drawLine(Offset(w - inset + 4, h - inset - 20), Offset(w - inset + 4, h - inset - 20 - tickLen), tickPaint);
    canvas.drawLine(Offset(w - inset - 20, h - inset + 4), Offset(w - inset - 20 - tickLen, h - inset + 4), tickPaint);
  }

  static void _drawTechUiHud(Canvas canvas, double w, double h) {
    // 1. Top Right Floating Glass AI HUD Panel
    final hudWidth = (w * 0.38).clamp(240.0, 420.0);
    const hudHeight = 110.0;
    final hudRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w - hudWidth - 30, 30, hudWidth, hudHeight),
      const Radius.circular(16),
    );

    // Smoked frosted glass background
    canvas.drawRRect(
      hudRect,
      Paint()..color = const Color(0xFF0B0D17).withValues(alpha: 0.78),
    );
    canvas.drawRRect(
      hudRect,
      Paint()
        ..color = const Color(0xFF00F2FE).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Live Spline Wave in HUD
    final wavePath = Path();
    const startY = 105.0;
    wavePath.moveTo(w - hudWidth - 10, startY);
    for (double i = 0; i < hudWidth - 20; i += 20) {
      final y = startY + 14 * sin(i * 0.08);
      wavePath.lineTo(w - hudWidth - 10 + i, y);
    }
    final wavePaint = Paint()
      ..color = const Color(0xFF00FFCC)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(wavePath, wavePaint);

    // Text in HUD
    final tp = TextPainter(
      text: const TextSpan(
        text: '⚡ AI SYSTEM NOMINAL • 99.8% FIDELITY\nLATENCY 12ms | ACTIVE INTELLIGENCE',
        style: TextStyle(
          color: Color(0xFFE2F1FF),
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
          fontFamily: 'monospace',
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout(maxWidth: hudWidth - 20);
    tp.paint(canvas, Offset(w - hudWidth - 16, 42));

    // 2. Circular Radar Scanner in Top-Left
    const radarCenter = Offset(70, 70);
    const radarRadius = 38.0;
    final radarPaint = Paint()
      ..color = const Color(0xFF00F2FE).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(radarCenter, radarRadius, radarPaint);
    canvas.drawCircle(radarCenter, radarRadius * 0.5, radarPaint);
    canvas.drawLine(const Offset(70, 32), const Offset(70, 108), radarPaint);
    canvas.drawLine(const Offset(32, 70), const Offset(108, 70), radarPaint);
  }

  static void _drawSacredMandala(Canvas canvas, double w, double h) {
    final center = Offset(w * 0.5, h * 0.5);
    final radius = (min(w, h) * 0.22).clamp(90.0, 240.0);

    final goldLine = Paint()
      ..color = const Color(0xFFFFDF79).withValues(alpha: 0.70)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    final petalPaint = Paint()
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;

    // Concentric rings
    for (double r = radius * 0.2; r <= radius; r += radius * 0.25) {
      canvas.drawCircle(center, r, goldLine);
    }

    // 12 Lotus Petals
    for (int i = 0; i < 12; i++) {
      final angle = (i * 2 * pi) / 12;
      final px = center.dx + radius * 0.75 * cos(angle);
      final py = center.dy + radius * 0.75 * sin(angle);
      canvas.drawCircle(Offset(px, py), radius * 0.18, petalPaint);
      canvas.drawCircle(Offset(px, py), radius * 0.18, goldLine);
    }

    // Center jewel
    canvas.drawCircle(center, radius * 0.12, Paint()..color = const Color(0xFFFFE082));
    canvas.drawCircle(center, radius * 0.06, Paint()..color = const Color(0xFF990000));
  }

  static void _drawGoldenZariBorder(Canvas canvas, double w, double h) {
    final minDim = min(w, h);
    final borderWidth = (minDim * 0.035).clamp(16.0, 48.0);
    final inset = borderWidth * 0.5;

    // Outer rich golden gradient
    final goldGradient = ui.Gradient.linear(
      Offset.zero,
      Offset(w, h),
      [
        const Color(0xFFFFDF79),
        const Color(0xFFD4AF37),
        const Color(0xFFFFF6D6),
        const Color(0xFFB8860B),
        const Color(0xFFFFE082),
      ],
      [0.0, 0.25, 0.50, 0.75, 1.0],
    );

    final borderPaint = Paint()
      ..shader = goldGradient
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;

    final outerRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, w - 2 * inset, h - 2 * inset),
      Radius.circular(borderWidth * 0.8),
    );
    canvas.drawRRect(outerRRect, borderPaint);

    // Fine inner delicate gold hairline
    final hairlinePaint = Paint()
      ..color = const Color(0xFFFFF0B3).withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final innerInset = inset + borderWidth * 0.7;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(innerInset, innerInset, w - 2 * innerInset, h - 2 * innerInset),
        Radius.circular(borderWidth * 0.4),
      ),
      hairlinePaint,
    );

    // Scalloped Zari lace dots along top and bottom borders
    final dotPaint = Paint()
      ..color = const Color(0xFFFFE885)
      ..style = PaintingStyle.fill;

    final dotSpacing = borderWidth * 0.75;
    for (double x = inset * 2; x < w - inset * 2; x += dotSpacing) {
      canvas.drawCircle(Offset(x, innerInset), 2.2, dotPaint);
      canvas.drawCircle(Offset(x, h - innerInset), 2.2, dotPaint);
    }

    // Corner ornate brackets (Filigree flourishes)
    _drawCornerFlourish(canvas, Offset(innerInset, innerInset), 0, borderWidth * 1.8);
    _drawCornerFlourish(canvas, Offset(w - innerInset, innerInset), pi / 2, borderWidth * 1.8);
    _drawCornerFlourish(canvas, Offset(w - innerInset, h - innerInset), pi, borderWidth * 1.8);
    _drawCornerFlourish(canvas, Offset(innerInset, h - innerInset), 3 * pi / 2, borderWidth * 1.8);
  }

  static void _drawCornerFlourish(Canvas canvas, Offset center, double rotation, double size) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    final paint = Paint()
      ..color = const Color(0xFFFFDF79)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;

    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(size * 0.5, size * 0.1, size, 0)
      ..moveTo(0, 0)
      ..quadraticBezierTo(size * 0.1, size * 0.5, 0, size);

    canvas.drawPath(path, paint);

    // Little jewel dot in corner
    canvas.drawCircle(Offset(size * 0.35, size * 0.35), 3.0, Paint()..color = const Color(0xFFFFF6D6));
    canvas.restore();
  }

  static void _drawRoyalPeacockMotif(Canvas canvas, double w, double h) {
    final minDim = min(w, h);
    final size = (minDim * 0.28).clamp(120.0, 320.0);

    // Place peacock in bottom-right corner
    final origin = Offset(w - size * 1.25, h - size * 1.25);

    canvas.save();
    canvas.translate(origin.dx, origin.dy);

    final goldGlow = Paint()
      ..color = const Color(0xFFFFD700).withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    final turquoiseGlow = Paint()
      ..color = const Color(0xFF00CED1).withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    // 1. Graceful S-curve Neck and Body
    final bodyPath = Path()
      ..moveTo(size * 0.35, size * 0.70)
      ..cubicTo(size * 0.25, size * 0.45, size * 0.50, size * 0.30, size * 0.42, size * 0.15)
      ..cubicTo(size * 0.45, size * 0.10, size * 0.52, size * 0.12, size * 0.55, size * 0.18)
      ..cubicTo(size * 0.50, size * 0.35, size * 0.70, size * 0.50, size * 0.60, size * 0.80);

    canvas.drawPath(bodyPath, goldGlow);

    // 2. Beak & Crown (Kalgi)
    final beak = Path()
      ..moveTo(size * 0.42, size * 0.15)
      ..lineTo(size * 0.36, size * 0.16)
      ..lineTo(size * 0.41, size * 0.18);
    canvas.drawPath(beak, Paint()..color = const Color(0xFFFFDF79)..style = PaintingStyle.fill);

    // Crown feathers
    for (int i = -1; i <= 1; i++) {
      final cx = size * 0.48 + i * 6;
      final cy = size * 0.08 - (1 - i.abs()) * 6;
      canvas.drawLine(Offset(size * 0.48, size * 0.14), Offset(cx, cy), goldGlow);
      canvas.drawCircle(Offset(cx, cy), 2.5, Paint()..color = const Color(0xFF00FFFF));
    }

    // 3. Majestic Fan Tail Plumage (with peacock eye feathers)
    for (int i = 0; i < 9; i++) {
      final angle = (pi * 0.8) + (i * pi * 0.8 / 8);
      final r = size * 0.75;
      final endX = size * 0.50 + r * cos(angle);
      final endY = size * 0.65 + r * sin(angle);

      final featherPath = Path()
        ..moveTo(size * 0.50, size * 0.65)
        ..quadraticBezierTo(
          size * 0.50 + r * 0.5 * cos(angle + 0.15),
          size * 0.65 + r * 0.5 * sin(angle + 0.15),
          endX,
          endY,
        );

      canvas.drawPath(featherPath, turquoiseGlow);

      // Peacock Eye (Chandrika)
      canvas.drawCircle(Offset(endX, endY), 8.0, Paint()..color = const Color(0xFFD4AF37));
      canvas.drawCircle(Offset(endX, endY), 5.0, Paint()..color = const Color(0xFF005580));
      canvas.drawCircle(Offset(endX, endY), 2.5, Paint()..color = const Color(0xFF00FFCC));
    }

    canvas.restore();
  }

  static void _drawFloralZariVines(Canvas canvas, double w, double h) {
    final vinePaint = Paint()
      ..color = const Color(0xFFFFDF79).withValues(alpha: 0.80)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;

    final flowerPaint = Paint()
      ..color = const Color(0xFFFFF6D6)
      ..style = PaintingStyle.fill;

    // Draw winding floral branches in top-left
    final topLeft = Path()
      ..moveTo(40, 120)
      ..cubicTo(120, 60, 180, 160, 260, 100)
      ..cubicTo(320, 50, 380, 120, 440, 80);
    canvas.drawPath(topLeft, vinePaint);

    // Leaves along vine
    for (final pt in [
      const Offset(100, 85),
      const Offset(190, 130),
      const Offset(290, 80),
      const Offset(370, 95),
    ]) {
      _drawFlowerBlossom(canvas, pt, 14.0, flowerPaint, vinePaint);
    }
  }

  static void _drawFlowerBlossom(Canvas canvas, Offset center, double radius, Paint fill, Paint stroke) {
    // 6-petal traditional blossom
    for (int i = 0; i < 6; i++) {
      final angle = (i * 2 * pi) / 6;
      final px = center.dx + radius * 0.65 * cos(angle);
      final py = center.dy + radius * 0.65 * sin(angle);
      canvas.drawCircle(Offset(px, py), radius * 0.45, fill);
      canvas.drawCircle(Offset(px, py), radius * 0.45, stroke);
    }
    // Flower center jewel
    canvas.drawCircle(center, radius * 0.35, Paint()..color = const Color(0xFFD4AF37));
  }

  static void _drawSilkButiGrid(Canvas canvas, double w, double h) {
    final butiPaint = Paint()
      ..color = const Color(0xFFFFE082).withValues(alpha: 0.38)
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.50)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    const step = 90.0;
    for (double y = 80; y < h - 80; y += step) {
      final isOdd = ((y / step).toInt() % 2) == 1;
      final offsetX = isOdd ? step * 0.5 : 0.0;

      for (double x = 80 + offsetX; x < w - 80; x += step) {
        // Delicate teardrop/paisley buti
        final path = Path()
          ..moveTo(x, y - 8)
          ..quadraticBezierTo(x + 7, y, x + 5, y + 6)
          ..quadraticBezierTo(x, y + 10, x - 5, y + 6)
          ..quadraticBezierTo(x - 7, y, x, y - 8);

        canvas.drawPath(path, butiPaint);
        canvas.drawPath(path, strokePaint);
      }
    }
  }

  static void _drawDiamondSparkles(Canvas canvas, double w, double h) {
    final rng = Random(42); // deterministic placement
    final sparklePaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.90)
      ..style = PaintingStyle.fill;

    final glowPaint = Paint()
      ..color = const Color(0xFFFFDF79).withValues(alpha: 0.40)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < 22; i++) {
      final x = 60 + rng.nextDouble() * (w - 120);
      final y = 60 + rng.nextDouble() * (h - 120);
      final size = 8.0 + rng.nextDouble() * 14.0;

      // Outer soft glow
      canvas.drawCircle(Offset(x, y), size * 1.5, glowPaint);

      // 4-point diamond star
      final star = Path()
        ..moveTo(x, y - size)
        ..quadraticBezierTo(x, y, x + size, y)
        ..quadraticBezierTo(x, y, x, y + size)
        ..quadraticBezierTo(x, y, x - size, y)
        ..quadraticBezierTo(x, y, x, y - size);

      canvas.drawPath(star, sparklePaint);
    }
  }

  static void _drawBrandCrest(Canvas canvas, double w, double h, String text) {
    final minDim = min(w, h);
    final crestWidth = (minDim * 0.42).clamp(180.0, 360.0);
    const crestHeight = 54.0;

    final rect = Rect.fromLTWH(w * 0.5 - crestWidth * 0.5, h - 80, crestWidth, crestHeight);

    // Smoked luxury glass background
    final bgPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.65)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(27)), bgPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFFD4AF37)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(27)), borderPaint);

    // Text rendering via TextPainter
    final textPainter = TextPainter(
      text: TextSpan(
        text: '👑  $text',
        style: const TextStyle(
          color: Color(0xFFFFDF79),
          fontSize: 14.0,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
          fontFamily: 'serif',
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(w * 0.5 - textPainter.width * 0.5, h - 80 + (crestHeight - textPainter.height) * 0.5),
    );
  }
}
