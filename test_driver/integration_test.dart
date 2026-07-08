import 'package:integration_test/integration_test.dart';
import 'package:flutter_driver/flutter_driver.dart';

Future<void> main() async {
  enableFlutterDriverExtension();
  await integrationDriver();
}
