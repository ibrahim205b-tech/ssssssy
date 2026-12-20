import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Numeric PIN entry with dot indicators and a large keypad (one-hand friendly).
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.submitLabel,
    required this.onSubmit,
    this.maxLength = 6,
    this.busy = false,
  });

  final String submitLabel;
  final ValueChanged<String> onSubmit;
  final int maxLength;
  final bool busy;

  @override
  State<PinPad> createState() => PinPadState();
}

class PinPadState extends State<PinPad> {
  String _pin = '';
  static const int _minLength = 4;

  void _add(String digit) {
    if (_pin.length >= widget.maxLength) return;
    setState(() => _pin += digit);
  }

  void _back() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  void _clear() => setState(() => _pin = '');

  void _submit() {
    if (_pin.length < _minLength || widget.busy) return;
    final value = _pin;
    widget.onSubmit(value);
  }

  /// Clears the entered PIN (used by the parent after a failed attempt).
  void reset() => _clear();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.maxLength, (i) {
            final filled = i < _pin.length;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 7),
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? AppColors.gold : Colors.transparent,
                border: Border.all(color: AppColors.gold, width: 2),
              ),
            );
          }),
        ),
        const SizedBox(height: 24),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            children: row
                .map((d) => Expanded(child: _key(d, () => _add(d))))
                .toList(),
          ),
        Row(
          children: [
            Expanded(child: _key('⌫', _back, icon: Icons.backspace_outlined)),
            Expanded(child: _key('0', () => _add('0'))),
            Expanded(child: _key('', _clear, icon: Icons.refresh_rounded)),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: (_pin.length >= _minLength && !widget.busy)
                ? _submit
                : null,
            child: widget.busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(widget.submitLabel),
          ),
        ),
      ],
    );
  }

  Widget _key(String label, VoidCallback onTap, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE2E5EE)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: widget.busy ? null : onTap,
          child: SizedBox(
            height: 64,
            child: Center(
              child: icon != null
                  ? Icon(icon, color: AppColors.navy)
                  : Text(
                      label,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
