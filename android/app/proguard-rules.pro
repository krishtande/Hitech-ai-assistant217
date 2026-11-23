# Flutter Proguard Rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Drift SQLite Native Libs
-keep class com.simonbinder.sqlite3_flutter_libs.** { *; }
-keep class org.sqlite.** { *; }

# Cryptography & Local Auth
-keep class androidx.biometric.** { *; }
-keep class io.flutter.plugins.localauth.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Keep line numbers and debugging attributes in release symbols
-keepattributes SourceFile,LineNumberTable
-dontwarn io.flutter.**
