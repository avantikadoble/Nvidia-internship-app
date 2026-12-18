
import 'package:flutter/material.dart';
import 'tb_patient_page.dart';
class TBHomePage extends StatelessWidget {
  const TBHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'TB Screening',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 20),
            const Icon(
              Icons.biotech,
              size: 85,
              color: Colors.deepPurple,
            ),
            const SizedBox(height: 18),
            const Text(
              'TB Screening',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'A separate section for tuberculosis screening '
              'using a dedicated AI model.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.black54),
            ),
            const SizedBox(height: 30),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 35,
                      color: Colors.orange,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'TB Model Integration Pending',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'The dedicated TB detection model has not '
                      'been integrated yet. This section is being '
                      'prepared for future model integration.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Planned Features',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
           _featureTile(
  Icons.person_outline,
  'Patient Information',
  'Enter patient details and medical history.',
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const TBPatientPage(),
      ),
    );
  },
),            _featureTile(
              Icons.audio_file,
              'Audio Recording / Upload',
              'Record or select an audio file.',
            ),
            _featureTile(
              Icons.analytics_outlined,
              'Screening Results',
              'View results after the validated TB model is integrated.',
            ),
            _featureTile(
              Icons.picture_as_pdf,
              'TB Screening Report',
              'Preview and download the screening report.',
            ),
            _featureTile(
              Icons.history,
              'Screening History',
              'View previous TB screening records.',
            ),
          ],
        ),
      ),
    );
  }

   Widget _featureTile(
    IconData icon,
    String title,
    String subtitle, {
    VoidCallback? onTap,
  }) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: Colors.deepPurple, size: 30),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      ),
    );
  }
}