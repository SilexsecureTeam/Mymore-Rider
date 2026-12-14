import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mymore_rider/support/support_repository.dart';

void main() {
  test(
    'ticket create, read and reply use the documented scoped endpoints',
    () async {
      final calls = <String>[];
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            calls.add('${r.method} ${r.path}');
            if (r.method == 'POST' && r.path.endsWith('/tickets')) {
              expect(r.data['booking_id'], '42');
              expect(r.data['message'], 'Help with delivery');
            }
            if (r.path.endsWith('/reply')) {
              expect(r.data, {'message': 'Follow up'});
            }
            h.resolve(
              Response(
                requestOptions: r,
                data: {
                  'data': {
                    'ticket': {
                      'id': 7,
                      'subject': 'Delivery',
                      'status': 'Open',
                      'messages': [
                        {'message': 'Support reply', 'sender_type': 'admin'},
                      ],
                    },
                  },
                },
              ),
            );
          },
        ),
      );
      final repo = SupportRepository(dio, 'rider');
      expect(
        (await repo.create(
          'Delivery',
          'Help with delivery',
          bookingId: '42',
        )).id,
        '7',
      );
      expect((await repo.get('7')).messages.single.text, 'Support reply');
      await repo.reply('7', 'Follow up');
      expect(calls, [
        'POST /rider/support/tickets',
        'GET /rider/support/tickets/7',
        'POST /rider/support/tickets/7/reply',
      ]);
    },
  );
  test(
    'ticket identity mismatch is not displayed as another conversation',
    () async {
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (r, h) => h.resolve(
              Response(
                requestOptions: r,
                data: {
                  'data': {'id': 8},
                },
              ),
            ),
          ),
        );
      await expectLater(
        SupportRepository(dio, 'rider').get('7'),
        throwsStateError,
      );
    },
  );
  test('explicit rejection never reports reply success', () async {
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) =>
              h.resolve(Response(requestOptions: r, data: {'success': false})),
        ),
      );
    await expectLater(
      SupportRepository(dio, 'rider').reply('7', 'test'),
      throwsStateError,
    );
  });
}
