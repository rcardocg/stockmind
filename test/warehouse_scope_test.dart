import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stockmind/repositories/inventory_flow_repository.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final requests = <Uri>[];
  setUp(() async {
    requests.clear();
    OrganizationRepository.current = const OrganizationContext(
      empresaId: 'empresa-a',
      sucursalId: 'sede-a',
      tipo: 'otro',
      rol: 'inventario',
      administrador: false,
    );
    await Supabase.initialize(
      url: 'https://warehouse.test',
      anonKey: 'public-test',
      httpClient: MockClient((request) async {
        requests.add(request.url);
        final query = request.url.queryParameters;
        final rows = request.url.path.endsWith('/estanterias')
            ? [
                    {'id': 'a', 'codigo': 'A', 'sucursal_id': 'sede-a'},
                    {'id': 'b', 'codigo': 'B', 'sucursal_id': 'sede-b'},
                  ]
                  .where(
                    (r) => query['sucursal_id'] == 'eq.${r['sucursal_id']}',
                  )
                  .toList()
            : <Map<String, dynamic>>[];
        return http.Response(
          jsonEncode(rows),
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
  });
  tearDown(() async {
    OrganizationRepository.current = null;
    await Supabase.instance.dispose();
  });

  test(
    'Ubicaciones respeta empresa y cambia con la sucursal seleccionada',
    () async {
      expect((await SupabaseService().getShelves()).single.codigo, 'A');
      expect(requests.last.queryParameters['empresa_id'], 'eq.empresa-a');
      OrganizationRepository.current = const OrganizationContext(
        empresaId: 'empresa-a',
        sucursalId: 'sede-b',
        tipo: 'otro',
        rol: 'inventario',
        administrador: false,
      );
      expect((await SupabaseService().getShelves()).single.codigo, 'B');
      expect(
        requests.every(
          (u) => u.queryParameters['empresa_id'] == 'eq.empresa-a',
        ),
        isTrue,
      );
    },
  );

  test('La consulta de auditoría incluye empresa y operación', () async {
    await InventoryFlowRepository().auditForOperation('operacion-a');
    expect(requests.single.queryParameters['empresa_id'], 'eq.empresa-a');
    expect(requests.single.queryParameters['operacion_id'], 'eq.operacion-a');
  });
}
