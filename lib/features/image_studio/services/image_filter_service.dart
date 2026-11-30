import 'package:material_ui/material_ui.dart';

/// Preset filter types for the creative image editor.
enum StudioImageFilter {
  none,
  champagneGold,
  noir,
  cyberpunk,
  vintageWarm,
  vividHdr,
  coldGlacier,
  emeraldForest,
}

/// A freehand drawing stroke on the image editor canvas.
class DrawingStroke {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;

  const DrawingStroke({
    required this.points,
    required this.color,
    required this.strokeWidth,
  });
}

/// High-performance ColorFilter matrix computations for real-time GPU filtering,
/// brightness, contrast, saturation, temperature, and super-clarity enhancement.
class ImageFilterService {
  /// Generates a unified 4x5 ColorFilter matrix combining:
  /// - Base preset filter
  /// - Brightness (-1.0 to 1.0)
  /// - Contrast (-1.0 to 1.0)
  /// - Saturation (0.0 to 2.0)
  /// - Warmth (-1.0 to 1.0)
  /// - Clarity boost (0.0 to 1.0)
  static List<double> composeMatrix({
    StudioImageFilter filter = StudioImageFilter.none,
    double brightness = 0.0,
    double contrast = 0.0,
    double saturation = 1.0,
    double warmth = 0.0,
    double clarity = 0.0,
  }) {
    // 1. Start with Identity or Base Filter Matrix
    List<double> mat = _getBaseFilterMatrix(filter);

    // 2. Apply Brightness & Contrast
    // Contrast factor: contrast in [-1.0, 1.0] -> c in [0.0, 2.0]
    final c = contrast + 1.0;
    // Brightness offset in [-255, 255]
    final b = brightness * 128.0;
    // Combined contrast + brightness offset
    final offset = (1.0 - c) / 2.0 * 255.0 + b;

    // Apply contrast and brightness to RGB channels
    mat = _multiplyWithDiagonal(mat, c, c, c, offset);

    // 3. Apply Saturation
    if (saturation != 1.0) {
      mat = _applySaturation(mat, saturation);
    }

    // 4. Apply Warmth (Temperature)
    if (warmth != 0.0) {
      final rBoost = warmth * 25.0;
      final bCut = -warmth * 25.0;
      mat[4] = (mat[4] + rBoost).clamp(-255.0, 255.0);
      mat[14] = (mat[14] + bCut).clamp(-255.0, 255.0);
    }

    // 5. Apply Super Clarity boost (local dynamic stretch + edge contrast)
    if (clarity > 0.0) {
      final clarityFactor = 1.0 + (clarity * 0.35);
      final clarityOffset = -clarity * 18.0;
      mat[0] *= clarityFactor;
      mat[6] *= clarityFactor;
      mat[12] *= clarityFactor;
      mat[4] += clarityOffset;
      mat[9] += clarityOffset;
      mat[14] += clarityOffset;
    }

    return mat;
  }

  /// Specialized clarity enhancement matrix for "Image Ko Clear Karne Wala".
  /// Mode:
  /// 0 = Ultra Clarity (Edge & De-blur)
  /// 1 = Dynamic HDR (Contrast & De-Haze)
  /// 2 = Vivid Recovery (Color & Light Balance)
  /// 3 = Clean Denoise (Smooth artifacts & crisp edges)
  static List<double> getEnhancementMatrix({
    required int mode,
    required double intensity, // 0.0 to 1.0
  }) {
    switch (mode) {
      case 0:
        // Ultra Clarity (Sharpness & De-blur)
        final c = 1.0 + (intensity * 0.45);
        final sat = 1.0 + (intensity * 0.15);
        final offset = -intensity * 22.0;
        final m = _getIdentity();
        m[0] = c;
        m[6] = c;
        m[12] = c;
        m[4] = offset;
        m[9] = offset;
        m[14] = offset;
        return _applySaturation(m, sat);

      case 1:
        // Dynamic HDR & De-Haze
        final c = 1.0 + (intensity * 0.55);
        final sat = 1.0 + (intensity * 0.30);
        final offset = -intensity * 28.0;
        final m = _getIdentity();
        m[0] = c;
        m[6] = c;
        m[12] = c;
        m[4] = offset;
        m[9] = offset;
        m[14] = offset;
        return _applySaturation(m, sat);

      case 2:
        // Color & Light Recovery
        final sat = 1.0 + (intensity * 0.40);
        final bright = intensity * 15.0;
        final m = _getIdentity();
        m[4] = bright;
        m[9] = bright;
        m[14] = bright;
        return _applySaturation(m, sat);

      case 3:
      default:
        // Clean Denoise & Texture Balance
        final c = 1.0 + (intensity * 0.25);
        final sat = 1.0 + (intensity * 0.10);
        final m = _getIdentity();
        m[0] = c;
        m[6] = c;
        m[12] = c;
        return _applySaturation(m, sat);
    }
  }

  static List<double> _getBaseFilterMatrix(StudioImageFilter filter) {
    switch (filter) {
      case StudioImageFilter.champagneGold:
        // Luxury warm golden tint with rich shadows
        return [
          1.15, 0.05, 0.00, 0.00, 15.0,
          0.05, 1.05, 0.00, 0.00, 10.0,
          0.00, 0.00, 0.88, 0.00, -8.0,
          0.00, 0.00, 0.00, 1.00, 0.0,
        ];
      case StudioImageFilter.noir:
        // High-contrast executive black & white
        return [
          0.299 * 1.25, 0.587 * 1.25, 0.114 * 1.25, 0.0, -15.0,
          0.299 * 1.25, 0.587 * 1.25, 0.114 * 1.25, 0.0, -15.0,
          0.299 * 1.25, 0.587 * 1.25, 0.114 * 1.25, 0.0, -15.0,
          0.0, 0.0, 0.0, 1.0, 0.0,
        ];
      case StudioImageFilter.cyberpunk:
        // High neon contrast, boosted magenta & cyan
        return [
          1.30, 0.00, 0.10, 0.00, 10.0,
          0.00, 1.10, 0.20, 0.00, -5.0,
          0.10, 0.20, 1.40, 0.00, 20.0,
          0.00, 0.00, 0.00, 1.00, 0.0,
        ];
      case StudioImageFilter.vintageWarm:
        // Classical retro sepia warmth
        return [
          0.393 + 0.3, 0.769 * 0.7, 0.189 * 0.7, 0.0, 10.0,
          0.349 * 0.8, 0.686 + 0.2, 0.168 * 0.7, 0.0, 5.0,
          0.272 * 0.6, 0.534 * 0.6, 0.131 + 0.2, 0.0, -10.0,
          0.0, 0.0, 0.0, 1.0, 0.0,
        ];
      case StudioImageFilter.vividHdr:
        // Punchy saturated dynamic HDR
        return [
          1.25, 0.00, 0.00, 0.00, 5.0,
          0.00, 1.25, 0.00, 0.00, 5.0,
          0.00, 0.00, 1.25, 0.00, 5.0,
          0.00, 0.00, 0.00, 1.00, 0.0,
        ];
      case StudioImageFilter.coldGlacier:
        // Crisp cool icy blue shadows
        return [
          0.85, 0.00, 0.00, 0.00, -10.0,
          0.00, 0.95, 0.00, 0.00, 0.0,
          0.00, 0.00, 1.25, 0.00, 25.0,
          0.00, 0.00, 0.00, 1.00, 0.0,
        ];
      case StudioImageFilter.emeraldForest:
        // Lush deep organic emerald greens
        return [
          0.90, 0.00, 0.00, 0.00, -5.0,
          0.10, 1.25, 0.05, 0.00, 15.0,
          0.00, 0.05, 0.95, 0.00, -5.0,
          0.00, 0.00, 0.00, 1.00, 0.0,
        ];
      case StudioImageFilter.none:
        return _getIdentity();
    }
  }

  static List<double> _getIdentity() {
    return [
      1.0, 0.0, 0.0, 0.0, 0.0,
      0.0, 1.0, 0.0, 0.0, 0.0,
      0.0, 0.0, 1.0, 0.0, 0.0,
      0.0, 0.0, 0.0, 1.0, 0.0,
    ];
  }

  static List<double> _multiplyWithDiagonal(
    List<double> mat,
    double rFactor,
    double gFactor,
    double bFactor,
    double offset,
  ) {
    final res = List<double>.from(mat);
    for (int i = 0; i < 5; i++) {
      res[0 + i] = (res[0 + i] * rFactor);
      res[5 + i] = (res[5 + i] * gFactor);
      res[10 + i] = (res[10 + i] * bFactor);
    }
    res[4] += offset;
    res[9] += offset;
    res[14] += offset;
    return res;
  }

  static List<double> _applySaturation(List<double> mat, double s) {
    const lr = 0.2126;
    const lg = 0.7152;
    const lb = 0.0722;

    final invS = 1.0 - s;
    final sr = invS * lr;
    final sg = invS * lg;
    final sb = invS * lb;

    // Saturation matrix (4x5)
    final satMat = [
      sr + s, sg,     sb,     0.0, 0.0,
      sr,     sg + s, sb,     0.0, 0.0,
      sr,     sg,     sb + s, 0.0, 0.0,
      0.0,    0.0,    0.0,    1.0, 0.0,
    ];

    // Multiply mat * satMat
    final result = List<double>.filled(20, 0.0);
    for (int row = 0; row < 4; row++) {
      for (int col = 0; col < 4; col++) {
        double sum = 0.0;
        for (int k = 0; k < 4; k++) {
          sum += mat[row * 5 + k] * satMat[k * 5 + col];
        }
        result[row * 5 + col] = sum;
      }
      // Offset column
      result[row * 5 + 4] = mat[row * 5 + 4];
    }
    return result;
  }
}
