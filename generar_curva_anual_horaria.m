%% generar_curva_anual_horaria.m
% Version inicial para construir una curva anual horaria de consumo
% a partir de consumos mensuales por periodo.

clear; clc;

fprintf('=== Generador de curva anual horaria (v2) ===\n\n');

%% 0) Seleccion de escenario BESS
escenarios = {
    'A - Solo respaldo', ...
    'B - Peak shaving', ...
    'C - Arbitraje energetico', ...
    'D - Hibrido (respaldo + peak shaving)'};

fprintf('Seleccione el escenario de trabajo BESS:\n');
for iEsc = 1:numel(escenarios)
    fprintf('  %d) %s\n', iEsc, escenarios{iEsc});
end
idEscenario = input('Escenario (1..4): ');

if ~isscalar(idEscenario) || idEscenario < 1 || idEscenario > numel(escenarios)
    error('Escenario invalido. Debe elegir un valor entre 1 y 4.');
end
nombreEscenario = escenarios{idEscenario};

%% 1) Fecha de inicio
fechaInicioTxt = input('\nIngrese fecha y hora de inicio [yyyy-MM-dd HH:mm] : ', 's');
fechaInicio = datetime(fechaInicioTxt, 'InputFormat', 'yyyy-MM-dd HH:mm');

if isnat(fechaInicio)
    error('Fecha de inicio invalida. Use formato yyyy-MM-dd HH:mm');
end

fechaFin = fechaInicio + calyears(1) - hours(1);
fechaHora = (fechaInicio:hours(1):fechaFin)';
N = numel(fechaHora);

%% 2) Definicion de los 6 periodos horarios
numPeriodos = 6;
periodos = struct('id', num2cell(1:numPeriodos), 'rangos', []);

fprintf('\nDefina los rangos horarios para cada periodo (horas enteras 0..23).\n');
fprintf('Cada rango se interpreta como [horaInicio, horaFin) y puede cruzar medianoche.\n\n');

for p = 1:numPeriodos
    fprintf('--- Periodo P%d ---\n', p);
    nRangos = input('Cantidad de rangos para este periodo: ');
    if isempty(nRangos) || nRangos < 1 || floor(nRangos) ~= nRangos
        error('Cada periodo debe tener al menos 1 rango entero.');
    end

    rangos = zeros(nRangos, 2);
    for r = 1:nRangos
        hIni = input(sprintf('  Rango %d - hora inicio (0..23): ', r));
        hFin = input(sprintf('  Rango %d - hora fin    (0..23): ', r));
        if ~isscalar(hIni) || ~isscalar(hFin) || hIni < 0 || hIni > 23 || hFin < 0 || hFin > 23 ...
                || floor(hIni) ~= hIni || floor(hFin) ~= hFin
            error('Horas invalidas. Deben ser enteros entre 0 y 23.');
        end
        rangos(r, :) = [hIni, hFin];
    end
    periodos(p).rangos = rangos;
    fprintf('\n');
end

%% 3) Configuracion mensual (12 meses desde fechaInicio)
mesInfo = struct(...
    'label', strings(12,1), ...
    'periodosHabiles', zeros(12,3), ...
    'periodoFinDeSemana', zeros(12,1), ...
    'consumoMensual', zeros(12,numPeriodos), ...
    'inicio', NaT(12,1), ...
    'fin', NaT(12,1));

fprintf('=== Carga de configuracion mensual ===\n');
for m = 1:12
    dtMesInicio = dateshift(fechaInicio, 'start', 'month', m-1);
    dtMesFin = dateshift(dtMesInicio + calmonths(1), 'start', 'month') - hours(1);

    mesInfo.inicio(m) = dtMesInicio;
    mesInfo.fin(m) = dtMesFin;
    mesInfo.label(m) = string(datestr(dtMesInicio, 'mmmm yyyy'));

    fprintf('\nMes %d (%s)\n', m, mesInfo.label(m));

    ph = input('  Ingrese 3 periodos activos en habiles, ej [1 3 5]: ');
    if numel(ph) ~= 3 || numel(unique(ph)) ~= 3 || any(ph < 1) || any(ph > numPeriodos) || any(floor(ph) ~= ph)
        error('Debe ingresar exactamente 3 IDs de periodos distintos entre 1 y 6.');
    end
    mesInfo.periodosHabiles(m,:) = ph;

    pfs = input('  Ingrese periodo de fin de semana (1..6): ');
    if ~isscalar(pfs) || pfs < 1 || pfs > numPeriodos || floor(pfs) ~= pfs
        error('Periodo de fin de semana invalido.');
    end
    if ~ismember(pfs, ph)
        error('El periodo de fin de semana debe pertenecer a los 3 periodos activos del mes.');
    end
    mesInfo.periodoFinDeSemana(m) = pfs;

    fprintf('  Ingrese consumos mensuales (kWh) para periodos activos:\n');
    for pp = ph
        c = input(sprintf('    Consumo mensual P%d [kWh]: ', pp));
        if ~isscalar(c) || c < 0
            error('Consumo mensual invalido para P%d.', pp);
        end
        mesInfo.consumoMensual(m, pp) = c;
    end
end

%% 4) Etiquetado horario y asignacion de periodo
mesSimulacion = zeros(N,1);
esFinDeSemana = ismember(weekday(fechaHora), [1 7]); % domingo=1, sabado=7
periodoHora = zeros(N,1);
consumoHora = zeros(N,1);

for i = 1:N
    m = find(fechaHora(i) >= mesInfo.inicio & fechaHora(i) <= mesInfo.fin, 1, 'first');
    if isempty(m)
        error('No se pudo determinar el mes de simulacion para %s.', string(fechaHora(i)));
    end
    mesSimulacion(i) = m;

    if esFinDeSemana(i)
        periodoHora(i) = mesInfo.periodoFinDeSemana(m);
    else
        horaActual = hour(fechaHora(i));
        ph = mesInfo.periodosHabiles(m,:);
        periodoAsignado = 0;

        for pp = ph
            if hourInAnyRange(horaActual, periodos(pp).rangos)
                periodoAsignado = pp;
                break;
            end
        end

        if periodoAsignado == 0
            error('Hora sin periodo asignado en %s. Revise rangos de periodos activos.', string(fechaHora(i)));
        end

        periodoHora(i) = periodoAsignado;
    end
end

%% 5) Distribucion de consumo mensual por periodo a nivel horario
for m = 1:12
    idxMes = mesSimulacion == m;
    ph = mesInfo.periodosHabiles(m,:);

    for pp = ph
        idxPeriodo = idxMes & (periodoHora == pp);
        horasPeriodo = sum(idxPeriodo);
        consumoMensual = mesInfo.consumoMensual(m, pp);

        if horasPeriodo == 0 && consumoMensual > 0
            error('Mes %d: P%d tiene consumo > 0 pero 0 horas asignadas.', m, pp);
        end

        if horasPeriodo > 0
            consumoHora(idxPeriodo) = consumoMensual / horasPeriodo;
        end
    end
end

%% 6) Resultados
escenarioBESS = repmat(string(nombreEscenario), N, 1);
tablaCurva = table(fechaHora, escenarioBESS, mesSimulacion, esFinDeSemana, periodoHora, consumoHora, ...
    'VariableNames', {'FechaHora','EscenarioBESS','MesSimulacion','EsFinDeSemana','PeriodoID','Consumo_kWh'});

archivoSalida = 'curva_anual_horaria.csv';
writetable(tablaCurva, archivoSalida);

fprintf('\n=== Proceso finalizado ===\n');
fprintf('Escenario BESS: %s\n', nombreEscenario);
fprintf('Horas generadas: %d\n', N);
fprintf('Archivo exportado: %s\n', archivoSalida);
fprintf('Consumo anual total [kWh]: %.3f\n', sum(consumoHora));

figure('Name','Curva anual horaria');
plot(tablaCurva.FechaHora, tablaCurva.Consumo_kWh, 'LineWidth', 1);
grid on;
xlabel('FechaHora');
ylabel('Consumo [kWh/h]');
title(sprintf('Curva anual horaria de consumo - %s', nombreEscenario));

%% Funciones locales
function tf = hourInAnyRange(h, rangos)
% Evalua si una hora (0..23) pertenece a algun rango [inicio, fin)
% Si inicio > fin, se asume rango que cruza medianoche.

    tf = false;
    for k = 1:size(rangos,1)
        ini = rangos(k,1);
        fin = rangos(k,2);

        if ini == fin
            tf = true; % interpreta como 24h completo
            return;
        elseif ini < fin
            if h >= ini && h < fin
                tf = true;
                return;
            end
        else
            if h >= ini || h < fin
                tf = true;
                return;
            end
        end
    end
end
