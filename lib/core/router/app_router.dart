import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/presentation/screens/home_screen.dart';
import 'package:hadir/presentation/screens/scan_screen.dart';
import 'package:hadir/presentation/screens/checkin_screen.dart';
import 'package:hadir/presentation/screens/sync_screen.dart';
import 'package:hadir/presentation/screens/kiosk_screen.dart';
import 'package:hadir/presentation/screens/form_screen.dart';
import 'package:hadir/presentation/screens/import_screen.dart';
import 'package:hadir/presentation/screens/guest_detail_screen.dart';
import 'package:hadir/presentation/screens/badge_designer_screen.dart';
import 'package:hadir/presentation/screens/stats_screen.dart';
import 'package:hadir/presentation/screens/more_screen.dart';
import 'package:hadir/presentation/screens/main_navigation_screen.dart';
import 'package:hadir/presentation/screens/pin_change_screen.dart';
import 'package:hadir/presentation/screens/help_screen.dart';
import 'package:hadir/presentation/screens/printer_settings_screen.dart';
import 'package:hadir/presentation/screens/tools_screen.dart';
import 'package:hadir/presentation/screens/csv_convert_screen.dart';
import 'package:hadir/presentation/screens/pdf_card_extract_screen.dart';
import 'package:hadir/presentation/screens/admin_custom_fields_screen.dart';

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
          final kioskMode = extra?['kioskMode'] == true;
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
          return FormScreen(qrPayload: qrPayload, kioskMode: kioskMode);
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
      GoRoute(
        path: '/checkin',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const CheckinScreen(),
      ),
      GoRoute(
        path: '/sync',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SyncScreen(),
      ),
      GoRoute(
        path: '/kiosk',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const KioskScreen(),
      ),
      GoRoute(
        path: '/pin-change',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const PinChangeScreen(),
      ),
      GoRoute(
        path: '/help',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const HelpScreen(),
      ),
      GoRoute(
        path: '/printer',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const PrinterSettingsScreen(),
      ),
      GoRoute(
        path: '/tools',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ToolsScreen(),
      ),
      GoRoute(
        path: '/tools/csv-convert',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const CsvConvertScreen(),
      ),
      GoRoute(
        path: '/tools/pdf-extract',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const PdfCardExtractScreen(),
      ),
      GoRoute(
        path: '/admin/custom-fields',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const AdminCustomFieldsScreen(),
      ),
    ],
  );
});
