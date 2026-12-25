import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'models.dart';

class DefcommMeetingClient {
  DefcommMeetingClient({
    String apiBase = 'https://meetingsdk.defcomm.ng/api',
    String wsBase = 'wss://meetingsdk.defcomm.ng/ws',
    String? participantId,
    String? authToken,
    this.autoSubscribe = true,
  })  : apiBase = apiBase.replaceFirst(RegExp(r'/$'), ''),
        wsBase = wsBase.replaceFirst(RegExp(r'/$'), ''),
        participantId = participantId ?? _newId(),
        _authToken = authToken;

  final String apiBase;
  final String wsBase;
  final String participantId;
  final bool autoSubscribe;

  /// Fetches a fresh SFU participant token from our own backend instead of
  /// this SDK's built-in `POST {apiBase}/token`, which DefComm retired. Set
  /// once after construction; called on every `join()` and on every
  /// reconnect, since our tokens are short-lived and must be re-minted.
  Future<String> Function()? sfuTokenProvider;

  String? _authToken;
  String? _sfuToken;
  String? _roomCode;
  String? _resumeToken;
  String? _pendingJoinRequestId;
  String? _displayName;
  String? _avatarUrl;
  bool _desiredAudioMuted = false;
  bool _desiredVideoMuted = false;
  int _requestId = 0;

  WebSocketChannel? _channel;
  StreamSubscription? _socketSubscription;
  Timer? _heartbeat;
  Timer? _reconnectTimer;
  int _reconnectAttempt = 0;
  bool _intentionalClose = false;
  bool _joiningWithResume = false;
  bool _joinCompleted = false;

  RTCPeerConnection? _publisher;
  RTCPeerConnection? _subscriber;
  RTCRtpSender? _audioSender;
  RTCRtpSender? _cameraSender;
  RTCRtpSender? _screenSender;
  RTCRtpTransceiver? _screenTransceiver;
  MediaStream? _localStream;
  MediaStream? _screenStream;

  final Map<String, Participant> _participants = {};
  final Map<String, TrackInfo> _tracks = {};
  final Set<String> _subscribedTracks = {};
  final Map<String, String> _trackToParticipant = {};
  final Map<String, String> _trackToSource = {};
  final Map<String, MediaStream> _remoteStreams = {};
  final Map<String, MediaStream> _remoteScreenStreams = {};
  final Map<String, String> _localTrackIds = {};
  final List<RTCIceCandidate> _publisherIce = [];
  final List<RTCIceCandidate> _subscriberIce = [];
  final List<Map<String, dynamic>> _offerQueue = [];
  bool _subscriberNegotiating = false;
  int _publisherRevision = 0;
  int _screenShareGeneration = 0;

  final _stateController = StreamController<SfuConnectionState>.broadcast();
  final _participantJoinedController = StreamController<Participant>.broadcast();
  final _participantLeftController = StreamController<String>.broadcast();
  final _participantMediaController =
      StreamController<({String participantId, bool audioMuted, bool videoMuted})>.broadcast();
  final _trackPublishedController = StreamController<TrackInfo>.broadcast();
  final _trackUnpublishedController = StreamController<TrackInfo>.broadcast();
  final _remoteTrackController = StreamController<({
    String participantId,
    MediaStream stream,
    MediaStreamTrack track,
    TrackInfo trackInfo,
  })>.broadcast();
  final _screenShareController = StreamController<({
    String participantId,
    MediaStream stream,
    bool started,
  })>.broadcast();
  final _joinRequestController = StreamController<JoinRequest>.broadcast();
  final _joinPendingController = StreamController<String>.broadcast();
  final _joinApprovedController = StreamController<String>.broadcast();
  final _joinRejectedController = StreamController<({String requestId, String? reason})>.broadcast();
  final _joinCanceledController = StreamController<String>.broadcast();
  final _participantRemovedController =
      StreamController<({String participantId, String removedBy})>.broadcast();
  final _permissionsController =
      StreamController<({String participantId, dynamic permissions})>.broadcast();
  final _chatController = StreamController<ChatMessage>.broadcast();
  final _reactionController = StreamController<Reaction>.broadcast();
  final _recordingStartedController = StreamController<RecordingInfo>.broadcast();
  final _recordingStoppedController = StreamController<RecordingInfo>.broadcast();
  final _roomUpdateController = StreamController<Map<String, dynamic>>.broadcast();
  final _errorController = StreamController<MeetingError>.broadcast();
  final _reconnectingController = StreamController<int>.broadcast();
  final _handRaisedController = StreamController<({String participantId, bool raised})>.broadcast();
  final _networkQualityController = StreamController<NetworkQuality>.broadcast();
  final _trackStateController = StreamController<TrackInfo>.broadcast();

  SfuConnectionState _state = SfuConnectionState.idle;

  Stream<SfuConnectionState> get connectionStateStream => _stateController.stream;
  Stream<Participant> get participantJoinedStream => _participantJoinedController.stream;
  Stream<String> get participantLeftStream => _participantLeftController.stream;
  Stream<({String participantId, bool audioMuted, bool videoMuted})>
      get participantMediaStateStream => _participantMediaController.stream;
  Stream<TrackInfo> get trackPublishedStream => _trackPublishedController.stream;
  Stream<TrackInfo> get trackUnpublishedStream => _trackUnpublishedController.stream;
  Stream<({String participantId, MediaStream stream, MediaStreamTrack track, TrackInfo trackInfo})>
      get remoteTrackStream => _remoteTrackController.stream;
  Stream<({String participantId, MediaStream stream, bool started})>
      get screenShareStream => _screenShareController.stream;
  Stream<JoinRequest> get joinRequestStream => _joinRequestController.stream;
  Stream<String> get joinPendingStream => _joinPendingController.stream;
  Stream<String> get joinApprovedStream => _joinApprovedController.stream;
  Stream<({String requestId, String? reason})> get joinRejectedStream =>
      _joinRejectedController.stream;
  Stream<String> get joinRequestCanceledStream => _joinCanceledController.stream;
  Stream<({String participantId, String removedBy})> get participantRemovedStream =>
      _participantRemovedController.stream;
  Stream<({String participantId, dynamic permissions})> get participantPermissionsStream =>
      _permissionsController.stream;
  Stream<ChatMessage> get chatMessageStream => _chatController.stream;
  Stream<Reaction> get reactionStream => _reactionController.stream;
  Stream<RecordingInfo> get recordingStartedStream => _recordingStartedController.stream;
  Stream<RecordingInfo> get recordingStoppedStream => _recordingStoppedController.stream;
  Stream<Map<String, dynamic>> get roomUpdateStream => _roomUpdateController.stream;
  Stream<MeetingError> get errorStream => _errorController.stream;
  Stream<int> get reconnectingStream => _reconnectingController.stream;
  Stream<({String participantId, bool raised})> get handRaisedStream => _handRaisedController.stream;
  Stream<NetworkQuality> get networkQualityStream => _networkQualityController.stream;
  Stream<TrackInfo> get trackStateChangedStream => _trackStateController.stream;

  SfuConnectionState get connectionState => _state;
  String get localParticipantId => participantId;
  MediaStream? get localStream => _localStream;
  MediaStream? get screenStream => _screenStream;
  List<Participant> get participants => List.unmodifiable(_participants.values);
  Participant? getParticipant(String id) => _participants[id];
  MediaStream? remoteStreamFor(String participantId) => _remoteStreams[participantId];
  MediaStream? remoteScreenStreamFor(String participantId) => _remoteScreenStreams[participantId];
  String? get pendingJoinRequestId => _pendingJoinRequestId;
  bool get isLocalHost => _participants[participantId]?.isHost ?? false;
  bool get isLocalModerator => _participants[participantId]?.isModerator ?? false;
  bool get isMicrophoneMuted => _desiredAudioMuted;
  bool get isCameraMuted => _desiredVideoMuted;
  NetworkQuality? _lastNetworkQuality;
  NetworkQuality? get networkQuality => _lastNetworkQuality;

  Future<void> initialize() async {
    await _loadResumeToken(_roomCode);
  }

  Future<void> setAuthToken(String? token) async {
    _authToken = token;
  }

  Future<Map<String, dynamic>> createRoom({
    required String name,
    String description = '',
    int capacity = 20,
    bool isPrivate = false,
  }) {
    return _requestJson(
      '/rooms',
      method: 'POST',
      body: {
        'name': name,
        'description': description,
        'capacity': capacity,
        'is_private': isPrivate,
      },
    );
  }

  Future<Map<String, dynamic>> getRoom(String roomCode) =>
      _requestJson('/rooms/${Uri.encodeComponent(roomCode)}');

  Future<JoinState> getJoinState(String roomCode) async {
    final data = await _requestJson('/rooms/${Uri.encodeComponent(roomCode)}/join-state');
    return JoinState.fromJson(data);
  }

  Future<Map<String, dynamic>> deleteRoom(String roomCode) =>
      _requestJson('/rooms/${Uri.encodeComponent(roomCode)}', method: 'DELETE');

  Future<Map<String, dynamic>> getModerators(String roomCode) =>
      _requestJson('/rooms/${Uri.encodeComponent(roomCode)}/moderators');

  Future<Map<String, dynamic>> addModerator(String roomCode, String userId) =>
      _requestJson(
        '/rooms/${Uri.encodeComponent(roomCode)}/moderators',
        method: 'POST',
        body: {'user_id': userId},
      );

  Future<Map<String, dynamic>> removeModerator(String roomCode, String userId) =>
      _requestJson(
        '/rooms/${Uri.encodeComponent(roomCode)}/moderators/${Uri.encodeComponent(userId)}',
        method: 'DELETE',
      );

  Future<void> prepareLocalMedia({LocalMediaOptions options = const LocalMediaOptions()}) async {
    if (_localStream != null) return;
    _localStream = await navigator.mediaDevices.getUserMedia({
      'audio': options.audio
          ? {
              'echoCancellation': true,
              'noiseSuppression': true,
              'autoGainControl': true,
            }
          : false,
      'video': options.video
          ? {
              'width': {'ideal': options.width},
              'height': {'ideal': options.height},
            }
          : false,
    });
    for (final track in _localStream!.getAudioTracks()) {
      track.enabled = !options.audioMuted;
    }
    for (final track in _localStream!.getVideoTracks()) {
      track.enabled = !options.videoMuted;
    }
    _desiredAudioMuted = options.audioMuted;
    _desiredVideoMuted = options.videoMuted;
  }

  Future<void> join({
    required String roomCode,
    required String displayName,
    String? avatarUrl,
    bool audioMuted = false,
    bool videoMuted = false,
    bool prepareMedia = true,
  }) async {
    if (roomCode.trim().isEmpty || displayName.trim().isEmpty) {
      throw ArgumentError('roomCode and displayName are required');
    }
    if (_state == SfuConnectionState.connected && _roomCode == roomCode) return;
    if (_roomCode != null && _roomCode != roomCode) {
      throw StateError('Leave the current meeting before joining another room.');
    }

    _roomCode = roomCode.trim();
    _displayName = displayName;
    _avatarUrl = avatarUrl;
    _desiredAudioMuted = audioMuted;
    _desiredVideoMuted = videoMuted;
    await _loadResumeToken(_roomCode);
    if (prepareMedia) {
      await prepareLocalMedia(
        options: LocalMediaOptions(
          audioMuted: audioMuted,
          videoMuted: videoMuted,
        ),
      );
    }

    if (sfuTokenProvider != null) {
      _sfuToken = await sfuTokenProvider!();
    } else {
      final tokenResponse = await _requestJson(
        '/token',
        method: 'POST',
        body: {
          'room_code': _roomCode,
          'user_id': participantId,
          'display_name': displayName,
          'avatar_url': avatarUrl,
        },
      );
      _sfuToken = tokenResponse['token']?.toString();
    }
    if (_sfuToken == null || _sfuToken!.isEmpty) {
      throw MeetingError('TOKEN_MISSING', 'Token endpoint returned no token.');
    }
    await _connectSocket();
  }

  Future<void> leave() async {
    _setState(SfuConnectionState.leaving);
    _intentionalClose = true;
    _heartbeat?.cancel();
    _reconnectTimer?.cancel();
    if (_isSocketOpen) {
      _send({'type': 'leave'});
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    try {
      await _channel?.sink.close(1000, 'client_leave');
    } catch (_) {}
    await _closePeerConnections();
    await _disposeStreams(stopLocal: true);
    _participants.clear();
    _tracks.clear();
    _remoteStreams.clear();
    _remoteScreenStreams.clear();
    _subscribedTracks.clear();
    _pendingJoinRequestId = null;
    _sfuToken = null;
    _roomCode = null;
    _resumeToken = null;
    _joinCompleted = false;
    _setState(SfuConnectionState.disconnected);
  }

  Future<void> publish({bool audio = true, bool video = true}) async {
    if (_publisher == null) {
      throw StateError('Meeting is not connected.');
    }
    if (_localStream == null) {
      await prepareLocalMedia(options: LocalMediaOptions(audio: audio, video: video));
    }
    await _publishExistingTracks(audio: audio, video: video);
  }

  Future<void> setMicrophoneMuted(bool muted) async {
    _desiredAudioMuted = muted;
    for (final track in _localStream?.getAudioTracks() ?? const <MediaStreamTrack>[]) {
      track.enabled = !muted;
    }
    _send({
      'type': 'set_media_state',
      'payload': {
        'audio_muted': muted,
        'video_muted': _desiredVideoMuted,
      },
    });
    final id = _localTrackIds['audio'];
    if (id != null) _send({'type': 'track_state', 'payload': {'track_id': id, 'muted': muted}});
  }

  Future<void> setCameraMuted(bool muted) async {
    _desiredVideoMuted = muted;
    for (final track in _localStream?.getVideoTracks() ?? const <MediaStreamTrack>[]) {
      track.enabled = !muted;
    }
    _send({
      'type': 'set_media_state',
      'payload': {
        'audio_muted': _desiredAudioMuted,
        'video_muted': muted,
      },
    });
    final id = _localTrackIds['camera'];
    if (id != null) _send({'type': 'track_state', 'payload': {'track_id': id, 'muted': muted}});
  }

  Future<void> toggleMic() => setMicrophoneMuted(!_desiredAudioMuted);
  Future<void> toggleCamera() => setCameraMuted(!_desiredVideoMuted);
  Future<void> toggleCam() => toggleCamera();

  Future<void> startScreenShare() async {
    if (_publisher == null || _screenSender == null || _screenTransceiver == null) {
      throw StateError('Publisher is not ready.');
    }
    final generation = ++_screenShareGeneration;
    _screenStream = await navigator.mediaDevices.getDisplayMedia({
      'video': true,
      'audio': false,
    });
    final screenTrack = _screenStream!.getVideoTracks().firstOrNull;
    if (screenTrack == null) throw StateError('No screen video track was returned.');
    await _screenSender!.replaceTrack(screenTrack);
    await _screenTransceiver!.setDirection(TransceiverDirection.SendOnly);
    _send({'type': 'start_screen_share'});
    await _renegotiatePublisher();
    screenTrack.onEnded = () {
      if (generation == _screenShareGeneration) unawaited(stopScreenShare());
    };
  }

  Future<void> stopScreenShare() async {
    ++_screenShareGeneration;
    try {
      await _screenSender?.replaceTrack(null);
    } catch (_) {}
    try {
      await _screenTransceiver?.setDirection(TransceiverDirection.Inactive);
    } catch (_) {}
    await _renegotiatePublisher();
    _send({'type': 'stop_screen_share'});
    for (final track in _screenStream?.getTracks() ?? const <MediaStreamTrack>[]) {
      await track.stop();
    }
    _screenStream = null;
  }

  Future<void> sendChatMessage(
    String message, {
    Map<String, dynamic>? replyTo,
    String? target,
  }) async {
    _ensureSocket();
    _send({
      'type': 'send_chat',
      'payload': {
        'message': message,
        'reply_to': replyTo,
        'target': target,
      },
    });
  }

  Future<void> sendReaction(String emoji) async {
    _ensureSocket();
    _send({'type': 'send_reaction', 'payload': {'emoji': emoji}});
  }

  Future<void> approveJoinRequest(String requestId) async {
    _ensureSocket();
    _send({'type': 'approve_join', 'payload': {'request_id': requestId}});
  }

  Future<void> rejectJoinRequest(String requestId, {String? reason}) async {
    _ensureSocket();
    _send({'type': 'reject_join', 'payload': {'request_id': requestId, 'reason': reason}});
  }

  Future<void> cancelJoinRequest([String? requestId]) async {
    final id = requestId ?? _pendingJoinRequestId;
    if (id == null) return;
    _ensureSocket();
    _send({'type': 'cancel_join_request', 'payload': {'request_id': id}});
    _pendingJoinRequestId = null;
  }

  Future<void> muteAllAudio() async {
    _ensureSocket();
    _send({'type': 'mute_all_audio'});
  }

  Future<void> muteParticipant(String targetParticipantId) async {
    _ensureSocket();
    _send({'type': 'mute_participant', 'payload': {'participant_id': targetParticipantId}});
  }

  Future<void> removeParticipant(String targetParticipantId) async {
    _ensureSocket();
    _send({'type': 'remove_participant', 'payload': {'participant_id': targetParticipantId}});
  }

  /// Raise or lower the local participant hand in the meeting.
  Future<void> setHandRaised(bool raised) async {
    _localHandRaised = raised;
    final local = _participants[participantId];
    if (local != null) local.handRaised = raised;
    _ensureSocket();
    _send({'type': 'set_hand_raised', 'payload': {'raised': raised}});
  }

  /// Convenience method for toggling the current hand state.
  bool _localHandRaised = false;
  Future<void> toggleHandRaised() => setHandRaised(!_localHandRaised);

  /// Compatibility bridge matching React SDK's typed PubSub topics.
  /// The current SFU protocol transports these topics as native chat/reaction events.
  Future<void> publishPubSub(DefcommPubSubTopic topic, Map<String, dynamic> data) async {
    switch (topic) {
      case DefcommPubSubTopic.secureChat:
        final message = data['message']?.toString() ?? '';
        if (message.trim().isEmpty) throw ArgumentError('message is required');
        await sendChatMessage(message, replyTo: data['reply_to'] is Map ? Map<String,dynamic>.from(data['reply_to']) : null, target: data['target']?.toString());
        return;
      case DefcommPubSubTopic.reaction:
        final emoji = data['emoji']?.toString() ?? '';
        if (emoji.isEmpty) throw ArgumentError('emoji is required');
        await sendReaction(emoji);
        return;
      default:
        throw ArgumentError.value(topic, 'topic', 'Unsupported PubSub topic');
    }
  }

  Future<List<MediaDeviceInfo>> getMediaDevices() async => navigator.mediaDevices.enumerateDevices();

  Future<MediaStreamTrack> selectCamera(String deviceId) async {
    if (deviceId.isEmpty) throw ArgumentError('deviceId is required');
    final stream = await navigator.mediaDevices.getUserMedia({'audio': false, 'video': {'deviceId': {'exact': deviceId}}});
    final next = stream.getVideoTracks().firstOrNull;
    if (next == null) { for (final track in stream.getTracks()) { await track.stop(); } throw StateError('Selected camera returned no video track.'); }
    final current = _localStream?.getVideoTracks().firstOrNull;
    next.enabled = current?.enabled ?? !_desiredVideoMuted;
    if (_localStream == null) _localStream = await createLocalMediaStream('defcomm-local');
    if (current != null) { await _localStream!.removeTrack(current); await current.stop(); }
    await _localStream!.addTrack(next);
    await _cameraSender?.replaceTrack(next);
    return next;
  }

  Future<MediaStreamTrack> selectMicrophone(String deviceId) async {
    if (deviceId.isEmpty) throw ArgumentError('deviceId is required');
    final stream = await navigator.mediaDevices.getUserMedia({'audio': {'deviceId': {'exact': deviceId}, 'echoCancellation': true, 'noiseSuppression': true, 'autoGainControl': true}, 'video': false});
    final next = stream.getAudioTracks().firstOrNull;
    if (next == null) { for (final track in stream.getTracks()) { await track.stop(); } throw StateError('Selected microphone returned no audio track.'); }
    final current = _localStream?.getAudioTracks().firstOrNull;
    next.enabled = current?.enabled ?? !_desiredAudioMuted;
    if (_localStream == null) _localStream = await createLocalMediaStream('defcomm-local');
    if (current != null) { await _localStream!.removeTrack(current); await current.stop(); }
    await _localStream!.addTrack(next);
    await _audioSender?.replaceTrack(next);
    return next;
  }

  Future<TranscriptResponse> getTranscript(String roomCode, {String? sessionId}) async {
    final query = sessionId == null ? '' : '?session_id=${Uri.encodeQueryComponent(sessionId)}';
    final data = await _requestJson('/rooms/${Uri.encodeComponent(roomCode)}/transcript$query');
    return TranscriptResponse.fromJson(data);
  }

  Future<MeetingSummary?> getMeetingSummary(String roomCode, String sessionId) async {
    final data = await _requestJson('/rooms/${Uri.encodeComponent(roomCode)}/transcript/${Uri.encodeComponent(sessionId)}/summary');
    return data['summary'] is Map ? MeetingSummary.fromJson(Map<String,dynamic>.from(data['summary'])) : null;
  }

  Future<void> startRecording() async {
    _ensureSocket();
    _send({'type': 'start_recording'});
  }

  Future<void> stopRecording() async {
    _ensureSocket();
    _send({'type': 'stop_recording'});
  }

  Future<Map<String, dynamic>> getRecordingStatus() => _requestJson(
        '/rooms/${Uri.encodeComponent(_roomCode ?? '')}/recording',
        extraToken: _sfuToken,
      );

  Future<void> dispose() async {
    await leave();
    await Future.wait([
      _stateController.close(),
      _participantJoinedController.close(),
      _participantLeftController.close(),
      _participantMediaController.close(),
      _trackPublishedController.close(),
      _trackUnpublishedController.close(),
      _remoteTrackController.close(),
      _screenShareController.close(),
      _joinRequestController.close(),
      _joinPendingController.close(),
      _joinApprovedController.close(),
      _joinRejectedController.close(),
      _joinCanceledController.close(),
      _participantRemovedController.close(),
      _permissionsController.close(),
      _chatController.close(),
      _reactionController.close(),
      _recordingStartedController.close(),
      _recordingStoppedController.close(),
      _roomUpdateController.close(),
      _errorController.close(),
      _reconnectingController.close(),
      _handRaisedController.close(),
      _networkQualityController.close(),
      _trackStateController.close(),
    ]);
  }

  bool get _isSocketOpen => _channel != null;

  Future<void> _connectSocket() async {
    _intentionalClose = false;
    _setState(_reconnectAttempt > 0
        ? SfuConnectionState.reconnecting
        : SfuConnectionState.connecting);
    await _socketSubscription?.cancel();
    try {
      final uri = Uri.parse('$wsBase?access_token=${Uri.encodeComponent(_sfuToken!)}');
      final channel = WebSocketChannel.connect(uri);
      _channel = channel;
      await channel.ready;
      _startHeartbeat();
      _setState(SfuConnectionState.joining);
      _joiningWithResume = _resumeToken != null;
      _joinCompleted = false;
      _send({
        'type': 'join',
        if (_pendingJoinRequestId != null) 'request_id': _pendingJoinRequestId,
        'payload': {
          'token': _sfuToken,
          'room_code': _roomCode,
          'resume_token': _resumeToken,
          'display_name': _displayName,
          'avatar_url': _avatarUrl,
          'audio_muted': _desiredAudioMuted,
          'video_muted': _desiredVideoMuted,
        },
      });
      _socketSubscription = channel.stream.listen(
        (data) async {
          try {
            final message = jsonDecode(data is String ? data : utf8.decode(data as List<int>))
                as Map<String, dynamic>;
            await _handleServerMessage(message);
          } catch (error, stack) {
            _emitError('SIGNALING_MESSAGE_ERROR', '$error', raw: stack);
          }
        },
        onError: (Object error, StackTrace stack) {
          _emitError('WEBSOCKET_ERROR', '$error', raw: stack);
        },
        onDone: _handleSocketClosed,
        cancelOnError: false,
      );
    } catch (error, stack) {
      _emitError('WEBSOCKET_CONNECT_FAILED', '$error', raw: stack);
      _scheduleReconnect();
      rethrow;
    }
  }

  Future<void> _handleServerMessage(Map<String, dynamic> message) async {
    final type = message['type']?.toString();
    final payload = message['payload'] is Map
        ? Map<String, dynamic>.from(message['payload'] as Map)
        : <String, dynamic>{};
    switch (type) {
      case 'joined':
        await _handleJoined(payload);
        return;
      case 'left':
        return;
      case 'join_pending':
        final id = (payload['request_id'] ?? message['request_id'])?.toString();
        if (id == null || id.isEmpty) return;
        _pendingJoinRequestId = id;
        _setState(SfuConnectionState.waitingApproval);
        _joinPendingController.add(id);
        return;
      case 'join_approved':
        final id = (payload['request_id'] ?? message['request_id'])?.toString();
        if (id == null || id.isEmpty) return;
        _pendingJoinRequestId = id;
        _joinApprovedController.add(id);
        if (_isSocketOpen) {
          _setState(SfuConnectionState.joining);
          _send({
            'type': 'join',
            'request_id': id,
            'payload': {
              'token': _sfuToken,
              'room_code': _roomCode,
              'resume_token': _resumeToken,
              'display_name': _displayName,
              'avatar_url': _avatarUrl,
              'audio_muted': _desiredAudioMuted,
              'video_muted': _desiredVideoMuted,
            },
          });
        }
        return;
      case 'join_rejected':
        final id = (payload['request_id'] ?? message['request_id'] ?? '').toString();
        _joinRejectedController.add((requestId: id, reason: payload['reason']?.toString()));
        _pendingJoinRequestId = null;
        return;
      case 'join_requested':
      case 'join_request':
        _joinRequestController.add(JoinRequest.fromJson(
          payload['request'] is Map
              ? Map<String, dynamic>.from(payload['request'] as Map)
              : payload,
        ));
        return;
      case 'join_request_canceled':
        final id = (payload['request_id'] ?? message['request_id'] ?? '').toString();
        _joinCanceledController.add(id);
        return;
      case 'participant_joined':
        final raw = payload['participant'] is Map
            ? Map<String, dynamic>.from(payload['participant'] as Map)
            : payload;
        final p = Participant.fromJson(raw, localId: participantId);
        if (p.id == participantId) return;
        _participants[p.id] = p;
        _participantJoinedController.add(p);
        return;
      case 'participant_left':
        final id = payload['participant_id']?.toString();
        if (id == null) return;
        _participants.remove(id);
        await _removeRemoteParticipant(id);
        _participantLeftController.add(id);
        return;
      case 'participant_removed':
        final id = payload['participant_id']?.toString();
        if (id == null) return;
        final removedBy = payload['removed_by']?.toString() ?? '';
        _participants.remove(id);
        await _removeRemoteParticipant(id);
        _participantRemovedController.add((participantId: id, removedBy: removedBy));
        if (id == participantId) await leave();
        return;
      case 'participant_permissions_changed':
        final id = payload['participant_id']?.toString();
        if (id != null) {
          final participant = _participants[id];
          final permissions = payload['permissions'] ?? participant?.permissions;
          final isHost = payload['is_host'] == null ? (participant?.isHost ?? false) : payload['is_host'] == true;
          if (participant != null) {
            participant.permissions = permissions;
            participant.isHost = isHost;
            participant.isModerator = permissions is Map && (permissions['moderate'] == true || permissions['allow_mod'] == true);
          }
          if (id == participantId) {
            _participants[id] = participant ?? Participant(id: id, isLocal: true, isHost: isHost,
              isModerator: permissions is Map && (permissions['moderate'] == true || permissions['allow_mod'] == true), permissions: permissions);
          }
          _permissionsController.add((participantId: id, permissions: {'permissions': permissions, 'is_host': isHost}));
        }
        return;
      case 'participant_media_state':
        final id = payload['participant_id']?.toString();
        if (id != null) {
          final audio = payload['audio_muted'] == true;
          final video = payload['video_muted'] == true;
          final p = _participants[id];
          if (p != null) {
            p.audioMuted = audio;
            p.videoMuted = video;
          }
          _participantMediaController.add((participantId: id, audioMuted: audio, videoMuted: video));
        }
        return;
      case 'track_published':
        final raw = payload['track'] is Map
            ? Map<String, dynamic>.from(payload['track'] as Map)
            : payload;
        final track = TrackInfo.fromJson(raw);
        _rememberTrack(track);
        _trackPublishedController.add(track);
        if (autoSubscribe && track.participantId != participantId) {
          await _subscribe([track.trackId]);
        }
        return;
      case 'track_unpublished':
        final raw = payload['track'] is Map
            ? Map<String, dynamic>.from(payload['track'] as Map)
            : payload;
        final trackId = raw['track_id']?.toString();
        if (trackId != null) {
          final track = _tracks.remove(trackId);
          _subscribedTracks.remove(trackId);
          if (track != null) _trackUnpublishedController.add(track);
        }
        return;
      case 'track_state_changed':
        final raw = payload['track'] is Map ? Map<String,dynamic>.from(payload['track']) : payload;
        final trackId = (payload['track_id'] ?? raw['track_id'])?.toString();
        if (trackId != null) {
          final existing = _tracks[trackId];
          final merged = <String,dynamic>{...?existing?.raw, ...raw, 'track_id': trackId,
            'participant_id': payload['participant_id'] ?? raw['participant_id'] ?? existing?.participantId,
            'kind': payload['kind'] ?? raw['kind'] ?? existing?.kind ?? 'video',
            'muted': payload['muted'] == true};
          final info = TrackInfo.fromJson(merged);
          _rememberTrack(info);
          _trackStateController.add(info);
        }
        return;
      case 'ice_candidate':
      case 'publisher_ice_candidate':
      case 'subscriber_ice_candidate':
        await _handleIce(payload, type);
        return;
      case 'publish_answer':
        if (_publisher != null) {
          await _publisher!.setRemoteDescription(RTCSessionDescription(payload['sdp']?.toString() ?? '', 'answer'));
          await _flushIce(_publisherIce, _publisher!);
        }
        return;
      case 'subscribe_offer':
        _offerQueue.add(payload);
        if (!_subscriberNegotiating) await _processOfferQueue();
        return;
      case 'recording_started':
        final info = RecordingInfo.fromJson(payload);
        _recordingStartedController.add(info);
        return;
      case 'recording_stopped':
        final info = RecordingInfo.fromJson(payload);
        _recordingStoppedController.add(info);
        return;
      case 'chat_message':
        _chatController.add(ChatMessage.fromJson(payload['message'] is Map
            ? Map<String, dynamic>.from(payload['message'] as Map)
            : payload));
        return;
      case 'reaction':
        _reactionController.add(Reaction.fromJson(payload['reaction'] is Map
            ? Map<String, dynamic>.from(payload['reaction'] as Map)
            : payload));
        return;
      case 'hand_raised':
        final id = (payload['participant_id'] ?? payload['participantId'] ?? '').toString();
        if (id.isNotEmpty) {
          final raised = payload['raised'] == true;
          if (id == participantId) _localHandRaised = raised;
          final participant = _participants[id];
          if (participant != null) participant.handRaised = raised;
          _handRaisedController.add((participantId: id, raised: raised));
        }
        return;
      case 'network_quality':
        final raw = payload['quality'] is Map ? Map<String,dynamic>.from(payload['quality']) : payload;
        final quality = NetworkQuality.fromJson({...raw, 'participant_id': raw['participant_id'] ?? participantId});
        _lastNetworkQuality = quality;
        _networkQualityController.add(quality);
        return;
      case 'screen_share_started':
        return;
      case 'screen_share_stopped':
        final id = payload['participant_id']?.toString();
        if (id != null) {
          final stream = _remoteScreenStreams.remove(id);
          if (stream != null) _screenShareController.add((participantId: id, stream: stream, started: false));
        }
        return;
      case 'room_state':
        _roomUpdateController.add(payload);
        return;
      case 'error':
        _emitError(
          payload['code']?.toString() ?? 'SFU_ERROR',
          payload['message']?.toString() ?? 'SFU returned an error.',
          raw: payload,
        );
        return;
    }
  }

  Future<void> _handleJoined(Map<String, dynamic> payload) async {
    final resumed = _joiningWithResume;
    _joiningWithResume = false;
    final iceServers = (payload['ice_servers'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        const <Map<String, dynamic>>[];
    _resumeToken = (payload['resume_token'] ?? payload['resumeToken'] ?? _resumeToken)?.toString();
    if (_roomCode != null && _resumeToken != null) await _saveResumeToken(_roomCode!, _resumeToken!);

    _participants.clear();
    final participantRows = (payload['participants'] as List? ?? const []).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList();
    final localRow = participantRows.where((row) => (row['participant_id'] ?? row['id'])?.toString() == participantId).firstOrNull;
    final local = localRow != null
        ? Participant.fromJson(localRow, localId: participantId)
        : Participant(id: participantId, name: _displayName, isLocal: true, isHost: payload['is_host'] == true, isModerator: payload['permissions'] is Map && payload['permissions']['moderate'] == true, permissions: payload['permissions']);
    _participants[participantId] = local;
    _localHandRaised = local.handRaised;
    _tracks.clear();
    _subscribedTracks.clear();
    _trackToParticipant.clear();
    _trackToSource.clear();
    _localTrackIds.clear();

    for (final raw in participantRows) {
      final p = Participant.fromJson(raw, localId: participantId);
      if (!p.isLocal) _participants[p.id] = p;
    }
    for (final raw in (payload['tracks'] as List? ?? const [])) {
      if (raw is Map) _rememberTrack(TrackInfo.fromJson(Map<String, dynamic>.from(raw)));
    }

    await _initializePeerConnections(iceServers);
    if (payload['recording'] is Map && payload['recording']['status'] == 'recording') {
      _recordingStartedController.add(RecordingInfo.fromJson(Map<String,dynamic>.from(payload['recording'])));
    }
    _setState(SfuConnectionState.connected);
    _joinCompleted = true;

    if (_localStream != null) await _publishExistingTracks();
    if (autoSubscribe) {
      final ids = _tracks.values
          .where((t) => t.participantId != participantId)
          .map((t) => t.trackId)
          .toList();
      if (ids.isNotEmpty) await _subscribe(ids);
    }
    for (final p in _participants.values) {
      _participantJoinedController.add(p);
    }
    for (final raw in (payload['chat_history'] as List? ?? const [])) {
      if (raw is Map) _chatController.add(ChatMessage.fromJson(Map<String, dynamic>.from(raw)));
    }
    _roomUpdateController.add(payload);
    _reconnectAttempt = resumed ? 0 : 0;
  }

  Future<void> _initializePeerConnections(List<Map<String, dynamic>> iceServers) async {
    await _closePeerConnections();
    final configuration = {
      'iceServers': iceServers.isEmpty
          ? [
              {'urls': ['stun:stun.l.google.com:19302']},
              {'urls': ['stun:stun1.l.google.com:19302']},
            ]
          : iceServers,
      'sdpSemantics': 'unified-plan',
    };
    _publisher = await createPeerConnection(configuration);
    _subscriber = await createPeerConnection(configuration);

    final audio = await _publisher!.addTransceiver(
      kind: RTCRtpMediaType.RTCRtpMediaTypeAudio,
      init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendOnly),
    );
    final camera = await _publisher!.addTransceiver(
      kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
      init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendOnly),
    );
    final screen = await _publisher!.addTransceiver(
      kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
      init: RTCRtpTransceiverInit(direction: TransceiverDirection.Inactive),
    );
    _audioSender = audio.sender;
    _cameraSender = camera.sender;
    _screenSender = screen.sender;
    _screenTransceiver = screen;

    _publisher!.onIceCandidate = (candidate) => _sendCandidate('publisher', candidate);
    _subscriber!.onIceCandidate = (candidate) => _sendCandidate('subscriber', candidate);
    _publisher!.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _emitError('PUBLISHER_CONNECTION_FAILED', 'Publisher peer connection failed.');
      }
    };
    _subscriber!.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _emitError('SUBSCRIBER_CONNECTION_FAILED', 'Subscriber peer connection failed.');
      }
    };
    _subscriber!.onTrack = (event) => unawaited(_handleRemoteTrack(event));
  }

  Future<void> _publishExistingTracks({bool audio = true, bool video = true}) async {
    if (_localStream == null || _publisher == null) return;
    final audioTrack = _localStream!.getAudioTracks().firstOrNull;
    final videoTrack = _localStream!.getVideoTracks().firstOrNull;
    if (_audioSender != null) await _audioSender!.replaceTrack(audio && audioTrack != null ? audioTrack : null);
    if (_cameraSender != null) await _cameraSender!.replaceTrack(video && videoTrack != null ? videoTrack : null);
    await _renegotiatePublisher();
  }

  Future<void> _renegotiatePublisher() async {
    if (_publisher == null || !_isSocketOpen) return;
    final offer = await _publisher!.createOffer();
    await _publisher!.setLocalDescription(offer);
    final local = await _publisher!.getLocalDescription();
    final sdp = local?.sdp;
    if (sdp == null) return;
    _send({
      'type': 'publish_offer',
      'payload': {'revision': ++_publisherRevision, 'sdp': sdp},
    });
  }

  Future<void> _handleRemoteTrack(RTCTrackEvent event) async {
    final trackId = _normalizeTrackId(event.track.id);
    final info = _tracks[trackId] ?? _tracks[event.streams.firstOrNull?.id];
    if (info == null || info.participantId.isEmpty) return;
    final participantId = info.participantId;
    final source = (info.source ?? _trackToSource[info.trackId] ?? '').toLowerCase();

    if (source == 'screen' || source == 'screen_share') {
      var stream = _remoteScreenStreams[participantId];
      if (stream == null) {
        stream = await createLocalMediaStream('screen-$participantId');
        _remoteScreenStreams[participantId] = stream;
      }
      for (final old in stream.getVideoTracks()) {
        if (old.id != event.track.id) {
          await stream.removeTrack(old);
          await old.stop();
        }
      }
      if (!stream.getTracks().any((t) => t.id == event.track.id)) await stream.addTrack(event.track);
      _screenShareController.add((participantId: participantId, stream: stream, started: true));
      _remoteTrackController.add((participantId: participantId, stream: stream, track: event.track, trackInfo: info));
      return;
    }

    var stream = _remoteStreams[participantId];
    if (stream == null) {
      stream = await createLocalMediaStream('remote-$participantId');
      _remoteStreams[participantId] = stream;
    }
    for (final old in stream.getTracks()) {
      if (old.kind == event.track.kind && old.id != event.track.id) {
        await stream.removeTrack(old);
        await old.stop();
      }
    }
    if (!stream.getTracks().any((t) => t.id == event.track.id)) await stream.addTrack(event.track);
    final sourceInfo = TrackInfo(
      trackId: info.trackId,
      participantId: participantId,
      kind: event.track.kind ?? info.kind,
      source: event.track.kind == 'audio' ? 'audio' : 'camera',
      raw: info.raw,
    );
    _remoteTrackController.add((participantId: participantId, stream: stream, track: event.track, trackInfo: sourceInfo));
  }

  Future<void> _subscribe(List<String> trackIds) async {
    final ids = trackIds.where((id) => id.isNotEmpty && !_subscribedTracks.contains(id)).toSet().toList();
    if (ids.isEmpty || !_isSocketOpen) return;
    _subscribedTracks.addAll(ids);
    _send({'type': 'subscribe', 'payload': {'track_ids': ids}});
  }

  Future<void> _processOfferQueue() async {
    if (_subscriber == null) return;
    while (_offerQueue.isNotEmpty) {
      _subscriberNegotiating = true;
      final offer = _offerQueue.removeAt(0);
      try {
        await _subscriber!.setRemoteDescription(RTCSessionDescription(offer['sdp']?.toString() ?? '', 'offer'));
        await _flushIce(_subscriberIce, _subscriber!);
        final answer = await _subscriber!.createAnswer();
        await _subscriber!.setLocalDescription(answer);
        final local = await _subscriber!.getLocalDescription();
        if (local?.sdp != null) {
          _send({
            'type': 'subscribe_answer',
            'payload': {'revision': offer['revision'], 'sdp': local!.sdp},
          });
        }
      } catch (error, stack) {
        _emitError('SUBSCRIBER_NEGOTIATION_FAILED', '$error', raw: stack);
      } finally {
        _subscriberNegotiating = false;
      }
    }
  }

  Future<void> _handleIce(Map<String, dynamic> payload, String? type) async {
    final peer = (payload['peer'] ?? (type == 'publisher_ice_candidate' ? 'publisher' : 'subscriber')).toString();
    final candidate = RTCIceCandidate(
      payload['candidate']?.toString(),
      payload['sdp_mid']?.toString() ?? payload['sdpMid']?.toString(),
      (payload['sdp_mline_index'] ?? payload['sdpMLineIndex']) as int?,
    );
    final pc = peer == 'publisher' ? _publisher : _subscriber;
    final queue = peer == 'publisher' ? _publisherIce : _subscriberIce;
    if (pc == null) {
      queue.add(candidate);
      return;
    }
    try {
      await pc.addCandidate(candidate);
    } catch (_) {
      queue.add(candidate);
    }
  }

  Future<void> _flushIce(List<RTCIceCandidate> queue, RTCPeerConnection pc) async {
    while (queue.isNotEmpty) {
      final candidate = queue.removeAt(0);
      try {
        await pc.addCandidate(candidate);
      } catch (_) {}
    }
  }

  void _sendCandidate(String peer, RTCIceCandidate candidate) {
    _send({
      'type': 'ice_candidate',
      'payload': {
        'peer': peer,
        'candidate': candidate.candidate,
        'sdp_mid': candidate.sdpMid,
        'sdp_mline_index': candidate.sdpMLineIndex,
      },
    });
  }

  void _rememberTrack(TrackInfo track) {
    _tracks[track.trackId] = track;
    _trackToParticipant[track.trackId] = track.participantId;
    if (track.source != null) _trackToSource[track.trackId] = track.source!;
  }

  Future<void> _removeRemoteParticipant(String id) async {
    final streams = [_remoteStreams.remove(id), _remoteScreenStreams.remove(id)];
    for (final stream in streams) {
      if (stream != null) {
        for (final track in stream.getTracks()) await track.stop();
        await stream.dispose();
      }
    }
    _tracks.removeWhere((key, value) => value.participantId == id);
  }

  Future<void> _closePeerConnections() async {
    final publisher = _publisher;
    final subscriber = _subscriber;
    _publisher = null;
    _subscriber = null;
    _audioSender = null;
    _cameraSender = null;
    _screenSender = null;
    _screenTransceiver = null;
    try {
      await publisher?.close();
    } catch (_) {}
    try {
      await subscriber?.close();
    } catch (_) {}
  }

  Future<void> _disposeStreams({required bool stopLocal}) async {
    if (stopLocal) {
      for (final track in _localStream?.getTracks() ?? const <MediaStreamTrack>[]) await track.stop();
      await _localStream?.dispose();
      _localStream = null;
    }
    for (final track in _screenStream?.getTracks() ?? const <MediaStreamTrack>[]) await track.stop();
    await _screenStream?.dispose();
    _screenStream = null;
  }

  void _handleSocketClosed() {
    _heartbeat?.cancel();
    if (_intentionalClose) return;
    _setState(SfuConnectionState.reconnecting);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_reconnectTimer != null || _intentionalClose || _roomCode == null) return;
    if (_reconnectAttempt >= 8) {
      _setState(SfuConnectionState.disconnected);
      _emitError('RECONNECT_EXHAUSTED', 'SFU reconnect attempts exhausted.', recoverable: false);
      return;
    }
    _reconnectAttempt++;
    final delaySeconds = min(15, pow(2, _reconnectAttempt - 1).toInt());
    _reconnectingController.add(_reconnectAttempt);
    _reconnectTimer = Timer(Duration(milliseconds: 750 * delaySeconds), () async {
      _reconnectTimer = null;
      try {
        if (sfuTokenProvider != null) {
          _sfuToken = await sfuTokenProvider!();
        } else {
          final response = await _requestJson(
            '/token',
            method: 'POST',
            body: {
              'room_code': _roomCode,
              'user_id': participantId,
              'display_name': _displayName,
              'avatar_url': _avatarUrl,
            },
          );
          _sfuToken = response['token']?.toString();
        }
        await _connectSocket();
      } catch (error, stack) {
        _emitError('RECONNECT_FAILED', '$error', raw: stack);
        _scheduleReconnect();
      }
    });
  }

  void _startHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_isSocketOpen) _send({'type': 'ping'});
    });
  }

  void _ensureSocket() {
    if (!_isSocketOpen) throw StateError('SFU signaling is not connected.');
  }

  void _send(Map<String, dynamic> message) {
    if (!_isSocketOpen) return;
    final outbound = <String, dynamic>{'request_id': (++_requestId).toString(), ...message};
    _channel!.sink.add(jsonEncode(outbound));
  }

  Future<Map<String, dynamic>> _requestJson(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
    String? extraToken,
  }) async {
    final uri = Uri.parse('$apiBase$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if ((_authToken ?? extraToken) != null) 'Authorization': 'Bearer ${_authToken ?? extraToken}',
    };
    final request = http.Request(method, uri)..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);
    final response = await http.Client().send(request);
    final raw = await response.stream.bytesToString();
    dynamic parsed;
    try {
      parsed = raw.isEmpty ? <String, dynamic>{} : jsonDecode(raw);
    } catch (_) {
      parsed = <String, dynamic>{'message': raw};
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = parsed is Map ? parsed['message']?.toString() : null;
      throw MeetingError(
        'HTTP_${response.statusCode}',
        message ?? 'Request failed with HTTP ${response.statusCode}.',
        raw: parsed,
        recoverable: response.statusCode >= 500,
      );
    }
    return parsed is Map ? Map<String, dynamic>.from(parsed) : {'data': parsed};
  }

  void _emitError(String code, String message, {dynamic raw, bool recoverable = true}) {
    final error = MeetingError(code, message, raw: raw, recoverable: recoverable);
    if (!_errorController.isClosed) _errorController.add(error);
  }

  void _setState(SfuConnectionState next) {
    if (_state == next) return;
    _state = next;
    if (!_stateController.isClosed) _stateController.add(next);
  }

  String _normalizeTrackId(String? value) {
    if (value == null) return '';
    return value.startsWith('track-') ? value.substring(6) : value;
  }

  Future<void> _loadResumeToken(String? room) async {
    if (room == null) return;
    final prefs = await SharedPreferencesAsync().getString(_resumeKey(room));
    _resumeToken = prefs;
  }

  Future<void> _saveResumeToken(String room, String token) async {
    await SharedPreferencesAsync().setString(_resumeKey(room), token);
  }

  String _resumeKey(String room) => 'defcomm:sfu:resume:$room';

  static String _newId() {
    final random = Random.secure();
    return '${DateTime.now().microsecondsSinceEpoch}-${List.generate(12, (_) => random.nextInt(16).toRadixString(16)).join()}';
  }
}

extension _FirstOrNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
