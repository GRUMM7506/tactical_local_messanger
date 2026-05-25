import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../app_theme.dart';
import '../models.dart';
import '../services/database_service.dart';
import '../services/device_readiness_service.dart';
import '../services/network_service.dart';
import '../services/profile_service.dart';
import '../widgets/military_widgets.dart';
import 'chat_screen.dart';
import 'discovery_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _db = DatabaseService();
  final _net = NetworkService();
  final _profile = ProfileService();
  final _readinessService = DeviceReadinessService();

  List<Contact> _contacts = [];
  StreamSubscription<NetworkEvent>? _netSub;
  String _myCallsign = '';
  String _myIp = '';
  DeviceReadiness? _readiness;
  bool _booting = true;
  bool _startingNetwork = false;
  bool _networkStarted = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final p = await _profile.getProfile();
    setState(() => _myCallsign = p.callsign);

    _netSub = _net.events.listen((event) {
      if (event is PeerDiscovered ||
          event is PeerConnected ||
          event is PeerDisconnected) {
        _reload();
      } else if (event is ChatRequestReceived) {
        _showChatRequest(event.contact);
      }
    });

    await _refreshReadiness();
    if (_readiness?.readyForMesh == true) {
      await _startNetwork();
    }
    await _reload();
    if (mounted) setState(() => _booting = false);
  }

  Future<void> _refreshReadiness() async {
    final readiness = await _readinessService.getStatus();
    if (mounted) setState(() => _readiness = readiness);
  }

  Future<void> _prepareDevice() async {
    setState(() => _booting = true);
    final readiness = await _readinessService.requestPermissions();
    if (mounted) setState(() => _readiness = readiness);
    if (readiness.readyForMesh) {
      await _startNetwork();
    }
    if (mounted) setState(() => _booting = false);
  }

  Future<void> _startNetwork() async {
    if (_networkStarted || _startingNetwork) return;
    setState(() => _startingNetwork = true);
    try {
      await _net.startAll();
      if (mounted) {
        setState(() {
          _myIp = _net.localIp ?? '---';
          _networkStarted = _net.serverRunning;
        });
      }
    } catch (e) {
      debugPrint('[HOME] Network startup failed: $e');
      if (mounted) {
        setState(() {
          _myIp = _net.localIp ?? '---';
          _networkStarted = _net.serverRunning;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _startingNetwork = false);
      }
    }
  }

  Future<void> _reload() async {
    final contacts = await _db.getContacts();
    if (mounted) setState(() => _contacts = contacts);
  }

  @override
  void dispose() {
    _netSub?.cancel();
    _net.dispose();
    super.dispose();
  }

  // ── HEADER ──────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() => AppBar(
        backgroundColor: TacticalColors.surface,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: TacticalColors.faintGreen),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '[ TACTICAL MESSENGER ]',
              style: GoogleFonts.vt323(
                color: TacticalColors.primary,
                fontSize: 20,
                letterSpacing: 3,
              ),
            ),
            Row(
              children: [
                const _PeerCountWidget(),
                const SizedBox(width: 12),
                Text(
                  _myIp.isEmpty ? '' : 'IP:$_myIp',
                  style: GoogleFonts.shareTechMono(
                    color: TacticalColors.textDim,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ],
        ),
        titleSpacing: 16,
        actions: [
          IconButton(
            icon:
                const Icon(Icons.person_outline, color: TacticalColors.primary),
            onPressed: _goProfile,
            tooltip: 'Profile',
          ),
          IconButton(
            icon: const Icon(Icons.radar, color: TacticalColors.primary),
            onPressed: _goDiscovery,
            tooltip: 'Scan',
          ),
        ],
      );

  void _goProfile() {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => const ProfileScreen(isSetup: false)));
  }

  void _goDiscovery() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => DiscoveryScreen(netService: _net)));
    await _reload();
  }

  Future<void> _showChatRequest(Contact contact) async {
    if (!mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('CHAT REQUEST'),
        content: Text('${contact.callsign} wants to start a chat.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'DECLINE',
              style: GoogleFonts.vt323(
                color: TacticalColors.textDim,
                fontSize: 16,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'ACCEPT',
              style: GoogleFonts.vt323(
                color: TacticalColors.primary,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );

    if (accepted == true) {
      await _net.acceptChatRequest(contact.id);
      await _reload();
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(contact: contact, netService: _net),
        ),
      );
      await _reload();
    } else if (accepted == false) {
      await _net.rejectChatRequest(contact.id);
    }
  }

  // ── BODY ─────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: TacticalColors.base,
        appBar: _buildAppBar(),
        body: GridBackground(
          child: ScanlineOverlay(
            child: Column(
              children: [
                const ClassifiedBanner(),
                _buildStatusStrip(),
                if (_readiness?.readyForMesh != true) _buildReadinessPanel(),
                Expanded(
                  child: _booting
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: TacticalColors.primary,
                          ),
                        )
                      : _contacts.isEmpty
                          ? _buildEmptyState()
                          : _buildContactList(),
                ),
              ],
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _goDiscovery,
          backgroundColor: TacticalColors.faintGreen,
          child: const Icon(Icons.radar, color: TacticalColors.primary),
        ),
      );

  Widget _buildStatusStrip() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        color: TacticalColors.surface,
        child: Row(
          children: [
            StatusBadge(
              text: _startingNetwork
                  ? 'STARTING'
                  : (_networkStarted ? 'SERVER ACTIVE' : 'SERVER OFF'),
              online: _networkStarted,
            ),
            const SizedBox(width: 16),
            StatusBadge(
              text: _networkStarted ? 'MESH READY' : 'SETUP NEEDED',
              online: _networkStarted,
            ),
            const SizedBox(width: 16),
            Text(
              'OPERATOR: ${_myCallsign.toUpperCase()}',
              style: GoogleFonts.shareTechMono(
                color: TacticalColors.textDim,
                fontSize: 10,
                letterSpacing: 1.5,
              ),
            ),
            const Spacer(),
            Text(
              '${DateFormat('HH:mm:ss').format(DateTime.now())}Z',
              style: GoogleFonts.shareTechMono(
                color: TacticalColors.textMuted,
                fontSize: 10,
              ),
            ),
          ],
        ),
      );

  Widget _buildReadinessPanel() {
    final readiness = _readiness;
    final blocked = readiness?.blockingLabels.join(', ') ?? 'Проверка...';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: TacticalPanel(
        label: '// ПОДГОТОВКА СВЯЗИ',
        borderColor: TacticalColors.amber.withValues(alpha: 0.75),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Для поиска рядом нужны разрешения Android, Bluetooth, Wi-Fi и геолокация. Сейчас мешает: $blocked.',
              style: GoogleFonts.shareTechMono(
                color: TacticalColors.textSecondary,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TacticalButton(
                  label: 'РАЗРЕШИТЬ',
                  icon: Icons.verified_user_outlined,
                  small: true,
                  color: TacticalColors.amber,
                  onPressed: _prepareDevice,
                ),
                TacticalButton(
                  label: 'BLUETOOTH',
                  icon: Icons.bluetooth,
                  small: true,
                  onPressed: () async {
                    await _readinessService.openBluetoothSettings();
                    await _refreshReadiness();
                  },
                ),
                TacticalButton(
                  label: 'WI-FI',
                  icon: Icons.wifi,
                  small: true,
                  onPressed: () async {
                    await _readinessService.openWifiSettings();
                    await _refreshReadiness();
                  },
                ),
                TacticalButton(
                  label: 'LOCATION',
                  icon: Icons.location_on_outlined,
                  small: true,
                  onPressed: () async {
                    await _readinessService.openLocationSettings();
                    await _refreshReadiness();
                  },
                ),
                TacticalButton(
                  label: 'ОБНОВИТЬ',
                  icon: Icons.refresh,
                  small: true,
                  onPressed: () async {
                    await _refreshReadiness();
                    if (_readiness?.readyForMesh == true) {
                      await _startNetwork();
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() => Center(
        child: TacticalPanel(
          label: '// NO CONTACTS',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.radar,
                  color: TacticalColors.primary.withValues(alpha: 0.3),
                  size: 60),
              const SizedBox(height: 12),
              Text(
                'NO CONTACTS IN DATABASE.\nSCAN FOR NEARBY DEVICES.',
                textAlign: TextAlign.center,
                style: GoogleFonts.shareTechMono(
                  color: TacticalColors.textDim,
                  fontSize: 13,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 16),
              TacticalButton(
                label: '[ INITIATE SCAN ]',
                icon: Icons.search,
                onPressed: _goDiscovery,
              ),
            ],
          ),
        ),
      );

  Widget _buildContactList() => ListView.separated(
        padding: const EdgeInsets.only(top: 8, bottom: 80),
        itemCount: _contacts.length,
        separatorBuilder: (_, __) => Divider(
            height: 1, color: TacticalColors.faintGreen.withValues(alpha: 0.4)),
        itemBuilder: (_, i) => _ContactTile(
          contact: _contacts[i],
          db: _db,
          onTap: () async {
            if (!mounted) return;
            await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ChatScreen(contact: _contacts[i], netService: _net),
                ));
            await _reload();
          },
          onDelete: () async {
            await _db.deleteContact(_contacts[i].id);
            await _reload();
          },
        ),
      );
}

// ─────────────────────────────────────────────────────────────
//  CONTACT TILE
// ─────────────────────────────────────────────────────────────
class _ContactTile extends StatefulWidget {
  final Contact contact;
  final DatabaseService db;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _ContactTile({
    required this.contact,
    required this.db,
    required this.onTap,
    required this.onDelete,
  });

  @override
  State<_ContactTile> createState() => _ContactTileState();
}

class _ContactTileState extends State<_ContactTile> {
  Message? _last;

  @override
  void initState() {
    super.initState();
    widget.db.getLastMessage(widget.contact.id).then((m) {
      if (mounted) setState(() => _last = m);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.contact;
    return Dismissible(
      key: ValueKey(c.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: TacticalColors.danger.withValues(alpha: 0.2),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: Text(
          '[ PURGE ]',
          style: GoogleFonts.vt323(
              color: TacticalColors.danger, fontSize: 16, letterSpacing: 2),
        ),
      ),
      confirmDismiss: (_) async {
        return await showDialog<bool>(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('PURGE CONTACT?'),
                content: Text('Delete ${c.callsign} and all messages?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text('CANCEL',
                        style: GoogleFonts.vt323(
                            color: TacticalColors.textDim, fontSize: 16)),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text('PURGE',
                        style: GoogleFonts.vt323(
                            color: TacticalColors.danger, fontSize: 16)),
                  ),
                ],
              ),
            ) ??
            false;
      },
      onDismissed: (_) => widget.onDelete(),
      child: InkWell(
        onTap: widget.onTap,
        highlightColor: TacticalColors.primary.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // Avatar
              _avatar(c),
              const SizedBox(width: 12),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          c.callsign.toUpperCase(),
                          style: GoogleFonts.vt323(
                            color: TacticalColors.primary,
                            fontSize: 18,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(
                          text: c.isConnected ? 'ONLINE' : 'OFFLINE',
                          online: c.isConnected,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _last?.content ?? '--- NO MESSAGES ---',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.shareTechMono(
                        color: TacticalColors.textDim,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              // Timestamp
              if (_last != null)
                Text(
                  DateFormat('HH:mm').format(_last!.timestamp),
                  style: GoogleFonts.shareTechMono(
                    color: TacticalColors.textMuted,
                    fontSize: 10,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avatar(Contact c) {
    final letters = c.callsign.substring(0, 1).toUpperCase();
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: TacticalColors.faintGreen,
        border: Border.all(
          color:
              c.isConnected ? TacticalColors.primary : TacticalColors.textMuted,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        letters,
        style: GoogleFonts.vt323(
          color: TacticalColors.primary,
          fontSize: 22,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  PEER COUNT WIDGET
// ─────────────────────────────────────────────────────────────
class _PeerCountWidget extends StatelessWidget {
  const _PeerCountWidget();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi,
              size: 12, color: TacticalColors.primary.withValues(alpha: 0.6)),
          const SizedBox(width: 4),
          Text(
            'SRV:ACTIVE',
            style: GoogleFonts.shareTechMono(
              color: TacticalColors.textDim,
              fontSize: 10,
            ),
          ),
        ],
      );
}
