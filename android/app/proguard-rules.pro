# kotlinx.serialization
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.**
-keepclassmembers class **$$serializer { *; }
-keepclasseswithmembers class * {
    kotlinx.serialization.KSerializer serializer(...);
}
-keep,includedescriptorclasses class store.inferencevision.monadmin.**$$serializer { *; }
-keepclassmembers class store.inferencevision.monadmin.** {
    *** Companion;
}
