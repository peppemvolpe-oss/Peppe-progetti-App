# Regole R8 per la build release.
# Le librerie Firebase e i plugin portano gia le loro regole consumer:
# qui restano solo i punti di ingresso raggiunti da Android e Flutter.

-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses

-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }

-keep class com.peppemvolpe.progetti.MainActivity { *; }

-keepclassmembers class * {
    native <methods>;
}

-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

# Classi Google Play opzionali richiamate da Flutter per i componenti
# differiti: l'app non usa asset pack ne installazione frazionata.
-dontwarn com.google.android.play.core.assetpacks.**
-dontwarn com.google.android.play.core.splitinstall.**
