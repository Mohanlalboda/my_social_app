// lib/widgets/verified_badge.dart

import 'package:flutter/material.dart';

class VerifiedBadge extends StatelessWidget {
  final bool isVerified;
  final double size;

  const VerifiedBadge({
    super.key,
    required this.isVerified,
    this.size = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    if (!isVerified) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(left: 4.0),
      child: Icon(
        Icons.verified,
        color: Colors.blueAccent,
        size: size,
      ),
    );
  }
}