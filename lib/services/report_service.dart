import 'package:intl/intl.dart';
import '../models/models.dart';

class ProfitLossSummary {
  final double totalExpense;
  final double totalIncome;
  final double netProfit;
  final double totalHarvestKg;
  final double costPerKg;
  final Map<String, double> expenseByCategory;
  final Map<String, double> incomeByChannel;

  const ProfitLossSummary({
    required this.totalExpense,
    required this.totalIncome,
    required this.netProfit,
    required this.totalHarvestKg,
    required this.costPerKg,
    required this.expenseByCategory,
    required this.incomeByChannel,
  });
}

class ReportService {
  ReportService._();

  static final NumberFormat _idrFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String formatRupiah(double value) => _idrFormat.format(value.round());

  static ProfitLossSummary summarize(List<FarmTransaction> transactions) {
    double expense = 0;
    double income = 0;
    double harvestKg = 0;
    final expMap = <String, double>{};
    final incMap = <String, double>{};

    for (final tx in transactions) {
      if (tx.isIncome) {
        income += tx.amountIdr;
        harvestKg += tx.weightKg;
        final ch =
            tx.salesChannel.trim().isEmpty ? tx.category : tx.salesChannel;
        incMap[ch] = (incMap[ch] ?? 0) + tx.amountIdr;
      } else {
        expense += tx.amountIdr;
        expMap[tx.category] = (expMap[tx.category] ?? 0) + tx.amountIdr;
      }
    }

    final costPerKg = harvestKg > 0 ? expense / harvestKg : 0.0;

    return ProfitLossSummary(
      totalExpense: expense,
      totalIncome: income,
      netProfit: income - expense,
      totalHarvestKg: harvestKg,
      costPerKg: costPerKg,
      expenseByCategory: expMap,
      incomeByChannel: incMap,
    );
  }

  static String formatWhatsAppReport({
    required FarmerProfile farmer,
    required Plot plot,
    required PlantingCycle cycle,
    required List<FarmTransaction> transactions,
  }) {
    final summary = summarize(transactions);
    final dateFmt = DateFormat('dd/MM/yyyy');
    final buffer = StringBuffer();

    buffer.writeln('*LAPORAN UNTUNG-RUGI SINGKONG (UbiTrack)*');
    buffer.writeln('Petani: ${farmer.name}');
    if (farmer.farmerGroup.isNotEmpty) {
      buffer.writeln('Kelompok Tani: ${farmer.farmerGroup}');
    }
    buffer.writeln('Petak: ${plot.name} (${plot.areaHa} ha)');
    buffer.writeln('Siklus: ${cycle.name} — Varietas: ${cycle.variety}');
    buffer.writeln('Tanggal Tanam: ${dateFmt.format(cycle.plantingDate)}');
    buffer.writeln('--------------------------------');
    buffer.writeln('*RINGKASAN KEUANGAN*');
    buffer.writeln('• Total Modal/Biaya: ${formatRupiah(summary.totalExpense)}');
    buffer.writeln('• Total Pemasukan: ${formatRupiah(summary.totalIncome)}');
    final statusLabel = summary.netProfit >= 0 ? 'UNTUNG' : 'RUGI';
    buffer.writeln(
      '• *$statusLabel BERSIH: ${formatRupiah(summary.netProfit)}*',
    );

    if (summary.totalHarvestKg > 0) {
      final ton = summary.totalHarvestKg / 1000.0;
      buffer.writeln(
        '• Total Panen: ${summary.totalHarvestKg.toStringAsFixed(0)} kg '
        '(${ton.toStringAsFixed(2)} ton)',
      );
      buffer.writeln('• Modal per kg: ${formatRupiah(summary.costPerKg)}/kg');
    }

    if (summary.expenseByCategory.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('*Rincian Biaya:*');
      for (final entry in summary.expenseByCategory.entries) {
        buffer.writeln('  - ${entry.key}: ${formatRupiah(entry.value)}');
      }
    }

    if (summary.incomeByChannel.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('*Rincian Penjualan / Panen:*');
      for (final entry in summary.incomeByChannel.entries) {
        buffer.writeln('  - ${entry.key}: ${formatRupiah(entry.value)}');
      }
    }

    buffer.writeln('');
    buffer.writeln('_Dikirim dari aplikasi UbiTrack (offline-first)_');
    return buffer.toString();
  }

  static String formatCsvTransactions(List<FarmTransaction> transactions) {
    final buffer = StringBuffer();
    buffer.writeln('Tanggal,Tipe,Kategori,Saluran,Berat_Kg,Nominal_IDR,Catatan');
    for (final tx in transactions) {
      final dateStr = DateFormat('yyyy-MM-dd').format(tx.txDate);
      final safeNote = tx.note.replaceAll('"', '""');
      final safeCat = tx.category.replaceAll('"', '""');
      final safeCh = tx.salesChannel.replaceAll('"', '""');
      buffer.writeln(
        '$dateStr,${tx.type},"$safeCat","$safeCh",'
        '${tx.weightKg.toStringAsFixed(1)},${tx.amountIdr.round()},"$safeNote"',
      );
    }
    return buffer.toString();
  }
}
