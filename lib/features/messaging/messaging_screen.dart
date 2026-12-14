import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../support/support_screen.dart';
import '../orders/delivery_flow_controller.dart';

class MessagingScreen extends ConsumerWidget {
  const MessagingScreen({
    super.key,
    this.conversationId = 'support',
    this.contactName,
  });
  final String conversationId;
  final String? contactName;
  @override
  Widget build(BuildContext context, WidgetRef ref) => SupportScreen(
    bookingId: ref.read(deliveryFlowControllerProvider).order?.id,
  );
}
