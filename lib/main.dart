import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KantinYukApp());
}

class KantinYukApp extends StatelessWidget {
  const KantinYukApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kantin Yuk',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFF6C244),
        useMaterial3: true,
      ),
      home: const KantinWebView(url: 'https://kantinyuk.infinityfreeapp.com'),
    );
  }
}

class KantinWebView extends StatefulWidget {
  final String url;
  const KantinWebView({super.key, required this.url});

  @override
  State<KantinWebView> createState() => _KantinWebViewState();
}

class _KantinWebViewState extends State<KantinWebView> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _hasError = false;

  Future<void> _openExternalUrl(String rawUrl) async {
    Uri? targetUri;

    if (rawUrl.startsWith('intent://')) {
      final fallbackMatch =
          RegExp(r'S\.browser_fallback_url=([^;]+)').firstMatch(rawUrl);
      if (fallbackMatch != null) {
        final decodedFallback = Uri.decodeComponent(fallbackMatch.group(1)!);
        targetUri = Uri.tryParse(decodedFallback);
      }

      if (targetUri == null) {
        final withoutIntentPrefix = rawUrl.replaceFirst('intent://', '');
        final hashIndex = withoutIntentPrefix.indexOf('#Intent');
        final cleanPath = hashIndex >= 0
            ? withoutIntentPrefix.substring(0, hashIndex)
            : withoutIntentPrefix;
        targetUri = Uri.tryParse('https://$cleanPath');
      }
    } else {
      targetUri = Uri.tryParse(rawUrl);
    }

    if (targetUri != null) {
      try {
        await launchUrl(targetUri, mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (NavigationRequest request) {
            final uri = Uri.tryParse(request.url);
            final scheme = uri?.scheme.toLowerCase() ?? '';

            if (scheme == 'http' || scheme == 'https') {
              return NavigationDecision.navigate;
            }

            _openExternalUrl(request.url);
            return NavigationDecision.prevent;
          },
          onProgress: (int progress) {
            if (!mounted) return;
            setState(() {
              _progress = progress;
              if (progress == 100) {
                _hasError = false;
              }
            });
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() => _hasError = false);
          },
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame ?? true) {
              if (!mounted) return;
              setState(() => _hasError = true);
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              if (!_hasError)
                WebViewWidget(controller: _controller)
              else
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.wifi_off_rounded, size: 56),
                        const SizedBox(height: 12),
                        const Text(
                          'Gagal memuat Kantin Yuk',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Periksa koneksi internet atau coba muat ulang halaman.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _hasError = false;
                              _progress = 0;
                            });
                            _controller.reload();
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (!_hasError && _progress > 0 && _progress < 100)
                Align(
                  alignment: Alignment.topCenter,
                  child: LinearProgressIndicator(
                    value: _progress / 100,
                    minHeight: 3,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
