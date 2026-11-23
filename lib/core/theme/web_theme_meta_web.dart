// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'package:flutter/material.dart';

void updateWebThemeMetaTag(Color color) {
  try {
    final hex = '#${(color.toARGB32() & 0x00FFFFFF).toRadixString(16).padLeft(6, '0')}';
    final meta = html.document.querySelector('meta[name="theme-color"]');
    if (meta != null) {
      meta.setAttribute('content', hex);
    } else {
      final newMeta = html.MetaElement()
        ..name = 'theme-color'
        ..content = hex;
      html.document.head?.append(newMeta);
    }
  } catch (_) {
    // Graceful fallback
  }
}
