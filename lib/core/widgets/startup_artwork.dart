import 'package:flutter/material.dart';

/// The sole in-app startup poster, also loaded by web/index.html.
/// No timer or ad SDK: the user enters the app as soon as setup completes.
class StartupArtwork extends StatelessWidget {
  const StartupArtwork({super.key});

  static const asset = 'assets/StartLOQTA.jpeg';
  static const background = Color(0xFF0B0B0B);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: background,
        body: SizedBox.expand(
          child: Image.asset(
            asset,
            fit: BoxFit.contain,
            alignment: Alignment.center,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stackTrace) => const Center(
              child: Text('LOQTA', style: TextStyle(color: Colors.white)),
            ),
          ),
        ),
      );
}
