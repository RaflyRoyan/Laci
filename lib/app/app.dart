import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/lock/application/auth_controller.dart';
import '../features/reminders/application/reminder_providers.dart';
import 'router.dart';
import 'theme.dart';

class LaciApp extends ConsumerStatefulWidget {
  const LaciApp({super.key});

  @override
  ConsumerState<LaciApp> createState() => _LaciAppState();
}

class _LaciAppState extends ConsumerState<LaciApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref.read(authControllerProvider.notifier).onLifecycle(state);
  }

  @override
  Widget build(BuildContext context) {
    // Menjaga sinkron jadwal pengingat selama aplikasi terbuka.
    ref.watch(reminderSyncProvider);
    return MaterialApp.router(
      title: 'Laci',
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
