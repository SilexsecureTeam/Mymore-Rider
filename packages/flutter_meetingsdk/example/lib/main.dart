import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:flutter_meetingsdk/flutter_meetingsdk.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  final meeting = DefcommMeetingClient();
  final roomController = TextEditingController();
  final nameController = TextEditingController(text: 'Flutter User');
  final tokenController = TextEditingController();
  final messageController = TextEditingController();
  final localRenderer = RTCVideoRenderer();
  final Map<String, RTCVideoRenderer> remoteRenderers = {};
  final List<StreamSubscription<dynamic>> subscriptions = [];
  String status = 'idle';
  String? error;
  bool initialized = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    await localRenderer.initialize();
    subscriptions.add(meeting.connectionStateStream.listen((state) {
      if (mounted) setState(() => status = state.name);
    }));
    subscriptions.add(meeting.errorStream.listen((event) {
      if (mounted) setState(() => error = event.message);
    }));
    subscriptions.add(meeting.remoteTrackStream.listen((event) async {
      if (event.track.kind != 'video') return;
      final renderer = remoteRenderers.putIfAbsent(
        event.participantId,
        RTCVideoRenderer.new,
      );
      if (renderer.textureId == null) await renderer.initialize();
      renderer.srcObject = event.stream;
      if (mounted) setState(() {});
    }));
    subscriptions.add(meeting.participantLeftStream.listen((participantId) {
      final renderer = remoteRenderers.remove(participantId);
      if (renderer != null) unawaited(renderer.dispose());
      if (mounted) setState(() {});
    }));
    if (mounted) setState(() => initialized = true);
  }

  Future<void> _join() async {
    try {
      setState(() => error = null);
      await meeting.setAuthToken(tokenController.text.trim());
      await meeting.join(
        roomCode: roomController.text.trim(),
        displayName: nameController.text.trim(),
        audioMuted: true,
        videoMuted: true,
        prepareMedia: false,
      );
      await meeting.prepareLocalMedia(
        options: const LocalMediaOptions(audio: true, video: true),
      );
      localRenderer.srcObject = meeting.localStream;
      if (mounted) setState(() {});
    } catch (cause) {
      if (mounted) setState(() => error = cause.toString());
    }
  }

  Future<void> _sendMessage() async {
    final message = messageController.text.trim();
    if (message.isEmpty) return;
    await meeting.sendChatMessage(message);
    messageController.clear();
  }

  @override
  void dispose() {
    roomController.dispose();
    nameController.dispose();
    tokenController.dispose();
    messageController.dispose();
    for (final subscription in subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(localRenderer.dispose());
    for (final renderer in remoteRenderers.values) {
      unawaited(renderer.dispose());
    }
    unawaited(meeting.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          appBar: AppBar(title: const Text('DefComm Meet · Flutter SDK')),
          body: !initialized
              ? const Center(child: CircularProgressIndicator())
              : Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: tokenController,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: 'Short-lived meeting token'),
                      ),
                      TextField(
                        controller: roomController,
                        decoration: const InputDecoration(labelText: 'Room code'),
                      ),
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(labelText: 'Display name'),
                      ),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        ElevatedButton(onPressed: _join, child: const Text('Join')),
                        OutlinedButton(onPressed: meeting.leave, child: const Text('Leave')),
                        OutlinedButton(onPressed: meeting.toggleMic, child: const Text('Toggle mic')),
                        OutlinedButton(onPressed: meeting.toggleCam, child: const Text('Toggle camera')),
                        OutlinedButton(onPressed: () => meeting.sendReaction('👏'), child: const Text('React 👏')),
                        OutlinedButton(onPressed: meeting.toggleHandRaised, child: const Text('Raise hand')),
                      ]),
                      const SizedBox(height: 8),
                      Text('Connection: $status'),
                      if (error != null)
                        Text(error!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 12),
                      Expanded(
                        child: GridView.count(
                          crossAxisCount: 2,
                          children: [
                            RTCVideoView(localRenderer, mirror: true),
                            ...remoteRenderers.values.map((renderer) => RTCVideoView(renderer)),
                          ],
                        ),
                      ),
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: messageController,
                            decoration: const InputDecoration(hintText: 'Send a chat message'),
                            onSubmitted: (_) => _sendMessage(),
                          ),
                        ),
                        IconButton(onPressed: _sendMessage, icon: const Icon(Icons.send)),
                      ]),
                    ],
                  ),
                ),
        ),
      );
}
