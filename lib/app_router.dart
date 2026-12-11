import 'package:go_router/go_router.dart';

import 'models/app_models.dart';
import 'screens/auth_screens.dart';
import 'screens/broadcast_screen.dart';
import 'screens/event_detail_screen.dart';
import 'screens/mall_screens.dart';
import 'screens/main_shell.dart';
import 'screens/match_insight_screens.dart';
import 'screens/orders_screen.dart';
import 'screens/profile_screens.dart';
import 'screens/search_screen.dart';
import 'screens/sports_screen.dart';
import 'state/auth_controller.dart';

GoRouter createAppRouter(AuthController auth) {
  return GoRouter(
    initialLocation: '/sport',
    refreshListenable: auth,
    redirect: (context, state) {
      final path = state.uri.path;
      if (!auth.isSignedIn) {
        return path == '/login' ? null : '/login';
      }
      if (auth.needsPasswordChange) {
        return path == '/force-password' ? null : '/force-password';
      }
      if (path == '/login' || path == '/force-password') {
        return '/sport';
      }
      if (path == '/') return '/sport';
      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (_, _) => '/sport'),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/force-password',
        builder: (_, _) => const PasswordScreen(force: true),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            MainShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/sport', builder: (_, _) => const SportsScreen()),
          GoRoute(path: '/orders', builder: (_, _) => const OrdersScreen()),
          GoRoute(
            path: '/records',
            builder: (_, _) => const OrdersScreen(recordsMode: true),
          ),
          GoRoute(path: '/mall', builder: (_, _) => const MallScreen()),
          GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
        ],
      ),
      GoRoute(
        path: '/event/:id',
        builder: (_, state) => EventDetailScreen(
          eventId: int.parse(state.pathParameters['id'] ?? '0'),
        ),
      ),
      GoRoute(
        path: '/event/:id/scoreboard',
        builder: (_, state) => ScoreboardScreen(
          eventId: int.parse(state.pathParameters['id'] ?? '0'),
          initialMatch: state.extra is SportMatch
              ? state.extra as SportMatch
              : null,
        ),
      ),
      GoRoute(
        path: '/event/:id/analysis',
        builder: (_, state) => MatchAnalysisScreen(
          eventId: int.parse(state.pathParameters['id'] ?? '0'),
          initialMatch: state.extra is SportMatch
              ? state.extra as SportMatch
              : null,
        ),
      ),
      GoRoute(
        path: '/event/:id/broadcast/:kind',
        builder: (_, state) => BroadcastScreen(
          eventId: int.parse(state.pathParameters['id'] ?? '0'),
          animation: state.pathParameters['kind'] == 'animation',
          initialMatch: state.extra is SportMatch
              ? state.extra as SportMatch
              : null,
        ),
      ),
      GoRoute(path: '/search', builder: (_, _) => const SearchScreen()),
      GoRoute(path: '/notices', builder: (_, _) => const NoticesScreen()),
      GoRoute(
        path: '/change-password',
        builder: (_, _) => const PasswordScreen(),
      ),
      GoRoute(
        path: '/mall/product/:id',
        builder: (_, state) {
          final extra = state.extra;
          return MallProductScreen(
            productId: int.parse(state.pathParameters['id'] ?? '0'),
            initialProduct: extra is MallProduct ? extra : null,
          );
        },
      ),
    ],
  );
}
