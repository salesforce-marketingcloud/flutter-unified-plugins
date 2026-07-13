import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sfmc_core/sfmc_core.dart';
import 'package:sfmc_push/sfmc_push.dart';
import 'package:sfmc_iam/sfmc_iam.dart';
import 'package:sfmc_marketingcloudsdk/sfmc_marketingcloudsdk.dart';
import 'package:sfmc_mobileappmessaging/sfmc_mobileappmessaging.dart';

class HomeTab extends StatefulWidget {
  final bool coreReady;
  final bool pushReady;
  final bool iamReady;
  final bool mcReady;
  final bool mamReady;
  final bool loggingEnabled;
  final ValueChanged<bool> onLoggingChanged;

  const HomeTab({
    super.key,
    required this.coreReady,
    required this.pushReady,
    required this.iamReady,
    required this.mcReady,
    required this.mamReady,
    required this.loggingEnabled,
    required this.onLoggingChanged,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String? _deviceId;
  String? _mamDeviceId;
  String? _pushToken;
  bool _pushEnabled = false;
  bool _mcAnalyticsEnabled = false;
  bool _mamAnalyticsEnabled = false;
  String? _iamLog;
  final _iamMessageIdController = TextEditingController();

  // Most recent in-app message lifecycle events (newest first), captured from
  // IamModule.inAppMessageEvents.
  final List<String> _iamEvents = [];
  StreamSubscription<InAppMessageEvent>? _iamEventSub;

  // When on, the app decides per message whether to display it (via
  // _shouldShowInAppMessage) instead of letting the SDK show it automatically.
  // On by default so the shouldShow decision rule is active from launch.
  bool _iamDecisionMode = true;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _listenForIamEvents();
    // Register the decision handler up front so the app owns the shouldShow
    // decision from the start (matching the default-on toggle).
    IamModule.setInAppMessageDecisionHandler(_shouldShowInAppMessage);
  }

  void _listenForIamEvents() {
    // Sample handler showing how a customer can react to every phase and read
    // any InAppMessage property that's useful for their business logic. The
    // per-phase branches are illustrative — trim to what your app needs.
    _iamEventSub = IamModule.inAppMessageEvents.listen((event) {
      final m = event.message;
      final title = m.title ?? '(untitled)';
      final buttons = m.buttons.map((b) => b.text ?? b.id ?? '').join(',');
      switch (event.type) {
        case InAppMessageEventType.shouldShow:
          _logIamEvent('shouldShow: "$title" (${m.id}) type=${m.type}');
          break;
        case InAppMessageEventType.didShow:
          _logIamEvent(
              'didShow: "$title" (${m.id}) buttons=[$buttons] media=${m.media?.url ?? '-'}');
          break;
        case InAppMessageEventType.didClose:
          // didClose also carries an action on the native side (e.g. button
          // tap vs. dismiss). It's not exposed here yet, but any custom
          // teardown, analytics, or navigation belongs in this branch.
          _logIamEvent('didClose: "$title" (${m.id})');
          break;
      }
    });
  }

  // Records a line in the IAM events list (newest first), capped at 10.
  void _logIamEvent(String line) {
    if (!mounted) return;
    setState(() {
      _iamEvents.insert(0, line);
      if (_iamEvents.length > 10) _iamEvents.removeLast();
    });
  }

  Future<void> _loadStatus() async {
    if (widget.pushReady) {
      final token = await PushModule.getPushToken();
      final enabled = await PushModule.isPushEnabled();
      setState(() {
        _pushToken = token;
        _pushEnabled = enabled;
      });
    }
    if (widget.mcReady) {
      final deviceId = await MarketingCloudSdk.getDeviceId();
      final analyticsOn = await MarketingCloudSdk.isAnalyticsEnabled();
      setState(() {
        _deviceId = deviceId;
        _mcAnalyticsEnabled = analyticsOn;
      });
    }
    if (widget.mamReady) {
      final mamDeviceId = await MobileAppMessaging.getDeviceId();
      final mamAnalytics = await MobileAppMessaging.isAnalyticsEnabled();
      setState(() {
        _mamDeviceId = mamDeviceId;
        _mamAnalyticsEnabled = mamAnalytics;
      });
    }
  }

  Future<bool> _ensureNotificationPermission() async {
    if (!Platform.isAndroid) return true;

    final status = await Permission.notification.status;
    if (status.isGranted) return true;

    final result = await Permission.notification.request();
    if (result.isGranted) return true;

    if (result.isPermanentlyDenied && mounted) {
      final shouldOpenSettings = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Notifications Blocked'),
          content: const Text(
            'Notifications are blocked. Enable them in system settings to receive push.',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Open Settings')),
          ],
        ),
      );
      if (shouldOpenSettings == true) {
        await openAppSettings();
      }
    }
    return false;
  }

  Future<void> _togglePush(bool value) async {
    if (value) {
      final granted = await _ensureNotificationPermission();
      if (!granted) {
        setState(() => _pushEnabled = false);
        return;
      }
      await PushModule.enablePush();
    } else {
      await PushModule.disablePush();
    }
    final enabled = await PushModule.isPushEnabled();
    setState(() => _pushEnabled = enabled);
  }

  Future<void> _toggleLogging() async {
    final newEnabled = !widget.loggingEnabled;
    final newLevel = newEnabled ? LogLevel.debug : LogLevel.none;
    await SFMCSdkModule.setLogging(newLevel);
    if (widget.mcReady) {
      if (newEnabled) {
        await MarketingCloudSdk.enableLogging();
      } else {
        await MarketingCloudSdk.disableLogging();
      }
    }
    widget.onLoggingChanged(newEnabled);
  }

  Future<void> _toggleMcAnalytics() async {
    if (_mcAnalyticsEnabled) {
      await MarketingCloudSdk.disableAnalytics();
    } else {
      await MarketingCloudSdk.enableAnalytics();
    }
    final enabled = await MarketingCloudSdk.isAnalyticsEnabled();
    setState(() => _mcAnalyticsEnabled = enabled);
  }

  Future<void> _toggleMamAnalytics() async {
    if (_mamAnalyticsEnabled) {
      await MobileAppMessaging.disableAnalytics();
    } else {
      await MobileAppMessaging.enableAnalytics();
    }
    final enabled = await MobileAppMessaging.isAnalyticsEnabled();
    setState(() => _mamAnalyticsEnabled = enabled);
  }

  Future<void> _showCustomEventDialog() async {
    final nameController = TextEditingController();
    final keyController = TextEditingController();
    final valueController = TextEditingController();
    final Map<String, String> attributes = {};
    bool sendImmediate = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Track Custom Event'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                      labelText: 'Event Name', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: keyController,
                  decoration: const InputDecoration(
                      labelText: 'Attribute Key', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: valueController,
                  decoration: const InputDecoration(
                      labelText: 'Attribute Value',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Add Attribute'),
                    onPressed: () {
                      final key = keyController.text.trim();
                      final value = valueController.text.trim();
                      if (key.isNotEmpty) {
                        setDialogState(() => attributes[key] = value);
                        keyController.clear();
                        valueController.clear();
                      }
                    },
                  ),
                ),
                if (attributes.isNotEmpty) ...[
                  const Divider(),
                  ...attributes.entries.map((e) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${e.key}: ${e.value}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () =>
                              setDialogState(() => attributes.remove(e.key)),
                        ),
                      )),
                ],
                SwitchListTile(
                  title: const Text('Send Immediate'),
                  value: sendImmediate,
                  onChanged: (v) => setDialogState(() => sendImmediate = v),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                final key = keyController.text.trim();
                if (key.isNotEmpty) {
                  attributes[key] = valueController.text.trim();
                }
                final event = CustomEvent(
                  name: name,
                  attributes: attributes.isNotEmpty ? attributes : null,
                );
                if (sendImmediate) {
                  await SFMCSdkModule.sendImmediate(event);
                } else {
                  await SFMCSdkModule.track(event);
                }
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(sendImmediate
                            ? 'Event sent immediately'
                            : 'Event tracked')),
                  );
                }
              },
              child: const Text('Send'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _flushEvents() async {
    await SFMCSdkModule.flush();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Events flushed')),
      );
    }
  }

  Future<void> _showInAppMessage() async {
    final id = _iamMessageIdController.text.trim();
    if (id.isEmpty) {
      setState(() => _iamLog = 'Enter a message ID first.');
      return;
    }
    await IamModule.showInAppMessage(id);
    setState(() => _iamLog = 'Showing in-app message: "$id"');
  }

  Future<void> _toggleDecisionMode(bool enabled) async {
    await IamModule.setInAppMessageDecisionHandler(
        enabled ? _shouldShowInAppMessage : null);
    setState(() => _iamDecisionMode = enabled);
  }

  // Message ids the app is willing to display. An empty set means "show
  // everything". Replace this with whatever the host app needs — this is just
  // a code-defined example of an allow-list.
  static const Set<String> _iamAllowedMessageIds = {};

  // Invoked by the SDK (via the bridge) for each message that wants to display.
  // This is the app's custom display rule: returning true shows the message,
  // false suppresses it. Here the rule consults the code-defined allow-list,
  // but it could be any business logic (feature flags, current screen, quiet
  // hours, A/B bucket, etc.).
  bool _shouldShowInAppMessage(InAppMessage message) {
    final id = message.id;
    final show = _iamAllowedMessageIds.isEmpty || _iamAllowedMessageIds.contains(id);
    final title = message.title ?? '(untitled)';
    _logIamEvent('decision: "$title" ($id) -> ${show ? "show" : "hide"}');
    return show;
  }

  void _copyToClipboard(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied')),
    );
  }

  @override
  void dispose() {
    _iamEventSub?.cancel();
    // Always clear the native decision handler to prevent memory leaks and
    // stale callbacks, regardless of the current toggle state. The handler was
    // registered in initState() unconditionally, so it must be cleared here.
    IamModule.setInAppMessageDecisionHandler(null);
    _iamMessageIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _section('Module Status', [
          _statusTile('Core', widget.coreReady),
          _statusTile('Push', widget.pushReady),
          _statusTile('IAM', widget.iamReady),
          _statusTile('MarketingCloud', widget.mcReady),
          _statusTile('MAM', widget.mamReady),
        ]),
        _section('Device Info', [
          _copyableTile('MC Device ID', _deviceId ?? 'Loading...'),
          _copyableTile('MAM Device ID', _mamDeviceId ?? 'N/A'),
          _copyableTile(
              'Push Token',
              _pushToken != null
                  ? '${_pushToken!.substring(0, _pushToken!.length > 16 ? 16 : _pushToken!.length)}…'
                  : 'Not available',
              fullValue: _pushToken),
        ]),
        _section('Push Notifications', [
          SwitchListTile(
            title: const Text('Push Enabled'),
            value: _pushEnabled,
            onChanged: widget.pushReady ? (v) => _togglePush(v) : null,
          ),
        ]),
        _section('Analytics', [
          SwitchListTile(
            title: const Text('MCE Analytics'),
            value: _mcAnalyticsEnabled,
            onChanged: widget.mcReady ? (_) => _toggleMcAnalytics() : null,
          ),
          SwitchListTile(
            title: const Text('MAM Analytics'),
            value: _mamAnalyticsEnabled,
            onChanged: widget.mamReady ? (_) => _toggleMamAnalytics() : null,
          ),
        ]),
        _section('Logging', [
          SwitchListTile(
            title: const Text('Debug Logging'),
            value: widget.loggingEnabled,
            onChanged: widget.coreReady ? (_) => _toggleLogging() : null,
          ),
        ]),
        _section('Events', [
          ListTile(
            title: const Text('Track Custom Event'),
            trailing: const Icon(Icons.add),
            onTap: widget.coreReady ? _showCustomEventDialog : null,
          ),
          ListTile(
            title: const Text('Flush Events'),
            trailing: const Icon(Icons.sync),
            onTap: widget.coreReady ? _flushEvents : null,
          ),
        ]),
        _section('In-App Messaging', [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _iamMessageIdController,
                    decoration: const InputDecoration(
                      labelText: 'Message ID',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: widget.iamReady ? _showInAppMessage : null,
                  child: const Text('Show'),
                ),
              ],
            ),
          ),
          SwitchListTile(
            title: const Text('App decides display'),
            subtitle: const Text(
              'Run a custom code rule per message instead of showing automatically.',
            ),
            value: _iamDecisionMode,
            onChanged: widget.iamReady ? _toggleDecisionMode : null,
          ),
          if (_iamLog != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                _iamLog!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.secondary,
                  fontSize: 13,
                ),
              ),
            ),
          const Divider(height: 1),
          ListTile(
            dense: true,
            title: const Text('Lifecycle Events'),
            subtitle: Text(
              _iamEvents.isEmpty
                  ? 'No events yet — shouldShow / didShow / didClose appear here.'
                  : _iamEvents.join('\n'),
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            ),
            trailing: _iamEvents.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    tooltip: 'Clear',
                    onPressed: () => setState(() => _iamEvents.clear()),
                  ),
          ),
        ]),
      ],
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
        Card(child: Column(children: children)),
      ],
    );
  }

  Widget _statusTile(String name, bool ready) {
    return ListTile(
      title: Text(name),
      trailing: Icon(
        ready ? Icons.check_circle : Icons.error,
        color: ready ? Colors.green : Colors.red,
      ),
    );
  }

  Widget _copyableTile(String label, String displayValue, {String? fullValue}) {
    final copyValue = fullValue ?? displayValue;
    final canCopy = copyValue.isNotEmpty &&
        !copyValue.startsWith('Loading') &&
        !copyValue.startsWith('N/A') &&
        !copyValue.startsWith('Not');
    return ListTile(
      title: Text(label),
      subtitle:
          Text(displayValue, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: canCopy ? () => _copyToClipboard(copyValue, label) : null,
      trailing: canCopy ? const Icon(Icons.copy, size: 18) : null,
    );
  }
}
