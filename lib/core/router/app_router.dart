import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:registrasi_tamu/domain/models/guest.dart';
import 'package:registrasi_tamu/presentation/screens/home_screen.dart';
import 'package:registrasi_tamu/presentation/screens/scan_screen.dart';
import 'package:registrasi_tamu/presentation/screens/form_screen.dart';
import 'package:registrasi_tamu/presentation/screens/import_screen.dart';
import 'package:registrasi_tamu/presentation/screens/guest_detail_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/scan',
        builder: (context, state) => const ScanScreen(),
      ),
      GoRoute(
        path: '/form',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return FormScreen(qrPayload: extra?['qrPayload']);
        },
      ),
      GoRoute(
        path: '/csv-import',
        builder: (context, state) => const ImportScreen(),
      ),
      GoRoute(
        path: '/guest-detail',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>;
          final guest = extra['guest'] as GuestModel;
          return GuestDetailScreen(guest: guest);
        },
      ),
    ],
  );
});