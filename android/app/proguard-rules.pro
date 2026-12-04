# الحفاظ على محرك media_kit و libmpv
-keep class org.mpv.** { *; }
-keep class com.alexmercerind.** { *; }

# الحفاظ على خدمة التشغيل في الخلفية وإشعارات النظام
-keep class com.ryanheise.audioservice.** { *; }
-keep class android.support.v4.media.** { *; }
-keep class androidx.media.** { *; }

# الحفاظ على مكتبة الصور المصغرة
-keep class com.fluttercandies.photo_manager.** { *; }