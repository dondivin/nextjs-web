import 'package:flutter/material.dart';

import 'oc_text_field.dart';

/// The @username field (sign-up and Edit profile): the @ is shown before it, and a shuffle button puts a ready one
/// in for people who don't want to choose.
class OcUsernameField extends StatelessWidget {
  const OcUsernameField({super.key, required this.controller, required this.label, this.help, this.error, required this.shuffleLabel, required this.onShuffle});

  final TextEditingController controller;
  final String label;
  final String? help;
  final String? error;
  final String shuffleLabel;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) => OcTextField(
        key: const Key('username'),
        controller: controller,
        label: label,
        help: help,
        error: error,
        prefix: '@',
        maxLength: 20,
        keyboard: TextInputType.visiblePassword, // (no capitals, no autocorrect)
        autofill: const [AutofillHints.newUsername],
        suffix: IconButton(
          key: const Key('username-shuffle'),
          tooltip: shuffleLabel,
          onPressed: onShuffle,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          icon: const Icon(Icons.shuffle_rounded, size: 20),
        ),
      );
}
