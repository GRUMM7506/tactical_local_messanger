import 'dart:convert';

// ─────────────────────────────────────────────────────────────
//  PROFILE  — local user identity
// ─────────────────────────────────────────────────────────────
class Profile {
  final String id;
  String callsign; // display name / codename
  String status;
  String? avatarPath;

  Profile({
    required this.id,
    required this.callsign,
    this.status = 'ONLINE',
    this.avatarPath,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'callsign': callsign,
        'status': status,
        'avatarPath': avatarPath,
      };

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: m['id'] as String,
        callsign: m['callsign'] as String,
        status: m['status'] as String? ?? 'ONLINE',
        avatarPath: m['avatarPath'] as String?,
      );

  String toJson() => jsonEncode(toMap());
  factory Profile.fromJson(String json) => Profile.fromMap(jsonDecode(json));
}

// ─────────────────────────────────────────────────────────────
//  CONTACT  — discovered peer
// ─────────────────────────────────────────────────────────────
class Contact {
  final String id; // peer's profile id (UUID)
  String callsign;
  String status;
  String? ipAddress;
  int port;
  String? avatarPath;
  DateTime lastSeen;
  bool isConnected;

  Contact({
    required this.id,
    required this.callsign,
    this.status = 'OFFLINE',
    this.ipAddress,
    this.port = 8765,
    this.avatarPath,
    required this.lastSeen,
    this.isConnected = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'callsign': callsign,
        'status': status,
        'ipAddress': ipAddress,
        'port': port,
        'avatarPath': avatarPath,
        'lastSeen': lastSeen.toIso8601String(),
        'isConnected': isConnected ? 1 : 0,
      };

  factory Contact.fromMap(Map<String, dynamic> m) => Contact(
        id: m['id'] as String,
        callsign: m['callsign'] as String,
        status: m['status'] as String? ?? 'OFFLINE',
        ipAddress: m['ipAddress'] as String?,
        port: m['port'] as int? ?? 8765,
        avatarPath: m['avatarPath'] as String?,
        lastSeen: DateTime.parse(m['lastSeen'] as String),
        isConnected: (m['isConnected'] as int? ?? 0) == 1,
      );
}

// ─────────────────────────────────────────────────────────────
//  MESSAGE
// ─────────────────────────────────────────────────────────────
enum MessageType { text, image, file, system }

enum MessageStatus { sending, sent, delivered, read }

class Message {
  final String id;
  final String contactId; // peer's id
  final String fromId; // sender's profile id
  final String content;
  final DateTime timestamp;
  final MessageType type;
  MessageStatus status;
  String? filePath;

  Message({
    required this.id,
    required this.contactId,
    required this.fromId,
    required this.content,
    required this.timestamp,
    this.type = MessageType.text,
    this.status = MessageStatus.sent,
    this.filePath,
  });

  bool get isSystem => type == MessageType.system;

  Map<String, dynamic> toMap() => {
        'id': id,
        'contactId': contactId,
        'fromId': fromId,
        'content': content,
        'timestamp': timestamp.toIso8601String(),
        'type': type.index,
        'status': status.index,
        'filePath': filePath,
      };

  Map<String, dynamic> toNetworkJson() => {
        'id': id,
        'fromId': fromId,
        'toId': contactId,
        'content': content,
        'timestamp': timestamp.toIso8601String(),
        'type': type.index,
      };

  factory Message.fromMap(Map<String, dynamic> m) => Message(
        id: m['id'] as String,
        contactId: m['contactId'] as String,
        fromId: m['fromId'] as String,
        content: m['content'] as String,
        timestamp: DateTime.parse(m['timestamp'] as String),
        type: MessageType.values[m['type'] as int? ?? 0],
        status: MessageStatus.values[m['status'] as int? ?? 1],
        filePath: m['filePath'] as String?,
      );

  factory Message.fromNetworkJson(Map<String, dynamic> m, String contactId) =>
      Message(
        id: m['id'] as String,
        contactId: contactId,
        fromId: m['fromId'] as String,
        content: m['content'] as String,
        timestamp: DateTime.now(),
        type: MessageType.values[m['type'] as int? ?? 0],
        status: MessageStatus.delivered,
      );

  // System message factory
  factory Message.system(String contactId, String text) => Message(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        contactId: contactId,
        fromId: 'system',
        content: text,
        timestamp: DateTime.now(),
        type: MessageType.system,
      );
}

// ─────────────────────────────────────────────────────────────
//  NETWORK PACKET  — wraps all socket messages
// ─────────────────────────────────────────────────────────────
enum PacketType {
  handshake,
  message,
  ack,
  ping,
  pong,
  presence,
  chatRequest,
  chatAccept,
  chatReject,
}

class NetworkPacket {
  final PacketType type;
  final Map<String, dynamic> payload;

  NetworkPacket({required this.type, required this.payload});

  String toJson() => jsonEncode({'type': type.index, 'payload': payload});

  factory NetworkPacket.fromJson(String raw) {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return NetworkPacket(
      type: PacketType.values[m['type'] as int],
      payload: m['payload'] as Map<String, dynamic>,
    );
  }
}
