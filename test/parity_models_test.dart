import 'package:flutter_test/flutter_test.dart';
import 'package:larktribe/models/models.dart';
import 'package:larktribe/services/api_service.dart';

void main() {
  group('API-backed models', () {
    test('wallet coupon parses a public offer', () {
      final coupon = WalletCoupon.fromAvailable({
        'code': 'WELCOME10',
        'percent_off': 10,
        'amount_off': null,
        'valid_until': '2027-01-01T00:00:00Z',
        'saved': true,
      });
      expect(coupon.code, 'WELCOME10');
      expect(coupon.percentOff, 10);
      expect(coupon.saved, isTrue);
    });

    test('support ticket preserves conversation replies', () {
      final ticket = SupportTicket.fromJson({
        'id': 8,
        'subject': 'Delivery update',
        'message': 'Please check my order.',
        'status': 'in_progress',
        'created_at': '2026-12-01T08:00:00Z',
        'replies': [
          {'id': 2, 'is_staff_reply': true, 'message': 'We are checking.'},
        ],
      });
      expect(ticket.status, 'in_progress');
      expect(ticket.replies, hasLength(1));
      expect(ticket.replies.first['message'], 'We are checking.');
    });

    test('user role is parsed for role-scoped workspaces', () {
      final profile = UserProfile.fromJson({
        'id': 1,
        'username': 'seller',
        'email': 'seller@example.com',
        'role': 'vendor',
      });
      expect(profile.role, 'vendor');
    });
  });

  group('checkout totals', () {
    test('member discount and delivery fee follow server rules', () {
      final totals = CartTotals.compute(4000, member: true);
      expect(totals.member, 200);
      expect(totals.shipping, 250);
      expect(totals.total, 4050);
    });

    test('free delivery applies only above the threshold', () {
      final atThreshold = CartTotals.compute(5000, member: false);
      final aboveThreshold = CartTotals.compute(5000.01, member: false);
      expect(atThreshold.shipping, 250);
      expect(aboveThreshold.shipping, 0);
    });
  });
}
