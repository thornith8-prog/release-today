import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../state/app_state.dart';
import 'animations.dart';
import 'pill_button.dart';

class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 30, color: c.muted),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: c.muted, height: 1.4),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            PillButton(
              label: state.t('retry'),
              icon: Icons.refresh_rounded,
              variant: PillButtonVariant.outlined,
              compact: true,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}

class ShimmerCarousel extends StatelessWidget {
  const ShimmerCarousel({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 240,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (_, __) => const ShimmerBox(
          width: 286,
          height: 240,
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
    );
  }
}

class ShimmerPartnerRow extends StatelessWidget {
  const ShimmerPartnerRow({super.key, this.count = 7});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 86,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (_, __) => const Column(
          children: [
            ShimmerBox(
              width: 60,
              height: 60,
              borderRadius: BorderRadius.all(Radius.circular(999)),
            ),
            SizedBox(height: 8),
            ShimmerBox(
              width: 56,
              height: 10,
              borderRadius: BorderRadius.all(Radius.circular(6)),
            ),
          ],
        ),
      ),
    );
  }
}

class ShimmerResultList extends StatelessWidget {
  const ShimmerResultList({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: List.generate(count, (i) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.line),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(
                width: 112,
                height: 82,
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(height: 16),
                    SizedBox(height: 8),
                    ShimmerBox(width: 200, height: 12),
                    SizedBox(height: 8),
                    ShimmerBox(width: 140, height: 12),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
