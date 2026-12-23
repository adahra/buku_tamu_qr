import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/printing/printer_settings.dart';
import 'package:hadir/core/printing/printer_transport.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/presentation/widgets/badge_preview.dart';
import 'package:permission_handler/permission_handler.dart';

/// Pilih printer thermal, lebar kertas, dan uji cetak.
class PrinterSettingsScreen extends ConsumerStatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  ConsumerState<PrinterSettingsScreen> createState() =>
      _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends ConsumerState<PrinterSettingsScreen> {
  bool _isPrinting = false;

  Future<void> _selectDevice(PrinterDevice device) async {
    await ref
        .read(guestRepositoryProvider)
        .setSetting(kPrinterDeviceKey, encodePrinterDevice(device));
    ref.invalidate(printerSettingsProvider);
  }

  Future<void> _selectPaper(PaperWidth paper) async {
    await ref
        .read(guestRepositoryProvider)
        .setSetting(kPrinterPaperKey, paper.name);
    ref.invalidate(printerSettingsProvider);
  }

  Future<void> _requestPermission() async {
    await <Permission>[
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
    ].request();
    ref.invalidate(printerDevicesProvider);
  }

  Future<void> _testPrint() async {
    if (_isPrinting) return;

    final PrinterSettings settings = await ref.read(
      printerSettingsProvider.future,
    );
    if (!mounted) return;

    final PrinterDevice? device = settings.device;
    if (device == null) {
      _snack(AppStrings.printNeedDevice, isError: true);
      return;
    }

    setState(() => _isPrinting = true);
    final PrintResult result = await ref
        .read(printServiceProvider)
        .printBadge(
          guest: BadgePreview.sampleGuest(),
          config: ref.read(badgeConfigProvider),
          device: device,
          paper: settings.paper,
        );
    if (!mounted) return;
    setState(() => _isPrinting = false);

    switch (result) {
      case PrintSuccess():
        _snack(AppStrings.printSuccess);
      case PrintFailure(:final String message):
        _snack(message, isError: true);
    }
  }

  void _snack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<PrinterDevice>> devices = ref.watch(
      printerDevicesProvider,
    );
    final AsyncValue<PrinterSettings> settings = ref.watch(
      printerSettingsProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.printerSettingsTitle),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: AppStrings.printerRefresh,
            onPressed: () => ref.invalidate(printerDevicesProvider),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _sectionHeader(context, AppStrings.printerDevicesLabel),
              Card(
                child: devices.when(
                  loading: () =>
                      const ListTile(title: Text(AppStrings.loading)),
                  error: (error, _) => ListTile(
                    title: const Text(AppStrings.printerDeviceEmpty),
                    subtitle: Text('$error'),
                  ),
                  data: (list) => list.isEmpty
                      ? const ListTile(
                          title: Text(AppStrings.printerDeviceEmpty),
                          subtitle: Text(
                            'Pasangkan lewat pengaturan Bluetooth Android.',
                          ),
                        )
                      : Column(
                          children: [
                            for (final PrinterDevice device in list)
                              ListTile(
                                leading: const Icon(Icons.print_outlined),
                                title: Text(device.name),
                                subtitle: Text(device.id),
                                trailing: _isSelected(settings, device)
                                    ? const Icon(Icons.check_circle)
                                    : null,
                                onTap: () => _selectDevice(device),
                              ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _requestPermission,
                  icon: const Icon(Icons.bluetooth),
                  label: const Text(AppStrings.requestPermission),
                ),
              ),
              const SizedBox(height: 16),
              _sectionHeader(context, AppStrings.paperWidthLabel),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: SegmentedButton<PaperWidth>(
                    segments: const [
                      ButtonSegment<PaperWidth>(
                        value: PaperWidth.mm58,
                        label: Text('58 mm'),
                      ),
                      ButtonSegment<PaperWidth>(
                        value: PaperWidth.mm80,
                        label: Text('80 mm'),
                      ),
                    ],
                    selected: <PaperWidth>{
                      settings.value?.paper ?? PaperWidth.mm58,
                    },
                    onSelectionChanged: (selection) =>
                        _selectPaper(selection.first),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _isPrinting ? null : _testPrint,
                icon: _isPrinting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print),
                label: const Text(AppStrings.testPrint),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isSelected(AsyncValue<PrinterSettings> settings, PrinterDevice device) {
    final PrinterDevice? selected = settings.value?.device;
    return selected != null && selected.id == device.id;
  }

  Widget _sectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}
