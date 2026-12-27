# AndroidX Room creates this WorkManager implementation by reflection.
-keep class androidx.work.impl.WorkDatabase { *; }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
# PacketCreator reads ProtoUtil$SerializedMessage.typeName and value via JNI.
# Keep the framework bridge and hand task, without pulling in unrelated ML tasks.
-keep class com.google.mediapipe.framework.ProtoUtil** { *; }
-keep class com.google.mediapipe.framework.Packet** { *; }
-keep,allowshrinking class com.google.mediapipe.framework.** { *; }
-keep,allowshrinking class com.google.mediapipe.tasks.core.** { *; }
-keep class com.google.mediapipe.tasks.vision.handlandmarker.** { *; }
-keepclassmembers class * extends com.google.protobuf.GeneratedMessageLite { <fields>; }
# Graph initializes FluentLogger by locating its calling class on the stack.
# R8 inlining/merging of these frames breaks graph initialization on Android.
-keep class com.google.common.flogger.** { *; }
