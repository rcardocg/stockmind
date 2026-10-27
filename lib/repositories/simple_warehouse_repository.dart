import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'organization_repository.dart';
import '../providers/inventory_flow_provider.dart';

class SimpleWarehouseRepository {
  Future<Map<String, dynamic>> call(
    String action, {
    Map<String, dynamic> data = const {},
    String? id,
  }) async {
    final ctx = OrganizationRepository.context;
    final result = await Supabase.instance.client.rpc(
      'warehouse_simple',
      params: {
        'p_empresa_id': ctx.empresaId,
        'p_sucursal_id': ctx.sucursalId,
        'p_accion': action,
        'p_datos': data,
        'p_id': id,
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }
}

final simpleWarehouseRepositoryProvider = Provider((ref) {
  ref.watch(organizationContextProvider);
  return SimpleWarehouseRepository();
});
final simpleWarehouseProvider = FutureProvider((ref) {
  return ref.watch(simpleWarehouseRepositoryProvider).call('consultar');
});

// An uncertain command survives navigation and stays tied to its original user/sucursal.
typedef SimpleWarehouseRequest = ({
  InventoryCommand command,
  OrganizationContext context,
  String? user,
});
final pendingSimpleWarehouseProvider = StateProvider<SimpleWarehouseRequest?>(
  (ref) => null,
);
