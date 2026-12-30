# What the shrinker (R8) must leave alone in a release build, on top of the
# rules Flutter and the packages bring themselves. It takes out code that
# nothing seems to use, so whatever is only looked up by name has to be here.
# Keep the rules narrow, and try a release build after changing them: a wrong
# one only shows when the app runs. See docs/DECISIONS.md, 2026-12-30.

# ML Kit, which reads handwriting and printed text, makes these by their name.
# The rule it brings keeps them, but no longer the constructor that takes.
-keepclassmembers class * implements com.google.firebase.components.ComponentRegistrar {
    <init>();
}

# ML Kit's handwriting reading has random numbers of its own, whose seed can
# only be set while they're being made, as Random's own constructor does. A
# field tells when that's over. R8 takes the field for true from the start, as
# it's never set to anything else, and the app closes at the first download.
-keepclassmembers class * extends java.util.Random {
    <fields>;
}

# The text reader asks for these other scripts, which the app doesn't have.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# The app's own code keeps its names, so a report of a crash still says where
# it was.
-keepnames class io.github.qwerty7605.lockin_z.** { *; }
