# UML Dr. – Flujo simplificado

```mermaid
flowchart TD
    Dr(["Dr."]) --> Login["Login"]
    Login --> Menu["Menú principal"]
    Menu --> Agenda["Agenda"]
    Menu --> Pac["Pacientes"]
    Menu --> Emg["Ingreso de emergencia"]
    Menu --> Trs["Traspaso"]

    Agenda --> Cita["Nueva cita"]
    Cita --> Triaje["Llegó / triaje"]
    Triaje --> Consulta

    Emg --> Urg["Consulta urgente"]
    Urg --> Consulta
    Emg --> Nuevo["Nuevo paciente"]
    Pac --> Nuevo
    Pac --> Ver["Ver expediente"]
    Nuevo --> Ver
    Ver -->|Iniciar atención| Consulta
    Ver --> Exp["Editar datos, historial y citas"]

    Trs --> Acep["Aceptar traspaso"]
    Trs --> Canc["Cancelar traspaso"]
    Acep --> Imp["Importar expediente"]
    Imp --> Consulta

    Consulta["Consulta"] --> Alta["Alta"]
    Consulta --> Seg["Seguimiento"]
    Consulta --> Der["Derivación"]
```