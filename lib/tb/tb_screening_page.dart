
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';

class TBScreeningPage extends StatefulWidget {
  final String accessToken;

  const TBScreeningPage({
    super.key,
    required this.accessToken,
  });

  @override
  State<TBScreeningPage> createState() => _TBScreeningPageState();
}

class _TBScreeningPageState extends State<TBScreeningPage> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final ageController = TextEditingController();
  final symptomsController = TextEditingController();
  final durationController = TextEditingController();
  final medicalHistoryController = TextEditingController();

  final String backendUrl = const String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  String gender = 'Male';
  String previousTB = 'No';

  bool consent = false;
  bool isSaving = false;
  bool isLoadingHistory = false;

  List<dynamic> screeningHistory = [];
  PlatformFile? selectedAudio;
  Uint8List? selectedAudioBytes;
  String? experimentalScore;
  String? tbResultMessage;
  static const Color primaryColor = Color(0xFF512DA8);
  static const Color lightPurple = Color(0xFFF3EEFA);

  @override
  void initState() {
    super.initState();
    loadHistory();
  }

  @override
  void dispose() {
    nameController.dispose();
    ageController.dispose();
    symptomsController.dispose();
    durationController.dispose();
    medicalHistoryController.dispose();
    super.dispose();
  }

  Future<void> loadHistory() async {
    if (!mounted) return;

    setState(() => isLoadingHistory = true);

    try {
      final response = await http.get(
        Uri.parse('$backendUrl/api/tb/screenings'),
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (mounted) {
          setState(() {
            screeningHistory = data['screenings'] ?? [];
          });
        }
      } else {
        debugPrint('TB history error: ${response.body}');
      }
    } catch (error) {
      debugPrint('TB history connection error: $error');
    } finally {
      if (mounted) {
        setState(() => isLoadingHistory = false);
      }
    }
  }
Future<void> pickAudioFile() async {
  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['wav'],
    );

    if (file == null) return;

    final bytes = await file.readAsBytes();

    if (!mounted) return;

    setState(() {
      selectedAudio = file;
      selectedAudioBytes = bytes;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Selected: ${file.name}'),
        backgroundColor: Colors.green,
      ),
    );
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Audio selection error: $error')),
    );
  }
}

  Future<void> saveScreening() async {
    if (!_formKey.currentState!.validate()) return;

    if (!consent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please provide consent before continuing.'),
        ),
      );
      return;
    }
    if (selectedAudio == null || selectedAudioBytes == null) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Please select a WAV audio file first.'),
    ),
  );
  return;
}
    setState(() => isSaving = true);

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$backendUrl/api/tb/screenings'),
      );

      request.headers['Authorization'] =
          'Bearer ${widget.accessToken}';

      request.fields.addAll({
        'full_name': nameController.text.trim(),
        'age': ageController.text.trim(),
        'gender': gender,
        'symptoms': symptomsController.text.trim(),
        'symptom_duration': durationController.text.trim(),
        'previous_tb': previousTB,
        'medical_history': medicalHistoryController.text.trim(),
        'consent': 'true',
      });
       request.files.add(
  http.MultipartFile.fromBytes(
    'file',
    selectedAudioBytes!,
    filename: selectedAudio!.name,
  ),
);
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (!mounted) return;

        setState(() {
          experimentalScore = data['experimental_score']?.toString();
          tbResultMessage = data['message']?.toString() ??
              'Experimental research score generated. This is not a TB diagnosis.';

          gender = 'Male';
          previousTB = 'No';
          consent = false;
          selectedAudio = null;
          selectedAudioBytes = null;
        });

        nameController.clear();
        ageController.clear();
        symptomsController.clear();
        durationController.clear();
        medicalHistoryController.clear();

        await loadHistory();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              data['message'] ?? 'TB screening details saved.',
            ),
            backgroundColor: Colors.green.shade700,
          ),
        );
      } else {
        throw Exception(
          data['detail'] ?? 'Unable to save screening details.',
        );
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Widget sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, top: 8),
      child: Row(
        children: [
          Icon(icon, color: primaryColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget textField({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    bool requiredField = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: maxLines == 1
              ? const Icon(Icons.edit_outlined)
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(
              color: primaryColor,
              width: 1.5,
            ),
          ),
          filled: true,
          fillColor: Colors.white,
          alignLabelWithHint: maxLines > 1,
        ),
        validator: requiredField
            ? (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter $label';
                }

                if (label == 'Age') {
                  final age = int.tryParse(value.trim());
                  if (age == null || age < 1 || age > 120) {
                    return 'Enter a valid age between 1 and 120';
                  }
                }

                return null;
              }
            : null,
      ),
    );
  }

  Widget dropdownField({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.arrow_drop_down_circle_outlined),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          filled: true,
          fillColor: Colors.white,
        ),
        items: items.map((item) {
          return DropdownMenuItem<String>(
            value: item,
            child: Text(item),
          );
        }).toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget sectionCard({
    required Widget child,
  }) {
    return Card(
      elevation: 1,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: child,
      ),
    );
  }
 Widget modelStatusCard() {
  return Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFFF3EEFA),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.deepPurple.shade200),
    ),
    child: const Column(
      children: [
        Icon(
          Icons.biotech,
          color: Colors.deepPurple,
          size: 38,
        ),
        SizedBox(height: 10),
        Text(
          'Experimental TB Model Connected',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: Colors.deepPurple,
          ),
        ),
        SizedBox(height: 8),
        Text(
          'The separate TB research model is integrated '
          'with the backend. Upload a WAV audio sample '
          'to generate an experimental research score. '
          'This is not a confirmed TB diagnosis.',
          textAlign: TextAlign.center,
          style: TextStyle(height: 1.5),
        ),
      ],
    ),
  );
}

  Widget historyCard(dynamic item) {
    final name = item['full_name']?.toString() ?? 'Patient';
    final age = item['age']?.toString() ?? '-';
    final patientGender = item['gender']?.toString() ?? '-';
    final symptoms = item['symptoms']?.toString() ?? '';
    final createdAt = item['created_at']?.toString() ?? '';

    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: lightPurple,
                  child: const Icon(
                    Icons.person_outline,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                const Icon(
                  Icons.check_circle_outline,
                  color: Colors.green,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                Text('Age: $age'),
                Text('Gender: $patientGender'),
              ],
            ),
            if (symptoms.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Symptoms: $symptoms',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (createdAt.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Submitted: $createdAt',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
             'Status: Screening details saved | Research model available',
              style: TextStyle(
                color: Colors.deepOrange,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F6FA),
      appBar: AppBar(
        title: const Text(
          'TB Screening',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: isLoadingHistory ? null : loadHistory,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh history',
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding =
                constraints.maxWidth < 600 ? 16.0 : 28.0;

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 24,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF512DA8),
                                Color(0xFF7E57C2),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Column(
                            children: [
                              Icon(
                                Icons.biotech,
                                size: 55,
                                color: Colors.white,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Separate TB Screening',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'A separate section for collecting '
                                'TB screening information.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 22),

                        sectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              sectionTitle(
                                'Patient Information',
                                Icons.person_outline,
                              ),
                              textField(
                                controller: nameController,
                                label: 'Patient name',
                                requiredField: true,
                              ),
                              textField(
                                controller: ageController,
                                label: 'Age',
                                keyboardType: TextInputType.number,
                                requiredField: true,
                              ),
                              dropdownField(
                                label: 'Gender',
                                value: gender,
                                items: ['Male', 'Female', 'Other'],
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => gender = value);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),

                        sectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              sectionTitle(
                                'Symptoms and Medical Details',
                                Icons.medical_information_outlined,
                              ),
                              textField(
                                controller: symptomsController,
                                label: 'Symptoms',
                                hint: 'Describe any symptoms',
                                maxLines: 3,
                              ),
                              textField(
                                controller: durationController,
                                label: 'Symptom duration',
                                hint: 'Example: 2 weeks',
                              ),
                              dropdownField(
                                label: 'Previous TB history',
                                value: previousTB,
                                items: ['No', 'Yes', 'Not sure'],
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => previousTB = value);
                                  }
                                },
                              ),
                              textField(
                                controller: medicalHistoryController,
                                label: 'Other medical history',
                                hint: 'Enter additional information',
                                maxLines: 3,
                              ),
                            ],
                          ),
                        ),

                        sectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              sectionTitle(
                                'TB Audio Sample',
                                Icons.audio_file_outlined,
                              ),
                              OutlinedButton.icon(
                                onPressed: isSaving ? null : pickAudioFile,
                                icon: const Icon(Icons.upload_file),
                                label: const Text('Choose WAV Audio File'),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                selectedAudio == null
                                    ? 'No audio file selected'
                                    : 'Selected: ${selectedAudio!.name}',
                                style: TextStyle(
                                  color: selectedAudio == null
                                      ? Colors.grey
                                      : Colors.green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Select a WAV recording for experimental TB model analysis.',
                              ),
                            ],
                          ),
                        ),

                        sectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              sectionTitle(
                                'Screening Consent',
                                Icons.verified_user_outlined,
                              ),
                              CheckboxListTile(
                                value: consent,
                                contentPadding: EdgeInsets.zero,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                activeColor: primaryColor,
                                title: const Text(
                                  'I consent to saving my screening details.',
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    consent = value ?? false;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),

                        modelStatusCard(),

                        const SizedBox(height: 18),

                        SizedBox(
                          height: 54,
                          child: ElevatedButton.icon(
                            onPressed: isSaving ? null : saveScreening,
                            icon: isSaving
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined),
                            label: Text(
                              isSaving
                                  ? 'Saving screening...'
                                  : 'Save TB Screening',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.grey,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        if (experimentalScore != null) ...[
                          Card(
    color: Colors.deepPurple.shade50,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Experimental TB Research Result',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Experimental score: $experimentalScore',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Text(tbResultMessage ?? ''),
          const SizedBox(height: 10),
          const Text(
            'This research score is not a TB diagnosis. '
            'It must not be interpreted as a confirmed '
            'positive or negative result.',
            style: TextStyle(
              color: Colors.red,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  ),
],
                        const SizedBox(height: 30),

                        sectionTitle(
                          'Previous TB Screening Records',
                          Icons.history,
                        ),

                        if (isLoadingHistory)
                          const Padding(
                            padding: EdgeInsets.all(25),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: primaryColor,
                              ),
                            ),
                          )
                        else if (screeningHistory.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Column(
                              children: [
                                Icon(
                                  Icons.folder_open_outlined,
                                  size: 40,
                                  color: Colors.grey,
                                ),
                                SizedBox(height: 10),
                                Text('No TB screening records found.'),
                              ],
                            ),
                          )
                        else
                          ...screeningHistory.map(historyCard),

                        const SizedBox(height: 22),

                        const Text(
                          'Important: This page is not a medical '
                          'diagnostic tool. No TB diagnosis is made. '
                          'Please consult a qualified healthcare '
                          'professional for TB testing and diagnosis.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                            height: 1.5,
                          ),
                        ),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
