import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../core/network/api_client.dart';
import '../core/network/colyseus_client.dart';
import '../core/services/audio_service.dart';
import '../models/game_models.dart';

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

class AuthState {
  final bool initialized;
  final bool loading;
  final UserProfileModel? user;
  final String? error;

  const AuthState({
    this.initialized = false,
    this.loading = false,
    this.user,
    this.error,
  });

  AuthState copyWith({
    bool? initialized,
    bool? loading,
    UserProfileModel? user,
    String? error,
    bool clearUser = false,
  }) {
    return AuthState(
      initialized: initialized ?? this.initialized,
      loading: loading ?? this.loading,
      user: clearUser ? null : (user ?? this.user),
      error: error,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final ApiClient api;
  AuthNotifier(this.api) : super(const AuthState());

  Future<void> initialize() async {
    await api.initFromStorage();
    if (api.token != null) {
      try {
        final data = await api.me();
        final user = UserProfileModel.fromJson(data);
        AudioService.instance.soundEnabled = user.soundEnabled;
        AudioService.instance.musicEnabled = user.musicEnabled;
        AudioService.instance.soundVolume = user.soundVolume;
        state = AuthState(initialized: true, user: user);
        return;
      } catch (_) {
        await api.setToken(null);
      }
    }
    state = const AuthState(initialized: true);
  }

  Future<bool> login(String identifier, String password) async {
    state = state.copyWith(loading: true, error: null);
    try {
      final res = await api.login(identifier: identifier, password: password);
      await api.setToken(res['token'].toString());
      final user = UserProfileModel.fromJson(Map<String, dynamic>.from(res['user'] as Map));
      state = AuthState(initialized: true, user: user);
      return true;
    } catch (e) {
      state = state.copyWith(loading: false, error: _extractError(e));
      return false;
    }
  }

  Future<bool> register({
    required String email,
    required String username,
    required String password,
    String? displayName,
  }) async {
    state = state.copyWith(loading: true, error: null);
    try {
      final res = await api.register(
        email: email,
        username: username,
        password: password,
        displayName: displayName,
      );
      await api.setToken(res['token'].toString());
      final user = UserProfileModel.fromJson(Map<String, dynamic>.from(res['user'] as Map));
      state = AuthState(initialized: true, user: user);
      return true;
    } catch (e) {
      state = state.copyWith(loading: false, error: _extractError(e));
      return false;
    }
  }

  Future<bool> guestLogin({String? displayName}) async {
    state = state.copyWith(loading: true, error: null);
    try {
      final res = await api.guestLogin(displayName: displayName);
      await api.setToken(res['token'].toString());
      final user = UserProfileModel.fromJson(Map<String, dynamic>.from(res['user'] as Map));
      state = AuthState(initialized: true, user: user);
      return true;
    } catch (e) {
      state = state.copyWith(loading: false, error: _extractError(e));
      return false;
    }
  }

  Future<void> refreshProfile() async {
    try {
      final data = await api.me();
      final user = UserProfileModel.fromJson(data);
      state = state.copyWith(user: user);
    } catch (_) {}
  }

  Future<void> logout() async {
    try {
      await api.updatePresence('OFFLINE');
    } catch (_) {}
    await api.setToken(null);
    state = const AuthState(initialized: true);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.read(apiClientProvider));
});

class GameSessionState {
  final bool connecting;
  final bool connected;
  final GameRoomStateModel? room;
  final String? lastError;
  final String? lastBanner;
  final String? selectedCitySlug;

  const GameSessionState({
    this.connecting = false,
    this.connected = false,
    this.room,
    this.lastError,
    this.lastBanner,
    this.selectedCitySlug,
  });

  GameSessionState copyWith({
    bool? connecting,
    bool? connected,
    GameRoomStateModel? room,
    String? lastError,
    String? lastBanner,
    String? selectedCitySlug,
    bool clearError = false,
    bool clearRoom = false,
  }) {
    return GameSessionState(
      connecting: connecting ?? this.connecting,
      connected: connected ?? this.connected,
      room: clearRoom ? null : (room ?? this.room),
      lastError: clearError ? null : (lastError ?? this.lastError),
      lastBanner: lastBanner ?? this.lastBanner,
      selectedCitySlug: selectedCitySlug ?? this.selectedCitySlug,
    );
  }
}

class GameSessionNotifier extends StateNotifier<GameSessionState> {
  final ApiClient api;
  final Ref ref;
  ColyseusRoomConnection? _conn;
  final _uuid = const Uuid();

  GameSessionNotifier(this.api, this.ref) : super(const GameSessionState());

  Future<bool> joinColyseusRoom(
    String colyseusRoomId, {
    bool asSpectator = false,
    String? teamCode,
  }) async {
    final user = ref.read(authProvider).user;
    if (user == null) return false;

    state = state.copyWith(connecting: true, clearError: true);
    try {
      await _conn?.disconnect(consented: true);
      _conn = ColyseusRoomConnection(
        dio: api.dio,
        httpBaseUrl: api.baseUrl,
        onMessage: _handleRoomMessage,
        onError: (err) {
          state = state.copyWith(lastError: err, connecting: false);
        },
        onConnectionChanged: (isConn) {
          state = state.copyWith(connected: isConn, connecting: false);
        },
      );

      await _conn!.joinById(colyseusRoomId, {
        'token': ?api.token,
        'userId': user.id,
        'username': user.username,
        'displayName': user.displayName,
        'asSpectator': asSpectator,
        'teamCode': ?teamCode,
      });

      return true;
    } catch (e) {
      state = state.copyWith(connecting: false, lastError: _extractError(e));
      return false;
    }
  }

  Future<void> reconnect() async {
    if (_conn == null) return;
    state = state.copyWith(connecting: true, clearError: true);
    try {
      await _conn!.reconnect();
    } catch (e) {
      state = state.copyWith(connecting: false, lastError: _extractError(e));
    }
  }

  void _handleRoomMessage(String type, Map<String, dynamic> payload) {
    if (type == 'state_sync') {
      final parsed = GameRoomStateModel.fromJson(payload);
      final prevRound = state.room?.currentRound;
      final prevStatus = state.room?.status;
      state = state.copyWith(room: parsed, connecting: false, connected: true, clearError: true);
      if (prevStatus != 'COMPLETED' && parsed.status == 'COMPLETED') {
        AudioService.instance.playSfx('victory');
      } else if (prevRound != null && parsed.currentRound > prevRound) {
        AudioService.instance.playSfx('cash');
      }
    } else if (type == 'action_error') {
      state = state.copyWith(lastError: payload['error']?.toString() ?? 'Action rejected');
    } else if (type == 'action_result') {
      final actionType = payload['type']?.toString() ?? '';
      if (actionType == 'roll_dice') {
        AudioService.instance.playSfx('dice_roll');
      } else if (actionType == 'buy_city' || actionType == 'build_infrastructure') {
        AudioService.instance.playSfx('buy_city');
      } else if (actionType == 'auction_bid' || actionType == 'auction_start') {
        AudioService.instance.playSfx('auction');
      } else if (actionType.contains('bank') || actionType.contains('stock') || actionType.contains('trade')) {
        AudioService.instance.playSfx('cash');
      } else {
        AudioService.instance.playSfx('click');
      }
    }
  }

  void sendAction(String type, [Map<String, dynamic>? payload]) {
    final data = <String, dynamic>{
      ...?payload,
      'idempotencyKey': _uuid.v4(),
    };
    _conn?.send(type, data);
  }

  void selectCity(String? slug) {
    state = state.copyWith(selectedCitySlug: slug);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  Future<void> leaveRoom() async {
    await _conn?.disconnect(consented: true);
    _conn = null;
    state = const GameSessionState();
  }
}

final gameSessionProvider = StateNotifierProvider<GameSessionNotifier, GameSessionState>((ref) {
  return GameSessionNotifier(ref.read(apiClientProvider), ref);
});

final catalogProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  return ref.read(apiClientProvider).getCatalog();
});

String _extractError(Object e) {
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Map && data['error'] != null) {
      return data['error'].toString();
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return 'Could not reach server. If using Render free tier, wait ~30s for cold-start wake-up or tap the Server icon (top-right) to verify your Render URL.';
    }
    return e.message ?? 'Network error';
  }
  return e.toString();
}
