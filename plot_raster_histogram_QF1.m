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
fprintf('Aggregating data by study day...\n');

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
fprintf('Generating final plot...\n');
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

% Home Time Zone (Days 1-6): UTC 10 to 22
if max_days >= 6
    y_top_home = (max_days - 1) * scale + max_sleep_count;
    y_bottom_home = (max_days - 6) * scale;
    y_patch_coords_home = [y_bottom_home, y_bottom_home, y_top_home, y_top_home];
    % Changed x-coordinates from [8, 20, 20, 8] to [10, 22, 22, 10]
    patch(ax, [10, 22, 22, 10], y_patch_coords_home, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Destination Time Zone Evening: 20-24 UTC, from Day 8 to end
if max_days >= 8
    y_top_dest_evening = (max_days - 8) * scale + max_sleep_count;
    y_bottom_dest_evening = 0; % Bottom of the last day
    y_patch_coords_dest_evening = [y_bottom_dest_evening, y_bottom_dest_evening, y_top_dest_evening, y_top_dest_evening];
    patch(ax, [20, 24, 24, 20], y_patch_coords_dest_evening, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Destination Time Zone Morning: 0-8 UTC, from Day 9 to end
if max_days >= 9
    y_top_dest_morning = (max_days - 9) * scale + max_sleep_count;
    y_bottom_dest_morning = 0; % Bottom of the last day
    y_patch_coords_dest_morning = [y_bottom_dest_morning, y_bottom_dest_morning, y_top_dest_morning, y_top_dest_morning];
    patch(ax, [0, 8, 8, 0], y_patch_coords_dest_morning, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Code for 'flight hours' rectangles
flightColor = 'r';
flightStyle = '--';
flightLineWidth = 1.5;

% Define Y-coordinates for Day 7 (bottom and top)
y_bottom_day7 = (max_days - 7) * scale;
y_top_day7 = y_bottom_day7 + max_sleep_count;

% Define Y-coordinates for Day 8 (bottom and top)
y_bottom_day8 = (max_days - 8) * scale;
y_top_day8 = y_bottom_day8 + max_sleep_count;


% 1. First Flight Segment: Day 7, 5:00 to 13:00
patch(ax, [5, 13, 13, 5], ...
    [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
    'w', 'FaceAlpha', 0, ... % 'w' with FaceAlpha 0 makes it transparent
    'EdgeColor', flightColor, ...
    'LineStyle', flightStyle, ...
    'LineWidth', flightLineWidth);


% 2. Second Flight Segment (Split over Day 7 and Day 8)
% 2a. Part on Day 7: 15:30 (15.5) to 24:00 (24)
patch(ax, [15.5, 24, 24, 15.5], ...
    [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
    'w', 'FaceAlpha', 0, ... 
    'EdgeColor', flightColor, ...
    'LineStyle', flightStyle, ...
    'LineWidth', flightLineWidth);

% 2b. Part on Day 8: 0:00 (0) to 5:30 (5.5)
patch(ax, [0, 5.5, 5.5, 0], ...
    [y_bottom_day8, y_bottom_day8, y_top_day8, y_top_day8], ...
    'w', 'FaceAlpha', 0, ... 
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
% Main axes setup
xlabel(ax, 'London Local Time, h');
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

% Legend setup
h1 = plot(NaN, NaN, 's', 'MarkerFaceColor', preFlightColor, 'MarkerSize', 15, 'MarkerEdgeColor', 'none');
h2 = plot(NaN, NaN, 's', 'MarkerFaceColor', duringFlightColor, 'MarkerSize', 15, 'MarkerEdgeColor', 'none');
h3 = plot(NaN, NaN, 's', 'MarkerFaceColor', postFlightColor, 'MarkerSize', 15, 'MarkerEdgeColor', 'none');
h_dummy_red = plot(NaN, NaN, 's', 'MarkerFaceColor', 'r', 'MarkerSize', 15, 'MarkerEdgeColor', 'none'); % Create an invisible, solid red line object for the 'Flight Time' legend entry
lgd = legend([h1, h2, h3, h_dummy_red], {'Pre-Flight', 'During-Flight', 'Post-Flight', 'Flight Time'}, 'Location', 'northeastoutside', 'FontSize', 16);
lgd.TextColor = [0 0 0];
ax.XColor = [0 0 0];
ax.YColor = [0 0 0]; 
ax.ZColor = [0 0 0]; 
lgd.Title.String = 'n=39';
lgd.Title.FontWeight = 'normal';

% Top x-axis setup
ax2 = axes('Position', get(ax, 'Position'), ...
           'XAxisLocation', 'top', ...
           'YAxisLocation', 'right',...
           'Color', 'none', ...
           'YTick', []);
       
ax2.XLim = ax.XLim;
ax2.XTick = ax.XTick;
top_labels = mod(ax2.XTick + 10, 24);
ax2.XTickLabel = top_labels;
xlabel(ax2, 'Sydney Local Time, h');
ax2.FontSize = 16;
linkaxes([ax, ax2], 'y');

% Alignment using linkprop to ensure plot doesnt change when resizing
linkprop([ax, ax2], 'InnerPosition');