import 'package:flutter/material.dart';

import '../../../app/laci_mark.dart';
import '../../../app/theme.dart';

/// Layar muat. Warna dan lambangnya sama dengan splash native supaya
/// peralihan dari peluncuran tidak berkedip.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: kInk,
      body: Center(child: LaciMark(size: 140, background: false)),
    );
  }
}
