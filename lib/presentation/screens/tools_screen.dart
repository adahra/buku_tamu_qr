import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/constants/breakpoints.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.toolsTitle),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.swap_horiz),
                  title: const Text(AppStrings.toolsCsvTitle),
                  subtitle: const Text(AppStrings.toolsCsvSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/tools/csv-convert'),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.grid_view_outlined),
                  title: const Text(AppStrings.toolsPdfTitle),
                  subtitle: const Text(AppStrings.toolsPdfSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/tools/pdf-extract'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
