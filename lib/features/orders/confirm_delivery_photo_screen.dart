import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/photo_capture.dart';
import '../../core/widgets/bordered_back_header.dart';
import '../../core/widgets/primary_button.dart';
import 'delivery_flow_controller.dart';
import 'package_verification_screen.dart' show DottedFrame;

class ConfirmDeliveryPhotoScreen extends ConsumerStatefulWidget {
  const ConfirmDeliveryPhotoScreen({super.key});

  @override
  ConsumerState<ConfirmDeliveryPhotoScreen> createState() =>
      _ConfirmDeliveryPhotoScreenState();
}

class _ConfirmDeliveryPhotoScreenState
    extends ConsumerState<ConfirmDeliveryPhotoScreen> {
  Uint8List? _preview;
  final _code = TextEditingController();
  bool _capturing = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    recoverLostPhoto().then((bytes) {
      if (bytes == null || !mounted || _preview != null) return;
      setState(() => _preview = bytes);
    });
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _capture() async {
    if (_capturing) return;
    setState(() => _capturing = true);
    final bytes = await pickDeliveryPhoto(context);
    if (!mounted) return;
    setState(() {
      _capturing = false;
      if (bytes != null) _preview = bytes;
    });
  }

  Future<void> _deliver() async {
    final photo = _preview;
    final code = _code.text.trim();
    if (photo == null || _submitting) return;
    if (code.length != 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter the 4-digit delivery code from the customer — not the order number.',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    await ref
        .read(deliveryFlowControllerProvider.notifier)
        .submitDeliveryPhoto(photo, code);
    if (!mounted) return;
    final flow = ref.read(deliveryFlowControllerProvider);
    setState(() => _submitting = false);
    if (flow.stage == DeliveryStage.delivered) {
      context.pushReplacement('/order/delivered');
    } else if (flow.error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(flow.error!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BorderedBackHeader(title: 'Confirm Delivery'),
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          // Keep the camera / confirm controls clear of the system nav bar.
          72 + MediaQuery.of(context).viewPadding.bottom,
        ),
        child: ListView(
          children: [
            const Text(
              'Please ensure the package is clearly visible at the drop-off location',
              style: AppTextStyles.body,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 220,
              child: DottedFrame(
                child: _preview == null
                    ? const Center(
                        child: Icon(
                          Icons.home_outlined,
                          size: 56,
                          color: AppColors.textSecondary,
                        ),
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.memory(
                          _preview!,
                          fit: BoxFit.cover,
                          width: double.infinity,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 24),
            if (_preview == null)
              Center(
                child: GestureDetector(
                  onTap: _capturing ? null : _capture,
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.border, width: 4),
                    ),
                    child: _capturing
                        ? const Padding(
                            padding: EdgeInsets.all(20),
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : const Icon(
                            Icons.camera_alt,
                            color: Colors.white,
                            size: 28,
                          ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            const Text('DELIVERY CODE', style: AppTextStyles.label),
            const SizedBox(height: 8),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                hintText: 'Code from the customer',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Deliver Package',
              loading: _submitting,
              onPressed: _preview == null || _submitting ? null : _deliver,
            ),
            if (_preview == null)
              const Text('Take a delivery photo to enable confirmation.'),
          ],
        ),
      ),
    );
  }
}
