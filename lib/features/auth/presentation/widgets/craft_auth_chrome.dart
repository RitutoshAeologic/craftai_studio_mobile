import 'package:flutter/material.dart';

import '../../../../core/design/craft_theme.dart';
import '../../../../shared/widgets/designer/common.dart';

/// Shared designer-grade dark-glass UI chrome for Login, Signup, and Forgot Password.
class CraftAuthScaffold extends StatelessWidget {
  const CraftAuthScaffold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const GlowBackground(),
          SafeArea(child: child),
        ],
      ),
    );
  }
}

class CraftAuthBrandHeader extends StatelessWidget {
  const CraftAuthBrandHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            GradientText(
              'CraftAI',
              gradient: AppGradients.wordmark,
              style: AppText.inter(size: 32, weight: FontWeight.w800),
            ),
            const SizedBox(width: 4),
            Text(
              'Studio',
              style: AppText.inter(
                size: 20,
                weight: FontWeight.w300,
                letterSpacing: AppText.track(20),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          title,
          style: AppText.inter(
            size: 28,
            weight: FontWeight.w700,
            letterSpacing: AppText.track(28),
            height: 1.15,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: AppText.inter(
            size: 15,
            color: AppColors.textMuted,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class CraftAuthField extends StatelessWidget {
  const CraftAuthField({
    super.key,
    this.formFieldKey,
    required this.controller,
    required this.label,
    required this.hintText,
    required this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autovalidateMode,
    this.validator,
    this.onSubmitted,
    this.autofocus = false,
  });

  final GlobalKey<FormFieldState<String>>? formFieldKey;
  final TextEditingController controller;
  final String label;
  final String hintText;
  final IconData prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final AutovalidateMode? autovalidateMode;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            label,
            style: AppText.inter(
              size: 13,
              weight: FontWeight.w600,
              color: Colors.white70,
              letterSpacing: AppText.track(13),
            ),
          ),
        ),
        TextFormField(
          key: formFieldKey,
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          autovalidateMode: autovalidateMode,
          validator: validator,
          onFieldSubmitted: onSubmitted,
          autofocus: autofocus,
          style: AppText.inter(size: 15, color: Colors.white),
          cursorColor: AppColors.brandPink,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: AppText.inter(size: 15, color: AppColors.textHint),
            prefixIcon: Icon(prefixIcon, color: Colors.white60, size: 20),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: AppColors.surfaceSubtle,
            errorMaxLines: 2,
            errorStyle: AppText.inter(
              size: 12,
              color: const Color(0xFFFF8A8A),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 17,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: const BorderSide(
                color: AppColors.brandPurple,
                width: 1.4,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: const BorderSide(color: Color(0xFFFF6B6B)),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: const BorderSide(
                color: Color(0xFFFF6B6B),
                width: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class CraftBrandButton extends StatelessWidget {
  const CraftBrandButton({
    super.key,
    required this.label,
    required this.onTap,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Opacity(
        opacity: isLoading ? 0.72 : 1.0,
        child: SizedBox(
          height: 66,
          child: BrandPill(
            radius: 100,
            child: Center(
              child: isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.black,
                      ),
                    )
                  : Text(
                      label,
                      style: AppText.inter(
                        size: 16,
                        weight: FontWeight.w600,
                        color: Colors.black,
                        letterSpacing: AppText.track(16),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class CraftAuthErrorBanner extends StatelessWidget {
  const CraftAuthErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    if (message.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0x28FF5C5C),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x66FF5C5C)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFFF8A8A),
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppText.inter(
                size: 13,
                color: const Color(0xFFFFC2C2),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

