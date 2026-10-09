# Flutter specific rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }
-keep class io.flutter.embedding.** { *; }

# Firebase rules
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**

# Supabase rules
-keep class io.supabase.** { *; }
-keep class io.github.jan.supabase.** { *; }
-keep class com.supabase.** { *; }
-dontwarn io.supabase.**

# Network libraries
-keep class okhttp3.** { *; }
-keep class retrofit2.** { *; }
-dontwarn okhttp3.**
-dontwarn retrofit2.**

# Image picker
-keep class io.flutter.plugins.imagepicker.** { *; }

# File picker
-keep class com.mr.flutter.plugin.filepicker.** { *; }

# Notifications
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Play Core library rules
-keep class com.google.android.play.core.** { *; }
-dontwarn com.google.android.play.core.**

# Generic rules
-dontwarn io.flutter.embedding.**
-dontwarn javax.annotation.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

# Keep native methods
-keepclasseswithmembernames class * {
    native <methods>;
}

# Additional crash prevention rules
-keep class ** extends java.lang.Exception { *; }
-keep class com.dnotas.app.** { *; }

# Provider and model classes
-keep class * extends android.content.ContentProvider { *; }
-keep class * extends java.io.Serializable { *; }

# Firebase specific
-keep class com.google.firebase.messaging.** { *; }
-keep class com.google.android.gms.tasks.** { *; }

# Prevent crashes from missing classes
-dontwarn android.webkit.**
-dontwarn java.lang.invoke.**