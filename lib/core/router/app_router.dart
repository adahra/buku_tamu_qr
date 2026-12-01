import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:registrasi_tamu/domain/models/guest.dart';
import 'package:registrasi_tamu/domain/models/qr_payload.dart';
import 'package:registrasi_tamu/presentation/screens/home_screen.dart';
import 'package:registrasi_tamu/presentation/screens/scan_screen.dart';
import 'package:registrasi_tamu/presentation/screens/form_screen.dart';
import 'package:registrasi_tamu/presentation/screens/import_screen.dart';
import 'package:registrasi_tamu/presentation/screens/guest_detail_screen.dart';
import 'package:registrasi_tamu/presentation/screens/badge_designer_screen.dart';
import 'package:registrasi_tamu/presentation/screens/stats_screen.dart';
import 'package:registrasi_tamu/presentation/screens/more_screen.dart';
import 'package:registrasi_tamu/presentation/screens/main_navigation_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    navigatorKey: rootNavigatorKey,
    routes: [
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell navigationShell,
            ) {
              return MainNavigationScreen(navigationShell: navigationShell);
            },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/stats',
                builder: (context, state) => const StatsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/more',
                builder: (context, state) => const MoreScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/form',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final rawPayload = extra?['qrPayload'];
          QrPayload? qrPayload;
          if (rawPayload is QrPayload) {
            qrPayload = rawPayload;
          } else if (rawPayload is String && rawPayload.isNotEmpty) {
            try {
              qrPayload = QrPayload.fromJson(rawPayload);
            } catch (_) {
              qrPayload = null;
            }
          }
          return FormScreen(qrPayload: qrPayload);
        },
      ),
      GoRoute(
        path: '/csv-import',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ImportScreen(),
      ),
      GoRoute(
        path: '/guest-detail',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final guest = extra?['guest'];
          if (guest is! GuestModel) {
            return const HomeScreen();
          }
          return GuestDetailScreen(guest: guest);
        },
      ),
      GoRoute(
        path: '/badge-designer',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const BadgeDesignerScreen(),
      ),
      GoRoute(
        path: '/scan',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ScanScreen(),
      ),
    ],
  );
});
