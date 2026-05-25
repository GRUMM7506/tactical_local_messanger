import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../app_theme.dart';
import '../models.dart';
import '../services/profile_service.dart';
import '../widgets/military_widgets.dart';
import 'home_screen.dart';

class ProfileScreen extends StatefulWidget {
  final bool isSetup;
  const ProfileScreen({super.key, this.isSetup = false});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  final _svc = ProfileService();
  final _callsignCtrl = TextEditingController();
  final _statusCtrl = TextEditingController();

  String? _avatarPath;
  bool _loading = true;
  bool _saving = false;
  String _myId = '';

  late final AnimationController _glowCtrl;

  final _statusPresets = [
    'ONLINE',
    'IN THE FIELD',
    'RADIO SILENCE',
    'ON MISSION',
    'STANDBY',
    'COMPROMISED',
    'OFFLINE',
  ];

  @override
  void initState() {
    super.initState();
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _load();
  }

  @override
  void dispose() {
    _glowCtrl.dispose();
    _callsignCtrl.dispose();
    _statusCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await _svc.getProfile();
    setState(() {
      _myId = p.id;
      _callsignCtrl.text = p.callsign;
      _statusCtrl.text = p.status;
      _avatarPath = p.avatarPath;
      _loading = false;
    });
  }

  Future<void> _pickAvatar() async {
    final xf = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 80, maxWidth: 512);
    if (xf == null) return;
    final saved = await _svc.saveAvatarFile(File(xf.path));
    setState(() => _avatarPath = saved);
  }

  Future<void> _save() async {
    final cs = _callsignCtrl.text.trim();
    if (cs.isEmpty) {
      _snack('// CALLSIGN CANNOT BE EMPTY');
      return;
    }
    if (cs.length > 24) {
      _snack('// MAX 24 CHARACTERS');
      return;
    }
    setState(() => _saving = true);
    final p = Profile(
      id: _myId.isEmpty ? const Uuid().v4() : _myId,
      callsign: cs.toUpperCase(),
      status: _statusCtrl.text.trim().isEmpty
          ? 'ONLINE'
          : _statusCtrl.text.trim().toUpperCase(),
      avatarPath: _avatarPath,
    );
    await _svc.saveProfile(p);
    setState(() => _saving = false);
    if (!mounted) return;
    if (widget.isSetup) {
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        pageBuilder: (_, __, ___) => const HomeScreen(),
        transitionDuration: const Duration(milliseconds: 600),
        transitionsBuilder: (_, a, __, c) =>
            FadeTransition(opacity: a, child: c),
      ));
    } else {
      Navigator.pop(context);
      _snack('// PROFILE UPDATED');
    }
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: TacticalColors.base,
        appBar: _loading ? null : _appBar(),
        body: GridBackground(
            child: ScanlineOverlay(
          child: _loading
              ? const Center(
                  child:
                      CircularProgressIndicator(color: TacticalColors.primary))
              : _body(),
        )),
      );

  PreferredSizeWidget _appBar() => AppBar(
        backgroundColor: TacticalColors.surface,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: widget.isSetup
            ? null
            : IconButton(
                icon:
                    const Icon(Icons.arrow_back, color: TacticalColors.primary),
                onPressed: () => Navigator.pop(context),
              ),
        title: Text(
          widget.isSetup ? '[ OPERATOR REGISTRATION ]' : '[ EDIT PROFILE ]',
          style: GoogleFonts.vt323(
              color: TacticalColors.primary, fontSize: 20, letterSpacing: 3),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: TacticalColors.faintGreen),
        ),
      );

  Widget _body() => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.isSetup) ...[
              const ClassifiedBanner(),
              const SizedBox(height: 16),
              _setupNotice(),
              const SizedBox(height: 20),
            ] else
              const SizedBox(height: 8),
            _avatarSection(),
            const SizedBox(height: 20),
            _idPanel(),
            const SizedBox(height: 16),
            TacticalPanel(
              label: '// OPERATOR CALLSIGN',
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TerminalTextField(
                      controller: _callsignCtrl,
                      hint: 'GHOST_ALPHA',
                      label: 'CALLSIGN (MAX 24 CHARS)',
                    ),
                    const SizedBox(height: 4),
                    Text('IDENTIFIES YOU ON THE NETWORK',
                        style: GoogleFonts.shareTechMono(
                            color: TacticalColors.textMuted,
                            fontSize: 10,
                            letterSpacing: 1)),
                  ]),
            ),
            const SizedBox(height: 14),
            TacticalPanel(
              label: '// OPERATIONAL STATUS',
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TerminalTextField(
                      controller: _statusCtrl,
                      hint: 'ONLINE',
                      label: 'STATUS MESSAGE',
                    ),
                    const SizedBox(height: 8),
                    Text('QUICK SELECT:',
                        style: GoogleFonts.shareTechMono(
                            color: TacticalColors.textDim,
                            fontSize: 10,
                            letterSpacing: 1.5)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _statusPresets
                          .map((s) => _Chip(
                                label: s,
                                selected: _statusCtrl.text.toUpperCase() == s,
                                onTap: () =>
                                    setState(() => _statusCtrl.text = s),
                              ))
                          .toList(),
                    ),
                  ]),
            ),
            const SizedBox(height: 24),
            SizedBox(
                width: double.infinity,
                child: _saving
                    ? const Center(
                        child: CircularProgressIndicator(
                            color: TacticalColors.primary))
                    : TacticalButton(
                        label: widget.isSetup
                            ? '[ CONFIRM IDENTITY ]'
                            : '[ SAVE CHANGES ]',
                        icon: widget.isSetup
                            ? Icons.verified_user
                            : Icons.save_outlined,
                        onPressed: _save,
                      )),
            if (!widget.isSetup) ...[
              const SizedBox(height: 10),
              SizedBox(
                  width: double.infinity,
                  child: TacticalButton(
                    label: '[ RESET IDENTITY ]',
                    icon: Icons.delete_forever,
                    danger: true,
                    onPressed: _confirmReset,
                  )),
            ],
            const SizedBox(height: 20),
          ],
        ),
      );

  Widget _setupNotice() => TacticalPanel(
        label: '// SYSTEM NOTICE',
        borderColor: TacticalColors.amber,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.warning_amber_rounded,
                color: TacticalColors.amber, size: 14),
            const SizedBox(width: 6),
            Text('FIRST-TIME OPERATOR SETUP',
                style: GoogleFonts.vt323(
                    color: TacticalColors.amber,
                    fontSize: 16,
                    letterSpacing: 2)),
          ]),
          const SizedBox(height: 6),
          Text(
              'ASSIGN A CALLSIGN TO JOIN THE TACTICAL MESH NETWORK. '
              'THIS DEVICE IS BOTH SERVER AND CLIENT. NO INFRASTRUCTURE REQUIRED.',
              style: GoogleFonts.shareTechMono(
                  color: TacticalColors.textDim,
                  fontSize: 10,
                  height: 1.6,
                  letterSpacing: 0.5)),
        ]),
      );

  Widget _avatarSection() => Center(
          child: Column(children: [
        AnimatedBuilder(
          animation: _glowCtrl,
          builder: (_, __) {
            final glow = 0.3 + _glowCtrl.value * 0.5;
            return GestureDetector(
              onTap: _pickAvatar,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  color: TacticalColors.faintGreen,
                  border: Border.all(color: TacticalColors.primary, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color:
                          TacticalColors.primary.withValues(alpha: glow * 0.4),
                      blurRadius: 16,
                      spreadRadius: 2,
                    )
                  ],
                ),
                child: Stack(fit: StackFit.expand, children: [
                  _avatarPath != null
                      ? Image.file(File(_avatarPath!),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _placeholder())
                      : _placeholder(),
                  Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        color: TacticalColors.base.withValues(alpha: 0.75),
                        child: Text('CHANGE',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.vt323(
                                color: TacticalColors.primary,
                                fontSize: 12,
                                letterSpacing: 2)),
                      )),
                  // Corner markers
                  _cm(0, 0, true, true), _cm(0, null, true, false),
                  _cm(null, 0, false, true), _cm(null, null, false, false),
                ]),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Text('TAP TO CHANGE AVATAR',
            style: GoogleFonts.shareTechMono(
                color: TacticalColors.textDim,
                fontSize: 10,
                letterSpacing: 1.5)),
      ]));

  Widget _placeholder() =>
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.person_outline,
            color: TacticalColors.primary.withValues(alpha: 0.5), size: 40),
        Text(
            _callsignCtrl.text.isNotEmpty
                ? _callsignCtrl.text[0].toUpperCase()
                : '?',
            style:
                GoogleFonts.vt323(color: TacticalColors.primary, fontSize: 36)),
      ]);

  Widget _cm(double? t, double? b, bool top, bool left) => Positioned(
        top: t,
        bottom: b,
        left: left ? 0 : null,
        right: left ? null : 0,
        child: CustomPaint(
          size: const Size(10, 10),
          painter: _CornerPainter(top: top, left: left),
        ),
      );

  Widget _idPanel() => TacticalPanel(
        label: '// OPERATOR ID',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('NODE ID: ',
                style: GoogleFonts.shareTechMono(
                    color: TacticalColors.textDim,
                    fontSize: 11,
                    letterSpacing: 1)),
            Expanded(
                child: Text(
              _myId.isEmpty ? 'GENERATING...' : _myId,
              style: GoogleFonts.shareTechMono(
                  color: TacticalColors.primary, fontSize: 11),
              overflow: TextOverflow.ellipsis,
            )),
          ]),
          const SizedBox(height: 4),
          Text('UNIQUE NETWORK IDENTIFIER — IMMUTABLE',
              style: GoogleFonts.shareTechMono(
                  color: TacticalColors.textMuted,
                  fontSize: 9,
                  letterSpacing: 1)),
        ]),
      );

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
              title: const Text('RESET IDENTITY?'),
              content: const Text(
                  'This will erase your callsign. Message history is preserved.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text('ABORT',
                        style: GoogleFonts.vt323(
                            color: TacticalColors.textDim, fontSize: 16))),
                TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text('CONFIRM',
                        style: GoogleFonts.vt323(
                            color: TacticalColors.danger, fontSize: 16))),
              ],
            ));
    if (ok == true && mounted) {
      await _svc.clearProfile();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ProfileScreen(isSetup: true)),
        (_) => false,
      );
    }
  }
}

// ── Status preset chip ────────────────────────────────────────
class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: selected
                ? TacticalColors.primary.withValues(alpha: 0.2)
                : TacticalColors.base,
            border: Border.all(
                color: selected
                    ? TacticalColors.primary
                    : TacticalColors.faintGreen),
          ),
          child: Text(label,
              style: GoogleFonts.shareTechMono(
                  color: selected
                      ? TacticalColors.primary
                      : TacticalColors.textDim,
                  fontSize: 10,
                  letterSpacing: 0.8)),
        ),
      );
}

// ── Corner marker painter ─────────────────────────────────────
class _CornerPainter extends CustomPainter {
  final bool top, left;
  const _CornerPainter({required this.top, required this.left});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = TacticalColors.cyan
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final x = left ? 0.0 : size.width;
    final y = top ? 0.0 : size.height;
    final dx = left ? size.width : -size.width;
    final dy = top ? size.height : -size.height;
    canvas.drawLine(Offset(x, y), Offset(x + dx, y), p);
    canvas.drawLine(Offset(x, y), Offset(x, y + dy), p);
  }

  @override
  bool shouldRepaint(_CornerPainter o) => o.top != top || o.left != left;
}
