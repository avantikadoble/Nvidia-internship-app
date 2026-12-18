
import 'package:flutter/material.dart';

class TBPatientPage extends StatefulWidget {
  const TBPatientPage({super.key});

  @override
  State<TBPatientPage> createState() => _TBPatientPageState();
}

class _TBPatientPageState extends State<TBPatientPage> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final ageController = TextEditingController();
  final symptomsController = TextEditingController();
  final historyController = TextEditingController();

  String? gender;
  String? symptomDuration;
  String? previousTB;
  bool consentGiven = false;

  @override
  void dispose() {
    nameController.dispose();
    ageController.dispose();
    symptomsController.dispose();
    historyController.dispose();
    super.dispose();
  }

  void continueToNextStep() {
    if (!_formKey.currentState!.validate()) return;

    if (!consentGiven) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please provide consent to continue.'),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Patient information validated. Audio screen will be added next.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Patient Information',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.person_outline,
                size: 65,
                color: Colors.deepPurple,
              ),
              const SizedBox(height: 12),
              const Text(
                'Patient Details',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Please provide the following information '
                'before starting TB screening.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 25),

              const Text(
                'Personal Information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter patient name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: ageController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Age',
                  prefixIcon: Icon(Icons.cake),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final age = int.tryParse(value ?? '');
                  if (age == null || age < 1 || age > 120) {
                    return 'Enter a valid age (1–120)';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              DropdownButtonFormField<String>(
                value: gender,
                decoration: const InputDecoration(
                  labelText: 'Gender',
                  prefixIcon: Icon(Icons.wc),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Female', child: Text('Female')),
                  DropdownMenuItem(value: 'Male', child: Text('Male')),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                  DropdownMenuItem(
                    value: 'Prefer not to say',
                    child: Text('Prefer not to say'),
                  ),
                ],
                onChanged: (value) => setState(() => gender = value),
                validator: (value) =>
                    value == null ? 'Please select gender' : null,
              ),
              const SizedBox(height: 25),

              const Text(
                'Health Information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: symptomsController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Current Symptoms',
                  hintText: 'Cough, fever, chest pain, weight loss, etc.',
                  prefixIcon: Icon(Icons.health_and_safety),
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 14),

              DropdownButtonFormField<String>(
                value: symptomDuration,
                decoration: const InputDecoration(
                  labelText: 'Duration of Symptoms',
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
              const SizedBox(height: 14),

              DropdownButtonFormField<String>(
                value: previousTB,
                decoration: const InputDecoration(
                  labelText: 'Previous TB History',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Yes', child: Text('Yes')),
                  DropdownMenuItem(value: 'No', child: Text('No')),
                  DropdownMenuItem(
                    value: 'Not sure',
                    child: Text('Not sure'),
                  ),
                ],
                onChanged: (value) {
                  setState(() => previousTB = value);
                },
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: historyController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Other Medical History (Optional)',
                  hintText: 'Mention any relevant medical history',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 20),

              Card(
                child: CheckboxListTile(
                  value: consentGiven,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (value) {
                    setState(() => consentGiven = value ?? false);
                  },
                  title: const Text(
                    'I consent to the use of the information '
                    'provided for this screening.',
                  ),
                ),
              ),
              const SizedBox(height: 20),

              ElevatedButton.icon(
                onPressed: continueToNextStep,
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Continue to Audio Screening'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
