import 'package:flutter_meetingsdk/flutter_meetingsdk.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('join state parses ready', () {
    final state = JoinState.fromJson({'status': 'ready', 'reason': 'admitted'});
    expect(state.status, JoinStatus.ready);
    expect(state.reason, JoinReadyReason.admitted);
  });

  test('join state parses approval required', () {
    final state = JoinState.fromJson({'status': 'approval_required'});
    expect(state.status, JoinStatus.approvalRequired);
  });

  test('participant keeps host separate from moderator permission', () {
    final participant = Participant.fromJson({
      'participant_id': 'user-1',
      'is_host': true,
      'permissions': {'moderate': false},
    });
    expect(participant.isHost, isTrue);
    expect(participant.isModerator, isFalse);
  });

  test('network quality parses SFU metrics', () {
    final quality = NetworkQuality.fromJson({
      'participant_id': 'user-1',
      'quality': 'good',
      'score': 87,
      'recommended_action': 'maintain',
      'packet_loss_percent': 1.5,
    });
    expect(quality.quality, 'good');
    expect(quality.score, 87);
    expect(quality.packetLossPercent, 1.5);
  });

  test('transcript response parses segments', () {
    final transcript = TranscriptResponse.fromJson({
      'segments': [
        {
          'id': 'segment-1',
          'transcript_session_id': 'session-1',
          'room_id': 'room-1',
          'participant_id': 'user-1',
          'sequence': 1,
          'text': 'Welcome',
        }
      ]
    });
    expect(transcript.segments, hasLength(1));
    expect(transcript.segments.first.text, 'Welcome');
  });
}
