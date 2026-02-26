# Flujo de operación propuesto (v2) para evaluar viabilidad BESS

## 0) Definición de escenarios de trabajo BESS (primero)
Antes de construir la curva, se debe seleccionar el escenario técnico-operativo a evaluar.

### Escenarios base sugeridos
1. **Escenario A - Solo respaldo**
   - Objetivo: continuidad operativa ante cortes.
   - La curva de consumo se usa para estimar autonomía requerida.
2. **Escenario B - Peak shaving**
   - Objetivo: recortar picos de demanda en horas críticas.
   - La curva horaria permite identificar ventanas de mayor potencia.
3. **Escenario C - Arbitraje energético**
   - Objetivo: cargar en horas de menor costo y descargar en horas de mayor costo.
   - En esta versión no se modelan tarifas, pero se prepara la base horaria.
4. **Escenario D - Híbrido (respaldo + peak shaving)**
   - Objetivo: balancear resiliencia y reducción de demanda máxima.

> **Resultado de esta etapa:** escenario seleccionado y criterios de evaluación asociados.

## 1) Captura de datos de entrada de consumo
1. Definir fecha y hora de inicio de la curva anual.
2. Definir la estructura de 6 periodos horarios (P1..P6) indicando sus rangos de horas.
3. Para cada uno de los 12 meses de simulación:
   - Seleccionar los 3 periodos activos en días hábiles.
   - Seleccionar el periodo único que aplica en fines de semana.
   - Cargar el consumo mensual (kWh) de cada periodo activo.

## 2) Construcción del calendario horario anual
1. Generar vector horario continuo de 12 meses desde la fecha de inicio.
2. Etiquetar cada hora con:
   - Mes de simulación (Mes 1..Mes 12).
   - Tipo de día (hábil o fin de semana).
   - Periodo horario asignado (según reglas del mes).

## 3) Distribución de energía mensual a nivel horario
1. Para cada mes y periodo activo:
   - Contar cuántas horas del calendario pertenecen a ese periodo.
   - Calcular energía horaria promedio del periodo:
     \
     energia_horaria = consumo_mensual_periodo / horas_periodo
     \
2. Asignar esa energía horaria a cada hora correspondiente del mes.

## 4) Validaciones de consistencia
1. Verificar que el periodo de fin de semana pertenezca a los 3 periodos activos del mes.
2. Verificar que cada hora hábil quede asignada a un único periodo.
3. Verificar que no existan periodos activos con 0 horas en el mes.
4. Confirmar balance energético mensual por periodo:
   - Suma horaria por periodo = consumo mensual cargado.

## 5) Salidas de la versión inicial
1. Tabla horaria anual con:
   - FechaHora, MesSimulacion, EsFinDeSemana, PeriodoID, Consumo_kWh.
2. Archivo CSV exportable para análisis posterior.
3. Gráfico inicial de la curva horaria anual.
4. Metadato de escenario BESS seleccionado.

## 6) Etapa siguiente (posterior)
1. Integrar módulo de despacho BESS según escenario elegido.
2. Incorporar módulo tarifario cuando se requiera.
3. Evaluar KPIs técnico-económicos (ahorro anual, payback, VAN, TIR, reducción de demanda máxima, autonomía).
