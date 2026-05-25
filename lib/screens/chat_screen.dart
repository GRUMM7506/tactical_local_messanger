import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../app_theme.dart';
import '../models.dart';
import '../services/database_service.dart';
import '../services/network_service.dart';
import '../services/profile_service.dart';
import '../widgets/military_widgets.dart';

class ChatScreen extends StatefulWidget {
  final Contact contact;
  final NetworkService netService;

  const ChatScreen({
    super.key,
    required this.contact,
    required this.netService,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _db = DatabaseService();
  final _profile = ProfileService();
  final _textCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  List<Message> _messages = [];
  StreamSubscription<NetworkEvent>? _sub;
  String _myId = '';
  bool _isConnected = false;
  bool _sending = false;
  bool _requestPending = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final p = await _profile.getProfile();
    _myId = p.id;

    _isConnected = widget.netService.isPeerConnected(widget.contact.id);

    await _loadMessages();

    _sub = widget.netService.events.listen((event) async {
      if (event is MessageReceived &&
          event.message.contactId == widget.contact.id) {
        _loadMessages();
      } else if (event is PeerConnected && event.peerId == widget.contact.id) {
        if (mounted) setState(() => _isConnected = true);
      } else if (event is ChatRequestAccepted &&
          event.peerId == widget.contact.id) {
        await _db.insertMessage(
            Message.system(widget.contact.id, '// CHAT REQUEST ACCEPTED'));
        if (mounted) {
          setState(() {
            _isConnected = true;
            _requestPending = false;
          });
          await _loadMessages();
        }
      } else if (event is ChatRequestRejected &&
          event.peerId == widget.contact.id) {
        await _db.insertMessage(
            Message.system(widget.contact.id, '// CHAT REQUEST DECLINED'));
        if (mounted) {
          setState(() {
            _isConnected = false;
            _requestPending = false;
          });
          await _loadMessages();
        }
      } else if (event is ChatRequestReceived &&
          event.contact.id == widget.contact.id) {
        _showIncomingChatRequest(event.contact);
      } else if (event is PeerDisconnected &&
          event.peerId == widget.contact.id) {
        if (mounted) setState(() => _isConnected = false);
      }
    });
  }

  Future<void> _loadMessages() async {
    final msgs = await _db.getMessages(widget.contact.id);
    if (!mounted) return;
    setState(() => _messages = msgs);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  void _scrollToBottom() {
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _sendMessage() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;
    if (!_isConnected) {
      _showSnack('Send a request and wait for confirmation first.');
      return;
    }
    _textCtrl.clear();

    final msg = Message(
      id: const Uuid().v4(),
      contactId: widget.contact.id,
      fromId: _myId,
      content: text,
      timestamp: DateTime.now(),
      status: MessageStatus.sending,
    );

    await _db.insertMessage(msg);
    await _loadMessages();

    setState(() => _sending = true);
    final ok = await widget.netService.sendMessage(widget.contact.id, msg);
    setState(() => _sending = false);

    if (!ok) {
      _showSnack('// TRANSMISSION FAILED - CHAT NOT CONNECTED');
    }
  }

  Future<void> _requestChat() async {
    if (_requestPending) return;
    setState(() => _requestPending = true);
    final ok = await widget.netService.requestChat(widget.contact);
    if (!ok) {
      if (mounted) setState(() => _requestPending = false);
      _showSnack('Could not send chat request. Check that the peer is online.');
      return;
    }

    await _db.insertMessage(
        Message.system(widget.contact.id, '// CHAT REQUEST SENT'));
    await _loadMessages();
  }

  Future<void> _showIncomingChatRequest(Contact contact) async {
    if (!mounted) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('CHAT REQUEST'),
        content: Text('${contact.callsign} wants to start this chat.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('DECLINE',
                style: GoogleFonts.vt323(
                    color: TacticalColors.textDim, fontSize: 16)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('ACCEPT',
                style: GoogleFonts.vt323(
                    color: TacticalColors.primary, fontSize: 16)),
          ),
        ],
      ),
    );

    if (accepted == true) {
      await widget.netService.acceptChatRequest(contact.id);
      await _db.insertMessage(
          Message.system(widget.contact.id, '// CHAT CONNECTED'));
      if (mounted) setState(() => _isConnected = true);
      await _loadMessages();
    } else if (accepted == false) {
      await widget.netService.rejectChatRequest(contact.id);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _sub?.cancel();
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  // в”Ђв”Ђ BUILD в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: TacticalColors.base,
        appBar: _buildAppBar(),
        body: GridBackground(
          child: ScanlineOverlay(
            child: Column(
              children: [
                _buildChannelInfo(),
                if (!_isConnected) _buildConnectPanel(),
                Expanded(child: _buildMessageList()),
                _buildInput(),
              ],
            ),
          ),
        ),
      );

  Widget _buildConnectPanel() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: TacticalColors.panel,
          border: Border(bottom: BorderSide(color: TacticalColors.faintGreen)),
        ),
        child: Row(
          children: [
            Icon(Icons.lock_outline,
                color: TacticalColors.amber.withValues(alpha: 0.9), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _requestPending
                    ? 'Request sent. Waiting for confirmation.'
                    : 'Send a request to start this chat.',
                style: GoogleFonts.shareTechMono(
                  color: TacticalColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
            TacticalButton(
              label: _requestPending ? 'WAITING' : 'REQUEST',
              icon: Icons.link,
              small: true,
              color: _requestPending
                  ? TacticalColors.textDim
                  : TacticalColors.amber,
              onPressed: _requestPending ? null : _requestChat,
            ),
          ],
        ),
      );

  PreferredSizeWidget _buildAppBar() => AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: TacticalColors.primary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.contact.callsign.toUpperCase(),
              style: GoogleFonts.vt323(
                color: TacticalColors.primary,
                fontSize: 20,
                letterSpacing: 2,
              ),
            ),
            StatusBadge(
              text: _isConnected ? 'LINK ACTIVE' : 'LINK DEAD',
              online: _isConnected,
            ),
          ],
        ),
        backgroundColor: TacticalColors.surface,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: TacticalColors.faintGreen),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined,
                color: TacticalColors.danger),
            onPressed: _confirmClear,
            tooltip: 'Clear chat',
          ),
        ],
      );

  Widget _buildChannelInfo() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        color: TacticalColors.surface.withValues(alpha: 0.6),
        child: Row(
          children: [
            Icon(Icons.security,
                size: 11, color: TacticalColors.primary.withValues(alpha: 0.6)),
            const SizedBox(width: 5),
            Text(
              'ENCRYPTION: AES-256-GCM | CHANNEL: P2P-DIRECT',
              style: GoogleFonts.shareTechMono(
                color: TacticalColors.textDim,
                fontSize: 9,
                letterSpacing: 1,
              ),
            ),
            const Spacer(),
            if (widget.contact.ipAddress != null)
              Text(
                widget.contact.ipAddress!,
                style: GoogleFonts.shareTechMono(
                  color: TacticalColors.textMuted,
                  fontSize: 9,
                ),
              ),
          ],
        ),
      );

  Widget _buildMessageList() => ListView.builder(
        controller: _scrollCtrl,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _messages.length,
        itemBuilder: (_, i) {
          final msg = _messages[i];
          if (msg.isSystem) return _SystemBubble(message: msg);
          final isMe = msg.fromId == _myId;
          return _MessageBubble(message: msg, isMe: isMe);
        },
      );

  Widget _buildInput() => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          color: TacticalColors.surface,
          border: Border(top: BorderSide(color: TacticalColors.faintGreen)),
        ),
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _textCtrl,
                  style: GoogleFonts.shareTechMono(
                    color: TacticalColors.primary,
                    fontSize: 14,
                  ),
                  cursorColor: TacticalColors.primary,
                  cursorWidth: 6,
                  enabled: _isConnected,
                  onSubmitted: (_) => _sendMessage(),
                  decoration: InputDecoration(
                    hintText: _isConnected
                        ? 'ENTER MESSAGE...'
                        : 'WAITING FOR CHAT CONFIRMATION...',
                    prefixText: '> ',
                    prefixStyle: GoogleFonts.shareTechMono(
                      color: TacticalColors.primary60,
                      fontSize: 14,
                    ),
                    filled: true,
                    fillColor: TacticalColors.base,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 11),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(0),
                      borderSide:
                          const BorderSide(color: TacticalColors.faintGreen),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(0),
                      borderSide:
                          const BorderSide(color: TacticalColors.faintGreen),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(0),
                      borderSide: const BorderSide(
                          color: TacticalColors.primary, width: 1.5),
                    ),
                    hintStyle: GoogleFonts.shareTechMono(
                      color: TacticalColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _isConnected ? _sendMessage : _requestChat,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: _isConnected
                        ? TacticalColors.primary.withValues(alpha: 0.15)
                        : TacticalColors.textMuted.withValues(alpha: 0.1),
                    border: Border.all(
                      color: _isConnected
                          ? TacticalColors.primary
                          : TacticalColors.textMuted,
                      width: 1,
                    ),
                  ),
                  child: _sending
                      ? const Center(
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              color: TacticalColors.primary,
                              strokeWidth: 1.5,
                            ),
                          ),
                        )
                      : Icon(_isConnected ? Icons.send : Icons.link,
                          color: TacticalColors.primary, size: 20),
                ),
              ),
            ],
          ),
        ),
      );

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('CLEAR CHANNEL?'),
        content: const Text('All messages will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('CANCEL',
                style: GoogleFonts.vt323(
                    color: TacticalColors.textDim, fontSize: 16)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('CONFIRM',
                style: GoogleFonts.vt323(
                    color: TacticalColors.danger, fontSize: 16)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _db.clearConversation(widget.contact.id);
      await _loadMessages();
    }
  }
}

// в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ
//  MESSAGE BUBBLE
// в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ
class _MessageBubble extends StatelessWidget {
  final Message message;
  final bool isMe;

  const _MessageBubble({required this.message, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final time = DateFormat('HH:mm:ss').format(message.timestamp);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: isMe
              ? TacticalColors.primary.withValues(alpha: 0.12)
              : TacticalColors.surface,
          border: Border(
            left: isMe
                ? BorderSide.none
                : const BorderSide(color: TacticalColors.primary, width: 2),
            right: isMe
                ? const BorderSide(color: TacticalColors.primary, width: 2)
                : BorderSide.none,
            top: const BorderSide(color: TacticalColors.faintGreen, width: 1),
            bottom:
                const BorderSide(color: TacticalColors.faintGreen, width: 1),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Column(
          crossAxisAlignment:
              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Text(
                message.fromId.substring(0, 8).toUpperCase(),
                style: GoogleFonts.shareTechMono(
                  color: TacticalColors.amber,
                  fontSize: 9,
                  letterSpacing: 1.5,
                ),
              ),
            Text(
              message.content,
              style: GoogleFonts.shareTechMono(
                color: TacticalColors.textPrimary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${time}Z',
                  style: GoogleFonts.shareTechMono(
                    color: TacticalColors.textMuted,
                    fontSize: 9,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  _StatusIcon(status: message.status),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusIcon extends StatelessWidget {
  final MessageStatus status;
  const _StatusIcon({required this.status});

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case MessageStatus.sending:
        return Icon(Icons.schedule, size: 10, color: TacticalColors.textMuted);
      case MessageStatus.sent:
        return Icon(Icons.check, size: 10, color: TacticalColors.textDim);
      case MessageStatus.delivered:
        return Icon(Icons.done_all, size: 10, color: TacticalColors.primary);
      case MessageStatus.read:
        return Icon(Icons.done_all, size: 10, color: TacticalColors.cyan);
    }
  }
}

class _SystemBubble extends StatelessWidget {
  final Message message;
  const _SystemBubble({required this.message});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: TacticalColors.amber.withValues(alpha: 0.08),
            border: Border.all(
                color: TacticalColors.amber.withValues(alpha: 0.3), width: 1),
          ),
          child: Text(
            message.content,
            style: GoogleFonts.shareTechMono(
              color: TacticalColors.amber,
              fontSize: 11,
              letterSpacing: 1,
            ),
          ),
        ),
      );
}
