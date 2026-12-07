library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/solicitud_insumo_model.dart';
import '../repositories/organization_repository.dart';
import '../repositories/solicitud_insumo_repository.dart';

// Real-time para bodega: todas las solicitudes de la empresa.
final solicitudesBodegaProvider = StreamProvider.autoDispose<List<SolicitudInsumo>>((ref) {
  final ctx = ref.watch(organizationContextProvider);
  if (ctx == null) return const Stream.empty();
  return SolicitudInsumoRepository().streamByEmpresa(ctx.empresaId);
});

// Real-time para el doctor: solo sus propias solicitudes.
final solicitudesMedicaProvider = StreamProvider.autoDispose<List<SolicitudInsumo>>((ref) {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return const Stream.empty();
  return SolicitudInsumoRepository().streamByUser(userId);
});

// Conteo de pendientes para badge en la navegación de bodega.
final solicitudesPendientesCountProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(solicitudesBodegaProvider).valueOrNull
          ?.where((s) => s.estado == 'pendiente').length ??
      0;
});

// Top productos más solicitados en 30 días.
final topSolicitadosProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  final ctx = ref.watch(organizationContextProvider);
  if (ctx == null) return Future.value([]);
  return SolicitudInsumoRepository().topSolicitados(ctx.empresaId);
});
