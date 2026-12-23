import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/domain/models/qr_payload.dart';

/// Kartu umpan balik besar untuk hasil check-in cepat.
class CheckinResultCard extends StatelessWidget {
  const CheckinResultCard({
    super.key,
    required this.result,
    required this.onContinue,
    required this.onRegister,
  });

  final CheckInResult result;
  final VoidCallback onContinue;
  final VoidCallback onRegister;

  static final _timeFormat = DateFormat('HH:mm');

  @override
  Widget build(BuildContext context) {
    final color = switch (result) {
      CheckInSuccess() => Colors.green.shade600,
      CheckInAlready() => Colors.amber.shade600,
      CheckInNotFound() => Colors.red.shade600,
    };
    final content = switch (result) {
      CheckInSuccess(:final guest) => _buildSuccess(guest),
      CheckInAlready(:final guest) => _buildAlready(guest),
      CheckInNotFound(:final payload) => _buildNotFound(payload),
    };

    return Container(
      key: const Key('checkin_result_card'),
      color: color,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: SingleChildScrollView(child: content),
    );
  }

  Widget _buildSuccess(GuestModel guest) {
    final time = guest.checkinAt ?? guest.scannedAt;
    final status =
        '${AppStrings.checkinHadir}'
        '${AppStrings.checkinStatusSeparator}'
        '${_timeFormat.format(time)}';
    return _ResultContent(
      icon: Icons.check_circle,
      title: guest.nama,
      instansi: guest.instansi,
      noMeja: guest.noMeja,
      status: status,
      onContinue: onContinue,
    );
  }

  Widget _buildAlready(GuestModel guest) {
    final checkinAt = guest.checkinAt;
    final status = checkinAt == null
        ? AppStrings.checkinAlready
        : '${AppStrings.checkinAlready}'
              '${AppStrings.checkinStatusSeparator}'
              '${_timeFormat.format(checkinAt)}';
    return _ResultContent(
      icon: Icons.info,
      title: guest.nama,
      instansi: guest.instansi,
      noMeja: guest.noMeja,
      status: status,
      onContinue: onContinue,
    );
  }

  Widget _buildNotFound(QrPayload payload) {
    final nama = payload.nama?.trim();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.error_outline, size: 88, color: Colors.white),
        const SizedBox(height: 16),
        const Text(
          AppStrings.checkinNotFound,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (nama != null && nama.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            nama,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            FilledButton(
              onPressed: onRegister,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.red.shade700,
              ),
              child: const Text(AppStrings.checkinRegister),
            ),
            OutlinedButton(
              onPressed: onContinue,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white),
              ),
              child: const Text(AppStrings.checkinContinue),
            ),
          ],
        ),
      ],
    );
  }
}

class _ResultContent extends StatelessWidget {
  const _ResultContent({
    required this.icon,
    required this.title,
    required this.instansi,
    required this.noMeja,
    required this.status,
    required this.onContinue,
  });

  final IconData icon;
  final String title;
  final String? instansi;
  final String? noMeja;
  final String status;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final instansiText = instansi?.trim();
    final noMejaText = noMeja?.trim();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 88, color: Colors.white),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (instansiText != null && instansiText.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            instansiText,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 20),
          ),
        ],
        if (noMejaText != null && noMejaText.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '${AppStrings.checkinMejaPrefix}$noMejaText',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 20),
          ),
        ],
        const SizedBox(height: 24),
        Text(
          status,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 24),
        TextButton(
          onPressed: onContinue,
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          child: const Text(AppStrings.checkinContinue),
        ),
      ],
    );
  }
}
