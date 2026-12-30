%% Monteil_MainCode: cartilage injury area from confocal images
% Jeffers Monteil, BME 221 class project (2026), revised for portfolio
%
% Steps
%   1. Load the Yoda2 z-stack and control projection; browse slices
%   2. Maximum intensity projection (MIP)
%   3. Manual injury outline, live cells removed with an Otsu threshold
%   4. Automatic outline from the red/green ratio, scored with Dice
%   5. Paired t-test on the provided n = 6 injury areas
%
% Data files are course/lab material and are not included in this repository.
% Needs: Yoda2AfterSeries.mat (Zseries), ControlAfterMIP.mat (MIPcombined),
%        InjuredArea2026distribute.dat
clear; clc; close all;

um_per_px = 1.243;

S = load('Yoda2AfterSeries.mat');
yoda = cat(3, max(S.Zseries(:,:,1,:),[],4), max(S.Zseries(:,:,2,:),[],4), ...
              zeros(size(S.Zseries,1), size(S.Zseries,2)));
C = load('ControlAfterMIP.mat');

% Z-stack slider (green channel)
G = S.Zseries(:,:,2,:);  n = size(G,4);
figure('Name','Z-stack'); h = imagesc(G(:,:,1,1), [0 255]); axis image; colorbar; title('Z = 1');
uicontrol('Style','slider','Min',1,'Max',n,'Value',1,'SliderStep',[1 5]/(n-1), ...
    'Units','normalized','Position',[0.2 0.02 0.6 0.04], ...
    'Callback', @(src,~) updateSlice(round(src.Value), h, G));

% Same pipeline for both samples
analyze(double(yoda), 'Yoda2', um_per_px);
analyze(double(C.MIPcombined), 'Control', um_per_px);

%% 5. Paired statistics on the provided n = 6 data set
data = load('InjuredArea2026distribute.dat');
colControl = 1;  colYoda = 2;   % CHECK against the data file description
ctrl = data(:,colControl);  yod = data(:,colYoda);

[~,p,ci,st] = ttest(yod, ctrl);
fprintf('Control %.0f, Yoda2 %.0f um^2 (means)\n', mean(ctrl), mean(yod));
fprintf('Paired t(%d) = %.2f, p = %.4f, 95%% CI of difference [%.0f, %.0f]\n', ...
        st.df, st.tstat, p, ci(1), ci(2));

higher = {'lower','higher'};
fprintf('Result: mean injury area was %s with Yoda2 (%.0f vs %.0f um^2, paired t-test p = %.4f).\n', ...
        higher{(mean(yod) > mean(ctrl)) + 1}, mean(yod), mean(ctrl), p);

figure; plot([1 2], [ctrl yod]', '-o');
xlim([0.7 2.3]); xticks([1 2]); xticklabels({'Control','Yoda2'});
ylabel('Injured area (\mum^2)'); title('Paired samples'); grid on;
saveas(gcf, 'paired_plot.png');

%% Functions
function updateSlice(z, h, G)
    h.CData = G(:,:,1,z);
    title(h.Parent, ['Z = ' num2str(z)]);
end

function analyze(rgb, name, um_per_px)
    rgb = rgb / max(rgb(:));
    red = rgb(:,:,1);  green = rgb(:,:,2);
    live = bwareaopen(green > multithresh(green,1), 50);

    % Manual region, then remove live-cell pixels
    figure; imshow(rgb); title([name ': outline the injury, double-click']);
    roi = roipoly();
    manual = roi & ~live;

    % Automatic region, made without the manual outline
    auto = red > 0.1 & red./(green + 0.01) > 0.5;   % 0.1 floor skips dark noise
    auto = bwareaopen(auto, 40);
    auto = imclose(imdilate(auto, strel('disk',7)), strel('disk',10));
    auto = bwareafilt(imfill(auto,'holes'), 1) & ~live;

    dice = 2*nnz(auto & manual) / (nnz(auto) + nnz(manual));
    fprintf('%s: manual %.0f um^2, auto %.0f um^2, Dice %.2f\n', ...
        name, nnz(manual)*um_per_px^2, nnz(auto)*um_per_px^2, dice);

    figure; imshow(rgb); hold on;
    visboundaries(manual, 'Color','w'); visboundaries(auto, 'Color','y');
    title([name ': manual (white), automatic (yellow)']);
    saveas(gcf, [name '_overlay.png']);
end
