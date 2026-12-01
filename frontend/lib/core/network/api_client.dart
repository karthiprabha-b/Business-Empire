import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

class ApiClient {
  late final Dio dio;
  String baseUrl;
  String? _token;

  ApiClient({String? initialBaseUrl}) : baseUrl = initialBaseUrl ?? AppConfig.defaultBaseUrl() {
    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 30),
        headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
      ),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.baseUrl = baseUrl;
          if (_token != null && _token!.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $_token';
          }
          handler.next(options);
        },
      ),
    );
  }

  String? get token => _token;

  Map<String, dynamic> _asMap(Response<dynamic> res) {
    final data = res.data;
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
      throw Exception(
        'Unexpected non-JSON response from $baseUrl (HTTP ${res.statusCode ?? '?'}). '
        'Verify your exact .onrender.com URL in the Server URL settings.',
      );
    }
    throw Exception('Unexpected response format from $baseUrl');
  }

  List<Map<String, dynamic>> _asListField(Response<dynamic> res, String field) {
    final map = _asMap(res);
    return List<Map<String, dynamic>>.from((map[field] as List?) ?? []);
  }

  Future<void> initFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('server_base_url');
    if (savedUrl != null &&
        savedUrl.isNotEmpty &&
        !savedUrl.contains('business-empire-server.onrender.com')) {
      baseUrl = savedUrl;
      dio.options.baseUrl = savedUrl;
    } else if (savedUrl != null && savedUrl.contains('business-empire-server.onrender.com')) {
      await prefs.setString('server_base_url', baseUrl);
    }
    _token = prefs.getString('auth_token');
  }

  Future<void> setBaseUrl(String newUrl) async {
    final clean = AppConfig.normalizeBaseUrl(newUrl);
    baseUrl = clean;
    dio.options.baseUrl = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_base_url', clean);
  }

  Future<Map<String, dynamic>> checkHealth() async {
    final res = await dio.get('/health');
    return _asMap(res);
  }

  Future<void> setToken(String? token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    if (token == null) {
      await prefs.remove('auth_token');
    } else {
      await prefs.setString('auth_token', token);
    }
  }

  // Auth
  Future<Map<String, dynamic>> register({
    required String email,
    required String username,
    required String password,
    String? displayName,
  }) async {
    final res = await dio.post('/api/auth/register', data: {
      'email': email,
      'username': username,
      'password': password,
      if (displayName != null && displayName.isNotEmpty) 'displayName': displayName,
    });
    return _asMap(res);
  }

  Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
  }) async {
    final res = await dio.post('/api/auth/login', data: {
      'identifier': identifier,
      'password': password,
    });
    return _asMap(res);
  }

  Future<Map<String, dynamic>> guestLogin({String? displayName}) async {
    final res = await dio.post('/api/auth/guest', data: {
      if (displayName != null && displayName.isNotEmpty) 'displayName': displayName,
    });
    return _asMap(res);
  }

  Future<Map<String, dynamic>> me() async {
    final res = await dio.get('/api/auth/me');
    return _asMap(res);
  }

  // Profile & Social
  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) async {
    final res = await dio.put('/api/profile', data: data);
    return _asMap(res);
  }

  Future<void> updatePresence(String status) async {
    await dio.put('/api/presence', data: {'onlineStatus': status});
  }

  Future<List<Map<String, dynamic>>> getFriends() async {
    final res = await dio.get('/api/friends');
    return _asListField(res, 'friends');
  }

  Future<void> sendFriendRequest(String username) async {
    await dio.post('/api/friends/request', data: {'username': username});
  }

  Future<void> respondFriendRequest(String friendshipId, String action) async {
    await dio.post('/api/friends/respond', data: {'friendshipId': friendshipId, 'action': action});
  }

  Future<List<Map<String, dynamic>>> getNotifications() async {
    final res = await dio.get('/api/notifications');
    return _asListField(res, 'notifications');
  }

  Future<void> markNotificationRead(String id) async {
    await dio.post('/api/notifications/$id/read');
  }

  Future<List<Map<String, dynamic>>> getMatchHistory() async {
    final res = await dio.get('/api/match-history');
    return _asListField(res, 'history');
  }

  Future<List<Map<String, dynamic>>> getLeaderboard({String? mode}) async {
    final res = await dio.get('/api/leaderboard', queryParameters: {
      if (mode != null && mode.isNotEmpty) 'mode': mode,
    });
    return _asListField(res, 'leaderboard');
  }

  // Catalog & Rooms
  Future<Map<String, dynamic>> getCatalog() async {
    final res = await dio.get('/api/catalog');
    return _asMap(res);
  }

  Future<List<Map<String, dynamic>>> getPublicRooms() async {
    final res = await dio.get('/api/rooms');
    return _asListField(res, 'rooms');
  }

  Future<Map<String, dynamic>> createRoom({
    required String name,
    required Map<String, dynamic> rules,
  }) async {
    final res = await dio.post('/api/rooms', data: {'name': name, 'rules': rules});
    return _asMap(res);
  }

  Future<Map<String, dynamic>> joinByCode(String roomCode) async {
    final res = await dio.post('/api/rooms/join-by-code', data: {'roomCode': roomCode});
    return _asMap(res);
  }

  Future<Map<String, dynamic>> quickMatch({
    String matchType = 'PUBLIC_MATCHMAKING',
    int maxPlayers = 4,
  }) async {
    final res = await dio.post('/api/rooms/quick-match', data: {
      'matchType': matchType,
      'maxPlayers': maxPlayers,
    });
    return _asMap(res);
  }

  Future<void> inviteFriend(String roomId, String targetUserId) async {
    await dio.post('/api/rooms/$roomId/invite', data: {'targetUserId': targetUserId});
  }

  Future<List<Map<String, dynamic>>> getPresets() async {
    final res = await dio.get('/api/presets');
    return _asListField(res, 'presets');
  }

  Future<Map<String, dynamic>> savePreset(String name, String description, Map<String, dynamic> settings) async {
    final res = await dio.post('/api/presets', data: {
      'name': name,
      'description': description,
      'settings': settings,
    });
    return _asMap(res);
  }

  // Tournaments
  Future<List<Map<String, dynamic>>> getTournaments() async {
    final res = await dio.get('/api/tournaments');
    return _asListField(res, 'tournaments');
  }

  Future<void> createTournament(String name, String description, int maxParticipants, double prizePoolBc) async {
    await dio.post('/api/tournaments', data: {
      'name': name,
      'description': description,
      'maxParticipants': maxParticipants,
      'prizePoolBc': prizePoolBc,
    });
  }

  Future<void> joinTournament(String id) async {
    await dio.post('/api/tournaments/$id/join');
  }

  // Admin Dashboard
  Future<Map<String, dynamic>> getAdminHealth() async {
    final res = await dio.get('/api/admin/health');
    return _asMap(res);
  }

  Future<List<Map<String, dynamic>>> getAdminCities() async {
    final res = await dio.get('/api/admin/cities');
    return _asListField(res, 'cities');
  }

  Future<void> updateAdminCity(String id, Map<String, dynamic> data) async {
    await dio.put('/api/admin/cities/$id', data: data);
  }

  Future<List<Map<String, dynamic>>> getAdminMatches() async {
    final res = await dio.get('/api/admin/matches');
    return _asListField(res, 'activeRooms');
  }

  Future<List<Map<String, dynamic>>> getAdminAuditLogs() async {
    final res = await dio.get('/api/admin/audit-logs');
    return _asListField(res, 'logs');
  }

  Future<List<Map<String, dynamic>>> getAdminReports() async {
    final res = await dio.get('/api/admin/reports');
    return _asListField(res, 'reports');
  }
}
