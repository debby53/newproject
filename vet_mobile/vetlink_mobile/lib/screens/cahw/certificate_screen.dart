import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/models.dart';
import '../../theme/app_colors.dart';

/// Renders a completion certificate and lets the learner download/print/share it as a PDF.
class CertificateScreen extends StatelessWidget {
  const CertificateScreen({super.key, required this.cert, required this.recipientName});

  final CertificationDTO cert;
  final String recipientName;

  String get _issuedDate {
    final d = DateTime.tryParse(cert.issuedDate ?? '');
    if (d == null) return DateTime.now().toLocal().toString().split(' ').first;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String get _certId => 'VL-CERT-${cert.id ?? '000'}';

  Future<pw.Document> _buildPdf() async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        build: (context) {
          return pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColor.fromInt(0xFF2E7D32), width: 6),
            ),
            padding: const pw.EdgeInsets.all(28),
            child: pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColor.fromInt(0xFF2E7D32), width: 1),
              ),
              padding: const pw.EdgeInsets.all(28),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.Text('VetLink', style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF2E7D32))),
                  pw.SizedBox(height: 8),
                  pw.Text('CERTIFICATE OF COMPLETION', style: pw.TextStyle(fontSize: 20, letterSpacing: 2)),
                  pw.SizedBox(height: 24),
                  pw.Text('This is proudly presented to', style: const pw.TextStyle(fontSize: 12)),
                  pw.SizedBox(height: 10),
                  pw.Text(recipientName, style: pw.TextStyle(fontSize: 30, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 18),
                  pw.Text('for successfully completing', style: const pw.TextStyle(fontSize: 12)),
                  pw.SizedBox(height: 8),
                  pw.Text(cert.title, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF2E7D32))),
                  if ((cert.description ?? '').isNotEmpty) ...[
                    pw.SizedBox(height: 10),
                    pw.Text(cert.description!, style: const pw.TextStyle(fontSize: 11), textAlign: pw.TextAlign.center),
                  ],
                  pw.SizedBox(height: 36),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(children: [
                        pw.Text(_issuedDate, style: const pw.TextStyle(fontSize: 12)),
                        pw.Container(width: 120, height: 1, color: PdfColors.grey),
                        pw.Text('Date Issued', style: const pw.TextStyle(fontSize: 10)),
                      ]),
                      pw.Column(children: [
                        pw.Text(cert.issuedBy ?? 'VetLink Training', style: const pw.TextStyle(fontSize: 12)),
                        pw.Container(width: 120, height: 1, color: PdfColors.grey),
                        pw.Text('Issued By', style: const pw.TextStyle(fontSize: 10)),
                      ]),
                    ],
                  ),
                  pw.SizedBox(height: 16),
                  pw.Text('Certificate ID: $_certId', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                ],
              ),
            ),
          );
        },
      ),
    );
    return doc;
  }

  Future<void> _download() async {
    final doc = await _buildPdf();
    await Printing.layoutPdf(onLayout: (format) async => doc.save(), name: '${recipientName}_certificate.pdf');
  }

  Future<void> _share() async {
    final doc = await _buildPdf();
    await Printing.sharePdf(bytes: await doc.save(), filename: '${recipientName}_certificate.pdf');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Certificate'),
        actions: [
          IconButton(tooltip: 'Share', icon: const Icon(Icons.share), onPressed: _share),
          IconButton(tooltip: 'Download / Print', icon: const Icon(Icons.download), onPressed: _download),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primary, width: 4),
              ),
              child: Column(
                children: [
                  const Text('VetLink', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.primary)),
                  const SizedBox(height: 6),
                  const Text('CERTIFICATE OF COMPLETION', style: TextStyle(fontSize: 14, letterSpacing: 2)),
                  const SizedBox(height: 20),
                  const Text('This is proudly presented to', style: TextStyle(color: AppColors.textMuted)),
                  const SizedBox(height: 8),
                  Text(recipientName, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 14),
                  const Text('for successfully completing'),
                  const SizedBox(height: 6),
                  Text(cert.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primary)),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(children: [Text(_issuedDate), const Text('Date Issued', style: TextStyle(fontSize: 11, color: AppColors.textMuted))]),
                      Column(children: [Text(cert.issuedBy ?? 'VetLink Training'), const Text('Issued By', style: TextStyle(fontSize: 11, color: AppColors.textMuted))]),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('Certificate ID: $_certId', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(onPressed: _share, icon: const Icon(Icons.share), label: const Text('Share')),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(onPressed: _download, icon: const Icon(Icons.download), label: const Text('Download')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
