## 0.2.0+mymore1 (vendored patch, MyMore)

- `DefcommMeetingClient` gains a settable `sfuTokenProvider` hook, used by `join()`
  and `_scheduleReconnect()` in place of the SDK's built-in `POST {apiBase}/token`
  call, which DefComm has retired (confirmed returning 404 regardless of
  credentials). Pass a callback that fetches/signs a fresh SFU token from our own
  backend (`POST /v1/calls/ticket`). Falls back to the original behaviour when
  `sfuTokenProvider` is left unset.

## 0.2.0

- Added typed network-quality models and event stream.
- Added hand-raise controls and events.
- Added typed PubSub compatibility for secure chat and reactions.
- Added media-device enumeration and live camera/microphone switching.
- Added transcript and meeting-summary REST methods and models.
- Added track-state and host/permission update handling, including the distinct `is_host` role.
- Restored local participant role state from the joined room snapshot and replayed chat/recording state on join.
- Expanded Flutter integration and platform documentation.

## 0.1.0

- Initial public Flutter SDK release.
- WebRTC publishing and subscription.
- Waiting-room and join-approval support.
- Reconnect and resume-token support.
- Audio, camera, and screen-sharing controls.
- Participants, chat, reactions, recording, and moderator controls.
