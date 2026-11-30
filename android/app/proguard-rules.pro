# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep Gson / reflection models if used by plugins
-keepattributes Signature
-keepattributes *Annotation*

# ML Kit / mobile_scanner
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**

# Flutter Play Store deferred components (not used)
-dontwarn com.google.android.play.core.**
