import 'package:bank_sms_analytics/services/sms_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  test('SyncState transitions correctly on permission grant', () {
    expect(
      permissionResultToState(PermissionStatus.granted),
      SyncState.success,
    );
    expect(
      permissionResultToState(PermissionStatus.denied),
      SyncState.permissionDenied,
    );
  });

  test('SyncState transitions to permanently denied on double denial', () {
    expect(
      permissionResultToState(PermissionStatus.permanentlyDenied),
      SyncState.permissionPermanentlyDenied,
    );
  });
}
