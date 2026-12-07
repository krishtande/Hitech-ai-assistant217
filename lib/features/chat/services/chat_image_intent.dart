/// Detects direct image-generation chat requests ("image banao", "photo generate", etc.)
/// while never hijacking explanatory/conceptual questions ("image compression kya hota hai").
class ChatImageIntentDetector {
  static final RegExp _explanatoryGuard = RegExp(
    r'\b(what\s+is|explain|define|meaning\s+of|ka\s+matlab|kya\s+hota\s+hai|'
    r'kaise\s+kaam|how\s+(?:to|does)|difference\s+between|farak\s+kya|why\s+is)\b',
    caseSensitive: false,
  );

  static final RegExp _explicitCommand = RegExp(
    r'(?:'
    r'\b(?:image|photo|pic|picture|tasveer|wallpaper|portrait|art|sketch|poster|logo)\s+'
    r'(?:banao|bana\s*do|generate(?:\s+karo)?|create(?:\s+karo)?|draw|dikhao|bnado|bna\s*do)\b'
    r'|'
    r'\b(?:generate|create|draw|render|make)\s+(?:an?\s+)?'
    r'(?:[a-z0-9-]+\s+){0,3}'
    r'(?:image|photo|picture|portrait|illustration|wallpaper|artwork|3d\s+render)\b'
    r'|'
    r'(?:फोटो|इमेज|तस्वीर|चित्र)\s*(?:बनाओ|बना\s*दो|जनरेट|दिखाओ)'
    r')',
    caseSensitive: false,
  );

  /// Returns true ONLY when the user is explicitly asking to create/generate an image.
  static bool isImageGenerationRequest(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.startsWith('/')) return false;
    if (_explanatoryGuard.hasMatch(trimmed)) return false;
    return _explicitCommand.hasMatch(trimmed);
  }

  static String detectStyle(String text) {
    final low = text.toLowerCase();
    if (low.contains('anime') || low.contains('ghibli')) return 'anime';
    if (low.contains('cinematic') || low.contains('movie')) return 'cinematic';
    if (low.contains('3d') || low.contains('render')) return '3d_render';
    if (low.contains('illustration') || low.contains('sketch') || low.contains('painting')) {
      return 'illustration';
    }
    if (low.contains('product')) return 'product_shot';
    return 'photoreal';
  }

  static String detectAspect(String text) {
    final low = text.toLowerCase();
    if (low.contains('16:9') || low.contains('widescreen') || low.contains('landscape')) {
      return '16:9';
    }
    if (low.contains('9:16') || low.contains('reel') || low.contains('story') || low.contains('vertical')) {
      return '9:16';
    }
    if (low.contains('4:5') || low.contains('portrait')) return '4:5';
    return '1:1';
  }
}
