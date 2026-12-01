import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../config/app_config.dart';

/// Colyseus 0.15 protocol constants
class ColyseusProtocol {
  static const int joinRoom = 10;
  static const int error = 11;
  static const int leaveRoom = 12;
  static const int roomData = 13;
  static const int roomState = 14;
  static const int roomStatePatch = 15;
  static const int roomDataBytes = 17;
}

class ColyseusRoomConnection {
  final Dio _dio;
  final String httpBaseUrl;

  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  String? _reconnectionToken;
  String? _colyseusRoomId;
  bool _joined = false;
  bool _disposed = false;
  Map<String, dynamic>? _lastJoinOptions;

  final void Function(String type, Map<String, dynamic> payload) onMessage;
  final void Function(String message) onError;
  final void Function(bool connected) onConnectionChanged;

  ColyseusRoomConnection({
    required Dio dio,
    required this.httpBaseUrl,
    required this.onMessage,
    required this.onError,
    required this.onConnectionChanged,
  }) : _dio = dio;

  bool get isConnected => _joined && _channel != null;
  String? get reconnectionToken => _reconnectionToken;

  Future<void> joinById(String colyseusRoomId, Map<String, dynamic> options) async {
    _colyseusRoomId = colyseusRoomId;
    _lastJoinOptions = options;
    final res = await _dio.post(
      '$httpBaseUrl/matchmake/joinById/$colyseusRoomId',
      data: options,
    );
    await _connectFromSeatReservation(Map<String, dynamic>.from(res.data as Map));
  }

  Future<void> reconnect() async {
    if (_colyseusRoomId == null || _reconnectionToken == null) {
      if (_colyseusRoomId != null && _lastJoinOptions != null) {
        await joinById(_colyseusRoomId!, _lastJoinOptions!);
      }
      return;
    }
    final res = await _dio.post(
      '$httpBaseUrl/matchmake/reconnect/$_colyseusRoomId',
      data: {'reconnectionToken': _reconnectionToken},
    );
    await _connectFromSeatReservation(Map<String, dynamic>.from(res.data as Map));
  }

  Future<void> _connectFromSeatReservation(Map<String, dynamic> seat) async {
    await disconnect(consented: false);
    _disposed = false;

    final roomMeta = Map<String, dynamic>.from(seat['room'] as Map);
    final processId = roomMeta['processId'].toString();
    final roomId = roomMeta['roomId'].toString();
    final sessionId = seat['sessionId'].toString();
    _colyseusRoomId = roomId;

    final wsBase = AppConfig.toWebSocketUrl(httpBaseUrl);
    final uri = Uri.parse('$wsBase/$processId/$roomId?sessionId=$sessionId');

    _channel = WebSocketChannel.connect(uri);
    await _channel!.ready;

    _subscription = _channel!.stream.listen(
      _handleIncomingPacket,
      onError: (err) {
        _joined = false;
        onConnectionChanged(false);
        onError('Connection error: $err');
      },
      onDone: () {
        _joined = false;
        onConnectionChanged(false);
      },
    );
  }

  void _handleIncomingPacket(dynamic raw) {
    if (raw is! List<int>) return;
    final bytes = raw is Uint8List ? raw : Uint8List.fromList(raw);
    if (bytes.isEmpty) return;

    final code = bytes[0];
    if (code == ColyseusProtocol.joinRoom) {
      // Extract reconnectionToken (first length-prefixed UTF-8 string)
      if (bytes.length > 2) {
        final tokenLen = bytes[1];
        if (2 + tokenLen <= bytes.length) {
          _reconnectionToken = utf8.decode(bytes.sublist(2, 2 + tokenLen), allowMalformed: true);
        }
      }
      // Send JOIN_ROOM acknowledgement
      _channel?.sink.add(Uint8List.fromList([ColyseusProtocol.joinRoom]));
      _joined = true;
      onConnectionChanged(true);
      send('request_state', {});
      return;
    }

    if (code == ColyseusProtocol.error) {
      final decoded = _decodeSchemaString(bytes, 2);
      onError(decoded.value.isNotEmpty ? decoded.value : 'Server room error');
      return;
    }

    if (code == ColyseusProtocol.roomDataBytes) {
      final typeDecoded = _decodeSchemaString(bytes, 1);
      final payloadBytes = bytes.sublist(typeDecoded.nextOffset);
      try {
        final jsonStr = utf8.decode(payloadBytes);
        final decoded = jsonDecode(jsonStr);
        if (decoded is Map) {
          onMessage(typeDecoded.value, Map<String, dynamic>.from(decoded));
        }
      } catch (e) {
        onError('Failed to decode packet ${typeDecoded.value}: $e');
      }
    }
  }

  void send(String type, Map<String, dynamic> payload) {
    if (_channel == null || !_joined) return;
    final typeBytes = _encodeSchemaString(type);
    final payloadBytes = utf8.encode(jsonEncode(payload));
    final packet = BytesBuilder()
      ..addByte(ColyseusProtocol.roomDataBytes)
      ..add(typeBytes)
      ..add(payloadBytes);
    _channel!.sink.add(packet.toBytes());
  }

  Future<void> disconnect({bool consented = true}) async {
    if (consented && _channel != null && _joined) {
      try {
        _channel!.sink.add(Uint8List.fromList([ColyseusProtocol.leaveRoom]));
      } catch (_) {}
    }
    _joined = false;
    _disposed = consented;
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
    if (!_disposed) {
      onConnectionChanged(false);
    }
  }

  // Matches @colyseus/schema encode.string framing
  static Uint8List _encodeSchemaString(String value) {
    final utf = utf8.encode(value);
    final len = utf.length;
    final builder = BytesBuilder();
    if (len < 0x20) {
      builder.addByte(len | 0xa0);
    } else if (len < 0x100) {
      builder.addByte(0xd9);
      builder.addByte(len);
    } else {
      builder.addByte(0xda);
      builder.addByte((len >> 8) & 0xff);
      builder.addByte(len & 0xff);
    }
    builder.add(utf);
    return builder.toBytes();
  }

  static ({String value, int nextOffset}) _decodeSchemaString(Uint8List bytes, int offset) {
    if (offset >= bytes.length) return (value: '', nextOffset: offset);
    final prefix = bytes[offset++];
    int len = 0;
    if (prefix < 0xc0) {
      len = prefix & 0x1f;
    } else if (prefix == 0xd9 && offset < bytes.length) {
      len = bytes[offset++];
    } else if (prefix == 0xda && offset + 1 < bytes.length) {
      len = (bytes[offset] << 8) | bytes[offset + 1];
      offset += 2;
    }
    final end = (offset + len).clamp(offset, bytes.length);
    final value = utf8.decode(bytes.sublist(offset, end), allowMalformed: true);
    return (value: value, nextOffset: end);
  }
}
