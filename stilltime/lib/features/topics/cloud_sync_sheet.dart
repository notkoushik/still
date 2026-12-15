import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/still_controller.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';

class CloudSyncSheet extends ConsumerStatefulWidget {
  const CloudSyncSheet({super.key});

  @override
  ConsumerState<CloudSyncSheet> createState() => _CloudSyncSheetState();
}

class _CloudSyncSheetState extends ConsumerState<CloudSyncSheet> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _keyCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _passCtrl;

  bool _showProjectConfig = false;
  bool _createAccount = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(stillControllerProvider);
    _urlCtrl = TextEditingController(text: state.effectiveCloudUrl);
    _keyCtrl = TextEditingController(text: state.effectiveCloudKey);
    _emailCtrl = TextEditingController();
    _passCtrl = TextEditingController();
    _showProjectConfig = !state.hasCloudProject;
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(stillControllerProvider);
    final ctrl = ref.read(stillControllerProvider.notifier);
    final signedInEmail = state.cloudUserEmail;
    final lastSync = state.lastCloudSyncAt;

    return Padding(
      padding: EdgeInsets.only(
        left: 22,
        right: 22,
        top: 20,
        bottom:
            24 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cloud Sync',
                        style: TextStyle(
                          fontFamily: displayFont,
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Offline-first backup & multi-device sync via Supabase',
                        style: TextStyle(color: muted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        signedInEmail != null
                            ? Icons.cloud_done_rounded
                            : state.hasCloudProject
                            ? Icons.cloud_queue_rounded
                            : Icons.cloud_off_rounded,
                        color: signedInEmail != null
                            ? emerald
                            : state.hasCloudProject
                            ? blue
                            : muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          signedInEmail != null
                              ? 'Signed in as $signedInEmail'
                              : state.hasCloudProject
                              ? 'Supabase connected · Sign in to sync'
                              : 'Connect your Supabase Project URL & key',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => _showProjectConfig = !_showProjectConfig,
                        ),
                        child: Text(_showProjectConfig ? 'Hide' : 'Project'),
                      ),
                    ],
                  ),
                  if (lastSync != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Last synced: ${dayHeading(midnight(lastSync), state.now)} at ${timeLabel(lastSync)}',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            if (_showProjectConfig) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _urlCtrl,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  labelText: 'Supabase Project URL',
                  hintText: 'https://your-project.supabase.co',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _keyCtrl,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  labelText: 'Publishable key (sb_publishable_...)',
                  hintText: 'sb_publishable_...',
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: state.cloudBusy
                    ? null
                    : () async {
                        final ok = await ctrl.saveCloudConfig(
                          _urlCtrl.text,
                          _keyCtrl.text,
                        );
                        if (ok && mounted) {
                          setState(() => _showProjectConfig = false);
                        }
                      },
                child: Text(
                  state.cloudBusy ? 'Connecting...' : 'Save Supabase project',
                ),
              ),
            ],
            if (state.hasCloudProject && signedInEmail == null) ...[
              const SizedBox(height: 14),
              Switcher(
                const ['Sign in', 'Create account'],
                _createAccount ? 1 : 0,
                (i) => setState(() => _createAccount = i == 1),
                height: 38,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  labelText: 'Email',
                  hintText: 'you@example.com',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  labelText: 'Password',
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: state.cloudBusy
                    ? null
                    : () => _createAccount
                          ? ctrl.signUpCloudPassword(
                              _emailCtrl.text,
                              _passCtrl.text,
                            )
                          : ctrl.signInCloudPassword(
                              _emailCtrl.text,
                              _passCtrl.text,
                            ),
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
                onPressed: state.cloudBusy
                    ? null
                    : () => ctrl.sendCloudMagicLink(_emailCtrl.text),
                child: const Text('Or email me a magic sign-in link'),
              ),
            ] else if (signedInEmail != null) ...[
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Also sync daily phone screen stats',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text(
                  'Uploads aggregated daily & hourly totals (never individual app names)',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                value: state.cloudSyncScreen,
                onChanged: ctrl.setCloudSyncScreen,
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: state.cloudBusy ? null : ctrl.syncWithSupabase,
                icon: state.cloudBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.sync_rounded, size: 18),
                label: Text(state.cloudBusy ? 'Syncing...' : 'Sync now'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: state.cloudBusy
                    ? null
                    : () async {
                        final clear = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Switch account?'),
                            content: const Text(
                              'Clear this device’s local sessions so the next person starts with their own clean workspace?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Keep local & sign out'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Clear local & switch'),
                              ),
                            ],
                          ),
                        );
                        if (clear == null) return;
                        if (clear) {
                          await ctrl.switchAccountAndResetLocal();
                        } else {
                          await ctrl.signOutCloud();
                        }
                      },
                icon: const Icon(Icons.switch_account_outlined, size: 18),
                label: const Text('Switch user / Sign out'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
