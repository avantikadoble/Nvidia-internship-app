import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;

import 'dart:convert';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tb/tb_screening_page.dart';
import 'chatbot_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'TB Cough Detection',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}


class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? accessToken;
  bool checkingSession = true;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      accessToken = prefs.getString('access_token');
      checkingSession = false;
    });
  }

  Future<void> _saveSession(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', token);
    if (!mounted) return;
    setState(() => accessToken = token);
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    if (!mounted) return;
    setState(() => accessToken = null);
  }

  @override
  Widget build(BuildContext context) {
    if (checkingSession) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (accessToken == null) {
      return AuthPage(onAuthenticated: _saveSession);
    }

    return HomePage(
      accessToken: accessToken!,
      onLogout: _logout,
    );
  }
}

class AuthPage extends StatefulWidget {
  final Future<void> Function(String token) onAuthenticated;

  const AuthPage({super.key, required this.onAuthenticated});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final nameController = TextEditingController();
  final ageController = TextEditingController();

  String gender = 'Female';
  bool isRegistering = false;
  bool isLoading = false;
  bool obscurePassword = true;

  final String backendUrl = const String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8000',
);

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    nameController.dispose();
    ageController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text;
    final name = nameController.text.trim();
    final age = int.tryParse(ageController.text.trim());

    if (email.isEmpty || password.isEmpty) {
      showMessage('Please enter email and password.');
      return;
    }

    if (isRegistering &&
        (name.isEmpty || age == null || age < 1 || age > 120)) {
      showMessage('Enter a valid name and age (1â€“120).');
      return;
    }

    setState(() => isLoading = true);

    try {
      if (isRegistering) {
        final registerResponse = await http.post(
          Uri.parse('$backendUrl/api/auth/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email,
            'password': password,
            'full_name': name,
            'age': age,
            'gender': gender,
          }),
        ).timeout(const Duration(seconds: 30));

        if (registerResponse.statusCode != 200 &&
            registerResponse.statusCode != 201) {
          final data = jsonDecode(registerResponse.body);
          throw Exception(data['detail'] ?? 'Registration failed.');
        }
      }

      final loginResponse = await http.post(
        Uri.parse('$backendUrl/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      ).timeout(const Duration(seconds: 30));

      final loginData = jsonDecode(loginResponse.body);

      if (loginResponse.statusCode != 200) {
        throw Exception(loginData['detail'] ?? 'Login failed.');
      }

      final token = loginData['access_token'] as String?;
      if (token == null || token.isEmpty) {
        throw Exception('The server did not return an access token.');
      }

      await widget.onAuthenticated(token);
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isRegistering ? 'Create Account' : 'Login'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.health_and_safety,
                    size: 76, color: Colors.teal),
                const SizedBox(height: 16),
                Text(
                  isRegistering ? 'Create your account' : 'Welcome back',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 25, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 24),
                if (isRegistering) ...[
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ageController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Age',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.cake),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: gender,
                    decoration: const InputDecoration(
                      labelText: 'Gender',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.wc),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Female', child: Text('Female')),
                      DropdownMenuItem(value: 'Male', child: Text('Male')),
                      DropdownMenuItem(value: 'Other', child: Text('Other')),
                      DropdownMenuItem(
                          value: 'Prefer not to say',
                          child: Text('Prefer not to say')),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => gender = value);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.email),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passwordController,
                  obscureText: obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => obscurePassword = !obscurePassword),
                      icon: Icon(obscurePassword
                          ? Icons.visibility
                          : Icons.visibility_off),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                    ),
                    child: isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(isRegistering ? 'Register' : 'Login'),
                  ),
                ),
                TextButton(
                  onPressed: isLoading
                      ? null
                      : () => setState(() => isRegistering = !isRegistering),
                  child: Text(isRegistering
                      ? 'Already have an account? Login'
                      : 'New user? Create an account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


class HomePage extends StatefulWidget {
  final String accessToken;
  final Future<void> Function() onLogout;

  const HomePage({super.key, required this.accessToken, required this.onLogout});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final AudioRecorder _audioRecorder = AudioRecorder();

  // Local development backend address.
  // This works when Chrome and FastAPI run on the same computer.
  final String backendUrl = const String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8000',
);

  bool isRecording = false;
  bool isLoading = false;

  String? audioPath;
  String? selectedFileName;
  Uint8List? selectedAudioBytes;

  String resultMessage = '';
  String? analysisId;

  // Patient information
  final TextEditingController patientNameController = TextEditingController();
  final TextEditingController patientAgeController = TextEditingController();
  String? patientGender;

  // Additional health screening information
  final TextEditingController symptomsController = TextEditingController();
  final TextEditingController medicalHistoryController = TextEditingController();

  String? symptomDuration;
  String? previousTB;
  bool consentGiven = false;

  bool? coughDetected;
  int? coughSegmentCount;
  List<dynamic> segmentProbabilities = [];
  DateTime? analysisDate;

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Generate a PDF report from the patient details and cough-audio result.
  Future<void> generatePatientReport() async {
    if (coughDetected == null || analysisDate == null) {
      showMessage('Please complete an audio analysis first.');
      return;
    }

    final pdf = pw.Document();
    final patientName = patientNameController.text.trim();
    final patientAge = patientAgeController.text.trim();
    final resultText = coughDetected!
        ? 'Cough-like sound detected'
        : 'No cough-like sound detected';
    final dateText = analysisDate!.toLocal().toString().split('.').first;

    pdf.addPage(
      pw.Page(
        build: (context) => pw.Padding(
          padding: const pw.EdgeInsets.all(28),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  'COUGH AUDIO SCREENING REPORT',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Center(child: pw.Text('AI-assisted cough sound analysis')),
              pw.Divider(),
              pw.SizedBox(height: 12),
              pw.Text('PATIENT DETAILS', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              pw.Text('Patient name: $patientName'),
              pw.Text('Age: $patientAge'),
              pw.Text('Gender: ${patientGender ?? 'Not provided'}'),
              pw.Text('Current symptoms: ${symptomsController.text.trim().isEmpty ? 'Not provided' : symptomsController.text.trim()}'),
              pw.Text('Symptom duration: ${symptomDuration ?? 'Not provided'}'),
              pw.Text('Previous TB history: ${previousTB ?? 'Not provided'}'),
              pw.Text('Other medical history: ${medicalHistoryController.text.trim().isEmpty ? 'Not provided' : medicalHistoryController.text.trim()}'),
              pw.SizedBox(height: 18),
              pw.Text('AUDIO TEST DETAILS', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              pw.Text('Test date and time: $dateText'),
              pw.Text('Audio file: ${selectedFileName ?? 'Recorded audio'}'),
              pw.SizedBox(height: 18),
              pw.Text('AI COUGH DETECTION RESULT', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              pw.Text('Result: $resultText', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.Text('Cough-positive segments: ${coughSegmentCount ?? 0}'),
              pw.Text('Segments analyzed: ${segmentProbabilities.length}'),
              pw.Text('Segment probabilities: ${segmentProbabilities.join(', ')}'),
              pw.SizedBox(height: 20),
              pw.Divider(),
              pw.Text('IMPORTANT MEDICAL DISCLAIMER', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              pw.Text('This report records an AI model output for cough-like sound detection only. It does not detect, confirm, or rule out tuberculosis (TB), and it is not a medical diagnosis. A cough-like sound can have many causes. Please consult a qualified healthcare professional for clinical assessment and appropriate TB testing.'),
              pw.Spacer(),
              pw.Text('Generated by TB Cough Screening App', style: const pw.TextStyle(fontSize: 9)),
            ],
          ),
        ),
      ),
    );

    try {
      await Printing.layoutPdf(
        onLayout: (format) async => pdf.save(),
        name: 'Cough_Screening_Report.pdf',
      );
    } catch (e) {
      showMessage('Could not create PDF report: $e');
    }
  }

  // Start microphone recording.
  Future<void> startRecording() async {
    try {
      final permission = await _audioRecorder.hasPermission();

      if (!permission) {
        showMessage('Microphone permission is required.');
        return;
      }

      String path;

      if (kIsWeb) {
        path = 'tb_cough_recording.wav';
      } else {
        final directory = await getApplicationDocumentsDirectory();
        path = '${directory.path}/tb_cough_recording.wav';
      }

      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: path,
      );

      setState(() {
        isRecording = true;
        audioPath = null;
        selectedFileName = null;
        selectedAudioBytes = null;
        resultMessage = '';
        analysisId = null;
      });

      showMessage('Recording started.');
    } catch (e) {
      showMessage('Recording error: $e');
    }
  }

  // Stop microphone recording.
  Future<void> stopRecording() async {
    try {
      final path = await _audioRecorder.stop();

      setState(() {
        isRecording = false;
        audioPath = path;
        selectedFileName = path == null
            ? null
            : 'Recorded cough audio.wav';
        selectedAudioBytes = null;
      });

      if (path != null) {
        showMessage('Recording saved successfully.');
      }
    } catch (e) {
      showMessage('Could not stop recording: $e');
    }
  }

  // Select an existing audio file.
  
Future<void> pickAudioFile() async {
  try {
    final result = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['wav'],
    );

    if (result == null) return;

    final Uint8List fileBytes = await result.readAsBytes();

    setState(() {
      audioPath = result.path;
      selectedFileName = result.name;
      selectedAudioBytes = fileBytes;
      resultMessage = '';
      analysisId = null;
    });

    showMessage('Audio file selected.');
  } catch (e) {
    showMessage('File selection error: $e');
  }
}

  // Send selected or recorded audio to the cough detection API.
  Future<void> uploadAudioToBackend() async {
    if (audioPath == null && selectedAudioBytes == null) {
      showMessage('Please record or select an audio file first.');
      return;
    }

    if (isRecording) {
      showMessage('Please stop recording first.');
      return;
    }

    final patientAge = int.tryParse(patientAgeController.text.trim());
    if (patientNameController.text.trim().isEmpty ||
        patientAge == null ||
        patientAge < 1 ||
        patientAge > 120 ||
        patientGender == null) {
      showMessage('Please enter a valid name, age (1â€“120) and gender.');
      return;
    }

    if (!consentGiven) {
      showMessage('Please provide consent before submitting your screening.');
      return;
    }

    setState(() {
      isLoading = true;
      resultMessage = '';
      analysisId = null;
    });

    try {
      final uri = Uri.parse('$backendUrl/api/cough/analyze_wav');
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer ${widget.accessToken}';
      final String fileName = selectedFileName ?? 'cough_audio.wav';
      Uint8List? audioBytes = selectedAudioBytes;

      if (kIsWeb) {
        if (audioBytes == null && audioPath != null) {
          final audioResponse = await http.get(Uri.parse(audioPath!)).timeout(
            const Duration(seconds: 30),
          );

          if (audioResponse.statusCode != 200) {
            throw Exception('Could not read recorded audio.');
          }
          audioBytes = audioResponse.bodyBytes;
        }

        if (audioBytes == null || audioBytes.isEmpty) {
          throw Exception('Audio data is empty.');
        }

        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            audioBytes,
            filename: fileName,
          ),
        );
      } else {
        if (audioPath == null) {
          throw Exception('Audio file path is unavailable.');
        }

        request.files.add(
          await http.MultipartFile.fromPath(
            'file',
            audioPath!,
            filename: fileName,
          ),
        );
      }

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 90),
      );
      final responseBody = await streamedResponse.stream.bytesToString();
      final responseData = jsonDecode(responseBody);

      if (streamedResponse.statusCode == 200) {
        final bool detected = responseData['cough_detected'] == true;
        final int coughCount = responseData['coughs'] ?? 0;
        final List probabilities = responseData['probs'] ?? [];

        if (!mounted) return;
        setState(() {
          coughDetected = detected;
          coughSegmentCount = coughCount;
          segmentProbabilities = List<dynamic>.from(probabilities);
          analysisDate = DateTime.now();
          analysisId = responseData['analysis_id']?.toString();
          resultMessage = '''
${responseData['message'] ?? 'Analysis completed.'}

Cough-positive segments: $coughCount
Segments analyzed: ${probabilities.length}
Segment probabilities: ${probabilities.join(', ')}

Result: ${detected ? 'Cough-like sound detected' : 'No cough-like sound detected'}

This result detects cough-like sounds only; it does not diagnose TB.''';
        });

        showMessage('Cough audio analysis completed.');
      } else {
        throw Exception(responseData['detail'] ?? 'Server error');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        coughDetected = null;
        coughSegmentCount = null;
        segmentProbabilities = [];
        analysisDate = null;
        resultMessage = 'Analysis failed: $e';
      });
      showMessage('Analysis failed. Check the error message.');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _audioRecorder.dispose();
    patientNameController.dispose();
    patientAgeController.dispose();
    symptomsController.dispose();
    medicalHistoryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'TB Cough Detection',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.teal,
        actions: [
          IconButton(
            tooltip: 'TB Screening',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TBScreeningPage(
                        accessToken: widget.accessToken,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.biotech, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: () async => await widget.onLogout(),
            icon: const Icon(Icons.logout, color: Colors.white),
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 20),

            const Icon(
              Icons.health_and_safety,
              size: 85,
              color: Colors.teal,
            ),

            const SizedBox(height: 20),

            const Text(
              'Welcome!',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            const Text(
              'AI-Assisted Cough Sound Screening',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w600,
                color: Colors.teal,
              ),
            ),

            const SizedBox(height: 15),

            const Text(
              'Record your cough or upload a WAV audio file '
              'to check for cough-like sounds.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: Colors.black54,
              ),
            ),

            const SizedBox(height: 25),

            Card(
  child: ListTile(
    leading: const CircleAvatar(
      backgroundColor: Colors.teal,
      child: Icon(Icons.chat, color: Colors.white),
    ),
    title: const Text(
      'TB Health Assistant',
      style: TextStyle(fontWeight: FontWeight.bold),
    ),
    subtitle: const Text('Chat in English, Hindi or Marathi'),
    trailing: const Icon(Icons.arrow_forward_ios),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatbotPage(backendUrl: backendUrl),
        ),
      );
    },
  ),
),

const SizedBox(height: 12),
Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Patient Information',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: patientNameController,
                      decoration: const InputDecoration(
                        labelText: 'Patient name',
                        prefixIcon: Icon(Icons.person),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: patientAgeController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Age',
                        prefixIcon: Icon(Icons.cake),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: patientGender,
                      decoration: const InputDecoration(
                        labelText: 'Gender',
                        prefixIcon: Icon(Icons.wc),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Female', child: Text('Female')),
                        DropdownMenuItem(value: 'Male', child: Text('Male')),
                        DropdownMenuItem(value: 'Other', child: Text('Other')),
                        DropdownMenuItem(value: 'Prefer not to say', child: Text('Prefer not to say')),
                      ],
                      onChanged: (value) => setState(() => patientGender = value),
                    ),
                    const SizedBox(height: 16),

                    // Symptoms
                    TextField(
                      controller: symptomsController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Current symptoms',
                        hintText: 'Example: Cough, fever, chest pain, weight loss',
                        prefixIcon: Icon(Icons.health_and_safety),
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Duration of symptoms
                    DropdownButtonFormField<String>(
                      value: symptomDuration,
                      decoration: const InputDecoration(
                        labelText: 'How long have you had these symptoms?',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Less than 2 weeks',
                          child: Text('Less than 2 weeks'),
                        ),
                        DropdownMenuItem(
                          value: '2 to 4 weeks',
                          child: Text('2 to 4 weeks'),
                        ),
                        DropdownMenuItem(
                          value: '1 to 3 months',
                          child: Text('1 to 3 months'),
                        ),
                        DropdownMenuItem(
                          value: 'More than 3 months',
                          child: Text('More than 3 months'),
                        ),
                        DropdownMenuItem(
                          value: 'Not sure',
                          child: Text('Not sure'),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => symptomDuration = value);
                      },
                    ),

                    const SizedBox(height: 12),

                    // Previous TB history
                    DropdownButtonFormField<String>(
                      value: previousTB,
                      decoration: const InputDecoration(
                        labelText: 'Have you had TB before?',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Yes',
                          child: Text('Yes'),
                        ),
                        DropdownMenuItem(
                          value: 'No',
                          child: Text('No'),
                        ),
                        DropdownMenuItem(
                          value: 'Not sure',
                          child: Text('Not sure'),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => previousTB = value);
                      },
                    ),

                    const SizedBox(height: 12),

                    // Other medical history
                    TextField(
                      controller: medicalHistoryController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Other medical history (optional)',
                        hintText: 'Mention any relevant medical conditions',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Consent
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: consentGiven,
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (value) {
                        setState(() {
                          consentGiven = value ?? false;
                        });
                      },
                      title: const Text(
                        'I consent to storing my patient information '
                        'and cough audio for my screening records.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),

                    
                  ],
                ),
              ),
            ),

            const SizedBox(height: 25),

            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: isLoading
                    ? null
                    : (isRecording
                        ? stopRecording
                        : startRecording),
                icon: Icon(
                  isRecording ? Icons.stop : Icons.mic,
                ),
                label: Text(
                  isRecording
                      ? 'Stop Recording'
                      : 'Record Cough',
                  style: const TextStyle(fontSize: 17),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isRecording ? Colors.red : Colors.teal,
                  foregroundColor: Colors.white,
                ),
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 55,
              child: OutlinedButton.icon(
                onPressed: isRecording || isLoading
                    ? null
                    : pickAudioFile,
                icon: const Icon(Icons.upload_file),
                label: const Text(
                  'Upload Cough Audio',
                  style: TextStyle(fontSize: 17),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.teal,
                  side: const BorderSide(color: Colors.teal),
                ),
              ),
            ),

            const SizedBox(height: 20),

            if (isRecording)
              const Text(
                'Recording in progress...',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),

            if (selectedFileName != null)
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.audio_file,
                    color: Colors.teal,
                  ),
                  title: Text(selectedFileName!),
                  subtitle: const Text('Audio ready to upload'),
                ),
              ),

            const SizedBox(height: 15),

            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: isLoading || isRecording
                    ? null
                    : uploadAudioToBackend,
                icon: isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.cloud_upload),
                label: Text(
                  isLoading ? 'Sending Audio...' : 'Send for Analysis',
                  style: const TextStyle(fontSize: 17),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              ),
            ),

            if (resultMessage.isNotEmpty) ...[
              const SizedBox(height: 20),
              Card(
                color: Colors.teal.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Backend Response',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(resultMessage),
                      if (analysisId != null) ...[
                        const SizedBox(height: 8),
                        SelectableText(
                          'Analysis ID: $analysisId',
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            if (coughDetected != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: generatePatientReport,
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('Download Patient Report (PDF)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 30),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.orange.shade200,
                ),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.orange,
                    size: 28,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Medical Disclaimer',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'This tool detects cough-like sounds only. It does not '
                    'diagnose, confirm, or rule out tuberculosis (TB). '
                    'A cough result is not a medical diagnosis. Please '
                    'consult a qualified healthcare professional for '
                    'clinical assessment and appropriate TB testing.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),
          ],
        ),
      ),
    );
  }
}
