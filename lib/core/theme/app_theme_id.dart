/// Identifiers for the 16 selectable luxury color themes in HiTech.
enum AppThemeId {
  // Original 6 Curated Themes
  auroraMidnight,
  emeraldMind,
  oceanPulse,
  roseNeon,
  royalGold,
  sunsetEmber,

  // 10 Brand New Curated Themes
  amethystSovereign,
  cyberMatrix,
  tokyoNeon,
  crimsonObsidian,
  arcticFrost,
  saharaMirage,
  solarFlare,
  alpineMoss,
  celestialOpal,
  stealthTitanium;

  String get displayName {
    switch (this) {
      case AppThemeId.auroraMidnight:
        return 'Aurora Midnight';
      case AppThemeId.emeraldMind:
        return 'Emerald Mind';
      case AppThemeId.oceanPulse:
        return 'Ocean Pulse';
      case AppThemeId.roseNeon:
        return 'Rose Neon';
      case AppThemeId.royalGold:
        return 'Royal Gold';
      case AppThemeId.sunsetEmber:
        return 'Sunset Ember';
      case AppThemeId.amethystSovereign:
        return 'Amethyst Sovereign';
      case AppThemeId.cyberMatrix:
        return 'Cyber Matrix';
      case AppThemeId.tokyoNeon:
        return 'Tokyo Neon';
      case AppThemeId.crimsonObsidian:
        return 'Crimson Obsidian';
      case AppThemeId.arcticFrost:
        return 'Arctic Frost';
      case AppThemeId.saharaMirage:
        return 'Sahara Mirage';
      case AppThemeId.solarFlare:
        return 'Solar Flare';
      case AppThemeId.alpineMoss:
        return 'Alpine Moss';
      case AppThemeId.celestialOpal:
        return 'Celestial Opal';
      case AppThemeId.stealthTitanium:
        return 'Stealth Titanium';
    }
  }

  String get description {
    switch (this) {
      case AppThemeId.auroraMidnight:
        return 'Deep midnight obsidian with electric violet & radiant cyan';
      case AppThemeId.emeraldMind:
        return 'Bio-digital deep obsidian with vivid emerald & lime';
      case AppThemeId.oceanPulse:
        return 'Deep abyssal navy with sapphire blue & lucid cyan';
      case AppThemeId.roseNeon:
        return 'Cyber velvet with vivid neon rose & violet';
      case AppThemeId.royalGold:
        return 'Imperial obsidian with radiant champagne gold & silk';
      case AppThemeId.sunsetEmber:
        return 'Volcanic charcoal with warm ember orange & sunset pink';
      case AppThemeId.amethystSovereign:
        return 'Royal celestial violet with radiant mystical lavender aura';
      case AppThemeId.cyberMatrix:
        return 'Deep terminal void with matrix neon green & digital cyan';
      case AppThemeId.tokyoNeon:
        return 'Synthwave midnight with hot neon magenta & laser sky blue';
      case AppThemeId.crimsonObsidian:
        return 'Carbon graphite with radiant ruby blaze & scarlet embers';
      case AppThemeId.arcticFrost:
        return 'Glacial abyssal navy with diamond ice blue & crystalline frost';
      case AppThemeId.saharaMirage:
        return 'Warm desert dunes with luminous sunlit amber & rich bronze';
      case AppThemeId.solarFlare:
        return 'Cosmic deep void with supernova radiant blaze & tangerine fire';
      case AppThemeId.alpineMoss:
        return 'Ancient Nordic pine with mint emerald & tranquil jade';
      case AppThemeId.celestialOpal:
        return 'Twilight cosmos with prismatic lilac & glowing quartz shimmer';
      case AppThemeId.stealthTitanium:
        return 'Brushed aerospace graphite with monolithic platinum steel';
    }
  }

  String get category {
    switch (this) {
      case AppThemeId.auroraMidnight:
      case AppThemeId.royalGold:
      case AppThemeId.amethystSovereign:
      case AppThemeId.stealthTitanium:
        return 'Royal & Sovereign';
      case AppThemeId.cyberMatrix:
      case AppThemeId.tokyoNeon:
      case AppThemeId.roseNeon:
      case AppThemeId.sunsetEmber:
        return 'Cyber & Neon';
      case AppThemeId.emeraldMind:
      case AppThemeId.alpineMoss:
      case AppThemeId.arcticFrost:
      case AppThemeId.oceanPulse:
        return 'Nature & Oceanic';
      case AppThemeId.solarFlare:
      case AppThemeId.saharaMirage:
      case AppThemeId.crimsonObsidian:
      case AppThemeId.celestialOpal:
        return 'Cosmic & Radiant';
    }
  }

  bool get isDefault => this == AppThemeId.auroraMidnight;

  String toJsonString() => name;

  static AppThemeId fromJsonString(String? raw) {
    if (raw == null) return AppThemeId.auroraMidnight;
    for (final id in AppThemeId.values) {
      if (id.name == raw || id.displayName.toLowerCase() == raw.toLowerCase()) {
        return id;
      }
    }
    return AppThemeId.auroraMidnight;
  }
}
