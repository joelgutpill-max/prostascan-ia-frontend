import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// URL del servidor Flask expuesto.
// **ATENCIÓN:** Esta URL debe ser reemplazada por la URL real expuesta por el puerto 5000.
// La URL expuesta es: https://5000-iejuv4q9wkw85s4x0xq23-9e426f2f.manusvm.computer
const String API_BASE_URL = "https://5000-iejuv4q9wkw85s4x0xq23-9e426f2f.manusvm.computer";

void main() {
  runApp(const ProstateCancerApp());
}

class ProstateCancerApp extends StatelessWidget {
  const ProstateCancerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'YOLOv12 Prostate Cancer',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: const DiagnosisScreen(),
    );
  }
}

class DiagnosisScreen extends StatefulWidget {
  const DiagnosisScreen({super.key});

  @override
  State<DiagnosisScreen> createState() => _DiagnosisScreenState();
}

class _DiagnosisScreenState extends State<DiagnosisScreen> {
  File? _selectedImage;
  String _diagnosisResult = "Seleccione una imagen mpMRI para comenzar el análisis.";
  bool _isLoading = false;
  String? _processedImageBase64;
  double? _riskScore;
  String? _riskLabel;

  final ImagePicker _picker = ImagePicker();

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        _selectedImage = File(image.path);
        _diagnosisResult = "Imagen seleccionada. Presione 'Analizar' para ejecutar YOLOv12.";
        _processedImageBase64 = null;
        _riskScore = null;
        _riskLabel = null;
      });
    }
  }

  Future<void> _analyzeImage() async {
    if (_selectedImage == null) {
      setState(() {
        _diagnosisResult = "Por favor, seleccione una imagen primero.";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _diagnosisResult = "Analizando imagen con YOLOv12 (simulado)...";
    });

    try {
      var uri = Uri.parse('$API_BASE_URL/api/infer');
      var request = http.MultipartRequest('POST', uri)
        ..files.add(await http.MultipartFile.fromPath('image', _selectedImage!.path));

      var response = await request.send();

      if (response.statusCode == 200) {
        final responseBody = await response.stream.bytesToString();
        final jsonResponse = json.decode(responseBody);

        if (jsonResponse['status'] == 'success') {
          setState(() {
            _processedImageBase64 = jsonResponse['processed_image'];
            _riskScore = jsonResponse['risk_score'];
            _riskLabel = jsonResponse['risk_label'];
            _diagnosisResult = "Análisis completado. Riesgo: $_riskLabel (Score: ${_riskScore!.toStringAsFixed(2)})";
          });
        } else {
          setState(() {
            _diagnosisResult = "Error en la inferencia: ${jsonResponse['message']}";
          });
        }
      } else {
        setState(() {
          _diagnosisResult = "Error de conexión con el servidor: ${response.statusCode}";
        });
      }
    } catch (e) {
      setState(() {
        _diagnosisResult = "Excepción al analizar la imagen: $e";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<Uint8List> _generatePdf() async {
    final pdf = pw.Document();
    
    // Convertir la imagen procesada a formato de imagen PDF
    pw.ImageProvider? processedImagePdf;
    if (_processedImageBase64 != null) {
      final imageBytes = base64Decode(_processedImageBase64!);
      processedImagePdf = pw.MemoryImage(imageBytes);
    }
    
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Informe de Diagnóstico Asistido por IA', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 20),
              pw.Text('Fecha del Análisis: ${DateTime.now().toLocal().toString().split(' ')[0]}'),
              pw.Text('Modelo de IA: YOLOv12 (Detección, Segmentación y Clasificación)'),
              pw.SizedBox(height: 20),
              pw.Divider(),
              pw.Text('Resultado de Clasificación de Riesgo', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),
              pw.Text('Nivel de Riesgo Detectado: ${_riskLabel ?? "N/A"}', style: pw.TextStyle(fontSize: 16, color: _riskLabel == 'Alto' ? PdfColors.red : PdfColors.green)),
              pw.Text('Puntuación de Riesgo (Score): ${_riskScore?.toStringAsFixed(2) ?? "N/A"}'),
              pw.SizedBox(height: 20),
              if (processedImagePdf != null) ...[
                pw.Text('Visualización del Análisis (ROI y Segmentación)', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 10),
                pw.Center(child: pw.Image(processedImagePdf, height: 300)),
              ],
              pw.SizedBox(height: 30),
              pw.Text('Recomendaciones (Simuladas):', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.Text('Se recomienda correlacionar este resultado con la clínica del paciente y otras pruebas diagnósticas. La detección de un riesgo alto (Score > 0.8) sugiere la necesidad de una biopsia dirigida.'),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  void _printPdf() async {
    if (_processedImageBase64 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debe realizar un análisis primero para generar el PDF.')),
      );
      return;
    }
    final pdfBytes = await _generatePdf();
    await Printing.sharePdf(bytes: pdfBytes, filename: 'Informe_YOLOv12_${DateTime.now().millisecondsSinceEpoch}.pdf');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('YOLOv12 Cáncer de Próstata'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _printPdf,
            tooltip: 'Generar y Compartir PDF',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 1. Área de Selección de Imagen
            ElevatedButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.image),
              label: const Text('Seleccionar Imagen mpMRI'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
            const SizedBox(height: 20),
            
            // 2. Previsualización y Resultados
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8.0),
              ),
              height: 300,
              child: _processedImageBase64 != null
                  ? Image.memory(
                      base64Decode(_processedImageBase64!),
                      fit: BoxFit.contain,
                    )
                  : _selectedImage != null
                      ? Image.file(_selectedImage!, fit: BoxFit.contain)
                      : const Center(child: Text('Sin imagen para mostrar')),
            ),
            const SizedBox(height: 20),

            // 3. Botón de Análisis
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _analyzeImage,
              icon: _isLoading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.local_hospital),
              label: Text(_isLoading ? 'Analizando...' : 'Ejecutar YOLOv12'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade800,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
            const SizedBox(height: 20),

            // 4. Panel de Resultados
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Resultado del Análisis',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const Divider(),
                    Text(_diagnosisResult),
                    if (_riskLabel != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Riesgo Detectado: $_riskLabel',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _riskLabel == 'Alto' ? Colors.red : Colors.green,
                        ),
                      ),
                      Text('Score de Riesgo: ${_riskScore!.toStringAsFixed(2)}'),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
