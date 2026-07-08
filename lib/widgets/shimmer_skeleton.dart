import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Gradient-sweep shimmer placeholder.
class ShimmerSkeleton extends StatefulWidget {
  const ShimmerSkeleton({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  State<ShimmerSkeleton> createState() => _ShimmerSkeletonState();
}

class _ShimmerSkeletonState extends State<ShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? AppColors.darkSurfaceVariant : AppColors.surfaceVariant;
    final highlight = isDark ? AppColors.darkSurface : AppColors.surface;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1.0 + _controller.value * 2, 0),
              end: Alignment(1.0 + _controller.value * 2, 0),
              colors: [base, highlight, base],
              stops: const [0.1, 0.5, 0.9],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class ShimmerBox extends StatelessWidget {
  const ShimmerBox({
    super.key,
    required this.width,
    required this.height,
    this.radius = AppShapes.cardRadius,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ShimmerSkeleton(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceVariant : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        ShimmerBox(width: double.infinity, height: 140, radius: AppShapes.cardRadius),
        SizedBox(height: AppSpacing.md),
        ShimmerBox(width: double.infinity, height: 140, radius: AppShapes.cardRadius),
        SizedBox(height: AppSpacing.md),
        ShimmerBox(width: double.infinity, height: 140, radius: AppShapes.cardRadius),
        SizedBox(height: AppSpacing.lg),
        ShimmerBox(width: double.infinity, height: 100, radius: AppShapes.cardRadius),
        SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(child: ShimmerBox(width: double.infinity, height: 88)),
            SizedBox(width: AppSpacing.md),
            Expanded(child: ShimmerBox(width: double.infinity, height: 88)),
          ],
        ),
      ],
    );
  }
}

class TransactionListSkeleton extends StatelessWidget {
  const TransactionListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: 8,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, __) => const ShimmerBox(
        width: double.infinity,
        height: 72,
        radius: AppShapes.buttonRadius,
      ),
    );
  }
}

class AnalyticsSkeleton extends StatelessWidget {
  const AnalyticsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        ShimmerBox(width: double.infinity, height: 40, radius: AppShapes.chipRadius),
        SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(child: ShimmerBox(width: double.infinity, height: 88)),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: ShimmerBox(width: double.infinity, height: 88)),
          ],
        ),
        SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(child: ShimmerBox(width: double.infinity, height: 88)),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: ShimmerBox(width: double.infinity, height: 88)),
          ],
        ),
        SizedBox(height: AppSpacing.lg),
        ShimmerBox(width: double.infinity, height: 200, radius: AppShapes.cardRadius),
        SizedBox(height: AppSpacing.md),
        ShimmerBox(width: double.infinity, height: 180, radius: AppShapes.cardRadius),
      ],
    );
  }
}
