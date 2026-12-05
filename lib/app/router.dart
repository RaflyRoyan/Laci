import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/backup/presentation/backup_screen.dart';
import '../features/documents/presentation/document_detail_screen.dart';
import '../features/documents/presentation/document_form_screen.dart';
import '../features/documents/presentation/encrypted_image.dart';
import '../features/documents/presentation/template_picker_screen.dart';
import '../features/home/home_screen.dart';
import '../features/lock/application/auth_controller.dart';
import '../features/lock/presentation/lock_screen.dart';
import '../features/lock/presentation/recovery_screens.dart';
import '../features/lock/presentation/setup_screens.dart';
import '../features/lock/presentation/splash_screen.dart';

String _homeFor(AuthPhase p) => switch (p) {
  AuthPhase.loading => '/splash',
  AuthPhase.needsSetup => '/setup',
  AuthPhase.showRecoveryKey => '/recovery-key',
  AuthPhase.locked => '/lock',
  AuthPhase.resetPin => '/new-pin',
  AuthPhase.unlocked => '/',
};

final routerProvider = Provider<GoRouter>((ref) {
  final phase = ValueNotifier<AuthPhase>(ref.read(authControllerProvider).phase);
  ref.listen(authControllerProvider, (_, next) => phase.value = next.phase);
  ref.onDispose(phase.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: phase,
    redirect: (context, state) {
      final target = _homeFor(phase.value);
      final loc = state.matchedLocation;
      // '/forgot' adalah sub-halaman dari layar kunci.
      if (phase.value == AuthPhase.locked && loc == '/forgot') return null;
      // Saat terbuka, semua halaman dokumen boleh diakses.
      if (phase.value == AuthPhase.unlocked && (loc.startsWith('/document') || loc == '/backup')) return null;
      return loc == target ? null : target;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/setup', builder: (_, _) => const SetupPinScreen()),
      GoRoute(path: '/recovery-key', builder: (_, _) => const ShowRecoveryKeyScreen()),
      GoRoute(path: '/lock', builder: (_, _) => const LockScreen()),
      GoRoute(path: '/forgot', builder: (_, _) => const EnterRecoveryKeyScreen()),
      GoRoute(path: '/new-pin', builder: (_, _) => const NewPinScreen()),
      GoRoute(path: '/backup', builder: (_, _) => const BackupScreen()),
      GoRoute(
        path: '/',
        builder: (_, _) => const HomeScreen(),
        routes: [
          GoRoute(path: 'document/new', builder: (_, _) => const TemplatePickerScreen()),
          GoRoute(
            path: 'document/new/:template',
            builder: (_, s) => DocumentFormScreen(templateKey: s.pathParameters['template']),
          ),
          GoRoute(
            path: 'document/:id',
            builder: (_, s) => DocumentDetailScreen(id: int.parse(s.pathParameters['id']!)),
            routes: [
              GoRoute(
                path: 'photo/:file',
                builder: (_, s) => PhotoViewerScreen(fileName: s.pathParameters['file']!),
              ),
              GoRoute(
                path: 'edit',
                builder: (_, s) => DocumentFormScreen(documentId: int.parse(s.pathParameters['id']!)),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
