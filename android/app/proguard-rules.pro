# Project shrinker (R8) rules.
#
# The Google Mobile Ads SDK starts WorkManager at launch. WorkManager opens its
# Room database by creating androidx.work.impl.WorkDatabase_Impl through
# reflection. The rule shipped with the old Room 2.2.5 it depends on keeps the
# class but not its constructor, and R8 full mode then strips the constructor:
# the app crashes on start with
#   "Failed to create an instance of androidx.work.impl.WorkDatabase".
-keep class * extends androidx.room.RoomDatabase { <init>(); }

# WorkManager also creates workers and input mergers by class name.
-keep class * extends androidx.work.ListenableWorker {
    <init>(android.content.Context, androidx.work.WorkerParameters);
}
-keep class * extends androidx.work.InputMerger { <init>(); }
