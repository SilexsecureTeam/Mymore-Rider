import 'package:flutter_webrtc/flutter_webrtc.dart';

enum SfuConnectionState {
  idle,
  connecting,
  joining,
  waitingApproval,
  connected,
  reconnecting,
  leaving,
  disconnected,
}

enum JoinStatus { ready, approvalRequired }

/// PubSub topics currently supported by the DefComm SFU protocol.
enum DefcommPubSubTopic { secureChat, reaction }

enum JoinReadyReason { admitted, open, moderator }

class JoinState {
  const JoinState.ready(this.reason)
      : status = JoinStatus.ready;
  const JoinState.approvalRequired()
      : status = JoinStatus.approvalRequired,
        reason = null;

  final JoinStatus status;
  final JoinReadyReason? reason;

  factory JoinState.fromJson(Map<String, dynamic> json) {
    final status = json['status']?.toString();
    if (status == 'ready') {
      final reason = json['reason']?.toString();
      return JoinState.ready(
        switch (reason) {
          'moderator' => JoinReadyReason.moderator,
          'open' => JoinReadyReason.open,
          _ => JoinReadyReason.admitted,
        },
      );
    }
    return const JoinState.approvalRequired();
  }
}

class Participant {
  Participant({
    required this.id,
    this.name,
    this.isHost = false,
    this.isModerator = false,
    this.permissions,
    this.audioMuted = false,
    this.videoMuted = false,
    this.presence,
    this.isLocal = false,
    this.isPresenter = false,
    this.handRaised = false,
    this.stream,
    this.screenStream,
  });

  final String id;
  final String? name;
  bool isHost;
  bool isModerator;
  dynamic permissions;
  bool audioMuted;
  bool videoMuted;
  final String? presence;
  final bool isLocal;
  bool isPresenter;
  bool handRaised;
  MediaStream? stream;
  MediaStream? screenStream;

  factory Participant.fromJson(Map<String, dynamic> json,
      {String? localId}) {
    final id = (json['participant_id'] ?? json['id']).toString();
    return Participant(
      id: id,
      name: (json['display_name'] ?? json['name'])?.toString(),
      isHost: json['is_host'] == true || json['isHost'] == true,
      isModerator: json['is_moderator'] == true || (json['permissions'] is Map && ((json['permissions'] as Map)['moderate'] == true || (json['permissions'] as Map)['allow_mod'] == true)),
      permissions: json['permissions'],
      audioMuted: json['audio_muted'] == true,
      videoMuted: json['video_muted'] == true,
      presence: json['presence']?.toString(),
      isLocal: id == localId,
      isPresenter: json['is_presenter'] == true,
      handRaised: json['hand_raised'] == true || json['handRaised'] == true,
    );
  }
}

class TrackInfo {
  TrackInfo({
    required this.trackId,
    required this.participantId,
    required this.kind,
    this.source,
    this.raw = const {},
  });

  final String trackId;
  final String participantId;
  final String kind;
  final String? source;
  final Map<String, dynamic> raw;

  factory TrackInfo.fromJson(Map<String, dynamic> json) => TrackInfo(
        trackId: (json['track_id'] ?? json['id']).toString(),
        participantId: (json['participant_id'] ?? json['publisher_id'] ?? '')
            .toString(),
        kind: (json['kind'] ?? '').toString(),
        source: json['source']?.toString(),
        raw: Map<String, dynamic>.from(json),
      );
}

class JoinRequest {
  JoinRequest({
    required this.requestId,
    required this.participantId,
    this.name,
  });

  final String requestId;
  final String participantId;
  final String? name;

  factory JoinRequest.fromJson(Map<String, dynamic> json) => JoinRequest(
        requestId: (json['request_id'] ?? '').toString(),
        participantId: (json['participant_id'] ?? '').toString(),
        name: (json['display_name'] ?? json['name'])?.toString(),
      );
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.senderId,
    this.senderName,
    required this.timestamp,
    this.replyTo,
    this.target,
  });

  final String id;
  final String text;
  final String senderId;
  final String? senderName;
  final DateTime timestamp;
  final Map<String, dynamic>? replyTo;
  final String? target;

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: (json['id'] ?? '').toString(),
        text: (json['text'] ?? json['message'] ?? '').toString(),
        senderId: (json['sender_id'] ?? '').toString(),
        senderName: json['sender_name']?.toString(),
        timestamp: _timestamp(json['timestamp']),
        replyTo: json['reply_to'] is Map
            ? Map<String, dynamic>.from(json['reply_to'] as Map)
            : null,
        target: json['target']?.toString(),
      );
}

class Reaction {
  Reaction({
    required this.id,
    required this.participantId,
    required this.emoji,
    required this.timestamp,
    this.senderName,
  });

  final String id;
  final String participantId;
  final String emoji;
  final DateTime timestamp;
  final String? senderName;

  factory Reaction.fromJson(Map<String, dynamic> json) => Reaction(
        id: (json['id'] ?? '').toString(),
        participantId: (json['participant_id'] ?? '').toString(),
        senderName: json['sender_name']?.toString(),
        emoji: (json['emoji'] ?? '').toString(),
        timestamp: _timestamp(json['timestamp']),
      );
}

class RecordingInfo {
  RecordingInfo({
    this.recordingId,
    this.startedAt,
    this.stoppedAt,
    this.status,
  });

  final String? recordingId;
  final DateTime? startedAt;
  final DateTime? stoppedAt;
  final String? status;

  factory RecordingInfo.fromJson(Map<String, dynamic> json) => RecordingInfo(
        recordingId: json['recording_id']?.toString(),
        startedAt: _nullableTimestamp(json['started_at']),
        stoppedAt: _nullableTimestamp(json['stopped_at']),
        status: json['status']?.toString(),
      );
}

class NetworkQuality {
  const NetworkQuality({
    required this.participantId, required this.quality, required this.score,
    required this.recommendedAction, this.packetLossPercent = 0,
    this.uploadKbps = 0, this.forwardedDropPercent = 0,
    this.queuedPackets = 0, this.packetsReceived = 0, this.packetsLost = 0,
    this.observedAt,
  });
  final String participantId;
  final String quality;
  final double score;
  final String recommendedAction;
  final double packetLossPercent;
  final double uploadKbps;
  final double forwardedDropPercent;
  final int queuedPackets;
  final int packetsReceived;
  final int packetsLost;
  final DateTime? observedAt;
  factory NetworkQuality.fromJson(Map<String, dynamic> json) => NetworkQuality(
    participantId: (json['participant_id'] ?? '').toString(),
    quality: (json['quality'] ?? 'unknown').toString(),
    score: (json['score'] as num?)?.toDouble() ?? 0,
    recommendedAction: (json['recommended_action'] ?? 'maintain').toString(),
    packetLossPercent: (json['packet_loss_percent'] as num?)?.toDouble() ?? 0,
    uploadKbps: (json['upload_kbps'] as num?)?.toDouble() ?? 0,
    forwardedDropPercent: (json['forwarded_drop_percent'] as num?)?.toDouble() ?? 0,
    queuedPackets: (json['queued_packets'] as num?)?.toInt() ?? 0,
    packetsReceived: (json['packets_received'] as num?)?.toInt() ?? 0,
    packetsLost: (json['packets_lost'] as num?)?.toInt() ?? 0,
    observedAt: _nullableTimestamp(json['observed_at']),
  );
}

class TranscriptSegment {
  const TranscriptSegment({required this.id, required this.transcriptSessionId, required this.roomId, required this.participantId, required this.sequence, required this.text, this.speakerName, this.offsetMs, this.startMs, this.endMs, this.createdAt});
  final String id, transcriptSessionId, roomId, participantId, text;
  final int sequence;
  final String? speakerName;
  final int? offsetMs, startMs, endMs;
  final DateTime? createdAt;
  factory TranscriptSegment.fromJson(Map<String,dynamic> j) => TranscriptSegment(
    id: '${j['id'] ?? ''}', transcriptSessionId: '${j['transcript_session_id'] ?? ''}',
    roomId: '${j['room_id'] ?? ''}', participantId: '${j['participant_id'] ?? ''}',
    sequence: (j['sequence'] as num?)?.toInt() ?? 0, text: '${j['text'] ?? ''}',
    speakerName: j['speaker_name']?.toString(), offsetMs: (j['offset_ms'] as num?)?.toInt(),
    startMs: (j['start_ms'] as num?)?.toInt(), endMs: (j['end_ms'] as num?)?.toInt(),
    createdAt: _nullableTimestamp(j['created_at']),
  );
}

class TranscriptSession {
  const TranscriptSession({required this.id, required this.roomId, required this.status, this.startedAt, this.finalizedAt});
  final String id, roomId, status;
  final DateTime? startedAt, finalizedAt;
  factory TranscriptSession.fromJson(Map<String,dynamic> j) => TranscriptSession(
    id: '${j['id'] ?? ''}', roomId: '${j['room_id'] ?? ''}', status: '${j['status'] ?? ''}',
    startedAt: _nullableTimestamp(j['started_at']), finalizedAt: _nullableTimestamp(j['finalized_at']),
  );
}

class MeetingSummary {
  const MeetingSummary({required this.transcriptSessionId, required this.roomId, required this.status,
    this.overview, this.topics = const [], this.decisions = const [], this.actionItems = const [],
    this.importantMoments = const [], this.error, this.createdAt, this.updatedAt});
  final String transcriptSessionId, roomId, status;
  final String? overview, error;
  final List<String> topics, decisions, actionItems;
  final List<Map<String,dynamic>> importantMoments;
  final DateTime? createdAt, updatedAt;
  factory MeetingSummary.fromJson(Map<String,dynamic> j) => MeetingSummary(
    transcriptSessionId: '${j['transcript_session_id'] ?? ''}', roomId: '${j['room_id'] ?? ''}', status: '${j['status'] ?? ''}',
    overview: j['overview']?.toString(), topics: (j['topics'] as List? ?? const []).map((e) => e.toString()).toList(),
    decisions: (j['decisions'] as List? ?? const []).map((e) => e.toString()).toList(),
    actionItems: (j['action_items'] as List? ?? const []).map((e) => e.toString()).toList(),
    importantMoments: (j['important_moments'] as List? ?? const []).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList(),
    error: j['error']?.toString(), createdAt: _nullableTimestamp(j['created_at']), updatedAt: _nullableTimestamp(j['updated_at']),
  );
}

class TranscriptResponse {
  const TranscriptResponse({this.session, this.segments = const [], this.summary});
  final TranscriptSession? session;
  final List<TranscriptSegment> segments;
  final MeetingSummary? summary;
  factory TranscriptResponse.fromJson(Map<String,dynamic> j) => TranscriptResponse(
    session: j['session'] is Map ? TranscriptSession.fromJson(Map<String,dynamic>.from(j['session'])) : null,
    segments: (j['segments'] as List? ?? const []).whereType<Map>().map((e) => TranscriptSegment.fromJson(Map<String,dynamic>.from(e))).toList(),
    summary: j['summary'] is Map ? MeetingSummary.fromJson(Map<String,dynamic>.from(j['summary'])) : null,
  );
}

class MeetingError implements Exception {
  MeetingError(this.code, this.message, {this.raw, this.recoverable = true});
  final String code;
  final String message;
  final dynamic raw;
  final bool recoverable;

  @override
  String toString() => 'MeetingError($code): $message';
}

class LocalMediaOptions {
  const LocalMediaOptions({
    this.audio = true,
    this.video = true,
    this.audioMuted = false,
    this.videoMuted = false,
    this.width = 1280,
    this.height = 720,
  });

  final bool audio;
  final bool video;
  final bool audioMuted;
  final bool videoMuted;
  final int width;
  final int height;
}

DateTime _timestamp(dynamic value) {
  final parsed = _nullableTimestamp(value);
  return parsed ?? DateTime.now();
}

DateTime? _nullableTimestamp(dynamic value) {
  if (value == null) return null;
  if (value is num) {
    final number = value.toInt();
    return DateTime.fromMillisecondsSinceEpoch(
      number < 100000000000 ? number * 1000 : number,
      isUtc: true,
    ).toLocal();
  }
  return DateTime.tryParse(value.toString())?.toLocal();
}
