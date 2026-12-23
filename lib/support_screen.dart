import 'package:flutter/material.dart';
import 'app_data.dart';
import 'constants.dart';
import 'utils.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final phone = appData.supportPhone;
    return Scaffold(
      appBar: AppBar(title: const Text('الدعم')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Icon(Icons.headset_mic, size: 64, color: kPrimary),
          const SizedBox(height: 12),
          Text(appData.supportText, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.7)),
          const SizedBox(height: 16),
          if (phone.isNotEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.phone, color: kPrimary),
                title: Text(phone, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('رقم الدعم'),
                trailing: IconButton(icon: const Icon(Icons.copy), onPressed: () => copyText(phone)),
              ),
            ),
        ],
      ),
    );
  }
}
