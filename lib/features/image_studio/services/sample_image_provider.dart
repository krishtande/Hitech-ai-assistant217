import 'dart:math';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

class SamplePhoto {
  final String id;
  final String title;
  final String subtitle;
  final String tag;
  final String url;
  final Color previewColor;

  const SamplePhoto({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.url,
    required this.previewColor,
  });
}

/// Provides curated high-definition sample photos for instant one-click testing
/// in Clear & Enhance and Creative Editor. Includes an offline procedural BMP generator
/// so testing works even without an internet connection!
class SampleImageProvider {
  static const List<SamplePhoto> samples = [
    SamplePhoto(
      id: 'blurry_night',
      title: 'Night Metropolis',
      subtitle: 'Ideal for testing Ultra Clarity & De-blur',
      tag: 'De-Blur',
      url: 'https://images.unsplash.com/photo-1514565131-fce0801e5785?w=900&auto=format&fit=crop&q=80',
      previewColor: Color(0xFF1E2238),
    ),
    SamplePhoto(
      id: 'lowlight_portrait',
      title: 'Studio Portrait',
      subtitle: 'Ideal for facial detail & Clean Denoise',
      tag: 'Clarity',
      url: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=900&auto=format&fit=crop&q=80',
      previewColor: Color(0xFF38222A),
    ),
    SamplePhoto(
      id: 'tropical_nature',
      title: 'Vivid Coastline',
      subtitle: 'Ideal for Dynamic HDR & Color Recovery',
      tag: 'HDR',
      url: 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=900&auto=format&fit=crop&q=80',
      previewColor: Color(0xFF1B3835),
    ),
    SamplePhoto(
      id: 'classic_supercar',
      title: 'Vintage Supercar',
      subtitle: 'Ideal for Contrast, Warmth & Filters',
      tag: 'Editor',
      url: 'https://images.unsplash.com/photo-1552519507-da3b142c6e3d?w=900&auto=format&fit=crop&q=80',
      previewColor: Color(0xFF382F1B),
    ),
    SamplePhoto(
      id: 'indian_silk_saree',
      title: 'Silk Saree Design',
      subtitle: 'Ideal for testing AI Zari Border & Peacock Motifs',
      tag: 'Saree',
      url: 'https://images.unsplash.com/photo-1610030469983-98e550d6193c?w=900&auto=format&fit=crop&q=80',
      previewColor: Color(0xFF4A1B28),
    ),
    SamplePhoto(
      id: 'ai_website_ui',
      title: 'AI Assistant Website UI',
      subtitle: 'Modern dark glassmorphism dashboard layout',
      tag: 'UI/UX',
      url: 'https://images.unsplash.com/photo-1551288049-bebda4e38f71?w=900&auto=format&fit=crop&q=80',
      previewColor: Color(0xFF1E2838),
    ),
  ];

  /// Loads image bytes for the given sample photo.
  /// First tries network fetch; if offline or slow, generates a high-res procedural test image.
  static Future<Uint8List> loadSampleBytes(SamplePhoto sample) async {
    try {
      final res = await http.get(Uri.parse(sample.url)).timeout(
        const Duration(seconds: 4),
      );
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        return res.bodyBytes;
      }
    } catch (_) {}

    // Resilient offline fallback: generate a beautiful 600x600 uncompressed 24-bit BMP image
    return generateOfflinePattern(sample.id);
  }

  /// Generates a valid 24-bit BMP bitmap in memory with rich gradients and textures
  static Uint8List generateOfflinePattern(String id) {
    const int width = 640;
    const int height = 480;
    const int rowPadding = (4 - (width * 3) % 4) % 4;
    const int rowSize = width * 3 + rowPadding;
    const int pixelDataSize = rowSize * height;
    const int fileSize = 54 + pixelDataSize;

    final bytes = Uint8List(fileSize);
    final data = ByteData.sublistView(bytes);

    // ─── BMP Header (14 bytes) ───
    data.setUint8(0, 0x42); // 'B'
    data.setUint8(1, 0x4D); // 'M'
    data.setUint32(2, fileSize, Endian.little);
    data.setUint32(6, 0, Endian.little); // Reserved
    data.setUint32(10, 54, Endian.little); // Offset to pixel array

    // ─── DIB Header (BITMAPINFOHEADER - 40 bytes) ───
    data.setUint32(14, 40, Endian.little); // Header size
    data.setInt32(18, width, Endian.little);
    data.setInt32(22, height, Endian.little); // Bottom-to-top
    data.setUint16(26, 1, Endian.little); // Planes
    data.setUint16(28, 24, Endian.little); // 24-bit color depth
    data.setUint32(30, 0, Endian.little); // BI_RGB (uncompressed)
    data.setUint32(34, pixelDataSize, Endian.little);
    data.setInt32(38, 2835, Endian.little); // 72 DPI
    data.setInt32(42, 2835, Endian.little);
    data.setUint32(46, 0, Endian.little);
    data.setUint32(50, 0, Endian.little);

    // ─── Pixel Generation ───
    int offset = 54;

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final u = x / width;
        final v = y / height;

        // Rich multi-frequency waves
        final wave1 = sin(u * 12.0 + v * 8.0);
        final wave2 = cos(u * 6.0 - v * 10.0);
        final radial = sqrt(pow(u - 0.5, 2) + pow(v - 0.5, 2));

        int r, g, b;
        if (id.contains('blurry') || id.contains('night')) {
          // Night city vibe: deep navy, electric gold & magenta bursts
          r = ((0.2 + 0.6 * wave1) * 255).clamp(20, 240).toInt();
          g = ((0.1 + 0.3 * wave2) * 255).clamp(10, 180).toInt();
          b = ((0.5 + 0.4 * (1.0 - radial)) * 255).clamp(40, 255).toInt();
        } else if (id.contains('portrait')) {
          // Studio portrait warmth: champagne gold, terracotta & soft shadows
          r = ((0.8 - 0.3 * radial + 0.1 * wave1) * 255).clamp(60, 245).toInt();
          g = ((0.6 - 0.3 * radial + 0.1 * wave2) * 255).clamp(40, 210).toInt();
          b = ((0.4 - 0.2 * radial) * 255).clamp(30, 160).toInt();
        } else if (id.contains('nature') || id.contains('tropical')) {
          // Emerald tropical coast: deep cyans, emerald green, sunlight
          r = ((0.1 + 0.4 * u) * 255).clamp(10, 190).toInt();
          g = ((0.5 + 0.4 * wave1) * 255).clamp(50, 235).toInt();
          b = ((0.6 + 0.3 * v) * 255).clamp(60, 250).toInt();
        } else {
          // Luxury gold & obsidian: metallic gradients
          final metal = (sin((u + v) * 16.0) * 0.5 + 0.5);
          r = ((0.85 * metal + 0.1) * 255).clamp(20, 240).toInt();
          g = ((0.70 * metal + 0.08) * 255).clamp(18, 200).toInt();
          b = ((0.35 * metal + 0.05) * 255).clamp(10, 120).toInt();
        }

        // BMP uses BGR byte order
        bytes[offset++] = b;
        bytes[offset++] = g;
        bytes[offset++] = r;
      }
      // Row padding
      for (int p = 0; p < rowPadding; p++) {
        bytes[offset++] = 0;
      }
    }

    return bytes;
  }
}
