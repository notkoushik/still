import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/still_controller.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';

class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key, this.allowOfflineContinue = true});

  final bool allowOfflineContinue;

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _nameCtrl = TextEditingController();
  final _roleCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _createAccount = false;
  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _showOtpEntry = false;
  bool _awaitingEmailConfirm = false;
  int _dailyGoalMinutes = 120;
  String? _inlineError;
  String? _inlineInfo;

  static const _goalOptions = [60, 120, 180, 240];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _roleCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) => InputDecoration(
    filled: true,
    fillColor: const Color(0xFFF5F8FD),
    prefixIcon: Icon(icon, size: 19, color: muted),
    suffixIcon: suffixIcon,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: Color(0xFFE1E9F4)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: blue, width: 1.5),
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: Color(0xFFE1E9F4)),
    ),
    labelText: label,
    hintText: hint,
  );

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _inlineError = null;
      _inlineInfo = null;
    });

    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;

    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _inlineError = 'Enter a valid email address.');
      return;
    }

    if (_createAccount) {
      if (_nameCtrl.text.trim().isEmpty) {
        setState(() => _inlineError = 'Enter your name to personalize Still.');
        return;
      }
      if (pass.length < 6) {
        setState(
          () => _inlineError = 'Use at least 6 characters for your password.',
        );
        return;
      }
      if (_confirmCtrl.text != pass) {
        setState(() => _inlineError = 'Passwords do not match.');
        return;
      }
      final res = await ref
          .read(stillControllerProvider.notifier)
          .signUpCloudPassword(
            email,
            pass,
            displayName: _nameCtrl.text,
            roleTitle: _roleCtrl.text,
            dailyGoalMinutes: _dailyGoalMinutes,
          );
      if (!mounted) return;
      if (!res.ok) {
        setState(
          () => _inlineError = res.error ?? 'Could not create your account.',
        );
        return;
      }
      if (res.info != null) {
        setState(() {
          _createAccount = false;
          _awaitingEmailConfirm = true;
          _inlineInfo = res.info;
        });
        return;
      }
      if (ref.read(stillControllerProvider).cloudUserEmail != null &&
          Navigator.canPop(context)) {
        Navigator.pop(context, true);
      }
      return;
    }

    if (pass.isEmpty) {
      setState(() => _inlineError = 'Enter your password.');
      return;
    }
    final res = await ref
        .read(stillControllerProvider.notifier)
        .signInCloudPassword(email, pass);
    if (!mounted) return;
    if (!res.ok) {
      final err = res.error ?? 'Invalid email or password.';
      setState(() {
        _inlineError = err;
        if (err.toLowerCase().contains('confirm')) {
          _awaitingEmailConfirm = true;
        }
      });
      return;
    }
    if (ref.read(stillControllerProvider).cloudUserEmail != null &&
        Navigator.canPop(context)) {
      Navigator.pop(context, true);
    }
  }

  Future<void> _sendMagicLink() async {
    FocusScope.of(context).unfocus();
    final email = _emailCtrl.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      setState(() {
        _inlineError = 'Enter your email address first.';
        _inlineInfo = null;
      });
      return;
    }
    setState(() {
      _inlineError = null;
      _inlineInfo = null;
    });
    final res = await ref
        .read(stillControllerProvider.notifier)
        .sendCloudMagicLink(email);
    if (!mounted) return;
    if (!res.ok) {
      setState(() => _inlineError = res.error ?? 'Could not send link.');
    } else if (res.info != null) {
      setState(() {
        _awaitingEmailConfirm = true;
        _inlineInfo = res.info;
      });
    }
  }

  Future<void> _resendConfirmation() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _inlineError = null;
      _inlineInfo = null;
    });
    final res = await ref
        .read(stillControllerProvider.notifier)
        .resendConfirmationEmail(_emailCtrl.text);
    if (!mounted) return;
    if (!res.ok) {
      setState(() => _inlineError = res.error ?? 'Could not resend email.');
    } else if (res.info != null) {
      setState(() => _inlineInfo = res.info);
    }
  }

  Future<void> _verifyOtp() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _inlineError = null;
      _inlineInfo = null;
    });
    final res = await ref
        .read(stillControllerProvider.notifier)
        .verifyEmailOtp(
          _emailCtrl.text,
          _otpCtrl.text,
          isSignup: _awaitingEmailConfirm,
        );
    if (!mounted) return;
    if (!res.ok) {
      setState(() => _inlineError = res.error ?? 'Invalid verification code.');
      return;
    }
    if (ref.read(stillControllerProvider).cloudUserEmail != null &&
        Navigator.canPop(context)) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(stillControllerProvider);
    final pass = _passCtrl.text;
    final confirm = _confirmCtrl.text;
    final passwordsMatch = confirm.isNotEmpty && confirm == pass;

    return Scaffold(
      backgroundColor: paper,
      body: Stack(
        children: [
          // Clean airy Liquid Glass backdrop with full ink contrast
          Container(
            height: 340,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFE5EFFD), Color(0xFFF1F6FE), paper],
              ),
            ),
          ),
          Positioned(
            top: -50,
            right: -30,
            child: Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: blue.withValues(alpha: .10),
              ),
            ),
          ),
          Positioned(
            top: 40,
            left: -50,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: emerald.withValues(alpha: .08),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    22,
                    12,
                    22,
                    28 + MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (Navigator.canPop(context))
                        Align(
                          alignment: Alignment.centerLeft,
                          child: GlassPressable(
                            onTap: () => Navigator.pop(context, false),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .85),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x0D0F1E3A),
                                    blurRadius: 12,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.chevron_left_rounded,
                                size: 24,
                                color: ink,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 18),
                      Center(
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF2C7BE5), Color(0xFF1D4ED8)],
                            ),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x302C7BE5),
                                blurRadius: 20,
                                offset: Offset(0, 8),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.timelapse_rounded,
                            size: 30,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _createAccount
                            ? 'Create your account'
                            : 'Sign in to Still',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: displayFont,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.7,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _createAccount
                            ? 'Personalize your daily focus goal and sync your sessions everywhere.'
                            : 'Track focus time, balance phone usage, and stay synced across devices.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF53647E),
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: const Color(0xFFE6EDF8)),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x100F1E3A),
                              blurRadius: 28,
                              offset: Offset(0, 12),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Switcher(
                              const ['Sign in', 'Create account'],
                              _createAccount ? 1 : 0,
                              (i) => setState(() {
                                _createAccount = i == 1;
                                _inlineError = null;
                                _inlineInfo = null;
                              }),
                              height: 42,
                            ),
                            const SizedBox(height: 18),
                            if (_inlineInfo != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: emerald.withValues(alpha: .10),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: emerald.withValues(alpha: .32),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.mark_email_read_outlined,
                                      size: 18,
                                      color: emerald,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _inlineInfo!,
                                        style: const TextStyle(
                                          color: ink,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_inlineError != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: coral.withValues(alpha: .10),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: coral.withValues(alpha: .32),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      size: 18,
                                      color: coral,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _inlineError!,
                                        style: const TextStyle(
                                          color: ink,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_awaitingEmailConfirm && !_createAccount) ...[
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  ActionChip(
                                    avatar: const Icon(
                                      Icons.refresh_rounded,
                                      size: 15,
                                    ),
                                    label: const Text('Resend email'),
                                    onPressed: state.cloudBusy
                                        ? null
                                        : _resendConfirmation,
                                  ),
                                  ActionChip(
                                    avatar: const Icon(
                                      Icons.pin_outlined,
                                      size: 15,
                                    ),
                                    label: Text(
                                      _showOtpEntry
                                          ? 'Hide code box'
                                          : 'Enter 6-digit code',
                                    ),
                                    onPressed: () => setState(
                                      () => _showOtpEntry = !_showOtpEntry,
                                    ),
                                  ),
                                ],
                              ),
                              if (_showOtpEntry) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _otpCtrl,
                                        keyboardType: TextInputType.number,
                                        maxLength: 6,
                                        decoration: _fieldDecoration(
                                          label: '6-digit code',
                                          hint: '123456',
                                          icon: Icons.password_rounded,
                                        ).copyWith(counterText: ''),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton.tonal(
                                      onPressed: state.cloudBusy
                                          ? null
                                          : _verifyOtp,
                                      child: const Text('Verify'),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 14),
                            ],
                            AutofillGroup(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_createAccount) ...[
                                    TextField(
                                      controller: _nameCtrl,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      autofillHints: const [AutofillHints.name],
                                      textInputAction: TextInputAction.next,
                                      decoration: _fieldDecoration(
                                        label: 'Full name',
                                        hint: 'e.g. Koushik',
                                        icon: Icons.person_outline_rounded,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                      controller: _roleCtrl,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      textInputAction: TextInputAction.next,
                                      decoration: _fieldDecoration(
                                        label: 'Focus role (optional)',
                                        hint:
                                            'e.g. Software Engineer, CS Student',
                                        icon: Icons.work_outline_rounded,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                  TextField(
                                    controller: _emailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    autofillHints: const [AutofillHints.email],
                                    textInputAction: TextInputAction.next,
                                    decoration: _fieldDecoration(
                                      label: 'Email',
                                      hint: 'you@example.com',
                                      icon: Icons.mail_outline_rounded,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: _passCtrl,
                                    obscureText: _hidePassword,
                                    onChanged: (_) => setState(() {}),
                                    autofillHints: [
                                      _createAccount
                                          ? AutofillHints.newPassword
                                          : AutofillHints.password,
                                    ],
                                    textInputAction: _createAccount
                                        ? TextInputAction.next
                                        : TextInputAction.done,
                                    onSubmitted: _createAccount
                                        ? null
                                        : (_) => state.cloudBusy
                                              ? null
                                              : _submit(),
                                    decoration: _fieldDecoration(
                                      label: 'Password',
                                      hint: _createAccount
                                          ? 'At least 6 characters'
                                          : 'Enter your password',
                                      icon: Icons.lock_outline_rounded,
                                      suffixIcon: IconButton(
                                        onPressed: () => setState(
                                          () => _hidePassword = !_hidePassword,
                                        ),
                                        icon: Icon(
                                          _hidePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          size: 20,
                                          color: muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (_createAccount) ...[
                                    const SizedBox(height: 10),
                                    TextField(
                                      controller: _confirmCtrl,
                                      obscureText: _hideConfirm,
                                      onChanged: (_) => setState(() {}),
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) =>
                                          state.cloudBusy ? null : _submit(),
                                      decoration: _fieldDecoration(
                                        label: 'Confirm password',
                                        hint: 'Re-enter your password',
                                        icon: Icons.verified_user_outlined,
                                        suffixIcon: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (passwordsMatch)
                                              const Padding(
                                                padding: EdgeInsets.only(
                                                  right: 4,
                                                ),
                                                child: Icon(
                                                  Icons.check_circle_rounded,
                                                  size: 18,
                                                  color: emerald,
                                                ),
                                              ),
                                            IconButton(
                                              onPressed: () => setState(
                                                () => _hideConfirm =
                                                    !_hideConfirm,
                                              ),
                                              icon: Icon(
                                                _hideConfirm
                                                    ? Icons.visibility_outlined
                                                    : Icons
                                                          .visibility_off_outlined,
                                                size: 20,
                                                color: muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        const Text(
                                          'Daily focus target',
                                          style: TextStyle(
                                            color: muted,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          brief(
                                            Duration(
                                              minutes: _dailyGoalMinutes,
                                            ),
                                          ),
                                          style: const TextStyle(
                                            color: blue,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        for (
                                          var i = 0;
                                          i < _goalOptions.length;
                                          i++
                                        ) ...[
                                          if (i > 0) const SizedBox(width: 8),
                                          Expanded(
                                            child: ChoiceChip(
                                              label: Center(
                                                child: Text(
                                                  '${_goalOptions[i] ~/ 60}h',
                                                ),
                                              ),
                                              selected:
                                                  _dailyGoalMinutes ==
                                                  _goalOptions[i],
                                              onSelected: (_) => setState(
                                                () => _dailyGoalMinutes =
                                                    _goalOptions[i],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (!_createAccount) ...[
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: state.cloudBusy
                                      ? null
                                      : _sendMagicLink,
                                  child: const Text(
                                    'Email me a sign-in link',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ),
                            ] else
                              const SizedBox(height: 18),
                            SizedBox(
                              height: 50,
                              child: FilledButton(
                                onPressed: state.cloudBusy ? null : _submit,
                                child: state.cloudBusy
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        _createAccount
                                            ? 'Create account'
                                            : 'Sign in',
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.allowOfflineContinue &&
                          Navigator.canPop(context)) ...[
                        const SizedBox(height: 14),
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text(
                            'Continue offline on this device',
                            style: TextStyle(color: muted),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
