import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../state/app_state.dart';

enum PinMode { unlock, setup, verify }

class PinLockScreen extends StatefulWidget {
  final PinMode mode;
  final String? title;
  final VoidCallback? onUnlocked;

  const PinLockScreen({
    super.key,
    required this.mode,
    this.title,
    this.onUnlocked,
  });

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  static const int _pinLength = 6;

  String _input = '';
  String? _firstPin; // untuk mode setup (konfirmasi PIN)
  String? _error;
  bool _biometricAvailable = false;

  @override
  void initState() {
    super.initState();
    if (widget.mode == PinMode.unlock) {
      _initBiometric();
    }
  }

  Future<void> _initBiometric() async {
    final app = context.read<AppState>();
    if (!app.settings.biometricEnabled) return;
    final available = await app.securityService.isBiometricAvailable();
    if (!mounted) return;
    setState(() => _biometricAvailable = available);
    if (available) {
      await _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    final app = context.read<AppState>();
    final ok = await app.securityService.authenticateBiometric();
    if (ok && mounted) {
      app.unlock();
      widget.onUnlocked?.call();
    }
  }

  void _tapDigit(String d) {
    if (_input.length >= _pinLength) return;
    HapticFeedback.selectionClick();
    setState(() {
      _input += d;
      _error = null;
    });
    if (_input.length == _pinLength) {
      _handleComplete();
    }
  }

  void _backspace() {
    if (_input.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _input = _input.substring(0, _input.length - 1);
      _error = null;
    });
  }

  Future<void> _handleComplete() async {
    final app = context.read<AppState>();
    switch (widget.mode) {
      case PinMode.unlock:
        if (app.verifyPin(_input)) {
          app.unlock();
          widget.onUnlocked?.call();
        } else {
          HapticFeedback.heavyImpact();
          setState(() {
            _input = '';
            _error = 'PIN salah. Silakan coba lagi.';
          });
        }
        break;
      case PinMode.verify:
        if (app.verifyPin(_input)) {
          if (mounted) Navigator.of(context).pop(true);
        } else {
          HapticFeedback.heavyImpact();
          setState(() {
            _input = '';
            _error = 'PIN tidak cocok.';
          });
        }
        break;
      case PinMode.setup:
        if (_firstPin == null) {
          setState(() {
            _firstPin = _input;
            _input = '';
            _error = null;
          });
        } else if (_firstPin == _input) {
          await app.setPin(_input);
          if (mounted) Navigator.of(context).pop(true);
        } else {
          HapticFeedback.heavyImpact();
          setState(() {
            _firstPin = null;
            _input = '';
            _error = 'Konfirmasi PIN tidak sama. Ulangi dari awal.';
          });
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final cs = Theme.of(context).colorScheme;
    final heading = widget.title ??
        switch (widget.mode) {
          PinMode.unlock => 'Masukkan PIN',
          PinMode.verify => 'Verifikasi PIN',
          PinMode.setup =>
            _firstPin == null ? 'Buat PIN 6 Digit' : 'Konfirmasi PIN',
        };

    return Scaffold(
      appBar: widget.mode == PinMode.unlock
          ? null
          : AppBar(title: const Text('Keamanan PIN')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.xxl),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: fc.hero,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(Icons.lock_outline_rounded,
                    color: Colors.white, size: 28),
              ),
              const SizedBox(height: Gap.lg),
              Text(heading, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: Gap.xs),
              Text(
                widget.mode == PinMode.unlock
                    ? 'MoneyDaily terkunci untuk melindungi data Anda'
                    : _firstPin == null
                        ? 'Gunakan 6 angka yang mudah Anda ingat'
                        : 'Masukkan kembali 6 angka yang sama',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: fc.muted),
              ),
              const SizedBox(height: Gap.xxl),

              // 6 Dot indikator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pinLength; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _input.length
                            ? cs.primary
                            : cs.surfaceContainerHighest,
                        border: Border.all(
                          color: _error != null
                              ? fc.expense
                              : i < _input.length
                                  ? cs.primary
                                  : fc.line,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: Gap.md),
              SizedBox(
                height: 20,
                child: _error != null
                    ? Text(
                        _error!,
                        style: TextStyle(
                            fontSize: 12.5,
                            color: fc.expense,
                            fontWeight: FontWeight.w600),
                      )
                    : null,
              ),
              const Spacer(),

              // Keypad angka
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Column(
                  children: [
                    for (final row in const [
                      ['1', '2', '3'],
                      ['4', '5', '6'],
                      ['7', '8', '9'],
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: Gap.md),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final d in row)
                              _PinKey(label: d, onTap: () => _tapDigit(d)),
                          ],
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _biometricAvailable
                            ? _PinIconKey(
                                icon: Icons.fingerprint_rounded,
                                tooltip: 'Gunakan Biometrik',
                                onTap: _tryBiometric,
                              )
                            : const SizedBox(width: 72, height: 60),
                        _PinKey(label: '0', onTap: () => _tapDigit('0')),
                        _PinIconKey(
                          icon: Icons.backspace_outlined,
                          tooltip: 'Hapus',
                          onTap: _backspace,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Gap.xxl),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinKey extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PinKey({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: cs.outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: SizedBox(
          width: 72,
          height: 60,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinIconKey extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _PinIconKey({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: SizedBox(
          width: 72,
          height: 60,
          child: Center(child: Icon(icon, size: 24)),
        ),
      ),
    );
  }
}
