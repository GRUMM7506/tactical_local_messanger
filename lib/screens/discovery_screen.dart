import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../app_theme.dart';
import '../models.dart';
import '../services/database_service.dart';
import '../services/device_readiness_service.dart';
import '../services/network_service.dart';
// import '../services/profile_service.dart';
import '../widgets/military_widgets.dart';

class DiscoveryScreen extends StatefulWidget {
  final NetworkService netService;
  const DiscoveryScreen({super.key, required this.netService});

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen>
    with TickerProviderStateMixin {
  final _db = DatabaseService();
  final _readinessService = DeviceReadinessService();

  List<Contact> _discovered = [];
  StreamSubscription<NetworkEvent>? _sub;

  bool _scanning = false;
  bool _checkingDevice = true;
  DeviceReadiness? _readiness;
  late final AnimationController _scanAnim;

  // Status log
  final List<String> _log = [];

  @override
  void initState() {
    super.initState();
    _scanAnim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    _init();
  }

  Future<void> _init() async {
    await _refreshReadiness();
    await _loadExisting();
    _sub = widget.netService.events.listen((event) {
      if (event is PeerDiscovered) {
        final already = _discovered.any((c) => c.id == event.contact.id);
        if (!already) {
          setState(() {
            _discovered.add(event.contact);
            _addLog(
                'CONTACT DETECTED: ${event.contact.callsign.toUpperCase()} [${event.contact.ipAddress ?? '???'}]');
          });
        }
      } else if (event is PeerConnected) {
        setState(() => _addLog(
            'LINK ESTABLISHED: ${event.peerId.substring(0, 8).toUpperCase()}'));
      } else if (event is ChatRequestReceived) {
        _showChatRequest(event.contact);
      }
    });
  }

  Future<void> _refreshReadiness() async {
    final readiness = await _readinessService.getStatus();
    if (mounted) {
      setState(() {
        _readiness = readiness;
        _checkingDevice = false;
      });
    }
  }

  Future<void> _loadExisting() async {
    final contacts = await _db.getContacts();
    setState(() => _discovered = contacts);
  }

  void _addLog(String line) {
    final ts = DateFormat('HH:mm:ss').format(DateTime.now());
    _log.insert(0, '[$ts] $line');
    if (_log.length > 20) _log.removeLast();
  }

  Future<void> _startScan() async {
    setState(() => _checkingDevice = true);
    var readiness = await _readinessService.requestPermissions();
    if (mounted) {
      setState(() {
        _readiness = readiness;
        _checkingDevice = false;
      });
    }

    if (!readiness.readyForMesh) {
      setState(() {
        _addLog('SCAN BLOCKED: ${readiness.blockingLabels.join(', ')}');
      });
      _showSnack(
          'Enable Bluetooth, Wi-Fi, location, and discovery permissions');
      return;
    }

    setState(() {
      _scanning = true;
      _log.clear();
      _addLog('SCAN STARTED');
      _addLog('LOCAL NETWORK: mDNS _tactical._tcp');
      _addLog('NEARBY: BLUETOOTH / WIFI DIRECT');
    });
    _scanAnim.repeat();

    await widget.netService.startDiscovery();

    // Auto-stop after 15 seconds
    await Future.delayed(const Duration(seconds: 15));
    _stopScan();
  }

  void _stopScan() {
    widget.netService.stopDiscovery();
    if (mounted) {
      setState(() {
        _scanning = false;
        _addLog('SCAN COMPLETE. ${_discovered.length} CONTACTS IN DATABASE.');
      });
    }
    _scanAnim.stop();
  }

  Future<void> _connect(Contact contact) async {
    setState(() =>
        _addLog('REQUESTING CHAT WITH ${contact.callsign.toUpperCase()}...'));

    final ok = await widget.netService.requestChat(contact);
    if (mounted) {
      if (ok) {
        setState(() {
          _addLog('// CHAT REQUEST SENT TO ${contact.callsign.toUpperCase()}');
          final i = _discovered.indexWhere((c) => c.id == contact.id);
          if (i >= 0) _discovered[i].isConnected = true;
        });
      } else {
        setState(() => _addLog('// REQUEST FAILED - TARGET UNREACHABLE'));
        _showSnack('FAILED TO REQUEST CHAT WITH ${contact.callsign}');
      }
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _showChatRequest(Contact contact) async {
    if (!mounted) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('CHAT REQUEST'),
        content: Text('${contact.callsign} wants to start a chat.'),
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
      setState(() => _addLog('// CHAT ACCEPTED: ${contact.callsign}'));
    } else if (accepted == false) {
      await widget.netService.rejectChatRequest(contact.id);
      setState(() => _addLog('// CHAT DECLINED: ${contact.callsign}'));
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _scanAnim.dispose();
    if (_scanning) widget.netService.stopDiscovery();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: TacticalColors.base,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: TacticalColors.primary),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            '[ PROXIMITY SCAN ]',
            style: GoogleFonts.vt323(
              color: TacticalColors.primary,
              fontSize: 20,
              letterSpacing: 3,
            ),
          ),
          backgroundColor: TacticalColors.surface,
          elevation: 0,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: TacticalColors.faintGreen),
          ),
        ),
        body: GridBackground(
          child: ScanlineOverlay(
            child: Column(
              children: [
                const ClassifiedBanner(),
                Expanded(child: _buildMainContent()),
                _buildLog(),
              ],
            ),
          ),
        ),
      );

  Widget _buildMainContent() => LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 720;
          if (narrow) {
            return ListView(
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                _buildRadarPane(compact: true),
                Divider(height: 1, color: TacticalColors.faintGreen),
                SizedBox(height: 360, child: _buildContactPane()),
              ],
            );
          }

          return Row(
            children: [
              Expanded(flex: 5, child: _buildRadarPane()),
              Container(width: 1, color: TacticalColors.faintGreen),
              Expanded(flex: 5, child: _buildContactPane()),
            ],
          );
        },
      );

  Widget _buildRadarPane({bool compact = false}) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            Text(
              '// PEER DISCOVERY',
              style: GoogleFonts.vt323(
                color: TacticalColors.textDim,
                fontSize: 14,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 16),

            if (!compact) ...[
              RadarWidget(
                detectedCallsigns: _discovered.map((c) => c.callsign).toList(),
              ),
              const SizedBox(height: 20),
            ],

            _buildReadinessPanel(),
            const SizedBox(height: 12),

            TacticalPanel(
              label: '// CHANNELS',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _infoRow('Local network', 'Wi-Fi / mDNS / port 8765'),
                  _infoRow('Nearby', 'Bluetooth + Nearby Connections'),
                  _infoRow('Found', '${_discovered.length}'),
                  _infoRow('State', _scanning ? 'Scanning' : 'Idle'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Scan button
            SizedBox(
              width: double.infinity,
              child: TacticalButton(
                label: _checkingDevice
                    ? 'CHECKING...'
                    : (_scanning ? 'STOP SCAN' : 'START SCAN'),
                icon: _scanning ? Icons.stop : Icons.radar,
                danger: _scanning,
                onPressed: _checkingDevice
                    ? null
                    : (_scanning ? _stopScan : _startScan),
              ),
            ),
          ],
        ),
      );

  Widget _buildReadinessPanel() {
    final readiness = _readiness;
    return TacticalPanel(
      label: '// DEVICE READINESS',
      borderColor: readiness?.readyForMesh == true
          ? TacticalColors.faintGreen
          : TacticalColors.amber.withValues(alpha: 0.75),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _statusLine(
            Icons.verified_user_outlined,
            'Android permissions',
            readiness?.permissionsGranted == true,
          ),
          _statusLine(
            Icons.bluetooth,
            'Bluetooth',
            readiness?.bluetoothEnabled == true,
            onTap: () async {
              await _readinessService.openBluetoothSettings();
              await _refreshReadiness();
            },
          ),
          _statusLine(
            Icons.wifi,
            'Wi-Fi',
            readiness?.wifiEnabled == true,
            onTap: () async {
              await _readinessService.openWifiSettings();
              await _refreshReadiness();
            },
          ),
          _statusLine(
            Icons.location_on_outlined,
            'Location',
            readiness?.locationEnabled == true,
            onTap: () async {
              await _readinessService.openLocationSettings();
              await _refreshReadiness();
            },
          ),
        ],
      ),
    );
  }

  Widget _statusLine(
    IconData icon,
    String label,
    bool ok, {
    VoidCallback? onTap,
  }) =>
      InkWell(
        onTap: ok ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Icon(
                ok ? Icons.check_circle : icon,
                size: 16,
                color: ok ? TacticalColors.primary : TacticalColors.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.shareTechMono(
                    color: ok
                        ? TacticalColors.textSecondary
                        : TacticalColors.amber,
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                ok ? 'OK' : 'NEEDED',
                style: GoogleFonts.shareTechMono(
                  color: ok ? TacticalColors.primary : TacticalColors.amber,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Text(
              '$label: ',
              style: GoogleFonts.shareTechMono(
                color: TacticalColors.textDim,
                fontSize: 11,
                letterSpacing: 1,
              ),
            ),
            Text(
              value,
              style: GoogleFonts.shareTechMono(
                color: TacticalColors.primary,
                fontSize: 11,
              ),
            ),
          ],
        ),
      );

  Widget _buildContactPane() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Text(
              '// PEERS (${_discovered.length})',
              style: GoogleFonts.vt323(
                color: TacticalColors.textDim,
                fontSize: 14,
                letterSpacing: 2,
              ),
            ),
          ),
          Expanded(
            child: _discovered.isEmpty
                ? Center(
                    child: Text(
                      'No peers yet\npress "Start scan"',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.shareTechMono(
                        color: TacticalColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    itemCount: _discovered.length,
                    separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color:
                            TacticalColors.faintGreen.withValues(alpha: 0.5)),
                    itemBuilder: (_, i) => _buildContactRow(_discovered[i]),
                  ),
          ),
        ],
      );

  Widget _buildContactRow(Contact c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              color: TacticalColors.faintGreen,
              alignment: Alignment.center,
              child: Text(
                c.callsign.substring(0, 1).toUpperCase(),
                style: GoogleFonts.vt323(
                    color: TacticalColors.primary, fontSize: 20),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.callsign.toUpperCase(),
                    style: GoogleFonts.shareTechMono(
                      color: TacticalColors.primary,
                      fontSize: 12,
                      letterSpacing: 1,
                    ),
                  ),
                  Text(
                    c.ipAddress ??
                        (c.status == 'NEARBY' ? 'Nearby' : 'IP unknown'),
                    style: GoogleFonts.shareTechMono(
                      color: TacticalColors.textDim,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
            TacticalButton(
              label: c.isConnected ? 'ONLINE' : 'CHAT',
              small: true,
              onPressed: c.isConnected ? null : () => _connect(c),
              color: c.isConnected
                  ? TacticalColors.textDim
                  : TacticalColors.primary,
            ),
          ],
        ),
      );

  Widget _buildLog() => Container(
        height: 110,
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: TacticalColors.base,
          border: Border(top: BorderSide(color: TacticalColors.faintGreen)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '[ SCAN LOG ]',
              style: GoogleFonts.vt323(
                color: TacticalColors.textDim,
                fontSize: 12,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: ListView.builder(
                reverse: true,
                itemCount: _log.length,
                itemBuilder: (_, i) => Text(
                  _log[i],
                  style: GoogleFonts.shareTechMono(
                    color: i == 0
                        ? TacticalColors.primary
                        : TacticalColors.textDim,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}
