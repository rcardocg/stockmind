/// FILE: onboarding_screen.dart
/// PURPOSE: Wizard de incorporación para usuarios nuevos sin membresía.
library;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../repositories/organization_repository.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  // ── Tipos de organización ────────────────────────────────────────────────
  // La clave es el valor que se envía a la DB; la etiqueta es lo que ve el usuario.
  // 'centro_medico' e 'independiente' mapean a 'clinica' hasta que se actualice
  // la restricción DB con el SQL proporcionado.
  static const _tipos = <String, (String, IconData)>{
    'hospital': ('Hospital', Icons.local_hospital_rounded),
    'clinica': ('Clínica', Icons.medical_services_rounded),
    'sanatorio': ('Sanatorio', Icons.healing_rounded),
    'laboratorio': ('Laboratorio', Icons.science_rounded),
    'centro_medico': ('Centro médico', Icons.health_and_safety_rounded),
    'independiente': ('Profesional independiente', Icons.person_rounded),
    'otro': ('Otro', Icons.business_rounded),
  };

  // Tipos que el DB ya acepta con la restricción actual.
  // Los que no están aquí se mapean a 'clinica' como fallback funcional.
  static const _tiposDb = {
    'hospital', 'clinica', 'sanatorio', 'laboratorio', 'otro',
  };

  static const _timezones = [
    'America/Guatemala',
    'America/Mexico_City',
    'America/Bogota',
    'America/Lima',
    'America/Santiago',
    'America/Argentina/Buenos_Aires',
    'America/Caracas',
    'America/New_York',
    'UTC',
  ];

  static const _staffSizes = <int, String>{
    1: 'Solo yo',
    5: '2 – 5 personas',
    20: '6 – 20 personas',
    50: '21 – 50 personas',
    100: '51 – 100 personas',
    250: 'Más de 100 personas',
  };

  static const _userSizes = <int, String>{
    1: 'Solo yo',
    3: '2 – 3 usuarios',
    10: '4 – 10 usuarios',
    25: '11 – 25 usuarios',
    50: '26 – 50 usuarios',
    100: 'Más de 50 usuarios',
  };

  // ── Departamentos y municipios de Guatemala ──────────────────────────────
  static const _guatemalaDepts = [
    'Alta Verapaz',
    'Baja Verapaz',
    'Chimaltenango',
    'Chiquimula',
    'El Progreso',
    'Escuintla',
    'Guatemala',
    'Huehuetenango',
    'Izabal',
    'Jalapa',
    'Jutiapa',
    'Petén',
    'Quetzaltenango',
    'Quiché',
    'Retalhuleu',
    'Sacatepéquez',
    'San Marcos',
    'Santa Rosa',
    'Sololá',
    'Suchitepéquez',
    'Totonicapán',
    'Zacapa',
  ];

  static const _guatemalaMunicipios = <String, List<String>>{
    'Alta Verapaz': [
      'Cobán', 'San Pedro Carchá', 'San Juan Chamelco', 'Tactic', 'Tamahú',
      'Tucurú', 'La Tinta', 'Panzós', 'Senahú', 'Chisec', 'Chahal',
      'Fray Bartolomé de las Casas', 'Santa Cruz Verapaz', 'Lanquín',
      'San Cristóbal Verapaz', 'Cahabón', 'Santa Catalina La Tinta',
    ],
    'Baja Verapaz': [
      'Salamá', 'Cubulco', 'Rabinal', 'San Miguel Chicaj', 'Purulhá',
      'Granados', 'El Chol', 'San Jerónimo',
    ],
    'Chimaltenango': [
      'Chimaltenango', 'San José Poaquil', 'San Martín Jilotepeque',
      'Comalapa', 'Santa Apolonia', 'Tecpán Guatemala', 'Patzún', 'Pochuta',
      'Patzicía', 'Santa Cruz Balanyá', 'Acatenango', 'Yepocapa',
      'San Andrés Itzapa', 'Parramos', 'Zaragoza', 'El Tejar',
    ],
    'Chiquimula': [
      'Chiquimula', 'San José La Arada', 'San Juan Ermita', 'Jocotán',
      'Camotán', 'Olopa', 'Esquipulas', 'Concepción Las Minas',
      'Quezaltepeque', 'San Jacinto', 'Ipala',
    ],
    'El Progreso': [
      'Guastatoya', 'Morazán', 'San Agustín Acasaguastlán',
      'San Cristóbal Acasaguastlán', 'El Jícaro', 'Sansare',
      'Sanarate', 'San Antonio La Paz',
    ],
    'Escuintla': [
      'Escuintla', 'Santa Lucía Cotzumalguapa', 'La Democracia', 'Siquinalá',
      'Masagua', 'Tiquisate', 'La Gomera', 'Guanagazapa', 'San José',
      'Iztapa', 'Palín', 'San Vicente Pacaya', 'Nueva Concepción',
    ],
    'Guatemala': [
      'Guatemala', 'Mixco', 'Villa Nueva', 'Petapa', 'San Miguel Petapa',
      'Villa Canales', 'Amatitlán', 'Santa Catarina Pinula',
      'San José Pinula', 'Fraijanes', 'Palencia', 'Chinautla',
      'San Pedro Ayampuc', 'San Pedro Sacatepéquez', 'San Juan Sacatepéquez',
      'San Raymundo', 'Chuarrancho', 'San José del Golfo',
    ],
    'Huehuetenango': [
      'Huehuetenango', 'Chiantla', 'Malacatancito', 'Cuilco', 'Nentón',
      'San Pedro Necta', 'Jacaltenango', 'San Pedro Soloma', 'Santa Bárbara',
      'La Libertad', 'La Democracia', 'San Miguel Acatán', 'Todos Santos Cuchumatán',
      'Santa Eulalia', 'San Mateo Ixtatán', 'Colotenango', 'Barillas',
      'Aguacatán', 'San Rafael La Independencia', 'San Juan Ixcoy',
      'San Antonio Huista', 'Concepción Huista', 'San Sebastián Coatán',
      'San Rafael Petzal', 'Tectitán',
    ],
    'Izabal': [
      'Puerto Barrios', 'Livingston', 'El Estor', 'Morales', 'Los Amates',
    ],
    'Jalapa': [
      'Jalapa', 'San Pedro Pinula', 'San Luis Jilotepeque',
      'San Manuel Chaparrón', 'San Carlos Alzatate', 'Monjas', 'Mataquescuintla',
    ],
    'Jutiapa': [
      'Jutiapa', 'El Progreso', 'Santa Catarina Mita', 'Agua Blanca',
      'Asunción Mita', 'Yupiltepeque', 'Atescatempa', 'Jerez', 'El Adelanto',
      'Zapotitlán', 'Comapa', 'Jalpatagua', 'Conguaco', 'Moyuta', 'Pasaco',
      'San José Acatempa', 'Quesada',
    ],
    'Petén': [
      'Flores', 'San Benito', 'San Andrés', 'La Libertad', 'San Francisco',
      'Santa Ana', 'Dolores', 'San Luis', 'Sayaxché', 'Melchor de Mencos',
      'Poptún', 'Las Cruces',
    ],
    'Quetzaltenango': [
      'Quetzaltenango', 'Salcajá', 'Olintepeque', 'San Carlos Sija',
      'Sibilia', 'Cajolá', 'San Miguel Sigüilá', 'Ostuncalco', 'San Mateo',
      'Concepción Chiquirichapa', 'San Martín Sacatepéquez', 'Almolonga',
      'Cantel', 'Zunil', 'Colomba', 'El Palmar', 'Coatepeque',
      'Génova', 'Flores Costa Cuca', 'La Esperanza', 'Palestina de Los Altos',
    ],
    'Quiché': [
      'Santa Cruz del Quiché', 'Chiché', 'Chinique', 'Zacualpa', 'Chajul',
      'Santo Tomás Chichicastenango', 'Patzité', 'San Antonio Ilotenango',
      'San Pedro Jocopilas', 'Cunén', 'San Juan Cotzal', 'Joyabaj', 'Nebaj',
      'San Andrés Sajcabajá', 'Uspantán', 'Sacapulas', 'Ixcán', 'Canillá',
      'Chicamán', 'Pachalum',
    ],
    'Retalhuleu': [
      'Retalhuleu', 'San Sebastián', 'Santa Cruz Muluá', 'San Martín Zapotitlán',
      'San Felipe', 'San Andrés Villa Seca', 'Champerico', 'Nuevo San Carlos',
      'El Asintal',
    ],
    'Sacatepéquez': [
      'Antigua Guatemala', 'Jocotenango', 'Pastores', 'Sumpango',
      'Santo Domingo Xenacoj', 'Santiago Sacatepéquez', 'San Bartolomé Milpas Altas',
      'San Lucas Sacatepéquez', 'Santa Lucía Milpas Altas', 'Magdalena Milpas Altas',
      'Santa María de Jesús', 'Ciudad Vieja', 'San Miguel Dueñas', 'Alotenango',
      'San Antonio Aguas Calientes', 'Santa Catarina Barahona',
    ],
    'San Marcos': [
      'San Marcos', 'San Pedro Sacatepéquez', 'San Antonio Sacatepéquez',
      'Comitancillo', 'San Miguel Ixtahuacán', 'Concepción Tutuapa', 'Tacaná',
      'Sibinal', 'Tajumulco', 'Tejutla', 'San Rafael Pie de la Cuesta',
      'Nuevo Progreso', 'El Tumbador', 'Malacatán', 'Catarina', 'Ayutla',
      'Ocós', 'San Pablo', 'Pajapita', 'Ixchiguán', 'San José Ojetenam',
      'La Reforma', 'Esquipulas Palo Gordo', 'El Rodeo',
    ],
    'Santa Rosa': [
      'Cuilapa', 'Barberena', 'Santa Rosa de Lima', 'Casillas',
      'San Rafael Las Flores', 'Oratorio', 'San Juan Tecuaco',
      'Chiquimulilla', 'Taxisco', 'Santa María Ixhuatán', 'Guazacapán',
      'Santa Cruz Naranjo', 'Pueblo Nuevo Viñas', 'Nueva Santa Rosa',
    ],
    'Sololá': [
      'Sololá', 'San José Chacayá', 'Santa María Visitación',
      'Santa Lucía Utatlán', 'Nahualá', 'Santa Catarina Ixtahuacán',
      'Santa Clara La Laguna', 'Concepción', 'San Andrés Semetabaj',
      'Panajachel', 'Santa Catarina Palopó', 'San Antonio Palopó',
      'San Lucas Tolimán', 'Santa Cruz La Laguna', 'San Pablo La Laguna',
      'San Marcos La Laguna', 'San Juan La Laguna', 'San Pedro La Laguna',
      'Santiago Atitlán',
    ],
    'Suchitepéquez': [
      'Mazatenango', 'Cuyotenango', 'San Francisco Zapotitlán',
      'San Bernardino', 'San José El Ídolo', 'Santo Domingo Suchitepéquez',
      'San Lorenzo', 'Samayac', 'San Pablo Jocopilas',
      'San Antonio Suchitepéquez', 'San Miguel Panán', 'Chicacao',
      'Patulul', 'Santa Bárbara', 'San Juan Bautista', 'Zunilito',
      'Pueblo Nuevo', 'Río Bravo',
    ],
    'Totonicapán': [
      'Totonicapán', 'San Cristóbal Totonicapán', 'San Francisco El Alto',
      'San Andrés Xecul', 'Momostenango', 'Santa María Chiquimula',
      'Santa Lucía La Reforma', 'San Bartolo',
    ],
    'Zacapa': [
      'Zacapa', 'Estanzuela', 'Río Hondo', 'Gualán', 'Teculután',
      'Usumatlán', 'Cabañas', 'San Diego', 'La Unión', 'Huité', 'San Jorge',
    ],
  };

  // ── Estado del wizard ───────────────────────────────────────────────────
  // step 0 = elegir contexto; steps 1–4 = wizard de org
  int _step = 0;
  bool _createOrg = true;

  String? _tipo;
  final _nombreCtrl = TextEditingController();
  final _sucursalCtrl = TextEditingController(text: 'Sede principal');
  final _paisCtrl = TextEditingController(text: 'Guatemala');
  String? _selectedDept;
  String? _selectedMunicipio;
  final _departamentoCtrl = TextEditingController(); // para países distintos a Guatemala
  final _municipioCtrl = TextEditingController();
  String _zonaHoraria = 'America/Guatemala';
  int? _tamanoPersonal;
  int? _usuariosEstimados;
  bool _busy = false;
  String _error = '';

  static const _totalSteps = 4;

  SupabaseClient get _client => Supabase.instance.client;

  bool get _isGuatemala =>
      _paisCtrl.text.trim().toLowerCase() == 'guatemala';

  /// Valor de tipo que el DB acepta actualmente.
  /// 'centro_medico' e 'independiente' mapean a 'clinica' como fallback
  /// hasta que se ejecute el SQL de actualización de la restricción.
  String get _tipoDb {
    if (_tipo == null) return 'otro';
    return _tiposDb.contains(_tipo!) ? _tipo! : 'clinica';
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _sucursalCtrl.dispose();
    _paisCtrl.dispose();
    _departamentoCtrl.dispose();
    _municipioCtrl.dispose();
    super.dispose();
  }

  bool _validate() {
    switch (_step) {
      case 1:
        if (_tipo == null) {
          setState(() => _error = 'Selecciona el tipo de organización.');
          return false;
        }
      case 2:
        if (_nombreCtrl.text.trim().isEmpty) {
          setState(() => _error = 'Ingresa el nombre de la organización.');
          return false;
        }
        if (_sucursalCtrl.text.trim().isEmpty) {
          setState(() => _error = 'Ingresa el nombre de la sede principal.');
          return false;
        }
      case 3:
        if (_paisCtrl.text.trim().isEmpty) {
          setState(() => _error = 'Ingresa el país de la organización.');
          return false;
        }
        final dept = _isGuatemala ? _selectedDept : _departamentoCtrl.text.trim();
        if (dept == null || dept.isEmpty) {
          setState(() => _error = 'Selecciona o ingresa el departamento.');
          return false;
        }
      case 4:
        if (_tamanoPersonal == null) {
          setState(() => _error = 'Indica el tamaño del personal.');
          return false;
        }
        if (_usuariosEstimados == null) {
          setState(
            () => _error =
                'Indica la cantidad estimada de usuarios del sistema.',
          );
          return false;
        }
    }
    return true;
  }

  void _next() {
    if (!_validate()) return;
    setState(() {
      _step++;
      _error = '';
    });
  }

  void _back() {
    setState(() {
      _step = _step > 1 ? _step - 1 : 0;
      _error = '';
    });
  }

  Future<void> _create() async {
    if (!_validate()) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final nombre = _nombreCtrl.text.trim();
      final sucursal = _sucursalCtrl.text.trim();
      final pais = _paisCtrl.text.trim();
      final departamento = _isGuatemala
          ? (_selectedDept ?? '')
          : _departamentoCtrl.text.trim();
      final municipio = _isGuatemala
          ? (_selectedMunicipio ?? '')
          : _municipioCtrl.text.trim();

      final result = await _client.rpc(
        'crear_empresa_con_qr',
        params: {
          'p_tipos': ['lote', 'estanteria'],
          'p_datos': {
            'nombre': nombre,
            'tipo': _tipoDb,
            'sucursal': sucursal.isEmpty ? 'Sede principal' : sucursal,
            'codigo_sucursal': 'SEDE-1',
            'direccion': municipio,
            'departamento': departamento,
            'municipio': municipio,
          },
        },
      );

      final created = Map<String, dynamic>.from(result as Map);
      final empresaId = created['empresa']['id'] as String;

      await _client.from('empresa').update({
        'pais': pais,
        'zona_horaria': _zonaHoraria,
        'tamano_personal': _tamanoPersonal,
        'usuarios_estimados': _usuariosEstimados,
      }).eq('id', empresaId);

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        setState(() {
          _error = OrganizationRepository.describeError(e);
          _busy = false;
        });
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: AppTheme.authGradient(context)),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: AppTheme.colors(context).borderSubtle,
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(
                      MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
                    ),
                    child: _step == 0
                        ? _buildContextChoice()
                        : !_createOrg
                        ? _buildPending()
                        : _buildWizard(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContextChoice() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(
          'Bienvenido a StockMind',
          'Cuéntanos cómo vas a usar la plataforma.',
        ),
        const SizedBox(height: 28),
        _choiceTile(
          icon: Icons.add_business_rounded,
          title: 'Crear mi organización',
          subtitle:
              'Registra tu empresa, clínica, hospital u organización en StockMind.',
          selected: _createOrg,
          onTap: () => setState(() => _createOrg = true),
        ),
        const SizedBox(height: 12),
        _choiceTile(
          icon: Icons.mail_outline_rounded,
          title: 'Esperando una invitación',
          subtitle:
              'Un administrador me agregará a su organización mediante una invitación.',
          selected: !_createOrg,
          onTap: () => setState(() => _createOrg = false),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => setState(() => _step = 1),
          child: const Text('Continuar'),
        ),
        TextButton(
          onPressed: () async {
            await _client.auth.signOut();
            if (mounted) Navigator.pop(context);
          },
          child: const Text('Cerrar sesión'),
        ),
      ],
    );
  }

  Widget _choiceTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final colors = AppTheme.colors(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? colors.primary : colors.borderSubtle,
            width: selected ? 2 : 1,
          ),
          color: selected
              ? colors.primary.withValues(alpha: 0.07)
              : colors.surfaceSecondary,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? colors.primary : colors.textSecondary,
              size: 28,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, color: colors.primary),
          ],
        ),
      ),
    );
  }

  Widget _buildPending() {
    final colors = AppTheme.colors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(
          'Esperando invitación',
          'Cuando un administrador te invite, la invitación aparecerá al iniciar sesión.',
        ),
        const SizedBox(height: 28),
        Center(
          child: Icon(
            Icons.mark_email_unread_outlined,
            size: 56,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'No tienes membresías activas por ahora.\n'
          'Solicita al administrador de la organización que te envíe una invitación a tu correo.',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.textSecondary, height: 1.5),
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Volver e iniciar sesión'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => setState(() {
            _createOrg = true;
            _step = 1;
          }),
          child: const Text('Crear una organización en su lugar'),
        ),
        TextButton(
          onPressed: () async {
            await _client.auth.signOut();
            if (mounted) Navigator.pop(context);
          },
          child: const Text('Cerrar sesión'),
        ),
      ],
    );
  }

  Widget _buildWizard() {
    final colors = AppTheme.colors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(_stepTitle(), _stepSubtitle()),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: _step / _totalSteps,
          backgroundColor: colors.borderSubtle,
          color: colors.primary,
        ),
        const SizedBox(height: 4),
        Text(
          'Paso $_step de $_totalSteps',
          textAlign: TextAlign.right,
          style: TextStyle(fontSize: 12, color: colors.textSecondary),
        ),
        const SizedBox(height: 20),
        _buildStepContent(),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.errorSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _error,
              style: TextStyle(fontSize: 13, color: colors.error),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : _back,
                child: const Text('Atrás'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _step < _totalSteps
                  ? FilledButton(
                      onPressed: _busy ? null : _next,
                      child: const Text('Siguiente'),
                    )
                  : FilledButton(
                      onPressed: _busy ? null : _create,
                      child: _busy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Crear organización'),
                    ),
            ),
          ],
        ),
      ],
    );
  }

  String _stepTitle() => switch (_step) {
    1 => 'Tipo de organización',
    2 => 'Datos de la organización',
    3 => 'Ubicación',
    4 => 'Tamaño del equipo',
    _ => '',
  };

  String _stepSubtitle() => switch (_step) {
    1 => 'Selecciona la categoría que mejor describe tu organización.',
    2 => 'Ingresa el nombre de tu organización y la sede principal.',
    3 => 'Departamento y municipio donde opera la organización.',
    4 => 'Datos aproximados para configurar el sistema.',
    _ => '',
  };

  Widget _buildStepContent() => switch (_step) {
    1 => _buildTipoStep(),
    2 => _buildDetailsStep(),
    3 => _buildLocationStep(),
    4 => _buildSizeStep(),
    _ => const SizedBox.shrink(),
  };

  // ── Paso 1: Tipo ─────────────────────────────────────────────────────────

  Widget _buildTipoStep() {
    final colors = AppTheme.colors(context);
    final width = MediaQuery.sizeOf(context).width;
    final tileWidth = ((width - 100) / 2).clamp(130.0, 200.0);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: _tipos.entries.map((entry) {
        final selected = _tipo == entry.key;
        final (label, icon) = entry.value;
        return GestureDetector(
          onTap: () => setState(() {
            _tipo = entry.key;
            _error = '';
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: tileWidth,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? colors.primary : colors.borderSubtle,
                width: selected ? 2 : 1,
              ),
              color: selected
                  ? colors.primary.withValues(alpha: 0.07)
                  : colors.surfaceSecondary,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: selected ? colors.primary : colors.textSecondary,
                  size: 28,
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                    color: selected ? colors.primary : colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Paso 2: Datos básicos ────────────────────────────────────────────────

  Widget _buildDetailsStep() {
    return Column(
      children: [
        TextField(
          controller: _nombreCtrl,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Nombre de la organización',
            prefixIcon: Icon(Icons.business_rounded),
          ),
          onChanged: (_) => setState(() => _error = ''),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _sucursalCtrl,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Nombre de la sede principal',
            prefixIcon: Icon(Icons.location_on_outlined),
            helperText: 'Se creará automáticamente como la sede principal.',
          ),
          onChanged: (_) => setState(() => _error = ''),
        ),
      ],
    );
  }

  // ── Paso 3: Ubicación ────────────────────────────────────────────────────

  Widget _buildLocationStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _paisCtrl,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'País',
            prefixIcon: Icon(Icons.flag_outlined),
          ),
          onChanged: (_) => setState(() {
            _error = '';
            // Reset dropdowns cuando cambia el país
            _selectedDept = null;
            _selectedMunicipio = null;
          }),
        ),
        const SizedBox(height: 16),
        if (_isGuatemala) ...[
          DropdownButtonFormField<String>(
            value: _selectedDept,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Departamento',
              prefixIcon: Icon(Icons.map_outlined),
            ),
            hint: const Text('Selecciona un departamento'),
            items: _guatemalaDepts
                .map(
                  (d) => DropdownMenuItem(value: d, child: Text(d)),
                )
                .toList(),
            onChanged: (v) => setState(() {
              _selectedDept = v;
              _selectedMunicipio = null;
              _error = '';
            }),
          ),
          if (_selectedDept != null) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedMunicipio,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Municipio',
                prefixIcon: Icon(Icons.location_city_outlined),
              ),
              hint: const Text('Selecciona un municipio'),
              items: (_guatemalaMunicipios[_selectedDept!] ?? [])
                  .map(
                    (m) => DropdownMenuItem(value: m, child: Text(m)),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _selectedMunicipio = v;
                _error = '';
              }),
            ),
          ],
        ] else ...[
          TextField(
            controller: _departamentoCtrl,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Departamento o región',
              prefixIcon: Icon(Icons.map_outlined),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _municipioCtrl,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'Ciudad o municipio',
              prefixIcon: Icon(Icons.location_city_outlined),
            ),
          ),
        ],
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: _zonaHoraria,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Zona horaria',
            prefixIcon: Icon(Icons.schedule_outlined),
          ),
          items: _timezones
              .map(
                (tz) => DropdownMenuItem(
                  value: tz,
                  child: Text(tz, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (v) => setState(() => _zonaHoraria = v ?? _zonaHoraria),
        ),
      ],
    );
  }

  // ── Paso 4: Tamaño ───────────────────────────────────────────────────────

  Widget _buildSizeStep() {
    final colors = AppTheme.colors(context);
    return Column(
      children: [
        DropdownButtonFormField<int>(
          value: _tamanoPersonal,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Tamaño del personal',
            prefixIcon: Icon(Icons.people_outline_rounded),
            helperText:
                'Total de personas en la organización (aproximado, no vinculante).',
          ),
          items: _staffSizes.entries
              .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
              .toList(),
          onChanged: (v) => setState(() {
            _tamanoPersonal = v;
            _error = '';
          }),
        ),
        const SizedBox(height: 20),
        DropdownButtonFormField<int>(
          value: _usuariosEstimados,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Usuarios del sistema',
            prefixIcon: Icon(Icons.computer_rounded),
            helperText:
                'Personas que accederán a StockMind (aproximado, puede ajustarse).',
          ),
          items: _userSizes.entries
              .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
              .toList(),
          onChanged: (v) => setState(() {
            _usuariosEstimados = v;
            _error = '';
          }),
        ),
        const SizedBox(height: 16),
        Card(
          color: colors.surfaceSecondary,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'El tamaño del personal y los usuarios del sistema son datos distintos y aproximados. '
              'El personal incluye a todos los que trabajan en la organización; '
              'los usuarios del sistema son quienes accederán a StockMind. '
              'Ambos pueden ajustarse más adelante.',
              style: TextStyle(
                fontSize: 12,
                color: colors.textSecondary,
                height: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Utilidades ──────────────────────────────────────────────────────────

  Widget _header(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.colors(context).textSecondary,
          ),
        ),
      ],
    );
  }
}
