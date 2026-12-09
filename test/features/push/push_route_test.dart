import 'package:flutter_test/flutter_test.dart';
import 'package:islah/features/push/push_notifications.dart';

void main() {
  test('one device opens its ticket', () {
    expect(pushRoute({'entityType': 'reception', 'entityId': 'r1', 'ticketIds': 't1'}), '/ticket/t1');
  });

  test('several devices open their order or bon', () {
    expect(pushRoute({'entityType': 'reception', 'entityId': 'r1', 'ticketIds': 't1,t2'}), '/reception/r1');
    expect(pushRoute({'entityType': 'shipment', 'entityId': 'B-1187', 'ticketIds': 't1,t2'}), '/shipment/B-1187');
  });

  test('anything else opens the journal', () {
    expect(pushRoute({'entityType': 'return', 'entityId': 'x', 'ticketIds': 't1,t2'}), '/journal');
    expect(pushRoute(const {}), '/journal');
  });
}
