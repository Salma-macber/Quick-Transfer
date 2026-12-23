import 'package:flutter_test/flutter_test.dart';
import 'package:quick_transfer/main.dart';

void main() {
  test('quick link contains payload and amount', () {
    final a = BankAccount(
        holder: 'Jane', bank: 'NBE', accountNumber: 'EG1234567890');
    final link = a.quickLink(amount: 50);
    expect(link, startsWith(kLinkBase));
    expect(link, contains('amt=50.0'));
  });

  testWidgets('shows validation errors', (tester) async {
    await tester.pumpWidget(const QuickTransferApp());
    await tester.tap(find.text('Save account & generate quick link'));
    await tester.pump();
    expect(find.text('Required'), findsWidgets);
  });
}
