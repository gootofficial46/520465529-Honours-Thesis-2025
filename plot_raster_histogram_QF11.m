clear
clc
close all % Any open plots

%Load Processed Data
fprintf('Loading processed timeline data...\n');
if ~exist('processed_timelines.mat', 'file')
    error('processed_timelines.mat not found. Please run the main analysis script first.');
end
load('processed_timelines.mat');

% Define colors for each flight phase
preFlightColor    = [218, 168, 162] / 255; % #DAA8A2 Heritage Rose
duringFlightColor = [143, 158, 201] / 255; % #8F9EC9 Jacaranda
postFlightColor   = [113, 163, 153] / 255; % #71A399 Eucalypt

all_phases = {preFlightTimelines, duringFlightTimelines, postFlightTimelines};
all_phase_colors = {preFlightColor, duringFlightColor, postFlightColor};
MINUTES_PER_DAY = 24 * 60;

% Aggregate data by study day
max_days = 0;
for phase = 1:length(all_phases)
    if isempty(all_phases{phase}), continue; end
    max_len = max(cellfun(@length, all_phases{phase}));
    max_days = max(max_days, ceil(max_len / MINUTES_PER_DAY));
end

all_daily_counts = {zeros(max_days, MINUTES_PER_DAY), ...
                    zeros(max_days, MINUTES_PER_DAY), ...
                    zeros(max_days, MINUTES_PER_DAY)};

for phase = 1:length(all_phases)
    timelines = all_phases{phase};
    for i = 1:length(timelines)
        timeline = timelines{i};
        if isempty(timeline), continue; end
        num_participant_days = ceil(length(timeline) / MINUTES_PER_DAY);
        padded_timeline = [timeline, zeros(1, num_participant_days * MINUTES_PER_DAY - length(timeline))];
        days_matrix = reshape(padded_timeline, MINUTES_PER_DAY, [])';
        all_daily_counts{phase}(1:num_participant_days, :) = all_daily_counts{phase}(1:num_participant_days, :) + days_matrix;
    end
end

% Create the plot
figure('Position', [100, 100, 900, 700]);
ax = gca;
hold(ax, 'on');

total_daily_counts = all_daily_counts{1} + all_daily_counts{2} + all_daily_counts{3};
max_sleep_count = max(total_daily_counts(:));

if max_sleep_count == 0
    warning('No sleep data found after aggregation. Plot will be empty.');
    max_sleep_count = 1;
end

vertical_gap = max_sleep_count * 0.8; 
time_hours = (0:MINUTES_PER_DAY-1) / 60;
y_tick_positions = [];
y_tick_labels = {};

% Background shading for night hours
shadingColor = [0.7, 0.8, 0.95];
shadingAlpha = 0.6;
scale = max_sleep_count + vertical_gap;

% Define Y-coordinates for relevant days
y_bottom_day7 = (max_days - 7) * scale;
y_top_day7 = y_bottom_day7 + max_sleep_count;

% Home Time Zone (Sydney, UTC+10) Shading - Night hours 20:00 to 08:00
% Convert to UTC: 20:00 SYD -> 10:00 UTC | 08:00 SYD -> 22:00 UTC
if max_days >= 6
    y_top_home = (max_days - 1) * scale + max_sleep_count;
    y_bottom_home = (max_days - 6) * scale;
    y_patch_coords_home = [y_bottom_home, y_bottom_home, y_top_home, y_top_home];
    patch(ax, [10, 22, 22, 10], y_patch_coords_home, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Destination Time Zone (Los Angeles, UTC-8) Shading - Night hours 20:00 to 08:00
% Convert to UTC: 20:00 LA -> 04:00 UTC (next day) | 08:00 LA -> 16:00 UTC
% The correct shaded UTC period is a single block from 04:00 to 16:00 UTC.
if max_days >= 8 % Apply shading from Day 8 onwards
    y_top_dest = (max_days - 8) * scale + max_sleep_count;
    y_bottom_dest = 0; % Apply from Day 8 to the last day shown
    y_patch_coords_dest = [y_bottom_dest, y_bottom_dest, y_top_dest, y_top_dest];
    
    % Use a single patch for the continuous 04:00 to 16:00 UTC block
    patch(ax, [4, 16, 16, 4], y_patch_coords_dest, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Code for 'flight hours' rectangles
flightColor = 'r';
flightStyle = '--';
flightLineWidth = 1.5;

% Flight from 18:45 Day 7 SYD to 08:30 Day 8 SYD
% Convert to UTC: Dep: 8.75h UTC | Arr: 22.5h UTC (relative to Day 7 start)
patch(ax, [8.75, 22.5, 22.5, 8.75], ...
    [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
    'w', 'FaceAlpha', 0, ... % Transparent face
    'EdgeColor', flightColor, ...
    'LineStyle', flightStyle, ...
    'LineWidth', flightLineWidth);

% Plot the sleep data on top of the shading
x_coords = [time_hours, fliplr(time_hours)];
for d = 1:max_days
    y_baseline_row = (max_days - d) * (max_sleep_count + vertical_gap);
    y_baseline_stack = zeros(1, MINUTES_PER_DAY);
    for phase = 1:length(all_phases)
        phase_data = all_daily_counts{phase}(d, :);
        y_coords = y_baseline_row + [y_baseline_stack, fliplr(y_baseline_stack + phase_data)];
        patch(ax, x_coords, y_coords, all_phase_colors{phase}, 'EdgeColor', 'none');
        y_baseline_stack = y_baseline_stack + phase_data;
    end
    y_tick_positions(end+1) = y_baseline_row;
    y_tick_labels{end+1} = sprintf('%d', d);
end

% Finalize plot appearance
% Main axes setup (Los Angeles Local Time, UTC-8)
xlabel(ax, 'Los Angeles Local Time, h');
ylabel(ax, 'Study Day');
xlim(ax, [0 24]);

[sorted_y_ticks, sort_idx] = sort(y_tick_positions);
sorted_y_labels = y_tick_labels(sort_idx);

ylim(ax, [min(y_tick_positions) - vertical_gap, max(y_tick_positions) + max_sleep_count + vertical_gap]);
set(ax, 'YTick', sorted_y_ticks + max_sleep_count/2);
set(ax, 'YTickLabel', sorted_y_labels);
set(ax, 'YColor', 'k');
ax.TickDir = 'out';
ax.Layer = 'top';
ax.FontSize = 16;

% Gridline setup
ax.XGrid = 'on';
ax.GridLineStyle = ':';
ax.GridAlpha = 0.5;
ax.XTick = 0:2:24;
bottom_lines = sorted_y_ticks;
top_lines = sorted_y_ticks + max_sleep_count;
all_grid_lines = unique([bottom_lines, top_lines]);
yline(ax, all_grid_lines, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5, 'Alpha', 0.7);

% Calculate and set LA Time XTickLabels for the bottom axis (ax)
% LA Time is UTC-8
la_labels = mod(ax.XTick - 8, 24);
set(ax, 'XTickLabel', la_labels); 

% Legend setup
h1 = plot(NaN, NaN, 's', 'MarkerFaceColor', preFlightColor, 'MarkerSize', 15, 'MarkerEdgeColor', 'none');
h2 = plot(NaN, NaN, 's', 'MarkerFaceColor', duringFlightColor, 'MarkerSize', 15, 'MarkerEdgeColor', 'none');
h3 = plot(NaN, NaN, 's', 'MarkerFaceColor', postFlightColor, 'MarkerSize', 15, 'MarkerEdgeColor', 'none');
h_dummy_red = plot(NaN, NaN, 's', 'MarkerFaceColor', 'r', 'MarkerSize', 15, 'MarkerEdgeColor', 'none'); 
lgd = legend([h1, h2, h3, h_dummy_red], {'Pre-Flight', 'During-Flight', 'Post-Flight', 'Flight Time'}, 'Location', 'northeastoutside', 'FontSize', 16);
lgd.TextColor = [0 0 0];
ax.XColor = [0 0 0];
ax.YColor = [0 0 0]; 
ax.ZColor = [0 0 0]; 
lgd.Title.String = 'n=15';
lgd.Title.FontWeight = 'normal';

% Top x-axis setup (Home Time Zone, Sydney/UTC+10)
ax2 = axes('Position', get(ax, 'Position'), ...
           'XAxisLocation', 'top', ...
           'YAxisLocation', 'right',...
           'Color', 'none', ...
           'YTick', []);
       
ax2.XLim = ax.XLim;
ax2.XTick = ax.XTick;
% Home Time Zone (Sydney) is UTC+10
top_labels = mod(ax2.XTick + 10, 24); 
ax2.XTickLabel = top_labels;
xlabel(ax2, 'Sydney Local Time, h');
ax2.FontSize = 16;
linkaxes([ax, ax2], 'y');

% Alignment using linkprop to ensure plot doesnt change when resizing
linkprop([ax, ax2], 'InnerPosition');