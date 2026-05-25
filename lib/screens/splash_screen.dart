import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../app_theme.dart';
import '../services/profile_service.dart';
import '../widgets/military_widgets.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  final List<String> _bootLog = [];
  bool _done = false;

  final _bootLines = [
    'TACTICAL MESSENGER OS v1.0.0',
    'COPYRIGHT (C) GHOST PROTOCOL SYSTEMS',
    '────────────────────────────────────',
    'BIOS INIT................... [OK]',
    'CRYPTO ENGINE LOAD.......... [OK]',
    'P2P STACK INIT.............. [OK]',
    'mDNS MODULE START........... [OK]',
    'WEBSOCKET SERVER BIND....... [OK]',
    'LOCAL STORAGE MOUNT......... [OK]',
    'ENCRYPTION KEYS GENERATE.... [OK]',
    '────────────────────────────────────',
    'SYSTEM READY.',
    'AWAITING OPERATOR CREDENTIALS...',
  ];

  @override
  void initState() {
    super.initState();
    _runBootSequence();
  }

  Future<void> _runBootSequence() async {
    for (final line in _bootLines) {
      await Future.delayed(
          Duration(milliseconds: 60 + (line.length * 4).clamp(0, 180)));
      if (!mounted) return;
      setState(() => _bootLog.add(line));
    }

    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    final hasProfile = await ProfileService().hasProfile();
    if (!mounted) return;

    setState(() => _done = true);

    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    if (hasProfile) {
      Navigator.of(context).pushReplacement(_fadeRoute(const HomeScreen()));
    } else {
      Navigator.of(context)
          .pushReplacement(_fadeRoute(const ProfileScreen(isSetup: true)));
    }
  }

  Route _fadeRoute(Widget page) => PageRouteBuilder(
        pageBuilder: (_, __, ___) => page,
        transitionDuration: const Duration(milliseconds: 600),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: TacticalColors.base,
        body: GridBackground(
          child: ScanlineOverlay(
            opacity: 0.06,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    // ASCII logo
                    Text(
                      '╔═══════════════════════════════╗\n'
                      '║  ████████╗ █████╗  ██████╗   ║\n'
                      '║  ╚══██╔══╝██╔══██╗██╔════╝   ║\n'
                      '║     ██║   ███████║██║         ║\n'
                      '║     ██║   ██╔══██║██║         ║\n'
                      '║     ██║   ██║  ██║╚██████╗    ║\n'
                      '║     ╚═╝   ╚═╝  ╚═╝ ╚═════╝   ║\n'
                      '║     TACTICAL MESSENGER v1.0   ║\n'
                      '╚═══════════════════════════════╝',
                      style: GoogleFonts.vt323(
                        color: TacticalColors.primary,
                        fontSize: 13,
                        height: 1.4,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 30),
                    Container(
                        height: 1,
                        color: TacticalColors.primary.withValues(alpha: 0.3)),
                    const SizedBox(height: 20),

                    // Boot log
                    Expanded(
                      child: ListView.builder(
                        itemCount: _bootLog.length,
                        itemBuilder: (_, i) {
                          final line = _bootLog[i];
                          Color color = TacticalColors.textSecondary;
                          if (line.contains('[OK]')) {
                            color = TacticalColors.primary;
                          }
                          if (line.contains('[ERR]')) {
                            color = TacticalColors.danger;
                          }
                          if (line.contains('[WARN]')) {
                            color = TacticalColors.amber;
                          }
                          if (line.contains('─') ||
                              line.contains('═') ||
                              line.contains('║')) {
                            color = TacticalColors.textDim;
                          }
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 1.5),
                            child: Text(
                              line,
                              style: GoogleFonts.shareTechMono(
                                color: color,
                                fontSize: 13,
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    if (_done) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            'READY',
                            style: GoogleFonts.vt323(
                              color: TacticalColors.primary,
                              fontSize: 20,
                              letterSpacing: 4,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const BlinkingCursor(),
                        ],
                      ),
                    ],

                    const SizedBox(height: 16),
                    Container(
                        height: 1,
                        color: TacticalColors.primary.withValues(alpha: 0.3)),
                    const SizedBox(height: 8),
                    const ClassifiedBanner(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
