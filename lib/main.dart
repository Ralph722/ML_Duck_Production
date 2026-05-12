import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:html' as html;

void main() {
  runApp(const DuckAIApp());
}

class DuckAIApp extends StatelessWidget {
  const DuckAIApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.orange, useMaterial3: true),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => DashboardScreenState();
}

class DashboardScreenState extends State<DashboardScreen> {
  // CHANGE THIS TO YOUR IP ADDRESS
  final String _baseUrl = "http://10.0.0.33:8000";

  final TextEditingController _duckController = TextEditingController(
    text: "100",
  );
  Map<String, dynamic>? _prediction;
  bool _isLoading = false;
  bool _isModelTrained = false;

  Future<void> _uploadCSV() async {
    html.FileUploadInputElement uploadInput = html.FileUploadInputElement();
    uploadInput.accept = '.csv';
    uploadInput.click();

    uploadInput.onChange.listen((e) async {
      if (uploadInput.files!.isEmpty) return;

      html.File file = uploadInput.files![0];

      setState(() => _isLoading = true);

      try {
        final reader = html.FileReader();
        reader.readAsArrayBuffer(file);

        await reader.onLoad.first;

        final bytes = reader.result as List<int>;

        var request = http.MultipartRequest(
          'POST',
          Uri.parse('$_baseUrl/upload-csv'),
        );
        request.files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: file.name),
        );

        var response = await request.send();
        var responseBody = await response.stream.bytesToString();

        print("Upload Response: $responseBody");

        if (response.statusCode == 200) {
          _isModelTrained = true;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("CSV Uploaded! Model Trained Successfully!"),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Upload Failed: $responseBody")),
          );
        }
      } catch (e) {
        print("Upload Error: $e");
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Connection Error: $e")));
      }

      setState(() => _isLoading = false);
    });
  }

  Future<void> _runAnalysis() async {
    if (!_isModelTrained) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please upload CSV file first!")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await http.get(
        Uri.parse(
          '$_baseUrl/predict?duck_count=${_duckController.text}&money_on_hand=0',
        ),
      );

      print("Prediction Response: ${response.body}");

      if (response.statusCode == 200) {
        setState(() {
          _prediction = jsonDecode(response.body);
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Prediction Failed: ${response.body}")),
        );
      }
    } catch (e) {
      print("Prediction Error: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Cannot connect to server. Make sure FastAPI is running.",
          ),
        ),
      );
    }

    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(" Duck Farming AI"),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Input Section
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    TextField(
                      controller: _duckController,
                      decoration: const InputDecoration(
                        labelText: "Number of Ducks",
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _uploadCSV,
                            icon: const Icon(Icons.upload_file),
                            label: const Text("Upload CSV"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.grey[200],
                              foregroundColor: Colors.black,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _runAnalysis,
                            icon: const Icon(Icons.analytics),
                            label: const Text("Predict"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!_isModelTrained)
                      const Padding(
                        padding: EdgeInsets.only(top: 8.0),
                        child: Text(
                          "⚠️ Upload a CSV file to train the model first",
                          style: TextStyle(color: Colors.orange, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Loading Indicator
            if (_isLoading) const Center(child: CircularProgressIndicator()),

            // Results Section
            if (_prediction != null && !_isLoading) _buildResults(),
          ],
        ),
      ),
    );
  }

  Widget _buildResults() {
    var ops = _prediction!['operational_forecast'];
    var fin = _prediction!['financial_forecast'];

    // Calculate profit/loss color
    bool isProfit = fin['net_income'] >= 0;

    return Column(
      children: [
        // Row 1: Feeds Consumed + Waste Produced
        Row(
          children: [
            Expanded(
              child: _statCard(
                title: "Feeds Consumed",
                value: "${ops['commercial_feeds_kg']} KG",
                subtitle: "Cost: ₱${fin['expenses']}",
                icon: Icons.restaurant,
                iconColor: Colors.brown,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statCard(
                title: "Waste Produced",
                value: "${ops['waste_pellets_kg']} KG",
                subtitle: "${ops['restaurants_needed']} Restaurants",
                icon: Icons.recycling,
                iconColor: Colors.green,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Row 2: Total Eggs + Egg Price
        Row(
          children: [
            Expanded(
              child: _statCard(
                title: "Total Eggs",
                value: "${ops['predicted_eggs']}",
                subtitle: "Daily Production",
                icon: Icons.egg,
                iconColor: Colors.amber,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statCard(
                title: "Egg Price",
                value: "₱7.00",
                subtitle: "Current Market Rate",
                icon: Icons.sell,
                iconColor: Colors.blue,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Financial Summary Section
        const Text(
          "Profit & Loss Summary",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const Divider(),
        _financeRow("Total Income", "₱${fin['income']}", Colors.green),
        _financeRow("Total Expenses", "- ₱${fin['expenses']}", Colors.red),
        const Divider(thickness: 2),
        _financeRow(
          "Net Income",
          "₱${fin['net_income']}",
          isProfit ? Colors.green : Colors.red,
          isBold: true,
        ),
        if (!isProfit)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Text(
              "⚠️ Warning: The farm is operating at a loss!",
              style: TextStyle(color: Colors.red[700], fontSize: 12),
            ),
          ),
      ],
    );
  }

  // Stat Card Widget (matches the exact style in your screenshot)
  Widget _statCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Icon(icon, color: iconColor, size: 32),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontSize: 14, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // Finance Row Widget
  Widget _financeRow(
    String label,
    String amount,
    Color color, {
    bool isBold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            amount,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
