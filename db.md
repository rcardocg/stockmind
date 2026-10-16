## Table `audit_logs`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id_audit` | `int8` | Primary Identity |
| `user_id` | `int4` |  Nullable |
| `created_at` | `timestamp` |  |
| `accion` | `varchar` |  |
| `entidad` | `varchar` |  |
| `entidad_id` | `uuid` |  Nullable |
| `valor_anterior` | `jsonb` |  Nullable |
| `valor_nuevo` | `jsonb` |  Nullable |
| `descripcion` | `text` |  Nullable |

## Table `pacientes`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `numero_expediente` | `varchar` |  Unique |
| `nombre` | `varchar` |  |
| `email` | `varchar` |  Nullable |
| `telefono` | `varchar` |  Nullable |
| `fecha_nacimiento` | `date` |  Nullable |
| `direccion` | `text` |  Nullable |
| `tipo_sangre` | `varchar` |  Nullable |
| `estado_civil` | `varchar` |  Nullable |
| `profesion` | `varchar` |  Nullable |
| `nit` | `varchar` |  Nullable |
| `dpi` | `varchar` |  Nullable |
| `seguro_compania` | `varchar` |  Nullable |
| `seguro_poliza` | `varchar` |  Nullable |
| `fecha_creacion` | `timestamptz` |  Nullable |
| `fecha_actualizacion` | `timestamptz` |  Nullable |
| `is_active` | `bool` |  Nullable |

## Table `contactos_emergencia`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `paciente_id` | `uuid` |  Unique |
| `nombre` | `varchar` |  |
| `telefono` | `varchar` |  |
| `tipo_sangre` | `varchar` |  Nullable |
| `fecha_creacion` | `timestamptz` |  Nullable |
| `fecha_actualizacion` | `timestamptz` |  Nullable |

## Table `inventario`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `sku` | `varchar` |  |
| `nombre` | `varchar` |  Nullable |
| `categoria` | `text` |  Nullable |
| `is_active` | `bool` |  Nullable |

## Table `estanterias`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `codigo` | `varchar` |  Nullable |
| `is_active` | `bool` |  Nullable |

## Table `lotes`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `id_producto` | `uuid` |  |
| `id_estanteria` | `uuid` |  Nullable |
| `numero_lote` | `text` |  |
| `fecha_ingreso` | `timestamptz` |  |
| `fecha_vencimiento` | `timestamptz` |  Nullable |
| `condiciones_almacenamiento` | `text` |  Nullable |

## Table `especialidades`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `nombre` | `varchar` |  Unique |
| `es_emergencia` | `bool` |  Nullable |
| `created_at` | `timestamptz` |  Nullable |

## Table `consultas`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `paciente_id` | `uuid` |  |
| `especialidad_id` | `uuid` |  |
| `medico_id` | `varchar` |  Nullable |
| `tipo_consulta` | `varchar` |  |
| `fecha_consulta` | `timestamptz` |  |
| `presion_arterial` | `varchar` |  Nullable |
| `frecuencia_cardiaca` | `int4` |  Nullable |
| `temperatura` | `numeric` |  Nullable |
| `peso` | `numeric` |  Nullable |
| `altura` | `numeric` |  Nullable |
| `queja_principal` | `text` |  Nullable |
| `antecedentes` | `text` |  Nullable |
| `alergias` | `text` |  Nullable |
| `medicamentos_actuales` | `text` |  Nullable |
| `diagnostico` | `text` |  Nullable |
| `tratamiento` | `text` |  Nullable |
| `observaciones` | `text` |  Nullable |
| `datos_adicionales` | `jsonb` |  Nullable |
| `requiere_seguimiento` | `bool` |  Nullable |
| `fecha_seguimiento` | `date` |  Nullable |
| `es_emergencia_confirmada` | `bool` |  Nullable |
| `resultado` | `varchar` |  Nullable |
| `derivado_a_especialidad_id` | `uuid` |  Nullable |
| `fecha_creacion` | `timestamptz` |  Nullable |
| `fecha_actualizacion` | `timestamptz` |  Nullable |
| `ubicacion` | `text` |  Nullable |

## Table `citas`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `paciente_id` | `uuid` |  |
| `especialidad_id` | `uuid` |  |
| `medico_id` | `varchar` |  Nullable |
| `fecha_cita` | `date` |  |
| `hora_cita` | `time` |  |
| `motivo` | `varchar` |  Nullable |
| `estado` | `varchar` |  Nullable |
| `consulta_id` | `uuid` |  Nullable |
| `fecha_creacion` | `timestamptz` |  Nullable |
| `fecha_actualizacion` | `timestamptz` |  Nullable |

## Table `lecturas_peso`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `estanteria_id` | `uuid` |  |
| `inventario_id` | `uuid` |  Nullable |
| `peso_gramos` | `numeric` |  |
| `creado_en` | `timestamptz` |  |

## Table `movimientos_inventario`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `lote_id` | `uuid` |  |
| `origen_id` | `uuid` |  |
| `destino_id` | `uuid` |  |
| `estado` | `text` |  |
| `solicitado_por` | `uuid` |  |
| `solicitado_en` | `timestamptz` |  |
| `autorizado_por` | `uuid` |  Nullable |
| `autorizado_en` | `timestamptz` |  Nullable |
| `ejecutado_por` | `uuid` |  Nullable |
| `ejecutado_en` | `timestamptz` |  Nullable |
| `motivo` | `text` |  |

## RLS Policies

### `lecturas_peso`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `Permitir insertar lecturas del sensor` | INSERT | anon | PERMISSIVE | — | `true` |

