%% Turbojet preliminary design: 50 kN at 1000 km/h, sea-level inlet
% Stations: 1 inlet, 2 diffuser exit, 3 compressor exit,
%           4 combustor exit, 5 turbine exit, 6 nozzle exit
clear; clc; close all;

in.F = 50e3;  in.V1 = 1000/3.6;  in.T1 = 280;  in.p1 = 1e5;  in.pe = 1e5;
in.T4 = 1400; in.cp = 1007; in.g = 1.4; in.R = 287;
in.hf = 42e6; in.rho_f = 800; in.price = 0.60;   % J/kg, kg/m^3, $/L
in.rV = 0.5;                                     % V2/V1 (allowed 0.4-0.6)
in.ec = 0.85; in.et = 0.90; in.en = 0.95;       % compressor, turbine, nozzle efficiency
in.eb = 0.98; in.dp = 0.05;                      % combustion efficiency, combustor dp/p
PR = 12;                                         % selected pressure ratio
ideal = in; ideal.ec = 1; ideal.et = 1; ideal.en = 1; ideal.eb = 1; ideal.dp = 0;

d = cycle(PR, in);

%% Results
T1tab = table((1:6)', d.p'/1e5, d.T', d.V', d.v', ...
    'VariableNames', {'Point','p_bar','T_K','V_ms','v_m3kg'});
disp(T1tab); writetable(T1tab, 'table1.csv');

fprintf('Air flow            %.3g kg/s\n', d.ma);
fprintf('Fuel flow           %.3g kg/s\n', d.mf);
fprintf('Fuel/air ratio      %.3g %%\n', 100*d.f);
fprintf('Turbine power       %.3g kW (%.3g hp)\n', d.P/1e3, d.P/745.7);
fprintf('Inlet diameter      %.3g m\n', d.D1);
fprintf('Exit diameter       %.3g m\n', d.D6);
fprintf('TSFC                %.3g g/(kN s)\n', d.TSFC);
for hr = [2 4]
    m = d.mf*3600*hr;
    fprintf('%d h flight: fuel %.3g kg, cost $%.0f\n', hr, m, m/in.rho_f*1000*in.price);
end

di = cycle(PR, ideal);
fprintf('Ideal vs real air flow: %.3g vs %.3g kg/s\n', di.ma, d.ma);
fprintf('Ideal vs real TSFC:     %.3g vs %.3g g/(kN s)\n', di.TSFC, d.TSFC);

%% Trade study: pressure ratio
PRs = 4:0.5:35;
s = arrayfun(@(x) cycle(x, in), PRs);
figure('Color','w');
yyaxis left;  plot(PRs, [s.ma], 'LineWidth', 1.5); ylabel('Air flow (kg/s)');
yyaxis right; plot(PRs, [s.TSFC], 'LineWidth', 1.5); ylabel('TSFC (g/(kN s))');
xline(PR, '--', 'Selected'); xlabel('Compressor pressure ratio'); grid on;
title('Engine size vs fuel economy');
saveas(gcf, 'trade_study.png');

%% p-v and T-s diagrams
figure('Color','w'); hold on;
P = []; v = []; T = []; S = [];
for i = 1:6
    j = mod(i,6) + 1;
    px = linspace(d.p(i), d.p(j), 100);
    if i == 3 || i == 6                 % combustor and ambient closure
        vx = linspace(d.v(i), d.v(j), 100);
    else                                % polytropic path between end states
        n = log(d.p(j)/d.p(i)) / log(d.v(i)/d.v(j));
        vx = d.v(i) * (d.p(i)./px).^(1/n);
    end
    Tx = px.*vx/in.R;
    P = [P px]; v = [v vx]; T = [T Tx];
    S = [S in.cp*log(Tx/in.T1) - in.R*log(px/in.p1)];
end
plot(v, P/1e5, 'LineWidth', 1.5);
plot(d.v, d.p/1e5, 'ko', 'MarkerFaceColor', 'k');
text(d.v*1.03, d.p/1e5 + 0.4, string(1:6));
xlabel('v (m^3/kg)'); ylabel('p (bar)'); title('p-v diagram'); grid on;
saveas(gcf, 'pv_diagram.png');

figure('Color','w'); plot(S, T, 'LineWidth', 1.5); grid on;
xlabel('s - s_1 (J/(kg K))'); ylabel('T (K)'); title('T-s diagram');
saveas(gcf, 'ts_diagram.png');

%% Cycle model
function d = cycle(PR, in)
    k = (in.g-1)/in.g;  cp = in.cp;
    V = in.rV*in.V1;                          % constant through stations 2-5
    T2 = in.T1 + (in.V1^2 - V^2)/(2*cp);      % diffuser (assumed isentropic)
    p2 = in.p1*(T2/in.T1)^(1/k);
    p3 = PR*p2;  T3 = T2*(1 + (PR^k - 1)/in.ec);   % compressor
    p4 = p3*(1 - in.dp);                            % combustor pressure loss
    f = cp*(in.T4 - T3)/(in.eb*in.hf - cp*in.T4);   % combustor energy balance
    T5 = in.T4 - (T3 - T2)/(1 + f);           % turbine work = compressor work
    p5 = p4*(1 - (in.T4 - T5)/(in.et*in.T4))^(1/k);
    V6 = sqrt(V^2 + 2*cp*in.en*T5*(1 - (in.pe/p5)^k));   % nozzle
    T6 = T5 - (V6^2 - V^2)/(2*cp);

    d.p = [in.p1 p2 p3 p4 p5 in.pe];
    d.T = [in.T1 T2 T3 in.T4 T5 T6];
    d.V = [in.V1 V V V V V6];
    d.v = in.R*d.T./d.p;
    d.f = f;
    A6term = 0;                               % pe = p_inf, so no pressure thrust
    d.ma = in.F/((1+f)*V6 - in.V1 + A6term);
    d.mf = f*d.ma;
    d.P  = d.ma*cp*(T3 - T2);
    d.D1 = sqrt(4*d.ma*d.v(1)/(pi*in.V1));
    d.D6 = sqrt(4*(d.ma + d.mf)*d.v(6)/(pi*V6));
    d.TSFC = d.mf/in.F*1e6;
end
