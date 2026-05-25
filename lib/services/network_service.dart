import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/foundation.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:nearby_connections/nearby_connections.dart';

import '../models.dart';
import 'database_service.dart';
import 'profile_service.dart';

// ─────────────────────────────────────────────────────────────
//  EVENTS
// ─────────────────────────────────────────────────────────────
abstract class NetworkEvent {}

class MessageReceived extends NetworkEvent {
  final Message message;
  MessageReceived(this.message);
}

class PeerDiscovered extends NetworkEvent {
  final Contact contact;
  PeerDiscovered(this.contact);
}

class PeerConnected extends NetworkEvent {
  final String peerId;
  PeerConnected(this.peerId);
}

class PeerDisconnected extends NetworkEvent {
  final String peerId;
  PeerDisconnected(this.peerId);
}

class ChatRequestReceived extends NetworkEvent {
  final Contact contact;
  ChatRequestReceived(this.contact);
}

class ChatRequestAccepted extends NetworkEvent {
  final String peerId;
  ChatRequestAccepted(this.peerId);
}

class ChatRequestRejected extends NetworkEvent {
  final String peerId;
  ChatRequestRejected(this.peerId);
}

// ─────────────────────────────────────────────────────────────
//  NETWORK SERVICE
// ─────────────────────────────────────────────────────────────
class NetworkService extends ChangeNotifier {
  static const int _port = 8765;
  static const String _serviceType = '_tactical._tcp';

  final _db = DatabaseService();
  final _profile = ProfileService();

  HttpServer? _server;
  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _discoverySub;

  /// peerId -> active WebSocketChannel (for outgoing messages)
  final Map<String, WebSocketChannel> _outgoing = {};

  /// peerId -> WebSocketChannel from incoming connections (server-side)
  final Map<String, WebSocketChannel> _incoming = {};

  /// peerId -> endpointId for Nearby Connections
  final Map<String, String> _nearbyPeers = {};

  /// endpointId -> peerId mapping
  final Map<String, String> _endpointToPeer = {};
  final Set<String> _activeChats = {};

  /// Mesh: avoid processing same packet multiple times
  final Set<String> _seenPacketIds = {};

  /// nearby_connections strategy
  final Strategy _strategy = Strategy.P2P_CLUSTER;

  final _eventCtrl = StreamController<NetworkEvent>.broadcast();
  Stream<NetworkEvent> get events => _eventCtrl.stream;

  String? _localIp;
  String? get localIp => _localIp;

  bool _serverRunning = false;
  bool get serverRunning => _serverRunning;
  bool get _nearbySupported => Platform.isAndroid;

  // ── STARTUP ─────────────────────────────────────────────────

  Future<void> startAll() async {
    await _resolveLocalIp();
    await _startServer();
    await _startBroadcast();
    if (_nearbySupported) {
      await _startNearbyService();
    }
  }

  Future<void> _startNearbyService() async {
    final profile = await _profile.getProfile();
    try {
      bool b = await Nearby()
          .startAdvertising(
            profile.callsign,
            _strategy,
            onConnectionInitiated: (id, info) =>
                _onNearbyConnectionInitiated(id, info),
            onConnectionResult: (id, status) =>
                _onNearbyConnectionResult(id, status),
            onDisconnected: (id) => _onNearbyDisconnected(id),
            serviceId: "com.tactical.messenger",
          )
          .timeout(const Duration(seconds: 8));
      debugPrint('[NET] Nearby Advertising started: $b');
    } catch (e) {
      debugPrint('[NET] Nearby Error: $e');
    }
  }

  void _onNearbyConnectionInitiated(String endpointId, ConnectionInfo info) {
    Nearby().acceptConnection(endpointId, onPayLoadRecieved: (id, payload) {
      if (payload.type == PayloadType.BYTES) {
        final str = String.fromCharCodes(payload.bytes!);
        _handleIncomingData(str, isNearby: true, sourceId: id);
      }
    });
  }

  void _onNearbyConnectionResult(String endpointId, Status status) async {
    if (status == Status.CONNECTED) {
      debugPrint('[NET] Nearby Connected to $endpointId');
      final me = await _profile.getProfile();
      final packet = NetworkPacket(
        type: PacketType.handshake,
        payload: {'id': me.id, 'callsign': me.callsign, 'status': me.status},
      );
      Nearby().sendBytesPayload(
          endpointId, Uint8List.fromList(packet.toJson().codeUnits));
    }
  }

  void _onNearbyDisconnected(String endpointId) {
    final peerId = _endpointToPeer.remove(endpointId);
    if (peerId != null) {
      _nearbyPeers.remove(peerId);
      _activeChats.remove(peerId);
      _db.setContactOnline(peerId, false);
      _eventCtrl.add(PeerDisconnected(peerId));
      notifyListeners();
    }
  }

  Future<void> _resolveLocalIp() async {
    try {
      _localIp = await NetworkInfo().getWifiIP();
    } catch (_) {
      _localIp = '127.0.0.1';
    }
  }

  // ── SERVER ──────────────────────────────────────────────────

  Future<void> _startServer() async {
    if (_serverRunning) return;
    final profile = await _profile.getProfile();

    final router = Router()
      ..get('/ping', _handlePing)
      ..get('/info', (r) => _handleInfo(r, profile));

    final wsHandler = webSocketHandler((dynamic socket, String? protocol) {
      if (socket is WebSocketChannel) {
        _handleIncomingSocket(socket);
      }
    });

    final handler = Cascade().add(wsHandler).add(router.call).handler;

    _server = await shelf_io.serve(handler, '0.0.0.0', _port);
    _serverRunning = true;
    debugPrint('[NET] Server listening on $_localIp:$_port');
    notifyListeners();
  }

  Response _handlePing(Request _) =>
      Response.ok('PONG', headers: {'Content-Type': 'text/plain'});

  Future<Response> _handleInfo(Request _, Profile profile) async => Response.ok(
        jsonEncode({
          'id': profile.id,
          'callsign': profile.callsign,
          'status': profile.status
        }),
        headers: {'Content-Type': 'application/json'},
      );

  void _handleIncomingSocket(WebSocketChannel channel) {
    String? currentPeerId;
    channel.stream.listen(
      (raw) {
        try {
          final packet = NetworkPacket.fromJson(raw as String);
          if (packet.type == PacketType.handshake) {
            currentPeerId = packet.payload['id'] as String;
          }
        } catch (_) {}
        _handleIncomingData(raw as String, channel: channel);
      },
      onDone: () {
        if (currentPeerId != null) {
          _incoming.remove(currentPeerId);
          _activeChats.remove(currentPeerId);
          _db.setContactOnline(currentPeerId!, false);
          _eventCtrl.add(PeerDisconnected(currentPeerId!));
          notifyListeners();
        } else {
          _incoming.removeWhere((key, value) => value == channel);
        }
      },
    );
  }

  Future<void> _startBroadcast() async {
    if (_broadcast?.isReady == true) return;
    final profile = await _profile.getProfile();
    _broadcast = BonsoirBroadcast(
      service: BonsoirService(
        name: '${profile.callsign}__${profile.id}',
        type: _serviceType,
        port: _port,
        attributes: {
          'id': profile.id,
          'callsign': profile.callsign,
          'status': profile.status,
        },
      ),
    );
    try {
      await _broadcast!.initialize().timeout(const Duration(seconds: 8));
      await _broadcast!.start().timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('[NET] Bonsoir broadcast unavailable: $e');
    }
  }

  // ── DATA HANDLER ────────────────────────────────────────────

  Future<void> _handleIncomingData(String raw,
      {WebSocketChannel? channel,
      bool isNearby = false,
      String? sourceId}) async {
    try {
      final packet = NetworkPacket.fromJson(raw);

      if (packet.type == PacketType.message) {
        final packetUid =
            packet.payload['id']?.toString() ?? raw.hashCode.toString();
        if (_seenPacketIds.contains(packetUid)) return;
        _seenPacketIds.add(packetUid);
        if (_seenPacketIds.length > 1000) {
          _seenPacketIds.remove(_seenPacketIds.first);
        }
      }

      if (packet.type == PacketType.handshake) {
        final peerId = packet.payload['id'] as String;
        final callsign = packet.payload['callsign'] as String;

        if (isNearby && sourceId != null) {
          _nearbyPeers[peerId] = sourceId;
          _endpointToPeer[sourceId] = peerId;
        } else if (channel != null) {
          _incoming[peerId] = channel;
        }

        final contact = Contact(
          id: peerId,
          callsign: callsign,
          status: packet.payload['status'] as String? ?? 'ONLINE',
          lastSeen: DateTime.now(),
          isConnected: true,
        );
        await _db.upsertContact(contact);
        _eventCtrl.add(PeerConnected(peerId));
        _eventCtrl.add(PeerDiscovered(contact));
        notifyListeners();

        if (channel != null || isNearby) {
          final me = await _profile.getProfile();
          final reply = NetworkPacket(
            type: PacketType.handshake,
            payload: {
              'id': me.id,
              'callsign': me.callsign,
              'status': me.status
            },
          ).toJson();

          if (channel != null) {
            channel.sink.add(reply);
          } else if (isNearby && _nearbySupported) {
            Nearby().sendBytesPayload(
                sourceId!, Uint8List.fromList(reply.codeUnits));
          }
        }
      } else if (packet.type == PacketType.presence) {
        final peerId = packet.payload['id'] as String;
        final callsign = packet.payload['callsign'] as String;

        final me = await _profile.getProfile();
        if (peerId == me.id) return;

        final contact = Contact(
          id: peerId,
          callsign: callsign,
          status: packet.payload['status'] as String? ?? 'ONLINE',
          lastSeen: DateTime.now(),
          isConnected: true,
        );
        await _db.upsertContact(contact);
        _eventCtrl.add(PeerDiscovered(contact));
        notifyListeners();

        _broadcastPacket(raw, excludePeerId: peerId);
      } else if (packet.type == PacketType.chatRequest) {
        await _handleChatRequest(packet, channel: channel, sourceId: sourceId);
      } else if (packet.type == PacketType.chatAccept) {
        final peerId = packet.payload['id'] as String;
        _activeChats.add(peerId);
        await _db.setContactOnline(peerId, true);
        _eventCtrl.add(ChatRequestAccepted(peerId));
        _eventCtrl.add(PeerConnected(peerId));
        notifyListeners();
      } else if (packet.type == PacketType.chatReject) {
        final peerId = packet.payload['id'] as String;
        _activeChats.remove(peerId);
        _eventCtrl.add(ChatRequestRejected(peerId));
        notifyListeners();
      } else if (packet.type == PacketType.message) {
        final me = await _profile.getProfile();
        final toId = packet.payload['toId'] as String?;

        if (toId == me.id || toId == null) {
          final msg = Message.fromNetworkJson(
            packet.payload,
            packet.payload['fromId'] as String,
          );
          await _db.insertMessage(msg);
          _eventCtrl.add(MessageReceived(msg));
        } else {
          _broadcastPacket(raw, excludePeerId: packet.payload['fromId']);
        }
      }
    } catch (e) {
      debugPrint('[NET] Data handle error: $e');
    }
  }

  Future<void> _handleChatRequest(
    NetworkPacket packet, {
    WebSocketChannel? channel,
    String? sourceId,
  }) async {
    final peerId = packet.payload['id'] as String;
    final callsign = packet.payload['callsign'] as String? ?? 'Unknown';

    if (channel != null) _incoming[peerId] = channel;
    if (sourceId != null) {
      _nearbyPeers[peerId] = sourceId;
      _endpointToPeer[sourceId] = peerId;
    }

    final contact = Contact(
      id: peerId,
      callsign: callsign,
      status: packet.payload['status'] as String? ?? 'ONLINE',
      ipAddress: packet.payload['ipAddress'] as String?,
      port: packet.payload['port'] as int? ?? _port,
      lastSeen: DateTime.now(),
      isConnected: true,
    );
    await _db.upsertContact(contact);
    _eventCtrl.add(PeerDiscovered(contact));
    _eventCtrl.add(ChatRequestReceived(contact));
    notifyListeners();
  }

  void _broadcastPacket(String raw, {String? excludePeerId}) {
    final data = Uint8List.fromList(raw.codeUnits);

    _outgoing.forEach((id, ch) {
      if (id != excludePeerId) ch.sink.add(raw);
    });
    _incoming.forEach((id, ch) {
      if (id != excludePeerId) ch.sink.add(raw);
    });

    _nearbyPeers.forEach((id, eid) {
      if (id != excludePeerId && _nearbySupported) {
        Nearby().sendBytesPayload(eid, data);
      }
    });
  }

  // ── DISCOVERY ───────────────────────────────────────────────

  Future<void> startDiscovery() async {
    await _discoverySub?.cancel();
    _discovery?.stop();
    _discovery = BonsoirDiscovery(type: _serviceType);
    try {
      await _discovery!.initialize().timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('[NET] Bonsoir discovery unavailable: $e');
      return;
    }

    final profile = await _profile.getProfile();

    _discoverySub = _discovery!.eventStream!.listen((event) async {
      if (event is BonsoirDiscoveryServiceFoundEvent) {
        await event.service.resolve(_discovery!.serviceResolver);
      } else if (event is BonsoirDiscoveryServiceResolvedEvent) {
        final svc = event.service;
        final attrs = svc.attributes;
        final peerId = attrs['id'];
        if (peerId == null || peerId == profile.id) return;

        final host = svc.hostAddress ?? svc.hostname;

        final contact = Contact(
          id: peerId,
          callsign: attrs['callsign'] ?? 'Unknown',
          status: attrs['status'] ?? 'ONLINE',
          ipAddress: host,
          port: svc.port,
          lastSeen: DateTime.now(),
          isConnected: true,
        );
        await _db.upsertContact(contact);
        _eventCtrl.add(PeerDiscovered(contact));
        notifyListeners();
      }
    });

    try {
      await _discovery!.start().timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('[NET] Bonsoir discovery start failed: $e');
    }

    if (_nearbySupported) {
      try {
        await Nearby().startDiscovery(
          profile.callsign,
          _strategy,
          onEndpointFound: (id, name, serviceId) {
            Nearby().requestConnection(
              profile.callsign,
              id,
              onConnectionInitiated: (id, info) =>
                  _onNearbyConnectionInitiated(id, info),
              onConnectionResult: (id, status) =>
                  _onNearbyConnectionResult(id, status),
              onDisconnected: (id) => _onNearbyDisconnected(id),
            );
          },
          onEndpointLost: (id) {},
          serviceId: "com.tactical.messenger",
        ).timeout(const Duration(seconds: 8));
      } catch (e) {
        debugPrint('[NET] Nearby discovery unavailable: $e');
      }
    }

    final me = await _profile.getProfile();
    final presence = NetworkPacket(
      type: PacketType.presence,
      payload: {'id': me.id, 'callsign': me.callsign, 'status': me.status},
    ).toJson();
    _broadcastPacket(presence);
  }

  void stopDiscovery() {
    _discoverySub?.cancel();
    _discoverySub = null;
    _discovery?.stop();
    if (_nearbySupported) {
      Nearby().stopDiscovery();
    }
    _discovery = null;
  }

  // ── CONNECT ─────────────────────────────────────────────────

  Future<bool> connectToPeer(Contact contact) async {
    return _ensureTransport(contact);
  }

  Future<bool> requestChat(Contact contact) async {
    final connected = await _ensureTransport(contact);
    if (!connected && !_nearbyPeers.containsKey(contact.id)) return false;

    final me = await _profile.getProfile();
    final packetRaw = NetworkPacket(
      type: PacketType.chatRequest,
      payload: {
        'id': me.id,
        'callsign': me.callsign,
        'status': me.status,
        'ipAddress': _localIp,
        'port': _port,
      },
    ).toJson();

    return _sendRawToPeer(contact.id, packetRaw);
  }

  Future<void> acceptChatRequest(String peerId) async {
    final me = await _profile.getProfile();
    _activeChats.add(peerId);
    await _db.setContactOnline(peerId, true);
    _sendRawToPeer(
      peerId,
      NetworkPacket(
        type: PacketType.chatAccept,
        payload: {'id': me.id, 'callsign': me.callsign, 'status': me.status},
      ).toJson(),
    );
    _eventCtrl.add(ChatRequestAccepted(peerId));
    _eventCtrl.add(PeerConnected(peerId));
    notifyListeners();
  }

  Future<void> rejectChatRequest(String peerId) async {
    final me = await _profile.getProfile();
    _activeChats.remove(peerId);
    _sendRawToPeer(
      peerId,
      NetworkPacket(
        type: PacketType.chatReject,
        payload: {'id': me.id, 'callsign': me.callsign, 'status': me.status},
      ).toJson(),
    );
    _eventCtrl.add(ChatRequestRejected(peerId));
    notifyListeners();
  }

  Future<bool> _ensureTransport(Contact contact) async {
    if (contact.ipAddress != null) {
      try {
        final uri = Uri.parse('ws://${contact.ipAddress}:${contact.port}');
        final channel = WebSocketChannel.connect(uri);
        _outgoing[contact.id] = channel;

        final me = await _profile.getProfile();
        channel.sink.add(NetworkPacket(
          type: PacketType.handshake,
          payload: {'id': me.id, 'callsign': me.callsign, 'status': me.status},
        ).toJson());

        channel.stream.listen(
          (raw) => _handleIncomingData(raw as String),
          onDone: () {
            _outgoing.remove(contact.id);
            _activeChats.remove(contact.id);
            _db.setContactOnline(contact.id, false);
            _eventCtrl.add(PeerDisconnected(contact.id));
            notifyListeners();
          },
        );
        await _db.setContactOnline(contact.id, true);
        _eventCtrl.add(PeerDiscovered(Contact(
          id: contact.id,
          callsign: contact.callsign,
          status: contact.status,
          ipAddress: contact.ipAddress,
          port: contact.port,
          avatarPath: contact.avatarPath,
          lastSeen: DateTime.now(),
          isConnected: true,
        )));
        return true;
      } catch (e) {
        debugPrint('[NET] WS Connect failed: $e');
      }
    } else if (contact.status == 'NEARBY' && _nearbySupported) {
      final me = await _profile.getProfile();
      await Nearby().requestConnection(
        me.callsign,
        contact.id,
        onConnectionInitiated: (id, info) =>
            _onNearbyConnectionInitiated(id, info),
        onConnectionResult: (id, status) =>
            _onNearbyConnectionResult(id, status),
        onDisconnected: (id) => _onNearbyDisconnected(id),
      );
      return false;
    }
    return false;
  }

  bool _sendRawToPeer(String peerId, String raw) {
    final ch = _outgoing[peerId] ?? _incoming[peerId];
    if (ch != null) {
      ch.sink.add(raw);
      return true;
    }

    final eid = _nearbyPeers[peerId];
    if (eid != null && _nearbySupported) {
      Nearby().sendBytesPayload(eid, Uint8List.fromList(raw.codeUnits));
      return true;
    }

    return false;
  }

  Future<bool> sendMessage(String peerId, Message message) async {
    if (!_activeChats.contains(peerId)) return false;

    final packetRaw = NetworkPacket(
      type: PacketType.message,
      payload: message.toNetworkJson(),
    ).toJson();

    if (_sendRawToPeer(peerId, packetRaw)) {
      await _db.updateMessageStatus(message.id, MessageStatus.sent);
      return true;
    }

    _broadcastPacket(packetRaw);
    await _db.updateMessageStatus(message.id, MessageStatus.sent);
    return true;
  }

  bool isPeerConnected(String peerId) => _activeChats.contains(peerId);

  bool isPeerOnline(String peerId) =>
      _outgoing.containsKey(peerId) ||
      _incoming.containsKey(peerId) ||
      _nearbyPeers.containsKey(peerId);

  @override
  void dispose() {
    _broadcast?.stop();
    _discoverySub?.cancel();
    _discovery?.stop();
    _server?.close(force: true);
    if (_nearbySupported) {
      Nearby().stopAdvertising();
      Nearby().stopDiscovery();
    }
    _eventCtrl.close();
    super.dispose();
  }
}
