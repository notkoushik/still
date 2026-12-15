import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/still_controller.dart';
import '../../core/theme/design.dart';

class FocusSoundsSheet extends ConsumerWidget {
  const FocusSoundsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audio = ref.watch(stillControllerProvider.select((s) => s.audio));
    final ctrl = ref.read(stillControllerProvider.notifier);
    final activeTrack = audio.track;

    return Padding(
      padding: EdgeInsets.only(
        left: 22,
        right: 22,
        top: 18,
        bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: muted.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Focus Sounds',
                        style: TextStyle(
                          fontFamily: displayFont,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        audio.isPlaying
                            ? 'Playing · ${activeTrack.title}'
                            : 'Royalty-free offline soundscapes',
                        style: const TextStyle(
                          color: muted,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => ctrl.toggleAudio(),
                  icon: Icon(
                    audio.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 20,
                  ),
                  label: Text(audio.isPlaying ? 'Pause' : 'Play'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            for (final track in focusAudioTracks) ...[
              _TrackTile(
                track: track,
                selected: track.id == audio.trackId,
                playing: track.id == audio.trackId && audio.isPlaying,
                onTap: () {
                  if (track.id == audio.trackId && audio.isPlaying) {
                    ctrl.pauseAudio();
                  } else {
                    ctrl.playAudio(track.id);
                  }
                },
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 6),
            Material(
              color: Colors.white.withValues(alpha: 0.72),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.volume_down_rounded,
                          size: 20,
                          color: muted,
                        ),
                        Expanded(
                          child: Slider(
                            value: audio.volume,
                            onChanged: ctrl.setAudioVolume,
                          ),
                        ),
                        const Icon(
                          Icons.volume_up_rounded,
                          size: 20,
                          color: muted,
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text(
                        'Pause when timer stops',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                      subtitle: const Text(
                        'Automatically resume & pause audio with your focus session',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      value: audio.syncWithTimer,
                      onChanged: ctrl.setAudioSyncWithTimer,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    required this.track,
    required this.selected,
    required this.playing,
    required this.onTap,
  });

  final FocusAudioTrack track;
  final bool selected;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? blue.withValues(alpha: 0.45)
        : Colors.white.withValues(alpha: 0.6);
    final bgColor = selected
        ? blue.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.72);

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected
                      ? blue.withValues(alpha: 0.14)
                      : muted.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  playing ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
                  size: 20,
                  color: selected ? blue : muted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: selected ? blue : ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      track.subtitle,
                      style: const TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
              Icon(
                playing
                    ? Icons.pause_circle_filled_rounded
                    : Icons.play_circle_outline_rounded,
                color: selected ? blue : muted,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
