# Keep all ML Kit text recognition classes (including inner classes)
-keep class com.google.mlkit.vision.text.** { *; }
-keep class com.google.mlkit.vision.text.**$** { *; }

# Keep all ML Kit common classes (in case they are stripped)
-keep class com.google.mlkit.** { *; }