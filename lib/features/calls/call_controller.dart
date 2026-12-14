import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_meetingsdk/flutter_meetingsdk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../data/providers.dart';

enum CallPhase { idle, connecting, connected, ended, failed }

class CallState {
  const CallState({
    this.phase = CallPhase.idle,
    this.micMuted = false,
    this.elapsed = Duration.zero,
    this.remoteName,
    this.remoteJoined = false,
    this.errorMessage,
    this.messages = const [],
    this.myParticipantId,
  });

  final CallPhase phase;
  final bool micMuted;
  final Duration elapsed;
  final String? remoteName;
  final bool remoteJoined;
  final String? errorMessage;
  final List<ChatMessage> messages;
  final String? myParticipantId;

  CallState copyWith({
    CallPhase? phase,
    bool? micMuted,
    Duration? elapsed,
    String? remoteName,
    bool? remoteJoined,
    String? errorMessage,
    List<ChatMessage>? messages,
    String? myParticipantId,
  }) {
    return CallState(
      phase: phase ?? this.phase,
      micMuted: micMuted ?? this.micMuted,
      elapsed: elapsed ?? this.elapsed,
      remoteName: remoteName ?? this.remoteName,
      remoteJoined: remoteJoined ?? this.remoteJoined,
      errorMessage: errorMessage,
      messages: messages ?? this.messages,
      myParticipantId: myParticipantId ?? this.myParticipantId,
    );
  }
}

/// Joins the DefComm room for [orderId] once (voice, muted or not — chat
/// rides the same room connection) and is shared by the in-call screen and
/// the chat screen, keyed per order so both reuse one live connection.
class CallController extends StateNotifier<CallState> {
  CallController(this._ref, this.orderId) : super(const CallState());

  final Ref _ref;
  final String orderId;

  DefcommMeetingClient? _client;
  Timer? _elapsedTimer;
  DateTime? _connectedAt;
  final List<StreamSubscription<dynamic>> _subs = [];

  Future<void> start({bool micMuted = false}) async {
    if (state.phase == CallPhase.connecting ||
        state.phase == CallPhase.connected) {
      return;
    }
    state = state.copyWith(phase: CallPhase.connecting, errorMessage: null);

    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      state = state.copyWith(
        phase: CallPhase.failed,
        errorMessage: 'Microphone access is needed to call your customer.',
      );
      return;
    }

    try {
      final ticket = await _ref.read(callRepositoryProvider).getTicket(orderId);
      final client = DefcommMeetingClient(participantId: ticket.participantId)
        ..sfuTokenProvider = () async {
          final fresh = await _ref
              .read(callRepositoryProvider)
              .getTicket(orderId);
          return fresh.token;
        };
      _client = client;
      _wireStreams(client);

      // Voice only: prepare audio ourselves so join() never requests the
      // camera (its own prepareMedia path defaults to capturing video too).
      await client.prepareLocalMedia(
        options: LocalMediaOptions(video: false, audioMuted: micMuted),
      );
      await client.join(
        roomCode: ticket.roomCode,
        displayName: ticket.name,
        audioMuted: micMuted,
        prepareMedia: false,
      );

      _connectedAt = DateTime.now();
      state = state.copyWith(
        phase: CallPhase.connected,
        micMuted: micMuted,
        myParticipantId: ticket.participantId,
      );
      _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        state = state.copyWith(
          elapsed: DateTime.now().difference(_connectedAt!),
        );
      });
    } catch (error) {
      debugPrint('Call failed: $error');
      state = state.copyWith(
        phase: CallPhase.failed,
        errorMessage: 'In-app calling isn\'t available right now.',
      );
    }
  }

  void _wireStreams(DefcommMeetingClient client) {
    _subs.add(
      client.participantJoinedStream.listen((p) {
        state = state.copyWith(remoteName: p.name, remoteJoined: true);
      }),
    );
    _subs.add(
      client.participantLeftStream.listen((_) {
        state = state.copyWith(remoteJoined: false);
      }),
    );
    _subs.add(
      client.errorStream.listen((e) {
        if (!e.recoverable) {
          state = state.copyWith(
            phase: CallPhase.failed,
            errorMessage: e.message,
          );
        }
      }),
    );
    _subs.add(
      client.chatMessageStream.listen((m) {
        state = state.copyWith(messages: [...state.messages, m]);
      }),
    );
  }

  Future<void> ensureJoined() {
    if (state.phase == CallPhase.connected ||
        state.phase == CallPhase.connecting) {
      return Future.value();
    }
    // Messaging alone shouldn't start a live mic — join muted.
    return start(micMuted: true);
  }

  Future<void> toggleMic() async {
    final client = _client;
    if (client == null) return;
    await client.toggleMic();
    state = state.copyWith(micMuted: client.isMicrophoneMuted);
  }

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await _client?.sendChatMessage(trimmed);
  }

  Future<void> end() async {
    _elapsedTimer?.cancel();
    final client = _client;
    _client = null;
    await client?.leave();
    await client?.dispose();
    state = state.copyWith(phase: CallPhase.ended);
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    _client?.dispose();
    super.dispose();
  }
}

final callControllerProvider = StateNotifierProvider.autoDispose
    .family<CallController, CallState, String>(
      (ref, orderId) => CallController(ref, orderId),
    );
