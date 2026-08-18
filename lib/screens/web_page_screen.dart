import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/app_text.dart';
import '../core/palette.dart';
import '../widgets/frost_panel.dart';
import '../widgets/game_button.dart';

/// In-app browser for the Privacy Policy and Support pages. These are the only
/// parts of the app that need a connection, so a friendly offline state is
/// shown instead of a raw WebView error.
class WebPageScreen extends StatefulWidget {
  const WebPageScreen({super.key, required this.title, required this.url});

  final String title;
  final String url;

  @override
  State<WebPageScreen> createState() => _WebPageScreenState();
}

class _WebPageScreenState extends State<WebPageScreen> {
  late final WebViewController _controller;
  double _progress = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      // The privacy/support pages use dark text on a light layout, so a white
      // background is needed for the copy to be readable.
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p / 100);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _progress = 1);
          },
          onWebResourceError: (error) {
            if (!mounted) return;
            if (error.isForMainFrame ?? true) {
              setState(() => _failed = true);
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  void _retry() {
    setState(() {
      _failed = false;
      _progress = 0;
    });
    _controller.loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.abyss,
      body: FrostScaffold(
        title: widget.title,
        actions: [
          RoundIconButton(
            icon: Icons.refresh_rounded,
            size: 40,
            onPressed: _retry,
          ),
        ],
        child: Stack(
          children: [
            if (!_failed)
              Positioned.fill(child: WebViewWidget(controller: _controller)),
            if (_failed) Positioned.fill(child: _Offline(onRetry: _retry)),
            if (_progress < 1 && !_failed)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 3,
                  backgroundColor: Palette.panel,
                  valueColor: const AlwaysStoppedAnimation(Palette.cyan),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Offline extends StatelessWidget {
  const _Offline({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: FrostPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 54, color: Palette.ice),
              const SizedBox(height: 14),
              Text('Page unavailable', style: AppText.title(18)),
              const SizedBox(height: 8),
              Text(
                'This page needs an internet connection.\n'
                'The game itself plays perfectly offline.',
                textAlign: TextAlign.center,
                style: AppText.copy(12.5),
              ),
              const SizedBox(height: 18),
              GameButton(
                label: 'TRY AGAIN',
                icon: Icons.refresh_rounded,
                width: 190,
                height: 48,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
