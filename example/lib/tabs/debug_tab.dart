import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart' show Share;
import 'package:sfmc_core/sfmc_core.dart';

class DebugTab extends StatefulWidget {
  final bool coreReady;

  const DebugTab({super.key, required this.coreReady});

  @override
  State<DebugTab> createState() => _DebugTabState();
}

class _DebugTabState extends State<DebugTab> {
  String? _sdkState;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.coreReady) _loadSdkState();
  }

  Future<void> _loadSdkState() async {
    if (!widget.coreReady) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final state = await SFMCSdkModule.getSdkState();
      // getSdkState() returns a Map on most platforms, but iOS may return the raw
      // JSON string when the native SDK emits non-strict JSON. Handle both.
      String formatted;
      if (state is String) {
        formatted = state;
      } else {
        try {
          formatted = const JsonEncoder.withIndent('  ').convert(state);
        } catch (_) {
          formatted = state?.toString() ?? 'null';
        }
      }
      setState(() {
        _sdkState = formatted;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
        _loading = false;
      });
    }
  }

  void _copyToClipboard() {
    if (_sdkState == null) return;
    Clipboard.setData(ClipboardData(text: _sdkState!));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('SDK state copied to clipboard')),
    );
  }

  void _shareState() {
    if (_sdkState == null) return;
    Share.share(_sdkState!);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.coreReady) {
      return const Center(child: Text('Core SDK not initialized'));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              FilledButton.icon(
                onPressed: _loading ? null : _loadSdkState,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.copy),
                onPressed: _sdkState != null ? _copyToClipboard : null,
                tooltip: 'Copy to clipboard',
              ),
              IconButton(
                icon: const Icon(Icons.share),
                onPressed: _sdkState != null ? _shareState : null,
                tooltip: 'Share',
              ),
            ],
          ),
        ),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(_error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        if (_sdkState != null)
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SelectableText(
                _sdkState!,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                ),
              ),
            ),
          )
        else if (!_loading)
          Expanded(
            child: Center(
              child: Text(
                'Tap Refresh to load SDK state',
                style: TextStyle(color: Theme.of(context).colorScheme.outline),
              ),
            ),
          ),
      ],
    );
  }
}
