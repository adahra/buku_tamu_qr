import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:registrasi_tamu/data/database/app_database.dart';
import 'package:registrasi_tamu/data/repositories/guest_repository.dart';
import 'package:registrasi_tamu/domain/models/guest.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase();
});

final guestRepositoryProvider = Provider<GuestRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return GuestRepository(db);
});

final guestListProvider = FutureProvider<List<GuestModel>>((ref) {
  final repo = ref.watch(guestRepositoryProvider);
  return repo.getAll();
});