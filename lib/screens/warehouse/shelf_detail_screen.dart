/// ═════════════════════════════════════════════
/// FILE: shelf_detail_screen.dart
/// PURPOSE: Pantalla de detalle de estantería con pestañas General y Compartimentos
/// STATUS: READY
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/shelf_compartment_model.dart';
import '../../models/shelf_model.dart';
import '../../providers/inventory_flow_provider.dart';
import '../../providers/shelf_compartment_provider.dart';
import '../../providers/shelf_provider.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/clinical_layout.dart';
import '../../widgets/custom_app_bar.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

class ShelfDetailScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: ShelfDetailScreen
  /// PURPOSE: Crear/editar estantería y configurar sus compartimentos IoT
  /// ROLE: WAREHOUSE (solo admin puede guardar)
  /// ─────────────────────────────────────
  const ShelfDetailScreen({super.key, this.shelf, this.initialTab = 0});

  /// null = nueva estantería; non-null = editar existente.
  final Shelf? shelf;

  /// 0 = General, 1 = Compartimentos.
  final int initialTab;

  @override
  ConsumerState<ShelfDetailScreen> createState() => _ShelfDetailScreenState();
}

class _ShelfDetailScreenState extends ConsumerState<ShelfDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  /// La estantería activa: comienza siendo la pasada como argumento y se
  /// actualiza cuando el admin guarda una nueva desde la pestaña General.
  Shelf? _shelf;

  @override
  void initState() {
    super.initState();
    _shelf = widget.shelf;
    _tabs = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String get _title {
    if (_shelf == null) return 'Nueva estantería';
    return 'Estantería ${_shelf!.codigo}';
  }

  void _onShelfSaved(Shelf saved) {
    setState(() => _shelf = saved);
    // Pasar automáticamente a la pestaña de Compartimentos
    _tabs.animateTo(1);
  }

  @override
  Widget build(BuildContext context) {
    final tabBar = TabBar(
      controller: _tabs,
      tabs: const [
        Tab(icon: Icon(Icons.info_outline_rounded), text: 'General'),
        Tab(icon: Icon(Icons.tune_rounded), text: 'Compartimentos'),
      ],
    );

    return ApplicationScaffold(
      module: AppModule.warehouse,
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(
          kToolbarHeight + kTextTabBarHeight + tabBar.preferredSize.height,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomAppBar(
              title: _title,
              role: UserRole.WAREHOUSE,
              toolbarHeight: kToolbarHeight + kTextTabBarHeight,
            ),
            tabBar,
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _GeneralTab(shelf: _shelf, onSaved: _onShelfSaved),
          _CompartmentsTab(shelf: _shelf),
        ],
      ),
    );
  }
}

// ─── Pestaña General ─────────────────────────────────────────────────────────

class _GeneralTab extends ConsumerStatefulWidget {
  const _GeneralTab({this.shelf, required this.onSaved});

  final Shelf? shelf;
  final ValueChanged<Shelf> onSaved;

  @override
  ConsumerState<_GeneralTab> createState() => _GeneralTabState();
}

class _GeneralTabState extends ConsumerState<_GeneralTab> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _capacityCtrl;
  late final TextEditingController _conditionsCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _codeCtrl = TextEditingController(text: widget.shelf?.codigo ?? '');
    _capacityCtrl = TextEditingController(
      text: widget.shelf?.capacidad?.toString() ?? '',
    );
    _conditionsCtrl = TextEditingController(
      text: widget.shelf?.condiciones.join(', ') ?? '',
    );
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _capacityCtrl.dispose();
    _conditionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (ref.read(inventoryConsultationOnlyProvider)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Esta sesión es de solo lectura. No se pueden guardar cambios.'),
        ),
      );
      return;
    }
    final code = _codeCtrl.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El código de la estantería es obligatorio.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final draft = Shelf(
        id: widget.shelf?.id ?? 'pending',
        codigo: code,
        capacidad: double.tryParse(_capacityCtrl.text.trim()),
        condiciones: _conditionsCtrl.text
            .split(',')
            .map((v) => v.trim())
            .where((v) => v.isNotEmpty)
            .toList(),
        isActive: widget.shelf?.isActive ?? true,
      );

      Shelf saved;
      if (widget.shelf == null) {
        saved = await ref.read(shelvesProvider.notifier).addShelfAndReturn(draft);
      } else {
        await ref.read(shelvesProvider.notifier).updateShelf(draft);
        saved = draft;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Estantería "$code" guardada.')),
        );
        widget.onSaved(saved);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClinicalContent(
      child: ListView(
        padding: AppTheme.pagePadding.copyWith(bottom: 80),
        children: [
          Text(
            widget.shelf == null
                ? 'Nueva estantería'
                : 'Estantería ${widget.shelf!.codigo}',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: AppTheme.spaceXS),
          Text(
            'Configura el código, la capacidad y las condiciones de esta ubicación.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppTheme.spaceLG),
          TextField(
            controller: _codeCtrl,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Código *',
              hintText: 'ej. EST-A-01',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppTheme.spaceMD),
          TextField(
            controller: _capacityCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Capacidad',
              hintText: 'ej. 50 (misma unidad que los productos)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppTheme.spaceMD),
          TextField(
            controller: _conditionsCtrl,
            decoration: const InputDecoration(
              labelText: 'Condiciones especiales',
              hintText: 'ej. Refrigerado, Inflamable (separadas por coma)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppTheme.spaceLG),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      widget.shelf == null
                          ? 'Crear estantería'
                          : 'Guardar cambios',
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Pestaña Compartimentos ───────────────────────────────────────────────────

class _CompartmentsTab extends ConsumerWidget {
  const _CompartmentsTab({this.shelf});
  final Shelf? shelf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (shelf == null) {
      return ClinicalContent(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 48,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Primero guarda la estantería\nen la pestaña General.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final compartmentsAsync =
        ref.watch(shelfCompartmentsProvider(shelf!.id));

    return ClinicalContent(
      child: compartmentsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Error al cargar compartimentos:\n$e',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (compartments) => _CompartmentList(
          shelf: shelf!,
          compartments: compartments,
        ),
      ),
    );
  }
}

// ─── Lista de compartimentos ─────────────────────────────────────────────────

class _CompartmentList extends ConsumerWidget {
  const _CompartmentList({
    required this.shelf,
    required this.compartments,
  });

  final Shelf shelf;
  final List<ShelfCompartment> compartments;

  ShelfCompartment? _find(int numero) =>
      compartments.where((c) => c.compartimento == numero).firstOrNull;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: AppTheme.pagePadding.copyWith(bottom: 80),
      children: [
        Text(
          'Estantería ${shelf.codigo}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: AppTheme.spaceXS),
        Text(
          'Configura qué producto hay en cada compartimento y cuánto pesa una unidad.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppTheme.spaceLG),
        for (int i = 1; i <= 4; i++) ...[
          _CompartmentCard(
            shelf: shelf,
            numero: i,
            existing: _find(i),
          ),
          const SizedBox(height: AppTheme.spaceMD),
        ],
      ],
    );
  }
}

// ─── Tarjeta de un compartimento ─────────────────────────────────────────────

class _CompartmentCard extends ConsumerStatefulWidget {
  const _CompartmentCard({
    required this.shelf,
    required this.numero,
    this.existing,
  });

  final Shelf shelf;
  final int numero;
  final ShelfCompartment? existing;

  @override
  ConsumerState<_CompartmentCard> createState() => _CompartmentCardState();
}

class _CompartmentCardState extends ConsumerState<_CompartmentCard> {
  late final TextEditingController _productoCtrl;
  late final TextEditingController _pesoCtrl;
  late final TextEditingController _minimoCtrl;
  late final TextEditingController _tempMinCtrl;
  late final TextEditingController _tempMaxCtrl;
  String? _inventarioId;
  String? _inventarioNombre;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _productoCtrl = TextEditingController(text: e?.producto ?? '');
    _pesoCtrl = TextEditingController(
      text: e != null && e.pesoUnidadG > 0 ? e.pesoUnidadG.toString() : '',
    );
    _minimoCtrl = TextEditingController(
      text: e?.minimoUnidades.toString() ?? '1',
    );
    _tempMinCtrl = TextEditingController(
      text: e?.tempMinC?.toString() ?? '',
    );
    _tempMaxCtrl = TextEditingController(
      text: e?.tempMaxC?.toString() ?? '',
    );
    _inventarioId = e?.inventarioId;
  }

  @override
  void dispose() {
    _productoCtrl.dispose();
    _pesoCtrl.dispose();
    _minimoCtrl.dispose();
    _tempMinCtrl.dispose();
    _tempMaxCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickInventario() async {
    final rows = await Supabase.instance.client
        .from('inventario')
        .select('id, nombre, sku')
        .eq('is_active', true)
        .order('nombre');

    if (!mounted) return;

    final items = List<Map<String, dynamic>>.from(rows as List);
    final picked = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => _InventarioPicker(items: items),
    );
    if (picked == null) return;
    setState(() {
      _inventarioId = picked['id'] as String;
      _inventarioNombre = (picked['nombre'] as String?)?.isNotEmpty == true
          ? picked['nombre'] as String
          : picked['sku'] as String;
      if (_productoCtrl.text.isEmpty) {
        _productoCtrl.text = _inventarioNombre ?? '';
      }
    });
  }

  Future<void> _save() async {
    final producto = _productoCtrl.text.trim();
    if (producto.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El nombre del producto es obligatorio.'),
        ),
      );
      return;
    }
    final peso = double.tryParse(_pesoCtrl.text.trim()) ?? 0;
    if (peso <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El peso por unidad debe ser mayor a 0.'),
        ),
      );
      return;
    }
    final minimo = int.tryParse(_minimoCtrl.text.trim()) ?? 0;
    if (minimo < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El mínimo no puede ser negativo.'),
        ),
      );
      return;
    }

    final tempMin = _tempMinCtrl.text.trim().isEmpty
        ? null
        : double.tryParse(_tempMinCtrl.text.trim());
    final tempMax = _tempMaxCtrl.text.trim().isEmpty
        ? null
        : double.tryParse(_tempMaxCtrl.text.trim());
    if ((_tempMinCtrl.text.trim().isNotEmpty && tempMin == null) ||
        (_tempMaxCtrl.text.trim().isNotEmpty && tempMax == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa valores numéricos válidos para temperatura.')),
      );
      return;
    }
    if (tempMin != null && tempMax != null && tempMin >= tempMax) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La temperatura mínima debe ser menor que la máxima.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final compartment = ShelfCompartment(
        id: widget.existing?.id ?? '',
        estanteriaId: widget.shelf.id,
        compartimento: widget.numero,
        producto: producto,
        inventarioId: _inventarioId,
        pesoUnidadG: peso,
        minimoUnidades: minimo,
        tempMinC: tempMin,
        tempMaxC: tempMax,
      );
      await ref
          .read(shelfCompartmentsProvider(widget.shelf.id).notifier)
          .upsert(compartment);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Compartimento ${widget.numero} guardado.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final hasData = widget.existing != null;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: hasData
              ? colors.primary.withValues(alpha: 0.4)
              : colors.borderSubtle,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor:
                      hasData ? colors.primarySoft : colors.borderSubtle,
                  foregroundColor:
                      hasData ? colors.primary : colors.textMuted,
                  child: Text(
                    '${widget.numero}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Compartimento ${widget.numero}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: colors.textPrimary,
                  ),
                ),
                const Spacer(),
                if (hasData)
                  Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: colors.success,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _productoCtrl,
              decoration: const InputDecoration(
                labelText: 'Producto',
                hintText: 'ej. Alcohol, Gasas',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: _pickInventario,
              borderRadius: BorderRadius.circular(8),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Producto en inventario (opcional)',
                  border: const OutlineInputBorder(),
                  suffixIcon: const Icon(Icons.search_rounded),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                child: Text(
                  _inventarioNombre ??
                      (widget.existing?.inventarioId != null
                          ? widget.existing!.inventarioId!.substring(0, 8)
                          : 'Sin vincular'),
                  style: TextStyle(
                    color: _inventarioId != null
                        ? colors.textPrimary
                        : colors.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pesoCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Peso por unidad (g)',
                      hintText: 'ej. 130',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _minimoCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Mínimo de unidades',
                      hintText: 'ej. 2',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            if (widget.existing != null &&
                widget.existing!.pesoUnidadG > 0 &&
                widget.existing!.minimoUnidades > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Peso mínimo de alerta: ${widget.existing!.pesoMinimoG.round()} g',
                style: TextStyle(fontSize: 12, color: colors.textMuted),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tempMinCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: true,
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Temp. mínima (°C)',
                      hintText: 'ej. 2',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _tempMaxCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: true,
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Temp. máxima (°C)',
                      hintText: 'ej. 8',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Guardar compartimento'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Diálogo picker de inventario ────────────────────────────────────────────

class _InventarioPicker extends StatefulWidget {
  const _InventarioPicker({required this.items});
  final List<Map<String, dynamic>> items;

  @override
  State<_InventarioPicker> createState() => _InventarioPickerState();
}

class _InventarioPickerState extends State<_InventarioPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.items.where((item) {
      final nombre = (item['nombre'] as String? ?? '').toLowerCase();
      final sku = (item['sku'] as String? ?? '').toLowerCase();
      return nombre.contains(_query) || sku.contains(_query);
    }).toList();

    return AlertDialog(
      title: const Text('Seleccionar producto'),
      contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Buscar...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _query = v.toLowerCase()),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: filtered.length,
                itemBuilder: (ctx, i) {
                  final item = filtered[i];
                  final nombre = item['nombre'] as String?;
                  final sku = item['sku'] as String? ?? '';
                  return ListTile(
                    dense: true,
                    title: Text(nombre?.isNotEmpty == true ? nombre! : sku),
                    subtitle: nombre?.isNotEmpty == true ? Text(sku) : null,
                    onTap: () => Navigator.pop(ctx, item),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}
