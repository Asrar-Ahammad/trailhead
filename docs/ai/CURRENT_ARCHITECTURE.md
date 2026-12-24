# Trailhead baseline at 425c14a

The mobile app is Flutter 1.6.0+10 under mobile/. The root README version and agent_detail.md Riverpod and Prisma proposal are stale. CLAUDE.md references an absent AGENTS.md. Feature folders separate UI, Cubits, use cases, repositories and data services. GetIt modules register them. Main supplies global Cubits through BlocProvider. Preserve Navigator screens, AppColors, AppTextStyles and the existing run detail card.

main.dart opens Isar with Run, RunPoint, Shoe, DailySteps, PersonalRecord, BestEffortCache, WeeklyReport and Goal schemas. RunIsar stores nullable metrics, client UUID, status and two text outputs. Generated schema files accompany models. No explicit versioned AI migration found. Backup v1 exports run fields and all preferences. Overwrite restore clears collections and preferences.

The live session Cubit uses location, step sensors, FlutterForegroundTask and FlutterTts. It schedules analysis after saving the run. Analysis currently scans all completed records twice, asserts a positive trend without evidence and writes a stale object. Keep AI outside GPS, sensor, audio and save paths. Android compiles against SDK 36 with Flutter's minimum SDK and location, health and foreground permissions. iOS targets 13.0. No Podfile found.

AiConfigCubit loads SharedPreferences. OpenAI, Gemini and Anthropic use a shared HTTP transport and isolate wrappers. Chat streams recent activity context. Stats coaching, prediction, natural language logging and summaries also call providers. Both summaries and analysis construct text prompts directly. aiAnalysis stores prose without provenance. A nonempty key currently implies availability. Plaintext credentials and preference backup require remediation before adding features.

Baseline commands in mobile with the existing dependency lock returned 137 analyzer findings (48 warnings, 89 info, zero errors). Tests passed 161 and failed 3 in responsive_layout_test.dart covering month browsing, pace adjustment and share preview. Map tile transport failures also appeared. See IMPLEMENTATION_STATUS.md for subsequent runs.
