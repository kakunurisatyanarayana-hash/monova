# ML Kit text recognition refers to optional language recognisers that are not bundled.
# R8 must not stop on them; the Latin recogniser used by the app is kept.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
