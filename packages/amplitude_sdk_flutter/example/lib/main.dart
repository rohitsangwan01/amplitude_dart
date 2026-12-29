import 'package:amplitude_sdk_flutter/amplitude_sdk_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// Pass your key with `--dart-define=AMPLITUDE_API_KEY=...`.
const String apiKey = String.fromEnvironment(
  'AMPLITUDE_API_KEY',
  defaultValue: 'YOUR_API_KEY',
);

late final Amplitude amplitude;

void main() {
  amplitude = Amplitude(
    Configuration(
      apiKey: apiKey,
      autocapture: AutocaptureOption.all,
      flushIntervalMillis: 10000,
      loggerProvider: FlutterLoggerProvider(logMode: LogMode.debug),
    ),
  );
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Amplitude Dart',
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      navigatorObservers: [AmplitudeNavigatorObserver(amplitude)],
      initialRoute: '/',
      routes: {
        '/': (_) => const HomePage(),
        '/details': (_) => const DetailsPage(),
      },
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _userId = TextEditingController();
  final List<String> _log = [];

  void _record(String message) => setState(() => _log.insert(0, message));

  @override
  Widget build(BuildContext context) {
    final buttons = <(String, VoidCallback)>[
      (
        'Track event',
        () {
          amplitude.track(
            'Button Clicked',
            eventProperties: {'source': 'example'},
          );
          _record('track: Button Clicked');
        },
      ),
      (
        'Identify',
        () {
          amplitude.identify(
            Identify()
              ..set('plan', 'pro')
              ..add('clicks', 1),
          );
          _record(r'identify: $set plan, $add clicks');
        },
      ),
      (
        'Revenue',
        () {
          amplitude.revenue(
            Revenue()
              ..productId = 'sku_1'
              ..price = 3.99
              ..quantity = 2,
          );
          _record('revenue: sku_1 x2');
        },
      ),
      (
        'Group',
        () {
          amplitude.setGroup('company', 'Acme');
          _record('setGroup: company=Acme');
        },
      ),
      (
        'Flush',
        () async {
          await amplitude.flush();
          _record('flushed');
        },
      ),
      (
        'Reset',
        () {
          amplitude.reset();
          _record('reset, device id: ${amplitude.getDeviceId()}');
        },
      ),
      ('Open details', () => Navigator.of(context).pushNamed('/details')),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Amplitude Dart example')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _userId,
                  decoration: const InputDecoration(labelText: 'User id'),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  amplitude.setUserId(
                    _userId.text.isEmpty ? null : _userId.text,
                  );
                  _record('setUserId: ${amplitude.getUserId()}');
                },
                child: const Text('Set'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, action) in buttons)
                OutlinedButton(onPressed: action, child: Text(label)),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Session: ${amplitude.sessionId}   Device: ${amplitude.getDeviceId()}',
          ),
          const Divider(),
          for (final line in _log) Text(line),
        ],
      ),
    );
  }
}

class DetailsPage extends StatelessWidget {
  const DetailsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Details')),
      body: const Center(child: Text('Navigating here tracked a screen view.')),
    );
  }
}
