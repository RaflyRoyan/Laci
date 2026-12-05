import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/documents_providers.dart';

/// Menampilkan foto terenkripsi; didekripsi di memori, tidak pernah ditulis polos.
class EncryptedImage extends ConsumerWidget {
  const EncryptedImage({
    super.key,
    required this.fileName,
    this.size,
    this.fit = BoxFit.cover,
  });

  final String fileName;
  final double? size;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(attachmentBytesProvider(fileName));
    return async.when(
      loading: () => SizedBox(
        width: size,
        height: size,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (_, _) => SizedBox(
        width: size,
        height: size,
        child: const Center(child: Icon(Icons.broken_image_outlined)),
      ),
      data: (bytes) => Image.memory(
        bytes,
        width: size,
        height: size,
        fit: fit,
        // Decode lebih kecil untuk thumbnail agar hemat memori.
        cacheWidth: size == null ? null : (size! * MediaQuery.devicePixelRatioOf(context)).round(),
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => SizedBox(
          width: size,
          height: size,
          child: const Center(child: Icon(Icons.broken_image_outlined)),
        ),
      ),
    );
  }
}

/// Layar penuh dengan zoom.
class PhotoViewerScreen extends StatelessWidget {
  const PhotoViewerScreen({super.key, required this.fileName});
  final String fileName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Foto dokumen'),
      ),
      body: InteractiveViewer(
        maxScale: 5,
        child: Center(child: EncryptedImage(fileName: fileName, fit: BoxFit.contain)),
      ),
    );
  }
}
