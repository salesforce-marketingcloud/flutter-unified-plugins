import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sfmc_core/sfmc_core.dart';
import 'package:sfmc_push/sfmc_push.dart';
import 'package:sfmc_iam/sfmc_iam.dart';
import 'package:sfmc_inbox/sfmc_inbox.dart';
import 'package:sfmc_marketingcloudsdk/sfmc_marketingcloudsdk.dart';
import 'package:sfmc_mobileappmessaging/sfmc_mobileappmessaging.dart';

import 'tabs/home_tab.dart';
import 'tabs/registration_tab.dart';
import 'tabs/inbox_tab.dart';
import 'tabs/debug_tab.dart';

void main() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  runApp(const SFMCExampleApp());
}

class SFMCExampleApp extends StatelessWidget {
  const SFMCExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SFMC Example',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF032D60)),
        useMaterial3: true,
      ),
      home: const AppShell(),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;
  bool _initializing = true;
  final List<String> _warnings = [];

  bool _coreReady = false;
  bool _pushReady = false;
  bool _iamReady = false;
  bool _inboxReady = false;
  bool _mcReady = false;
  bool _mamReady = false;

  bool _loggingEnabled = false;

  /// SharedPreferences key backing the Debug Logging toggle. The SDK resets its
  /// log level to off on every launch, so we persist the user's choice here and
  /// re-apply it in [_initAllSdks] once the modules are ready.
  static const _loggingPrefKey = 'debug_logging_enabled';

  final GlobalKey<InboxTabState> _inboxKey = GlobalKey<InboxTabState>();

  @override
  void initState() {
    super.initState();
    _initAllSdks();
  }

  Future<void> _initAllSdks() async {
    final results = await Future.wait([
      _initModule('Core', () => SFMCSdkModule.requestSdk()),
      _initModule('Push', () => PushModule.requestSdk()),
      _initModule('IAM', () => IamModule.requestSdk()),
      _initModule('Inbox', () => InboxModule.requestSdk()),
      _initModule('MarketingCloud', () => MarketingCloudSdk.requestSdk()),
      _initModule('MAM', () => MobileAppMessaging.requestSdk()),
    ]);

    setState(() {
      _coreReady = results[0];
      _pushReady = results[1];
      _iamReady = results[2];
      _inboxReady = results[3];
      _mcReady = results[4];
      _mamReady = results[5];
      _initializing = false;
    });

    await _restoreLogging();
  }

  /// Restores the persisted Debug Logging preference and re-applies it to the
  /// native SDK, which starts each launch with logging off. Failures here are
  /// non-fatal — logging simply stays off.
  Future<void> _restoreLogging() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_loggingPrefKey) ?? false;
    if (!enabled) return;

    await SFMCSdkModule.setLogging(LogLevel.debug);
    if (_mcReady) {
      await MarketingCloudSdk.enableLogging();
    }
    if (mounted) {
      setState(() => _loggingEnabled = true);
    }
  }

  Future<bool> _initModule(String name, Future<void> Function() init) async {
    try {
      await init();
      return true;
    } catch (e) {
      if (mounted) {
        setState(() => _warnings.add('$name: $e'));
      }
      return false;
    }
  }

  Future<void> _onLoggingChanged(bool enabled) async {
    setState(() => _loggingEnabled = enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_loggingPrefKey, enabled);
  }

  @override
  Widget build(BuildContext context) {
    if (_initializing) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                'Initializing SFMC SDK…',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_currentIndex]),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        actions: _buildAppBarActions(),
      ),
      body: Column(
        children: [
          if (_warnings.isNotEmpty)
            ..._warnings.map(
              (w) => Container(
                width: double.infinity,
                color: Colors.orange.shade100,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Text(w, style: TextStyle(color: Colors.orange.shade900)),
              ),
            ),
          Expanded(child: _buildBody()),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Identity'),
          NavigationDestination(icon: Icon(Icons.inbox), label: 'Inbox'),
          NavigationDestination(icon: Icon(Icons.bug_report), label: 'Debug'),
        ],
      ),
    );
  }

  List<Widget>? _buildAppBarActions() {
    if (_currentIndex != 2) return null;
    return [
      IconButton(
        icon: const Icon(Icons.refresh),
        onPressed: () => _inboxKey.currentState?.refresh(),
        tooltip: 'Refresh',
      ),
      IconButton(
        icon: const Icon(Icons.done_all),
        onPressed: () => _inboxKey.currentState?.markAllRead(),
        tooltip: 'Mark All Read',
      ),
      IconButton(
        icon: const Icon(Icons.delete_sweep),
        onPressed: () => _inboxKey.currentState?.deleteAll(),
        tooltip: 'Delete All',
      ),
    ];
  }

  static const _titles = ['SFMC SDK', 'Identity', 'Inbox', 'Debug'];

  Widget _buildBody() {
    switch (_currentIndex) {
      case 0:
        return HomeTab(
          coreReady: _coreReady,
          pushReady: _pushReady,
          iamReady: _iamReady,
          inboxReady: _inboxReady,
          mcReady: _mcReady,
          mamReady: _mamReady,
          loggingEnabled: _loggingEnabled,
          onLoggingChanged: _onLoggingChanged,
        );
      case 1:
        return RegistrationTab(coreReady: _coreReady, mcReady: _mcReady);
      case 2:
        return InboxTab(key: _inboxKey, inboxReady: _inboxReady);
      case 3:
        return DebugTab(coreReady: _coreReady);
      default:
        return const SizedBox.shrink();
    }
  }
}
