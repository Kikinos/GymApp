# Pravidla pro R8 v release sestavení.
#
# flutter_local_notifications ukládá naplánovaná upozornění přes Gson a při
# jejich doručení je čte zpět s TypeToken. R8 bez těchto pravidel odstraní
# generické signatury a přijímač upozornění pak spadne na
# "RuntimeException: Missing type parameter" – upozornění nepřijde a aplikace
# na pozadí spadne.

# Generické signatury a anotace, ze kterých Gson zjišťuje typy.
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses

# TypeToken a jeho anonymní podtřídy (new TypeToken<List<...>>() {}).
-keep,allowobfuscation,allowshrinking class com.google.gson.reflect.TypeToken
-keep,allowobfuscation,allowshrinking class * extends com.google.gson.reflect.TypeToken

-keep class * extends com.google.gson.TypeAdapter
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer
-keepclassmembers,allowobfuscation class * {
  @com.google.gson.annotations.SerializedName <fields>;
}
-dontwarn sun.misc.**

# Modely pluginu se serializují podle názvů polí – nepřejmenovávat.
-keep class com.dexterous.** { *; }
