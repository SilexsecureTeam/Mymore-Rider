import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mymore_rider/data/models/call_ticket.dart';
import 'package:mymore_rider/data/models/order.dart';
import 'package:mymore_rider/data/providers.dart';
import 'package:mymore_rider/data/repositories/call_repository.dart';
import 'package:mymore_rider/data/repositories/http_call_repository.dart';
import 'package:mymore_rider/data/repositories/http_order_repository.dart';
import 'package:mymore_rider/features/calls/chat_screen.dart';
import 'package:mymore_rider/features/calls/in_call_screen.dart';
import 'package:mymore_rider/features/orders/widgets/contact_sheet.dart';

DeliveryOrder _sampleOrder({
  String senderName = 'Abu Sender',
  String senderPhone = '08011112222',
  String receiverName = 'Unknown Receiver',
  String receiverPhone = '08099998888',
}) => DeliveryOrder.fromJson({
  'id': 77,
  'order_number': 'ORD-77',
  'status': 'accepted',
  'pickup_address': '10 Allen Ave, Ikeja',
  'dropoff_address': '5 Ozumba Mbadiwe, VI',
  'sender_name': senderName,
  'sender_phone': senderPhone,
  'receiver_name': receiverName,
  'receiver_phone': receiverPhone,
  'price': 3500,
  'rider_earning': 2500,
  'distance_km': 12.4,
  'payment_method': 'cash',
  'payment_status': 'pending',
});

class _StubCallRepository implements CallRepository {
  final requestedOrderIds = <String>[];

  @override
  Future<CallTicket> getTicket(String orderId) async {
    requestedOrderIds.add(orderId);
    throw Exception('network disabled in widget test');
  }
}

void main() {
  test(
    'DeliveryOrder.fromJson keeps sender and receiver distinct and falls back sender to customer',
    () {
      final order = _sampleOrder();
      expect(order.senderName, 'Abu Sender');
      expect(order.senderPhone, '08011112222');
      expect(order.customerName, 'Unknown Receiver');
      expect(order.customerPhone, '08099998888');

      final fallbackOrder = DeliveryOrder.fromJson({
        'id': 78,
        'customer': {'name': 'Abu Account', 'phone': '08012345678'},
        'receiver_name': 'Unknown Receiver',
        'receiver_phone': '08099998888',
      });
      expect(fallbackOrder.senderName, 'Abu Account');
      expect(fallbackOrder.senderPhone, '08012345678');
      expect(fallbackOrder.customerName, 'Unknown Receiver');
      expect(fallbackOrder.customerPhone, '08099998888');
    },
  );

  test(
    'HttpOrderRepository.fetchOrder and HttpCallRepository.getTicket hit rider endpoints',
    () async {
      final requests = <({String method, String path})>[];
      final fakeJwtPayload = base64Url.encode(
        utf8.encode(jsonEncode({'sub': 'rider-9', 'name': 'Rider One'})),
      );
      final fakeJwt = 'hdr.$fakeJwtPayload.sig';

      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com/api'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add((method: options.method, path: options.path));
            if (options.path == '/rider/orders/77') {
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'data': {
                      'order': {
                        'id': 77,
                        'sender_name': 'Abu Sender',
                        'sender_phone': '08011112222',
                        'receiver_name': 'Unknown Receiver',
                        'receiver_phone': '08099998888',
                        'pickup_address': '10 Allen Ave',
                        'dropoff_address': '5 Ozumba Mbadiwe',
                      },
                    },
                  },
                ),
              );
            }
            if (options.path == '/rider/orders/77/call') {
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'data': {'room_code': 'room-77', 'token': fakeJwt},
                  },
                ),
              );
            }
            return handler.reject(
              DioException(
                requestOptions: options,
                response: Response(requestOptions: options, statusCode: 404),
              ),
            );
          },
        ),
      );

      final orderRepo = HttpOrderRepository(dio);
      final callRepo = HttpCallRepository(dio);

      final order = await orderRepo.fetchOrder('77');
      final ticket = await callRepo.getTicket('77');

      expect(requests, [
        (method: 'GET', path: '/rider/orders/77'),
        (method: 'POST', path: '/rider/orders/77/call'),
      ]);
      expect(order.senderName, 'Abu Sender');
      expect(order.customerName, 'Unknown Receiver');
      expect(ticket.roomCode, 'room-77');
      expect(ticket.participantId, 'rider-9');
      expect(ticket.name, 'Rider One');
      expect(ticket.token, fakeJwt);
    },
  );

  testWidgets(
    'ContactSheet shows in-app chat and call only for Sender, never Receiver',
    (tester) async {
      final order = _sampleOrder();
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: Column(
                children: [
                  ElevatedButton(
                    onPressed: () => showContactSheet(
                      context,
                      order: order,
                      name: order.senderName,
                      phone: order.senderPhone,
                      roleLabel: 'Sender',
                    ),
                    child: const Text('Open Sender'),
                  ),
                  ElevatedButton(
                    onPressed: () => showContactSheet(
                      context,
                      order: order,
                      name: order.customerName,
                      phone: order.customerPhone,
                      roleLabel: 'Receiver',
                    ),
                    child: const Text('Open Receiver'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));

      await tester.tap(find.text('Open Sender'));
      await tester.pumpAndSettle();
      expect(find.text('Abu Sender'), findsOneWidget);
      expect(find.text('Chat with\nsender'), findsOneWidget);
      expect(find.text('Call sender\nin-app'), findsOneWidget);
      expect(find.text('Call sender\nby phone'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Receiver'));
      await tester.pumpAndSettle();
      expect(find.text('Unknown Receiver'), findsOneWidget);
      expect(find.text('Chat with\nreceiver'), findsNothing);
      expect(find.text('Call receiver\nin-app'), findsNothing);
      expect(find.text('Call receiver\nby phone'), findsOneWidget);
    },
  );

  testWidgets(
    'ChatScreen and InCallScreen display senderName and ChatScreen Call button opens InCallScreen',
    (tester) async {
      final order = _sampleOrder();
      final calls = _StubCallRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [callRepositoryProvider.overrideWithValue(calls)],
          child: MaterialApp(home: ChatScreen(order: order)),
        ),
      );
      await tester.pump();

      expect(find.text('Abu Sender'), findsOneWidget);
      expect(find.text('Unknown Receiver'), findsNothing);
      expect(find.text('Message the sender'), findsOneWidget);

      await tester.tap(find.byTooltip('Call'));
      await tester.pumpAndSettle();

      expect(find.byType(InCallScreen), findsOneWidget);
      expect(find.text('Abu Sender'), findsOneWidget);
      expect(find.text('Unknown Receiver'), findsNothing);
    },
  );
}
