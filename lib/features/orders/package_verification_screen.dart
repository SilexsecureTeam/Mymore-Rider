import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/photo_capture.dart';
import '../../core/widgets/bordered_back_header.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/success_check_icon.dart';
import 'delivery_flow_controller.dart';
import 'widgets/customer_contact_row.dart';

enum _Phase {
  capturing,
  checking,
  unclear,
  readyToConfirm,
  unavailable,
  rideStarted,
}

class PackageVerificationScreen extends ConsumerStatefulWidget {
  const PackageVerificationScreen({super.key});

  @override
  ConsumerState<PackageVerificationScreen> createState() =>
      _PackageVerificationScreenState();
}

class _PackageVerificationScreenState
    extends ConsumerState<PackageVerificationScreen> {
  Uint8List? _preview;
  _Phase _phase = _Phase.capturing;
  bool _isPicking = false;

  @override
  void initState() {
    super.initState();
    recoverLostPhoto().then((bytes) {
      if (bytes == null || !mounted || _preview != null) return;
      setState(() {
        _preview = bytes;
        _phase = _Phase.readyToConfirm;
      });
    });
  }

  Future<void> _capture() async {
    if (_isPicking) return;
    _isPicking = true;
    final bytes = await pickDeliveryPhoto(context);
    _isPicking = false;
    if (bytes == null || !mounted) return;

    setState(() {
      _preview = bytes;
      _phase = _Phase.readyToConfirm;
    });
  }

  void _retake() {
    setState(() {
      _preview = null;
      _phase = _Phase.capturing;
    });
  }

  bool _uploading = false;

  Future<void> _confirm() async {
    final photo = _preview;
    if (photo == null || _uploading) return;
    setState(() => _uploading = true);
    final ok = await ref
        .read(deliveryFlowControllerProvider.notifier)
        .packageVerified(photo);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      if (ok) _phase = _Phase.rideStarted;
    });
    if (!ok) {
      final error = ref.read(deliveryFlowControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error ??
                'Photo upload failed. Check your connection and tap Confirm to retry.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(deliveryFlowControllerProvider).order;

    if (_phase == _Phase.rideStarted && order != null) {
      return Scaffold(
        appBar: const BorderedBackHeader(title: 'Package Verification'),
        body: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            24 + MediaQuery.of(context).viewPadding.bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Ongoing Delivery', style: AppTextStyles.h3),
              const SizedBox(height: 16),
              const Center(child: SuccessCheckIcon(size: 60)),
              const SizedBox(height: 12),
              const Center(
                child: Text('Package picked up', style: AppTextStyles.h3),
              ),
              const SizedBox(height: 24),
              CustomerContactRow(
                name: order.senderName,
                phone: order.senderPhone,
                roleLabel: 'Sender',
                order: order,
              ),
              const SizedBox(height: 16),
              CustomerContactRow(
                name: order.customerName,
                phone: order.customerPhone,
                roleLabel: 'Receiver',
                order: order,
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.location_on,
                    size: 18,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.dropoffLabel.toUpperCase(),
                          style: AppTextStyles.label,
                        ),
                        const SizedBox(height: 2),
                        Text(order.dropoffAddress, style: AppTextStyles.body),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              const Text(
                'Open the map and tap Start delivery when you set off.',
                style: AppTextStyles.bodyMuted,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              PrimaryButton(label: 'Map View', onPressed: () => context.pop()),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Package Verification')),
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          // Keep the camera / confirm controls clear of the system nav bar.
          72 + MediaQuery.of(context).viewPadding.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              switch (_phase) {
                _Phase.unclear => 'Image Not Clear enough',
                _Phase.unavailable => 'Photo Verification Unavailable',
                _ => 'Take a snap of Package',
              },
              style: AppTextStyles.h2,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              switch (_phase) {
                _Phase.unclear => 'Kindly Retake',
                _Phase.unavailable =>
                  "This isn't available yet — you can continue without it.",
                _ => 'Take a picture of the item received with your device',
              },
              style: _phase == _Phase.unclear
                  ? AppTextStyles.bodyMuted.copyWith(color: AppColors.error)
                  : AppTextStyles.bodyMuted,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Expanded(
              child: DottedFrame(
                error: _phase == _Phase.unclear,
                child: _buildFrameContent(),
              ),
            ),
            const SizedBox(height: 24),
            _buildAction(),
          ],
        ),
      ),
    );
  }

  Widget _buildFrameContent() {
    if (_preview == null) {
      return const Center(
        child: Icon(
          Icons.inventory_2_outlined,
          size: 56,
          color: AppColors.textSecondary,
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(_preview!, fit: BoxFit.cover),
          if (_phase == _Phase.checking)
            Container(
              color: Colors.black38,
              alignment: Alignment.center,
              child: const CircularProgressIndicator(color: Colors.white),
            ),
        ],
      ),
    );
  }

  Widget _buildAction() {
    switch (_phase) {
      case _Phase.capturing:
        return Center(
          child: GestureDetector(
            onTap: _capture,
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border, width: 4),
              ),
              child: const Icon(
                Icons.camera_alt,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        );
      case _Phase.checking:
        return const SizedBox(height: 52);
      case _Phase.unclear:
        return PrimaryButton(label: 'Retake Photo', onPressed: _retake);
      case _Phase.readyToConfirm:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _retake,
                child: const Text('Retake'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PrimaryButton(
                label: 'Confirm',
                loading: _uploading,
                onPressed: _confirm,
              ),
            ),
          ],
        );
      case _Phase.unavailable:
        return PrimaryButton(label: 'Continue', onPressed: _confirm);
      case _Phase.rideStarted:
        return const SizedBox.shrink();
    }
  }
}

class DottedFrame extends StatelessWidget {
  const DottedFrame({super.key, required this.child, this.error = false});

  final Widget child;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: error ? AppColors.error : AppColors.border,
          width: 1.5,
        ),
      ),
      child: child,
    );
  }
}
