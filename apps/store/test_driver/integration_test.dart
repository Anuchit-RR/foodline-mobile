import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Saves the screenshots the integration test takes into build/screens/.
Future<void> main() => integrationDriver(
      onScreenshot: (name, bytes, [args]) async {
        File('build/screens/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes);
        return true;
      },
    );
