import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/still_controller.dart';
import '../../core/theme/design.dart';

class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key, this.allowOfflineContinue = true});

  final bool allowOfflineContinue;

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  late final TextEditingController _urlCtrl;
  late final TextEditingController _keyCtrl;

  bool _createAccount = false;
  bool _hidePassword = true;
  bool _showProjectConfig = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(stillControllerProvider);
    _urlCtrl = TextEditingController(text: state.effectiveCloudUrl);
    _keyCtrl = TextEditingController(text: state.effectiveCloudKey);
    _showProjectConfig = !state.hasCloudProject;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ctrl = ref.read(stillControllerProvider.notifier);
    if (_createAccount) {
      await ctrl.signUpCloudPassword(_emailCtrl.text, _passCtrl.text);
    } else {
      await ctrl.signInCloudPassword(_emailCtrl.text, _passCtrl.text);
    }
    if (!mounted) return;
    final next = ref.read(stillControllerProvider);
    if (next.cloudUserEmail != null && Navigator.canPop(context)) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(stillControllerProvider);
    final ctrl = ref.read(stillControllerProvider.notifier);
    final connected = state.hasCloudProject;

    return Scaffold(
      backgroundColor: paper,
      body: Stack(
        children: [
          const SizedBox(
            height: 290,
            width: double.infinity,
            child: CustomPaint(painter: Horizon(HorizonMood.study)),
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
                      Row(
                        children: [
                          if (Navigator.canPop(context))
                            GlassPressable(
                              onTap: () => Navigator.pop(context, false),
                              child: const Glass(
                                radius: 22,
                                child: SizedBox(
                                  width: 40,
                                  height: 40,
                                  child: Icon(
                                    Icons.chevron_left_rounded,
                                    size: 24,
                                    color: ink,
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 40, height: 40),
                          const Spacer(),
                          GlassPressable(
                            onTap: () => setState(
                              () => _showProjectConfig = !_showProjectConfig,
                            ),
                            child: Glass(
                              radius: 18,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      connected
                                          ? Icons.cloud_done_outlined
                                          : Icons.settings_outlined,
                                      size: 15,
                                      color: connected ? emerald : ink,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      connected ? 'Supabase' : 'Connect DB',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .9),
                          shape: BoxShape.circle,
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x160F1E3A),
                              blurRadius: 18,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.timelapse_rounded,
                          size: 28,
                          color: blue,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _createAccount
                            ? 'Create your Still account'
                            : 'Sign in to Still',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: displayFont,
                          fontSize: 27,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.7,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Your sessions, topics, screen insights, and profile stay synced cleanly in Postgres.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted, fontSize: 13.5),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .96),
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x120F1E3A),
                              blurRadius: 26,
                              offset: Offset(0, 10),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_showProjectConfig) ...[
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: paper,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const Text(
                                      'Supabase project connection',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                      controller: _urlCtrl,
                                      keyboardType: TextInputType.url,
                                      decoration: InputDecoration(
                                        filled: true,
                                        fillColor: Colors.white,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          borderSide: BorderSide.none,
                                        ),
                                        labelText: 'Supabase Project URL',
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: _keyCtrl,
                                      decoration: InputDecoration(
                                        filled: true,
                                        fillColor: Colors.white,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          borderSide: BorderSide.none,
                                        ),
                                        labelText:
                                            'Publishable key (sb_publishable_...)',
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    FilledButton.tonal(
                                      onPressed: state.cloudBusy
                                          ? null
                                          : () async {
                                              final ok = await ctrl
                                                  .saveCloudConfig(
                                                    _urlCtrl.text,
                                                    _keyCtrl.text,
                                                  );
                                              if (ok && mounted) {
                                                setState(
                                                  () => _showProjectConfig =
                                                      false,
                                                );
                                              }
                                            },
                                      child: Text(
                                        state.cloudBusy
                                            ? 'Connecting...'
                                            : 'Save Supabase project',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            Switcher(
                              const ['Sign in', 'Create account'],
                              _createAccount ? 1 : 0,
                              (i) => setState(() => _createAccount = i == 1),
                              height: 40,
                            ),
                            const SizedBox(height: 16),
                            AutofillGroup(
                              child: Column(
                                children: [
                                  TextField(
                                    controller: _emailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    autofillHints: const [AutofillHints.email],
                                    textInputAction: TextInputAction.next,
                                    decoration: InputDecoration(
                                      filled: true,
                                      fillColor: paper,
                                      prefixIcon: const Icon(
                                        Icons.mail_outline_rounded,
                                        size: 20,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide.none,
                                      ),
                                      labelText: 'Email',
                                      hintText: 'you@example.com',
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: _passCtrl,
                                    obscureText: _hidePassword,
                                    autofillHints: [
                                      _createAccount
                                          ? AutofillHints.newPassword
                                          : AutofillHints.password,
                                    ],
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) =>
                                        connected && !state.cloudBusy
                                        ? _submit()
                                        : null,
                                    decoration: InputDecoration(
                                      filled: true,
                                      fillColor: paper,
                                      prefixIcon: const Icon(
                                        Icons.lock_outline_rounded,
                                        size: 20,
                                      ),
                                      suffixIcon: IconButton(
                                        onPressed: () => setState(
                                          () => _hidePassword = !_hidePassword,
                                        ),
                                        icon: Icon(
                                          _hidePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          size: 20,
                                        ),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide.none,
                                      ),
                                      labelText: 'Password',
                                      hintText: _createAccount
                                          ? 'At least 6 characters'
                                          : 'Your password',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: !connected || state.cloudBusy
                                  ? null
                                  : _submit,
                              child: Text(
                                state.cloudBusy
                                    ? 'Please wait...'
                                    : _createAccount
                                    ? 'Create account'
                                    : 'Sign in',
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: !connected || state.cloudBusy
                                  ? null
                                  : () => ctrl.sendCloudMagicLink(
                                      _emailCtrl.text,
                                    ),
                              child: const Text(
                                'Or email me a magic sign-in link',
                              ),
                            ),
                            if (!connected)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text(
                                  'Add your Supabase Publishable key above (or configure SUPABASE_PUBLISHABLE_KEY in GitHub Secrets) to sign in.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: muted, fontSize: 12),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (widget.allowOfflineContinue &&
                          Navigator.canPop(context)) ...[
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Use offline on this device only'),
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
