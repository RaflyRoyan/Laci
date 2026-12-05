import 'package:flutter/material.dart';

import 'laci_mark.dart';

/// Lambang Laci untuk layar kunci dan setup.
class LaciEmblem extends StatelessWidget {
  const LaciEmblem({super.key, this.size = 72});
  final double size;

  @override
  Widget build(BuildContext context) => LaciMark(size: size);
}
