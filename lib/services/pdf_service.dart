import 'dart:io';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart'; 
import 'package:open_file/open_file.dart';        
import '../models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PdfService {
  
  // --- MÉTODO INTERNO PARA GUARDAR FÍSICAMENTE Y ABRIR EL ARCHIVO ---
  static Future<void> _saveAndOpenPdf(pw.Document pdf, String fileName) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final String filePath = "${directory.path}/$fileName";
      final file = File(filePath);
      await file.writeAsBytes(await pdf.save());
      await OpenFile.open(filePath);
    } catch (e) {
      print("Error al descargar o abrir el PDF: $e");
    }
  }

  // --- NUEVO MÉTODO: REPORTE DE AGENDA (ESTILO GOOGLE CALENDAR) ---
  static Future<void> generateAgendaPDF(List<dynamic> tareas, DateTime fecha) async {
    final pdf = pw.Document();
    final String fechaStr = DateFormat('EEEE, d MMMM yyyy').format(fecha);
    final logo = await _loadLogo();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text("WORK SCHEDULE", style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: PdfColors.purple900)),
                if (logo != null) pw.Image(logo, width: 80),
              ],
            ),
            pw.SizedBox(height: 10),
            pw.Text("Date: $fechaStr", style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.Divider(thickness: 1.5, color: PdfColors.purple),
            pw.SizedBox(height: 20),
            if (tareas.isEmpty)
              pw.Center(child: pw.Text("No tasks scheduled for this day.", style: pw.TextStyle(fontStyle: pw.FontStyle.italic)))
            else
              pw.TableHelper.fromTextArray(
                headerDecoration: const pw.BoxDecoration(color: PdfColors.purple800),
                headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold),
                headers: ['Time', 'Description', 'Status'],
                data: tareas.map((t) {
                  final data = t.data() as Map<String, dynamic>;
                  final hora = DateFormat('HH:mm').format((data['fecha_hora'] as Timestamp).toDate());
                  final estado = (data['completada'] ?? false) ? "COMPLETED" : "PENDING";
                  return [hora, data['tarea'], estado];
                }).toList(),
              ),
            pw.Spacer(),
            pw.Center(child: pw.Text("Purple Quality Building & Maintenance - Action Route Report", style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey))),
          ],
        ),
      ),
    );

    await _saveAndOpenPdf(pdf, 'Agenda_${DateFormat('yyyyMMdd').format(fecha)}.pdf');
  }

  // --- MÉTODO 1: FACTURA PARA CLIENTE ---
  static Future<void> generateInvoice(Factura factura, String nombreCliente, Job job) async {
    final pdf = pw.Document();
    final logo = await _loadLogo();
    final DateFormat formatter = DateFormat('dd MMMM yyyy');

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (logo != null) pw.Image(logo, width: 110) 
                  else pw.SizedBox(width: 100, child: pw.Text("PQ LOGO")),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text("Attila Gozner", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
                      pw.Text("27 Larch Avenue"),
                      pw.Text("Chorley"),
                      pw.Text("Lancashire PR6 0JL"),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 40),
              pw.Divider(thickness: 0.5, color: PdfColors.grey400),
              pw.SizedBox(height: 10),

              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(nombreCliente, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      pw.Text(job.address),
                      pw.Text(job.postcode),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text("INVOICE ${factura.facturaNro}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16)),
                      pw.Text(formatter.format(factura.fechaEmision), style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      pw.Text("Payment due by ${formatter.format(factura.fechaVencimiento)}", 
                        style: pw.TextStyle(color: PdfColors.grey600, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 30),

              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.black),
                cellStyle: const pw.TextStyle(fontSize: 9),
                columnWidths: {
                  0: const pw.FlexColumnWidth(1),
                  1: const pw.FlexColumnWidth(4),
                  2: const pw.FlexColumnWidth(1.5),
                  3: const pw.FlexColumnWidth(1.5),
                },
                headers: ['Quantity', 'Details', 'Unit Price (£)', 'Subtotal (£)'],
                data: [
                  [
                    '1:00 Job', 
                    '${job.brief}\nMaterials £${job.materialCosts.toStringAsFixed(2)}', 
                    factura.montoTotal.toStringAsFixed(2), 
                    factura.montoTotal.toStringAsFixed(2)
                  ],
                ],
              ),

              pw.SizedBox(height: 10),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Text("GBP Total", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                  pw.SizedBox(width: 50),
                  pw.Text("£${factura.montoTotal.toStringAsFixed(2)}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                ],
              ),

              pw.Spacer(),
              pw.Divider(thickness: 0.5),

              pw.Text("Payment Details", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
              pw.SizedBox(height: 10),
              pw.Text("Mettel"),
              pw.RichText(text: pw.TextSpan(children: [
                pw.TextSpan(text: "Bank/Sort Code: ", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                const pw.TextSpan(text: "04-03-33", style: pw.TextStyle(fontSize: 10)),
              ])),
              pw.RichText(text: pw.TextSpan(children: [
                pw.TextSpan(text: "Account Number: ", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                const pw.TextSpan(text: "19278427", style: pw.TextStyle(fontSize: 10)),
              ])),
              pw.RichText(text: pw.TextSpan(children: [
                pw.TextSpan(text: "Payment Reference: ", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                pw.TextSpan(text: factura.facturaNro, style: const pw.TextStyle(fontSize: 10)),
              ])),
            ],
          );
        },
      ),
    );

    await _saveAndOpenPdf(pdf, 'Invoice_${factura.facturaNro}.pdf');
  }

  // --- MÉTODO 2: COMPROBANTE PARA EMPLEADO ---
  static Future<void> generateEmployeeReceipt({
    required Employee employee,
    required Job job,
    required double hours,
    required double totalPay,
  }) async {
    final pdf = pw.Document();
    final logo = await _loadLogo();
    final DateFormat formatter = DateFormat('dd/MM/yyyy'); 

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Padding(
            padding: const pw.EdgeInsets.all(35),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _buildHeaderReceipt(logo),
                pw.SizedBox(height: 30),
                pw.Text("PAYMENT RECEIPT (LABOR SERVICES)", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.purple900)),
                pw.Divider(thickness: 1, color: PdfColors.purple100),
                pw.SizedBox(height: 20),
                pw.Text("EMPLOYEE: ${employee.nombre}", style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                pw.Text("PROJECT: ${job.clientName}"),
                pw.Text("DATE: ${formatter.format(DateTime.now())}"), 
                pw.SizedBox(height: 20),
                pw.TableHelper.fromTextArray(
                  headerDecoration: const pw.BoxDecoration(color: PdfColors.purple800),
                  headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold),
                  headers: ['Description', 'Hours', 'Rate', 'Subtotal'],
                  data: [[
                    'Labor services provided',
                    hours.toStringAsFixed(1),
                    'Calculation Applied',
                    '£ ${totalPay.toStringAsFixed(2)}'
                  ]],
                ),
                pw.SizedBox(height: 30),
                pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text("TOTAL: £ ${totalPay.toStringAsFixed(2)}", style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold))),
                pw.Spacer(),
                pw.Center(child: pw.Text("Purple Quality - Lancashire, UK", style: const pw.TextStyle(fontSize: 8))),
              ],
            ),
          );
        },
      ),
    );

    String safeName = employee.nombre.replaceAll(' ', '_');
    await _saveAndOpenPdf(pdf, 'Receipt_$safeName.pdf');
  }

  // --- MÉTODO 3: RUTA DE ACCIÓN ---
  static Future<void> generateWorkOrder(Job job, Map<String, dynamic> data) async {
    final pdf = pw.Document();
    final logo = await _loadLogo();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(35),
        build: (pw.Context context) => [
          pw.Center(child: logo != null ? pw.Image(logo, width: 140) : pw.Text("PURPLE QUALITY", style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold))),
          pw.SizedBox(height: 15),
          pw.Center(child: pw.Text("WORK ORDER / JOB INSTRUCTION", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold))),
          pw.SizedBox(height: 25),
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey400),
            columnWidths: {0: const pw.FlexColumnWidth(1), 1: const pw.FlexColumnWidth(2)},
            cellPadding: const pw.EdgeInsets.all(8),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            data: [
              ['Client', job.clientName],
              ['Employee', data['employee_names'] ?? 'Not assigned'],
              ['Job Address', "${job.address}, ${job.postcode}"],
              ['Payment for Job', "£${job.totalAmount.toStringAsFixed(2)}"],
              ['Start Date & Time', data['start_date_time'] ?? 'As per schedule'],
            ],
          ),
          pw.SizedBox(height: 30),
          _buildWorkSection("Job Description", data['description']),
          _buildWorkSection("Exclusions – DO NOT TOUCH", data['exclusions']),
          _buildWorkSection("Materials Provided", data['materials'] ?? "All materials are provided by Purple Quality Building & Maintenance."),
          _buildWorkSection("Important Instruction", data['important'] ?? "The technician must take clear photos before starting the job and after completing the work."),
          pw.SizedBox(height: 40),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text("Signed:", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
              pw.SizedBox(height: 5),
              pw.Text("Attila Gozner", style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.Text("Director\nPurple Quality Building & Maintenance"),
              pw.SizedBox(height: 10),
              pw.Text("Valeria Planas", style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.Text("Manager\nPurple Quality Building & Maintenance"),
              pw.SizedBox(height: 20),
              pw.Text("Website: www.purplequality.co.uk", style: const pw.TextStyle(fontSize: 10)),
              pw.Text("Email: gozner@purplequality.co.uk", style: const pw.TextStyle(fontSize: 10)),
            ]
          )
        ],
      ),
    );

    await _saveAndOpenPdf(pdf, 'WorkOrder_${job.clientName.replaceAll(' ', '_')}.pdf');
  }

  // --- HELPERS ---
  static pw.Widget _buildWorkSection(String title, String? content) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(title, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text(content ?? 'N/A', style: const pw.TextStyle(fontSize: 11)),
        pw.SizedBox(height: 18),
      ]
    );
  }

  static Future<pw.MemoryImage?> _loadLogo() async {
    try {
      final ByteData bytes = await rootBundle.load('assets/logo_purple.png');
      return pw.MemoryImage(bytes.buffer.asUint8List());
    } catch (e) { return null; }
  }

  static pw.Widget _buildHeaderReceipt(pw.MemoryImage? logo) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        if (logo != null) pw.Image(logo, width: 80),
        pw.Text("PURPLE QUALITY", style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColors.purple900)),
      ],
    );
  }
}