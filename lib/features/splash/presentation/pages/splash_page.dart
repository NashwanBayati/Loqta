import 'dart:convert';

import 'package:flutter/material.dart';

import 'splash_image_data.dart';

/// LOQTA splash: chosen Iraq image with a real loading indicator below it.
class SplashPage extends StatefulWidget {
  const SplashPage({Key? key}) : super(key: key);

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) Navigator.pushReplacementNamed(context, '/onboarding');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4FAFF),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Image.memory(
                base64Decode(loqtaSplashImageBase64),
                width: double.infinity,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
            const SizedBox(height: 18),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 48),
              child: LinearProgressIndicator(
                minHeight: 7,
                color: Color(0xFFF97316),
                backgroundColor: Color(0xFFD7EEF7),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'جاري التحميل ...',
              style: TextStyle(
                color: Color(0xFF0B4F7A),
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}
