import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'dart:io';

void main() {
  runApp(const VirtualAssistantApp());
}

class VirtualAssistantApp extends StatelessWidget {
  const VirtualAssistantApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Virtual Assistant',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const AssistantHomePage(),
    );
  }
}

class AssistantHomePage extends StatefulWidget {
  const AssistantHomePage({super.key});

  @override
  State<AssistantHomePage> createState() => _AssistantHomePageState();
}

class _AssistantHomePageState extends State<AssistantHomePage> {
  late AudioRecorder _audioRecorder;
  bool _isRecording = false;
  String? _audioPath;
  String _transcribedText = '';

  // IMPORTANT: Replace with your actual backend server address.
  // For Android emulator, it's typically 'http://10.0.2.2:5000/upload'
  // For iOS simulator, it's 'http://localhost:5000/upload'
  final String _uploadUrl = 'http://10.0.2.2:5000/upload';

  @override
  void initState() {
    super.initState();
    _audioRecorder = AudioRecorder();
  }

  @override
  void dispose() {
    _audioRecorder.dispose();
    super.dispose();
  }

  Future<void> _sendAudioToServer(String path) async {
    setState(() {
      _transcribedText = 'Transcribing...';
    });

    try {
      var request = http.MultipartRequest('POST', Uri.parse(_uploadUrl));
      request.files.add(await http.MultipartFile.fromPath('file', path));
      var response = await request.send();

      if (response.statusCode == 200) {
        final responseBody = await response.stream.bytesToString();
        setState(() {
          _transcribedText = responseBody;
        });
      } else {
        setState(() {
          _transcribedText = 'Error: ${response.reasonPhrase}';
        });
      }
    } catch (e) {
      setState(() {
        _transcribedText = 'Error sending file: $e';
      });
    }
  }

  Future<void> _toggleRecording() async {
    if (await _audioRecorder.isRecording()) {
      final path = await _audioRecorder.stop();
      if (path != null) {
        setState(() {
          _isRecording = false;
          _audioPath = path;
        });
        _sendAudioToServer(path);
      }
    } else {
      if (await Permission.microphone.request().isGranted) {
        final dir = await getApplicationDocumentsDirectory();
        // Start recording to a temporary path
        await _audioRecorder.start(const RecordConfig(), path: '${dir.path}/recording.m4a');
        setState(() {
          _isRecording = true;
          _transcribedText = ''; // Clear previous transcription
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Virtual Assistant'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                _isRecording ? 'Recording in progress...' : 'Press the button and speak:',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              Text(
                _transcribedText,
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _toggleRecording,
        tooltip: 'Activate Assistant',
        child: Icon(_isRecording ? Icons.stop : Icons.mic),
      ),
    );
  }
}
