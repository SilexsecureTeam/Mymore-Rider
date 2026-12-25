# flutter_meetingsdk

Flutter SDK for integrating DefComm Meet into Android, iOS, desktop, and Flutter web applications.

The SDK provides a typed Dart client for room access, meeting admission, WebRTC media, participants, screen sharing, chat, reactions, recording, moderation, and connection lifecycle events.

Repository: https://github.com/defcommng/flutter_meetingsdk

## Features

- Join and leave DefComm Meet rooms
- Private-room admission and waiting-room approval
- Persistent admission/resume support
- Audio and camera publishing
- Remote participant media streams
- Screen sharing
- Participant presence and media-state events
- In-meeting chat
- Reactions
- Moderator approval/rejection of join requests
- Participant mute and removal controls
- Room moderator management
- Recording controls and recording status
- Transcript and meeting-summary retrieval
- Network-quality metrics and hand-raise events
- Camera and microphone device selection
- Host-role and effective-permission change events
- Typed PubSub compatibility for secure chat and reactions
- Automatic reconnect handling
- Typed Dart models and event streams

## Requirements

- Flutter 3.24.0 or newer
- Dart 3.5.0 or newer
- `flutter_webrtc` compatible platform configuration

## Installation

### From GitHub

Add the package to `pubspec.yaml`:

```yaml
dependencies:
  flutter_meetingsdk:
    git:
      url: https://github.com/defcommng/flutter_meetingsdk.git
```

Then run:

```bash
flutter pub get
```

### Local development

```yaml
dependencies:
  flutter_meetingsdk:
    path: ../flutter_meetingsdk
```

## Import

```dart
import 'package:flutter_meetingsdk/flutter_meetingsdk.dart';
```

## Authentication

Create the client with the application authentication token issued by your DefComm backend:

```dart
final meeting = DefcommMeetingClient(
  authToken: applicationToken,
);
```

Do not ship a permanent server/API secret in a Flutter application. The application should obtain a short-lived or appropriately scoped credential from its backend.

The client can also be created without a token and supplied later:

```dart
final meeting = DefcommMeetingClient();
await meeting.setAuthToken(applicationToken);
```

## Basic meeting integration

A minimal meeting flow is:

```dart
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:flutter_meetingsdk/flutter_meetingsdk.dart';

final meeting = DefcommMeetingClient(
  authToken: applicationToken,
);

final localRenderer = RTCVideoRenderer();
final remoteRenderer = RTCVideoRenderer();

Future<void> initializeMeeting() async {
  await localRenderer.initialize();
  await remoteRenderer.initialize();

  meeting.remoteTrackStream.listen((event) {
    remoteRenderer.srcObject = event.stream;
  });

  meeting.participantLeftStream.listen((participantId) {
    // Remove the participant from the UI.
  });

  meeting.connectionStateStream.listen((state) {
    // Update connection UI.
  });

  await meeting.join(
    roomCode: 'ROOM123',
    displayName: 'Jane Doe',
  );

  localRenderer.srcObject = meeting.localStream;
}
```

Render a video stream with `RTCVideoView`:

```dart
RTCVideoView(
  remoteRenderer,
  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
)
```

Dispose the SDK and renderers when the meeting screen is destroyed:

```dart
await meeting.dispose();
await localRenderer.dispose();
await remoteRenderer.dispose();
```

## Meeting lifecycle

### Join

```dart
await meeting.join(
  roomCode: roomCode,
  displayName: displayName,
  avatarUrl: avatarUrl,
  audioMuted: false,
  videoMuted: false,
);
```

The SDK obtains the room SFU token, establishes the WebSocket signaling connection, prepares local media, and starts publishing/subscribing according to the meeting state.

To connect without opening the camera/microphone immediately:

```dart
await meeting.join(
  roomCode: roomCode,
  displayName: displayName,
  prepareMedia: false,
);
```

You can prepare media later with `prepareLocalMedia()`.

### Leave

```dart
await meeting.leave();
```

### Dispose

```dart
await meeting.dispose();
```

Use `dispose()` when the client will no longer be reused.

## Join state and waiting rooms

Before entering a private room, check the admission state:

```dart
final state = await meeting.getJoinState(roomCode);

switch (state.status) {
  case JoinStatus.ready:
    // The participant can join directly.
    break;
  case JoinStatus.approvalRequired:
    // Show waiting-room UI.
    break;
}
```

When a participant must be approved, listen for admission events:

```dart
meeting.joinPendingStream.listen((requestId) {
  // Show "Waiting for approval".
});

meeting.joinApprovedStream.listen((requestId) {
  // Update the UI; the SDK proceeds with the approved join flow.
});

meeting.joinRejectedStream.listen((event) {
  final reason = event.reason;
  // Show rejection state/reason.
});
```

A waiting participant can cancel its request:

```dart
await meeting.cancelJoinRequest();
```

## Local media

Prepare local audio/video explicitly when needed:

```dart
await meeting.prepareLocalMedia(
  options: const LocalMediaOptions(
    audio: true,
    video: true,
    audioMuted: false,
    videoMuted: false,
    width: 1280,
    height: 720,
  ),
);
```

Access the local stream:

```dart
final stream = meeting.localStream;
```

Publish selected tracks:

```dart
await meeting.publish(
  audio: true,
  video: true,
);
```

## Microphone and camera controls

Mute the local microphone:

```dart
await meeting.setMicrophoneMuted(true);
```

Unmute:

```dart
await meeting.setMicrophoneMuted(false);
```

Mute the camera:

```dart
await meeting.setCameraMuted(true);
```

Unmute:

```dart
await meeting.setCameraMuted(false);
```

Listen for participant media changes:

```dart
meeting.participantMediaStateStream.listen((event) {
  print(event.participantId);
  print(event.audioMuted);
  print(event.videoMuted);
});
```

## Participants

Get the current participant list:

```dart
final participants = meeting.participants;
```

Find a participant:

```dart
final participant = meeting.getParticipant(participantId);
```

Participants expose information such as:

```text
id
name
isHost
isModerator
permissions
audioMuted
videoMuted
presence
isLocal
isPresenter
stream
screenStream
```

Listen for participant lifecycle events:

```dart
meeting.participantJoinedStream.listen((participant) {
  // Add participant to UI.
});

meeting.participantLeftStream.listen((participantId) {
  // Remove participant from UI.
});
```

## Remote video and screen sharing

Subscribe to remote track events:

```dart
meeting.remoteTrackStream.listen((event) {
  final participantId = event.participantId;
  final stream = event.stream;
  final track = event.track;
  final trackInfo = event.trackInfo;

  // Attach `stream` to an RTCVideoRenderer.
});
```

Remote participant streams can also be accessed directly:

```dart
final cameraStream = meeting.remoteStreamFor(participantId);
final screenStream = meeting.remoteScreenStreamFor(participantId);
```

Listen for screen-share lifecycle events:

```dart
meeting.screenShareStream.listen((event) {
  if (event.started) {
    // Attach event.stream to a renderer.
  } else {
    // Remove the screen-share renderer.
  }
});
```

Start local screen sharing:

```dart
await meeting.startScreenShare();
```

Stop it:

```dart
await meeting.stopScreenShare();
```

## Chat

Send a message:

```dart
await meeting.sendChatMessage('Hello everyone');
```

Receive messages:

```dart
meeting.chatMessageStream.listen((message) {
  print(message.text);
});
```

## Reactions

Send a reaction:

```dart
await meeting.sendReaction('👍');
```

Receive reactions:

```dart
meeting.reactionStream.listen((reaction) {
  print('${reaction.senderName}: ${reaction.emoji}');
});
```

## Moderator controls

Approve a waiting participant:

```dart
await meeting.approveJoinRequest(requestId);
```

Reject a request:

```dart
await meeting.rejectJoinRequest(
  requestId,
  reason: 'Meeting is full',
);
```

Listen for incoming requests as a host/moderator:

```dart
meeting.joinRequestStream.listen((request) {
  print(request.requestId);
  print(request.participantId);
  print(request.name);
});
```

Mute all participants:

```dart
await meeting.muteAllAudio();
```

Mute one participant:

```dart
await meeting.muteParticipant(participantId);
```

Remove a participant:

```dart
await meeting.removeParticipant(participantId);
```

Listen for removals:

```dart
meeting.participantRemovedStream.listen((event) {
  print(event.participantId);
  print(event.removedBy);
});
```

The server remains authoritative for moderator permissions. A client should not assume that displaying a moderator control means the operation will be accepted.

## Room management

Create a room:

```dart
final room = await meeting.createRoom(
  name: 'Weekly Team Meeting',
  description: 'Internal meeting room',
  capacity: 25,
  isPrivate: true,
);
```

Get room information:

```dart
final room = await meeting.getRoom(roomCode);
```

Delete a room:

```dart
await meeting.deleteRoom(roomCode);
```

Manage moderators:

```dart
final moderators = await meeting.getModerators(roomCode);

await meeting.addModerator(roomCode, userId);
await meeting.removeModerator(roomCode, userId);
```

These methods require the corresponding server-side permissions.

## Recording

Start recording:

```dart
await meeting.startRecording();
```

Stop recording:

```dart
await meeting.stopRecording();
```

Read recording status:

```dart
final status = await meeting.getRecordingStatus();
```

Listen for recording lifecycle events:

```dart
meeting.recordingStartedStream.listen((recording) {
  // Recording started.
});

meeting.recordingStoppedStream.listen((recording) {
  // Recording stopped.
});
```

## Connection events and reconnects

Monitor connection state:

```dart
meeting.connectionStateStream.listen((state) {
  switch (state) {
    case SfuConnectionState.connected:
      // Meeting is connected.
      break;
    case SfuConnectionState.reconnecting:
      // Show reconnecting state.
      break;
    case SfuConnectionState.disconnected:
      // Connection is closed.
      break;
    default:
      break;
  }
});
```

Receive reconnect attempts:

```dart
meeting.reconnectingStream.listen((attempt) {
  print('Reconnect attempt: $attempt');
});
```

Handle SDK errors:

```dart
meeting.errorStream.listen((error) {
  print(error.code);
  print(error.message);
  print(error.recoverable);
});
```

## Screen sharing and platform configuration

Because media is provided by `flutter_webrtc`, the host application must configure the permissions and platform capabilities required by the target platform.

### Android

Ensure the application declares Internet, microphone, and camera permissions in `android/app/src/main/AndroidManifest.xml` as required by the application's target SDK and WebRTC usage.

Typical permissions include:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.CAMERA" />
<uses-permission android:name="android.permission.RECORD_AUDIO" />
<uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS" />
```

Request runtime camera/microphone permissions through the application when necessary.

### iOS

Add camera and microphone usage descriptions to `ios/Runner/Info.plist`:

```xml
<key>NSCameraUsageDescription</key>
<string>Camera access is required for video meetings.</string>
<key>NSMicrophoneUsageDescription</key>
<string>Microphone access is required for voice meetings.</string>
```

For iOS screen sharing, the host application must also configure the required ReplayKit broadcast extension and Apple capabilities.

### Flutter web

The app must be served from a secure context (HTTPS, or a browser-supported local development context) for camera, microphone, and WebRTC features.

## State model

`connectionState` can be one of:

```text
idle
connecting
joining
waitingApproval
connected
reconnecting
leaving
disconnected
```

Use `connectionStateStream` rather than building meeting UI from a single local boolean.

## Device selection

Enumerate available devices and replace the active input without leaving the room:

```dart
final devices = await meeting.getMediaDevices();
final cameras = devices.where((device) => device.kind == 'videoinput');
final microphones = devices.where((device) => device.kind == 'audioinput');

await meeting.selectCamera(cameras.first.deviceId);
await meeting.selectMicrophone(microphones.first.deviceId);
```

Device labels may be empty until the user grants permission. Device availability and hot-swapping support depend on the platform.

## Hand raising and typed PubSub

```dart
await meeting.setHandRaised(true);
await meeting.toggleHandRaised();

meeting.handRaisedStream.listen((event) {
  print('${event.participantId}: ${event.raised}');
});

await meeting.publishPubSub(DefcommPubSubTopic.secureChat, {
  'message': 'Hello',
  'target': null,
});
await meeting.publishPubSub(DefcommPubSubTopic.reaction, {'emoji': '👏'});
```

`DefcommPubSubTopic` currently supports `secureChat` and `reaction`, matching the topics exposed by the React SDK and the current SFU wire protocol.

## Host role and permission updates

Host and moderator are separate roles. Read `Participant.isHost`, `Participant.isModerator`, and `Participant.permissions`. Subscribe to permission updates:

```dart
meeting.participantPermissionsStream.listen((event) {
  final participantId = event.participantId;
  final update = event.permissions as Map<String, dynamic>;
  final isHost = update['is_host'] == true;
  // Refresh role controls for this participant.
});
```

A live host transfer is a privileged backend operation, not a Flutter client operation. Your trusted backend calls `PUT /api/app/rooms/{room_code}/host` with the `meetings:host:manage` scope; the application policy must also grant the `host` capability. The SFU then broadcasts `participant_permissions_changed`, which the SDK exposes through `participantPermissionsStream`. Never ship an application API secret in Flutter.

## Network quality

```dart
meeting.networkQualityStream.listen((quality) {
  print(quality.quality);
  print(quality.packetLossPercent);
  print(quality.recommendedAction);
});

final latest = meeting.networkQuality;
```

The SDK exposes the quality metrics reported by the SFU. Your app can use `recommendedAction` to adapt its UI or request a lower media profile where your integration supports it.

## Transcripts and meeting summaries

```dart
final transcript = await meeting.getTranscript(
  roomCode,
  sessionId: recordingSessionId,
);
for (final segment in transcript.segments) {
  print('${segment.speakerName}: ${segment.text}');
}

final summary = await meeting.getMeetingSummary(
  roomCode,
  recordingSessionId,
);
```

These endpoints require a valid bearer token and the corresponding server-side access policy. A summary can be `null` until processing has completed.

## Track-state and recording events

```dart
meeting.trackStateChangedStream.listen((track) {
  final muted = track.raw['muted'] == true;
  // Update the participant's track UI.
});
```

When joining a room that is already recording, the SDK emits the active recording through `recordingStartedStream` after the `joined` snapshot is processed.

## API reference

### `DefcommMeetingClient`

Constructor options:

```dart
DefcommMeetingClient({
  String apiBase,
  String wsBase,
  String? participantId,
  String? authToken,
  bool autoSubscribe = true,
})
```

Public lifecycle methods:

```text
initialize()
setAuthToken()
join()
leave()
dispose()
```

Room methods:

```text
createRoom()
getRoom()
getJoinState()
deleteRoom()
getModerators()
addModerator()
removeModerator()
getRecordingStatus()
getTranscript()
getMeetingSummary()
getMediaDevices()
selectCamera()
selectMicrophone()
```

Media methods:

```text
prepareLocalMedia()
publish()
setMicrophoneMuted()
setCameraMuted()
toggleMic()
toggleCam()
startScreenShare()
stopScreenShare()
```

Meeting methods:

```text
sendChatMessage()
sendReaction()
setHandRaised()
toggleHandRaised()
publishPubSub()
```

Moderation methods:

```text
approveJoinRequest()
rejectJoinRequest()
cancelJoinRequest()
muteAllAudio()
muteParticipant()
removeParticipant()
```

Recording methods:

```text
startRecording()
stopRecording()
```

## Public streams

The client exposes broadcast streams for the main SDK events:

```text
connectionStateStream
participantJoinedStream
participantLeftStream
participantMediaStateStream
trackPublishedStream
trackUnpublishedStream
remoteTrackStream
screenShareStream
joinRequestStream
joinPendingStream
joinApprovedStream
joinRejectedStream
joinRequestCanceledStream
participantRemovedStream
participantPermissionsStream
chatMessageStream
reactionStream
recordingStartedStream
recordingStoppedStream
roomUpdateStream
errorStream
reconnectingStream
handRaisedStream
networkQualityStream
trackStateChangedStream
```

## Resource management

The SDK owns the WebRTC peer connections and media streams it creates. Applications should:

1. Initialize `RTCVideoRenderer` instances before assigning streams.
2. Remove renderer references when participants leave.
3. Call `leave()` when leaving a meeting.
4. Call `dispose()` when the client is no longer needed.
5. Dispose `RTCVideoRenderer` instances owned by the application.

## Error handling

SDK operations can throw `MeetingError`, `ArgumentError`, or `StateError` depending on the failure.

Example:

```dart
try {
  await meeting.join(
    roomCode: roomCode,
    displayName: displayName,
  );
} on MeetingError catch (error) {
  print(error.code);
  print(error.message);
} on StateError catch (error) {
  print(error);
}
```

For long-running screens, also subscribe to `errorStream` so recoverable connection/runtime errors can be reflected in the UI.


## Platform parity notes

The Flutter SDK mirrors the core React meeting workflow and the shared SFU protocol, but browser-only React features are not automatically portable. In particular, the current Flutter release exposes SFU network-quality metrics but does not yet implement the React SDK's browser AudioContext-based active-speaker detector or its automatic browser sender-bitrate adaptation. Screen capture, audio routing, and device enumeration also depend on each Flutter platform and the installed `flutter_webrtc` implementation. These differences are intentional and should be tested on the exact platforms you support.

## Example application

The repository includes an example Flutter application under `example/`.

Run it with:

```bash
cd example
flutter pub get
flutter run
```

## Development

Clone the repository:

```bash
git clone https://github.com/defcommng/flutter_meetingsdk.git
cd flutter_meetingsdk
```

Install dependencies:

```bash
flutter pub get
```

Run tests:

```bash
flutter test
```

Analyze the package:

```bash
flutter analyze
```

## Repository

https://github.com/defcommng/flutter_meetingsdk

## License

MIT
