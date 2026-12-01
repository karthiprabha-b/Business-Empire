import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/auth/auth_screens.dart';
import 'screens/game/main_board_screen.dart';
import 'screens/home/home_dashboard_screen.dart';
import 'screens/lobby/lobby_screens.dart';
import 'screens/social/social_screens.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginRegisterScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/home', builder: (_, _) => const HomeDashboardScreen()),
      GoRoute(path: '/profile', builder: (_, _) => const PlayerProfileScreen()),
      GoRoute(path: '/friends', builder: (_, _) => const FriendsListScreen()),
      GoRoute(path: '/matchmaking', builder: (_, _) => const PublicMatchmakingScreen()),
      GoRoute(path: '/create-room', builder: (_, _) => const CreateRoomScreen()),
      GoRoute(path: '/join-room', builder: (_, _) => const JoinRoomScreen()),
      GoRoute(path: '/lobby', builder: (_, _) => const MultiplayerLobbyScreen()),
      GoRoute(path: '/game', builder: (_, _) => const MainGameBoardScreen()),
      GoRoute(path: '/results', builder: (_, _) => const GameResultsScreen()),
      GoRoute(path: '/history', builder: (_, _) => const MatchHistoryScreen()),
      GoRoute(path: '/leaderboard', builder: (_, _) => const LeaderboardScreen()),
      GoRoute(path: '/tournaments', builder: (_, _) => const TournamentCenterScreen()),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/admin', builder: (_, _) => const AdminDashboardScreen()),
    ],
  );
});
