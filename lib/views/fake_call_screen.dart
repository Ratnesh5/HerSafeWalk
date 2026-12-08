import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/ringtone_service.dart';

class FakeCallScreen extends StatefulWidget {
  final String callerName;
  final String callerNumber;

  const FakeCallScreen({
    super.key,
    required this.callerName,
    required this.callerNumber,
  });

  @override
  State<FakeCallScreen> createState() => _FakeCallScreenState();
}

class _FakeCallScreenState extends State<FakeCallScreen> {
  bool _isAnswered = false;
  bool _isMuted = false;
  bool _isSpeaker = false;
  int _elapsedSeconds = 0;
  Timer? _callTimer;

  @override
  void initState() {
    super.initState();
    RingtoneService.instance.startRingtone();
  }

  @override
  void dispose() {
    _callTimer?.cancel();
    RingtoneService.instance.stopRingtone();
    super.dispose();
  }

  void _answerCall() {
    unawaited(RingtoneService.instance.stopRingtone());
    setState(() {
      _isAnswered = true;
      _elapsedSeconds = 0;
    });
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  void _endCall() {
    unawaited(RingtoneService.instance.stopRingtone());
    Navigator.of(context).pop();
  }

  String _formatElapsed(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.callerName.trim().isNotEmpty
        ? widget.callerName.trim()[0].toUpperCase()
        : 'M';

    return Scaffold(
      backgroundColor: const Color(0xFF0E1525),
      body: SafeArea(
        child: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF141E36), Color(0xFF0B101D)],
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          child: Column(
            children: [
              Text(
                _isAnswered
                    ? _formatElapsed(_elapsedSeconds)
                    : 'Incoming voice call',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 15,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 36),
              CircleAvatar(
                radius: 52,
                backgroundColor: const Color(0xFF283A63),
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                widget.callerName,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Mobile • ${widget.callerNumber}',
                style: const TextStyle(fontSize: 15, color: Colors.white60),
              ),
              const Spacer(),
              if (_isAnswered) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _CallControlChip(
                      icon: _isMuted ? Icons.mic_off : Icons.mic_none,
                      label: 'Mute',
                      active: _isMuted,
                      onTap: () => setState(() => _isMuted = !_isMuted),
                    ),
                    _CallControlChip(
                      icon: Icons.dialpad,
                      label: 'Keypad',
                      active: false,
                      onTap: () {},
                    ),
                    _CallControlChip(
                      icon: _isSpeaker
                          ? Icons.volume_up
                          : Icons.volume_up_outlined,
                      label: 'Speaker',
                      active: _isSpeaker,
                      onTap: () => setState(() => _isSpeaker = !_isSpeaker),
                    ),
                  ],
                ),
                const SizedBox(height: 44),
                FloatingActionButton.large(
                  heroTag: 'fake_call_end',
                  backgroundColor: const Color(0xFFE53935),
                  foregroundColor: Colors.white,
                  shape: const CircleBorder(),
                  onPressed: _endCall,
                  child: const Icon(Icons.call_end, size: 32),
                ),
              ] else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    GestureDetector(
                      onTap: _endCall,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FloatingActionButton.large(
                            heroTag: 'fake_call_decline',
                            backgroundColor: const Color(0xFFE53935),
                            foregroundColor: Colors.white,
                            shape: const CircleBorder(),
                            onPressed: _endCall,
                            child: const Icon(Icons.call_end, size: 32),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Decline',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: _answerCall,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FloatingActionButton.large(
                            heroTag: 'fake_call_answer',
                            backgroundColor: const Color(0xFF2EBD59),
                            foregroundColor: Colors.white,
                            shape: const CircleBorder(),
                            onPressed: _answerCall,
                            child: const Icon(Icons.call, size: 32),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Answer',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _CallControlChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _CallControlChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? Colors.white : Colors.white.withValues(alpha: 0.12),
            ),
            child: Icon(
              icon,
              color: active ? const Color(0xFF0E1525) : Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
