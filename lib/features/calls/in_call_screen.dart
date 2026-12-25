import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/order.dart';
import 'call_controller.dart';
import 'chat_screen.dart';

/// Full-screen in-app voice call with the order's sender (who shares the
/// DefComm room with the rider), replacing the old `tel:` call button.
class InCallScreen extends ConsumerStatefulWidget {
  const InCallScreen({super.key, required this.order});

  final DeliveryOrder order;

  @override
  ConsumerState<InCallScreen> createState() => _InCallScreenState();
}

class _InCallScreenState extends ConsumerState<InCallScreen> {
  bool _speakerOn = false;

  String get _orderId => widget.order.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(callControllerProvider(_orderId).notifier).start();
    });
  }

  Future<void> _toggleSpeaker() async {
    final next = !_speakerOn;
    await Helper.setSpeakerphoneOn(next);
    if (mounted) setState(() => _speakerOn = next);
  }

  /// Fallback when in-app calling fails: open the normal phone dialer.
  Future<void> _callByPhone() async {
    final cleaned = widget.order.senderPhone.replaceAll(RegExp(r'[^\d+]'), '');
    final number = cleaned.startsWith('0') && cleaned.length == 11
        ? '+234${cleaned.substring(1)}'
        : cleaned.startsWith('234')
        ? '+$cleaned'
        : cleaned;
    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: 'tel', path: number));
    } catch (_) {}
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open the dialer. Number: $number')),
      );
    }
  }

  String _elapsedLabel(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(callControllerProvider(_orderId));
    final senderName = widget.order.senderName.trim().isEmpty
        ? 'Sender'
        : widget.order.senderName;

    String statusLabel;
    switch (state.phase) {
      case CallPhase.idle:
      case CallPhase.connecting:
        statusLabel = 'Connecting…';
        break;
      case CallPhase.connected:
        statusLabel = state.remoteJoined
            ? _elapsedLabel(state.elapsed)
            : 'Ringing…';
        break;
      case CallPhase.ended:
        statusLabel = 'Call ended';
        break;
      case CallPhase.failed:
        statusLabel = state.errorMessage ?? 'Call failed';
        break;
    }

    return PopScope(
      canPop: state.phase != CallPhase.connected,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _endAndClose();
      },
      child: Scaffold(
        backgroundColor: AppColors.textPrimary,
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 48),
              CircleAvatar(
                radius: 56,
                backgroundColor: AppColors.primaryDark,
                child: Text(
                  senderName.trim().isEmpty
                      ? '?'
                      : senderName.trim()[0].toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 36),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                senderName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                statusLabel,
                style: const TextStyle(color: Colors.white70, fontSize: 15),
              ),
              const Spacer(),
              if (state.phase == CallPhase.failed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: ElevatedButton(
                    onPressed: () => ref
                        .read(callControllerProvider(_orderId).notifier)
                        .start(),
                    child: const Text('Retry'),
                  ),
                ),
              if (state.phase == CallPhase.failed &&
                  widget.order.senderPhone.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 8, 32, 0),
                  child: OutlinedButton.icon(
                    onPressed: _callByPhone,
                    icon: const Icon(Icons.call),
                    label: const Text('Call by phone instead'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 36,
                  horizontal: 32,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _RoundButton(
                      icon: state.micMuted ? Icons.mic_off : Icons.mic,
                      background: Colors.white24,
                      onTap: () => ref
                          .read(callControllerProvider(_orderId).notifier)
                          .toggleMic(),
                    ),
                    _RoundButton(
                      icon: Icons.call_end,
                      background: AppColors.primary,
                      size: 64,
                      onTap: _endAndClose,
                    ),
                    _RoundButton(
                      icon: _speakerOn ? Icons.volume_up : Icons.volume_down,
                      background: Colors.white24,
                      onTap: _toggleSpeaker,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        ChatScreen(order: widget.order, fromCall: true),
                  ),
                ),
                icon: const Icon(
                  Icons.chat_bubble_outline,
                  color: Colors.white70,
                ),
                label: const Text(
                  'Message',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  void _endAndClose() {
    ref.read(callControllerProvider(_orderId).notifier).end();
    Navigator.of(context).pop();
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.background,
    required this.onTap,
    this.size = 56,
  });

  final IconData icon;
  final Color background;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: Colors.white, size: size * 0.45),
        ),
      ),
    );
  }
}
