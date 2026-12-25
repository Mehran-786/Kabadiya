import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../services/wallet_service.dart';
import '../theme/app_theme.dart';
import 'state_views.dart';

// A payment screenshot from the private bucket. Tap it to open it full screen and zoom.
class ProofImage extends StatefulWidget {
  final String path;
  const ProofImage(this.path, {super.key});

  @override
  State<ProofImage> createState() => _ProofImageState();
}

class _ProofImageState extends State<ProofImage> {
  late Future<String> _future;

  @override
  void initState() {
    super.initState();
    _future = WalletService.proofUrl(widget.path);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Text('Could not load the screenshot: ${errorText(snap.error!)}', style: TextStyle(color: AppColors.red)),
          );
        }
        if (!snap.hasData) return const SizedBox(height: 160, child: LoadingView());
        final url = snap.data!;
        return GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProofViewerScreen(url: url))),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              url,
              height: 220,
              width: double.infinity,
              fit: BoxFit.cover,
              loadingBuilder: (c, child, progress) => progress == null ? child : const SizedBox(height: 220, child: LoadingView()),
              errorBuilder: (c, e, s) => const SizedBox(height: 120, child: Center(child: Text('Screenshot cannot be shown'))),
            ),
          ),
        );
      },
    );
  }
}

class ProofViewerScreen extends StatelessWidget {
  final String url;
  const ProofViewerScreen({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('Payment screenshot')),
      body: Center(
        child: InteractiveViewer(
          maxScale: 5,
          child: Image.network(url, fit: BoxFit.contain, errorBuilder: (c, e, s) => const Text('Screenshot cannot be shown', style: TextStyle(color: Colors.white))),
        ),
      ),
    );
  }
}
