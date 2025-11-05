clear
clc
close all % Any open plots

% -------------------------------------------------------------------------
% --- Global Definitions --------------------------------------------------
% -------------------------------------------------------------------------
fprintf('Setting up global plot definitions...\n');

% Define colors for each flight phase
preFlightColor    = [218, 168, 162] / 255; % #DAA8A2 Heritage Rose
duringFlightColor = [143, 158, 201] / 255; % #8F9EC9 Jacaranda
postFlightColor   = [113, 163, 153] / 255; % #71A399 Eucalypt

% Common shading and flight line properties
shadingColor    = [0.7, 0.8, 0.95];
shadingAlpha    = 0.6;
flightColor     = 'r';
flightStyle     = '--';
flightLineWidth = 1.5;
MINUTES_PER_DAY = 24 * 60;

% Set figure to A4 portrait size
figure('Position', [100, 100, 800, 1100]);


% -------------------------------------------------------------------------
% --- Panel 1 (Top-Left): QF1 ---------------------------------------------
% -------------------------------------------------------------------------
fprintf('Generating Panel 1: QF1\n');
% --- Adjust subplot position ---
ax1 = axes('Position', [0.1, 0.54, 0.38, 0.38]); % [left, bottom, width, height]
hold(ax1, 'on');

% Load Processed Data
if ~exist('processed_timelines_QF1.mat', 'file')
    error('processed_timelines_QF1.mat not found. Please run run_all_binary_assignments.m first.');
end
load('processed_timelines_QF1.mat');

% --- Data Aggregation (QF1) ---
all_phases = {preFlightTimelines, duringFlightTimelines, postFlightTimelines};
all_phase_colors = {preFlightColor, duringFlightColor, postFlightColor};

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

total_daily_counts = all_daily_counts{1} + all_daily_counts{2} + all_daily_counts{3};
max_sleep_count = max(total_daily_counts(:));
if max_sleep_count == 0, max_sleep_count = 1; end

% --- Reduce vertical gap further ---
vertical_gap = max_sleep_count * 0.4; % Was 0.6
time_hours = (0:MINUTES_PER_DAY-1) / 60;
y_tick_positions = [];
y_tick_labels = {};
scale = max_sleep_count + vertical_gap;

% --- Plotting Logic (QF1) ---
% Home Time Zone (Days 1-6): UTC 10 to 22
if max_days >= 6
    y_top_home = (max_days - 1) * scale + max_sleep_count;
    y_bottom_home = (max_days - 6) * scale;
    y_patch_coords_home = [y_bottom_home, y_bottom_home, y_top_home, y_top_home];
    patch(ax1, [10, 22, 22, 10], y_patch_coords_home, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Destination Time Zone Evening: 20-24 UTC, from Day 8 to end
if max_days >= 8
    y_top_dest_evening = (max_days - 8) * scale + max_sleep_count;
    y_bottom_dest_evening = 0; % Bottom of the last day
    y_patch_coords_dest_evening = [y_bottom_dest_evening, y_bottom_dest_evening, y_top_dest_evening, y_top_dest_evening];
    patch(ax1, [20, 24, 24, 20], y_patch_coords_dest_evening, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Destination Time Zone Morning: 0-8 UTC, from Day 9 to end
if max_days >= 9
    y_top_dest_morning = (max_days - 9) * scale + max_sleep_count;
    y_bottom_dest_morning = 0; % Bottom of the last day
    y_patch_coords_dest_morning = [y_bottom_dest_morning, y_bottom_dest_morning, y_top_dest_morning, y_top_dest_morning];
    patch(ax1, [0, 8, 8, 0], y_patch_coords_dest_morning, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Flight hours rectangles
y_bottom_day7 = (max_days - 7) * scale;
y_top_day7 = y_bottom_day7 + max_sleep_count;
y_bottom_day8 = (max_days - 8) * scale;
y_top_day8 = y_bottom_day8 + max_sleep_count;

% 1. First Flight Segment: Day 7, 5:00 to 13:00
patch(ax1, [5, 13, 13, 5], [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
    'w', 'FaceAlpha', 0, 'EdgeColor', flightColor, 'LineStyle', flightStyle, 'LineWidth', flightLineWidth);

% 2a. Part on Day 7: 15:30 (15.5) to 24:00 (24)
patch(ax1, [15.5, 24, 24, 15.5], [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
    'w', 'FaceAlpha', 0, 'EdgeColor', flightColor, 'LineStyle', flightStyle, 'LineWidth', flightLineWidth);

% 2b. Part on Day 8: 0:00 (0) to 5:30 (5.5)
patch(ax1, [0, 5.5, 5.5, 0], [y_bottom_day8, y_bottom_day8, y_top_day8, y_top_day8], ...
    'w', 'FaceAlpha', 0, 'EdgeColor', flightColor, 'LineStyle', flightStyle, 'LineWidth', flightLineWidth);

% Plot the sleep data
x_coords = [time_hours, fliplr(time_hours)];
for d = 1:max_days
    y_baseline_row = (max_days - d) * (max_sleep_count + vertical_gap);
    y_baseline_stack = zeros(1, MINUTES_PER_DAY);
    for phase = 1:length(all_phases)
        phase_data = all_daily_counts{phase}(d, :);
        y_coords = y_baseline_row + [y_baseline_stack, fliplr(y_baseline_stack + phase_data)];
        patch(ax1, x_coords, y_coords, all_phase_colors{phase}, 'EdgeColor', 'none');
        y_baseline_stack = y_baseline_stack + phase_data;
    end
    y_tick_positions(end+1) = y_baseline_row;
    y_tick_labels{end+1} = sprintf('%d', d);
end

% --- Finalize Axes (QF1) ---
% --- NEW: Add panel label ---
text(ax1, -0.1, 1.15, 'a', 'Units', 'normalized', 'FontSize', 14, 'FontWeight', 'bold');

xlabel(ax1, 'London Local Time, h');
ylabel(ax1, 'Study Day');
xlim(ax1, [0 24]);

[sorted_y_ticks, sort_idx] = sort(y_tick_positions);
sorted_y_labels = y_tick_labels(sort_idx);

ylim(ax1, [min(y_tick_positions) - vertical_gap, max(y_tick_positions) + max_sleep_count + vertical_gap]);
set(ax1, 'YTick', sorted_y_ticks + max_sleep_count/2);
set(ax1, 'YTickLabel', sorted_y_labels);
set(ax1, 'YColor', 'k');
ax1.TickDir = 'out';
ax1.Layer = 'top';
% --- Reduce font size ---
ax1.FontSize = 10; % Was 12
ax1.XGrid = 'on';
ax1.GridLineStyle = ':';
ax1.GridAlpha = 0.5;
ax1.XTick = 0:2:24;
bottom_lines = sorted_y_ticks;
top_lines = sorted_y_ticks + max_sleep_count;
all_grid_lines = unique([bottom_lines, top_lines]);
yline(ax1, all_grid_lines, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5, 'Alpha', 0.7);
ax1.XColor = [0 0 0];
ax1.YColor = [0 0 0]; 
ax1.ZColor = [0 0 0]; 

% Top x-axis setup (Sydney/UTC+10)
ax1_top = axes('Position', get(ax1, 'Position'), ...
           'XAxisLocation', 'top', 'YAxisLocation', 'right',...
           'Color', 'none', 'YTick', []);
ax1_top.XLim = ax1.XLim;
ax1_top.XTick = ax1.XTick;
top_labels = mod(ax1_top.XTick + 10, 24);
ax1_top.XTickLabel = top_labels;
xlabel(ax1_top, 'Sydney Local Time, h');
% --- Reduce font size ---
ax1_top.FontSize = 10; % Was 12

% -------------------------------------------------------------------------
% --- Panel 2 (Top-Right): QF63 -------------------------------------------
% -------------------------------------------------------------------------
fprintf('Generating Panel 2: QF63\n');
% --- Adjust subplot position ---
ax2 = axes('Position', [0.55, 0.54, 0.38, 0.38]);
hold(ax2, 'on');

% Load Processed Data
if ~exist('processed_timelines_QF63.mat', 'file')
    error('processed_timelines_QF63.mat not found. Please run run_all_binary_assignments.m first.');
end
load('processed_timelines_QF63.mat');

% --- Data Aggregation (QF63) ---
all_phases = {preFlightTimelines, duringFlightTimelines, postFlightTimelines};
all_phase_colors = {preFlightColor, duringFlightColor, postFlightColor};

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

total_daily_counts = all_daily_counts{1} + all_daily_counts{2} + all_daily_counts{3};
max_sleep_count = max(total_daily_counts(:));
if max_sleep_count == 0, max_sleep_count = 1; end

% --- Reduce vertical gap further ---
vertical_gap = max_sleep_count * 0.4; % Was 0.6
time_hours = (0:MINUTES_PER_DAY-1) / 60;
y_tick_positions = [];
y_tick_labels = {};
scale = max_sleep_count + vertical_gap;

% --- Plotting Logic (QF63) ---
% Define Y-coordinates for Day 6 through Day 9
y_bottom_day6 = (max_days - 6) * scale;
y_top_day6 = y_bottom_day6 + max_sleep_count;
y_bottom_day7 = (max_days - 7) * scale;
y_top_day7 = y_bottom_day7 + max_sleep_count;
y_bottom_day8 = (max_days - 8) * scale;
y_top_day8 = y_bottom_day8 + max_sleep_count;
y_bottom_day9 = (max_days - 9) * scale;
y_top_day9 = y_bottom_day9 + max_sleep_count;

% Home Time Zone (Days 1-6) - Timing: 10 to 22 UTC
if max_days >= 6
    y_top_home = (max_days - 1) * scale + max_sleep_count;
    y_bottom_home = (max_days - 6) * scale;
    y_patch_coords_home = [y_bottom_home, y_bottom_home, y_top_home, y_top_home];
    patch(ax2, [10, 22, 22, 10], y_patch_coords_home, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% --- NEW SHADING: Destination Time Zone (20:00 to 08:00 LMT / UTC+2) ---
% --- NEW: Evening part: 20:00 LMT to 24:00 LMT (18:00 UTC to 22:00 UTC) from Day 8 to end
if max_days >= 8
    y_top_dest_evening = (max_days - 8) * scale + max_sleep_count;
    y_bottom_dest_evening = 0; % Bottom of the last day
    y_patch_coords_dest_evening = [y_bottom_dest_evening, y_bottom_dest_evening, y_top_dest_evening, y_top_dest_evening];
    patch(ax2, [18, 22, 22, 18], y_patch_coords_dest_evening, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% --- NEW: Morning part: 00:00 LMT to 08:00 LMT (22:00 UTC prev day to 06:00 UTC) from Day 9
if max_days >= 9
    % 1. Patch from 22:00 to 24:00 UTC (Day N-1)
    y_top_dest_morning_pre = (max_days - 9) * scale + max_sleep_count;
    y_bottom_dest_morning_pre = 0; % Bottom of the last day
    y_patch_coords_dest_morning_pre = [y_bottom_dest_morning_pre, y_bottom_dest_morning_pre, y_top_dest_morning_pre, y_top_dest_morning_pre];
    patch(ax2, [22, 24, 24, 22], y_patch_coords_dest_morning_pre, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
    
    % 2. Patch from 0:00 to 06:00 UTC (Day N)
    y_top_dest_morning_post = (max_days - 9) * scale + max_sleep_count;
    y_bottom_dest_morning_post = 0; % Bottom of the last day
    y_patch_coords_dest_morning_post = [y_bottom_dest_morning_post, y_bottom_dest_morning_post, y_top_dest_morning_post, y_top_dest_morning_post];
    patch(ax2, [0, 6, 6, 0], y_patch_coords_dest_morning_post, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% --- NEW: 1. Day 7 Shading: 20:00 LMT to 24:00 LMT -> 18:00 to 22:00 UTC
if max_days >= 7
    patch(ax2, [18, 22, 22, 18], [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
        shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% --- NEW: 2. Day 8 Shading: (00:00-08:00 LMT) AND (20:00-24:00 LMT)
% 2a. Morning Part (00:00-08:00 LMT -> 22:00 UTC Day 7 to 06:00 UTC Day 8)
% 2a-i (22:00 to 24:00 UTC on Day 7 row)
if max_days >= 7
    patch(ax2, [22, 24, 24, 22], [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
        shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end
% 2a-ii (0:00 to 6:00 UTC on Day 8 row)
if max_days >= 8
    patch(ax2, [0, 6, 6, 0], [y_bottom_day8, y_bottom_day8, y_top_day8, y_top_day8], ...
        shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% 2b. Evening Part (20:00 to 24:00 LMT -> 18:00 to 22:00 UTC on Day 8 row)
if max_days >= 8
    patch(ax2, [18, 22, 22, 18], [y_bottom_day8, y_bottom_day8, y_top_day8, y_top_day8], ...
        shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end


% --- NEW: Gap 7-8 Shading: (18:00 to 24:00 UTC)
if max_days >= 8
    y_gap_coords_7_8 = [y_top_day8, y_top_day8, y_bottom_day7, y_bottom_day7];
    patch(ax2, [18, 24, 24, 18], y_gap_coords_7_8, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% --- NEW: Gap 8-9 Shading: (0:00-6:00 UTC) AND (18:00-24:00 UTC)
if max_days >= 9
    % Y range is from top of Day 9 histogram to bottom of Day 8 histogram
    y_gap_coords_8_9 = [y_top_day9, y_top_day9, y_bottom_day8, y_bottom_day8];
    
    % a) 0:00 to 6:00 UTC
    patch(ax2, [0, 6, 6, 0], y_gap_coords_8_9, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
    
    % b) 18:00 to 22:00 UTC
    patch(ax2, [18, 22, 22, 18], y_gap_coords_8_9, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
    
    % c) 22:00 to 24:00 UTC
    patch(ax2, [22, 24, 24, 22], y_gap_coords_8_9, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Flight from 23:30 Day 6 to 16:30 Day 7 LMT (JNB time, UTC+2)
% 23:30 JNB (Day 6) -> 21:30 UTC (Day 6)
% 16:30 JNB (Day 7) -> 14:30 UTC (Day 7)
% 1a. Part on Day 6: 21:30 (21.5) to 24:00 (24) UTC
patch(ax2, [21.5, 24, 24, 21.5], [y_bottom_day6, y_bottom_day6, y_top_day6, y_top_day6], ...
    'w', 'FaceAlpha', 0, 'EdgeColor', flightColor, 'LineStyle', flightStyle, 'LineWidth', flightLineWidth);
% 1b. Part on Day 7: 0:00 (0) to 14:30 (14.5) UTC
patch(ax2, [0, 14.5, 14.5, 0], [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
    'w', 'FaceAlpha', 0, 'EdgeColor', flightColor, 'LineStyle', flightStyle, 'LineWidth', flightLineWidth);


% Plot the sleep data
x_coords = [time_hours, fliplr(time_hours)];
for d = 1:max_days
    y_baseline_row = (max_days - d) * (max_sleep_count + vertical_gap);
    y_baseline_stack = zeros(1, MINUTES_PER_DAY);
    for phase = 1:length(all_phases)
        phase_data = all_daily_counts{phase}(d, :);
        y_coords = y_baseline_row + [y_baseline_stack, fliplr(y_baseline_stack + phase_data)];
        patch(ax2, x_coords, y_coords, all_phase_colors{phase}, 'EdgeColor', 'none');
        y_baseline_stack = y_baseline_stack + phase_data;
    end
    y_tick_positions(end+1) = y_baseline_row;
    y_tick_labels{end+1} = sprintf('%d', d);
end

% --- Finalize Axes (QF63) ---
% --- NEW: Add panel label ---
text(ax2, -0.1, 1.15, 'b', 'Units', 'normalized', 'FontSize', 14, 'FontWeight', 'bold');

xlabel(ax2, 'Johannesburg Local Time, h');
ylabel(ax2, 'Study Day');
xlim(ax2, [0 24]);

[sorted_y_ticks, sort_idx] = sort(y_tick_positions);
sorted_y_labels = y_tick_labels(sort_idx);

ylim(ax2, [min(y_tick_positions) - vertical_gap, max(y_tick_positions) + max_sleep_count + vertical_gap]);
set(ax2, 'YTick', sorted_y_ticks + max_sleep_count/2);
set(ax2, 'YTickLabel', sorted_y_labels);
set(ax2, 'YColor', 'k');
ax2.TickDir = 'out';
ax2.Layer = 'top';
% --- Reduce font size ---
ax2.FontSize = 10; % Was 12
ax2.XGrid = 'on';
ax2.GridLineStyle = ':';
ax2.GridAlpha = 0.5;
ax2.XTick = 0:2:24;
bottom_lines = sorted_y_ticks;
top_lines = sorted_y_ticks + max_sleep_count;
all_grid_lines = unique([bottom_lines, top_lines]);
yline(ax2, all_grid_lines, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5, 'Alpha', 0.7);

% JST is UTC+2
jst_labels = mod(ax2.XTick + 2, 24);
set(ax2, 'XTickLabel', jst_labels); 
ax2.XColor = [0 0 0];
ax2.YColor = [0 0 0]; 
ax2.ZColor = [0 0 0]; 

% Top x-axis setup (Sydney/UTC+10)
ax2_top = axes('Position', get(ax2, 'Position'), ...
           'XAxisLocation', 'top', 'YAxisLocation', 'right',...
           'Color', 'none', 'YTick', []);
ax2_top.XLim = ax2.XLim;
ax2_top.XTick = ax2.XTick;
top_labels = mod(ax2_top.XTick + 10, 24); 
ax2_top.XTickLabel = top_labels;
xlabel(ax2_top, 'Sydney Local Time, h');
% --- Reduce font size ---
ax2_top.FontSize = 10; % Was 12

% --- GLOBAL LEGEND ---
% --- Reduce MarkerSize and FontSize ---
h1 = plot(ax2, NaN, NaN, 's', 'MarkerFaceColor', preFlightColor, 'MarkerSize', 8, 'MarkerEdgeColor', 'none'); % Was 10
h2 = plot(ax2, NaN, NaN, 's', 'MarkerFaceColor', duringFlightColor, 'MarkerSize', 8, 'MarkerEdgeColor', 'none'); % Was 10
h3 = plot(ax2, NaN, NaN, 's', 'MarkerFaceColor', postFlightColor, 'MarkerSize', 8, 'MarkerEdgeColor', 'none'); % Was 10
h_dummy_red = plot(ax2, NaN, NaN, 's', 'MarkerFaceColor', 'r', 'MarkerSize', 8, 'MarkerEdgeColor', 'none'); % Was 10

% Create the legend, explicitly telling it to use the handles from ax2
lgd = legend(ax2, [h1, h2, h3, h_dummy_red], {'Pre-Flight', 'During-Flight', 'Post-Flight', 'Flight Time'}, 'FontSize', 10); % Was 12
lgd.TextColor = [0 0 0];
lgd.Orientation = 'horizontal';

% --- Manually move the legend to the top of the figure ---
lgd.Units = 'normalized'; % Change units to 'normalized' (0 to 1)
new_pos = lgd.Position; % Get its current position
new_pos(1) = 0.5 - new_pos(3)/2; % Center it horizontally (0.5 - half_width)
new_pos(2) = 0.95; % Place it near the top (e.g., 95% up)
lgd.Position = new_pos; % Set the new position


% -------------------------------------------------------------------------
% --- Panel 3 (Bottom-Left): QF3 ------------------------------------------
% -------------------------------------------------------------------------
fprintf('Generating Panel 3: QF3\n');
% --- Adjust subplot position ---
ax3 = axes('Position', [0.1, 0.07, 0.38, 0.38]);
hold(ax3, 'on');

% Load Processed Data
if ~exist('processed_timelines_QF3.mat', 'file')
    error('processed_timelines_QF3.mat not found. Please run run_all_binary_assignments.m first.');
end
load('processed_timelines_QF3.mat');

% --- Data Aggregation (QF3) ---
all_phases = {preFlightTimelines, duringFlightTimelines, postFlightTimelines};
all_phase_colors = {preFlightColor, duringFlightColor, postFlightColor};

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

total_daily_counts = all_daily_counts{1} + all_daily_counts{2} + all_daily_counts{3};
max_sleep_count = max(total_daily_counts(:));
if max_sleep_count == 0, max_sleep_count = 1; end

% --- Reduce vertical gap further ---
vertical_gap = max_sleep_count * 0.4; % Was 0.6
time_hours = (0:MINUTES_PER_DAY-1) / 60;
y_tick_positions = [];
y_tick_labels = {};
scale = max_sleep_count + vertical_gap;

% --- Plotting Logic (QF3) ---
% Home Time Zone (Sydney, UTC+10): 10:00 UTC to 22:00 UTC.
if max_days >= 6
    y_top_home = (max_days - 1) * scale + max_sleep_count;
    y_bottom_home = (max_days - 6) * scale;
    y_patch_coords_home = [y_bottom_home, y_bottom_home, y_top_home, y_top_home];
    patch(ax3, [10, 22, 22, 10], y_patch_coords_home, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Destination Time Zone (New York, EDT, UTC-4): 00:00 UTC to 12:00 UTC.
if max_days >= 8
    y_top_dest = (max_days - 8) * scale + max_sleep_count;
    y_bottom_dest = 0; % From day 8 to the bottom
    y_patch_coords_dest = [y_bottom_dest, y_bottom_dest, y_top_dest, y_top_dest];
    patch(ax3, [0, 12, 12, 0], y_patch_coords_dest, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Flight hours
y_bottom_day7 = (max_days - 7) * scale;
y_top_day7 = y_bottom_day7 + max_sleep_count;

% 1. First Flight Segment: 10:10 to 13:10 SYD (UTC+10) -> 0.1667 to 3.1667 UTC
x_start1 = 10/60;
x_end1 = 3 + 10/60;
patch(ax3, [x_start1, x_end1, x_end1, x_start1], [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
    'w', 'FaceAlpha', 0, 'EdgeColor', flightColor, 'LineStyle', flightStyle, 'LineWidth', flightLineWidth);

% 2. Second Flight Segment: 17:25 SYD to 09:25 SYD (next day)
% 7.4167 UTC to 23.4167 UTC (all on Day 7 UTC)
x_start2 = 7 + 25/60;
x_end2 = 23 + 25/60;
patch(ax3, [x_start2, x_end2, x_end2, x_start2], [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
    'w', 'FaceAlpha', 0, 'EdgeColor', flightColor, 'LineStyle', flightStyle, 'LineWidth', flightLineWidth);

% Plot the sleep data
x_coords = [time_hours, fliplr(time_hours)];
for d = 1:max_days
    y_baseline_row = (max_days - d) * (max_sleep_count + vertical_gap);
    y_baseline_stack = zeros(1, MINUTES_PER_DAY);
    for phase = 1:length(all_phases)
        phase_data = all_daily_counts{phase}(d, :);
        y_coords = y_baseline_row + [y_baseline_stack, fliplr(y_baseline_stack + phase_data)];
        patch(ax3, x_coords, y_coords, all_phase_colors{phase}, 'EdgeColor', 'none');
        y_baseline_stack = y_baseline_stack + phase_data;
    end
    y_tick_positions(end+1) = y_baseline_row;
    y_tick_labels{end+1} = sprintf('%d', d);
end

% --- Finalize Axes (QF3) ---
% --- NEW: Add panel label ---
text(ax3, -0.1, 1.15, 'c', 'Units', 'normalized', 'FontSize', 14, 'FontWeight', 'bold');

xlabel(ax3, 'New York Local Time, h');
ylabel(ax3, 'Study Day');
xlim(ax3, [0 24]);

[sorted_y_ticks, sort_idx] = sort(y_tick_positions);
sorted_y_labels = y_tick_labels(sort_idx);

ylim(ax3, [min(y_tick_positions) - vertical_gap, max(y_tick_positions) + max_sleep_count + vertical_gap]);
set(ax3, 'YTick', sorted_y_ticks + max_sleep_count/2);
set(ax3, 'YTickLabel', sorted_y_labels);
set(ax3, 'YColor', 'k');
ax3.TickDir = 'out';
ax3.Layer = 'top';
% --- Reduce font size ---
ax3.FontSize = 10; % Was 12
ax3.XGrid = 'on';
ax3.GridLineStyle = ':';
ax3.GridAlpha = 0.5;
ax3.XTick = 0:2:24;

% Set tick labels for bottom axis (New York EDT, UTC-4)
ny_labels = mod(ax3.XTick - 4, 24);
set(ax3, 'XTickLabel', ny_labels);

bottom_lines = sorted_y_ticks;
top_lines = sorted_y_ticks + max_sleep_count;
all_grid_lines = unique([bottom_lines, top_lines]);
yline(ax3, all_grid_lines, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5, 'Alpha', 0.7);
ax3.XColor = [0 0 0];
ax3.YColor = [0 0 0]; 
ax3.ZColor = [0 0 0]; 

% Top x-axis setup (Sydney/UTC+10)
ax3_top = axes('Position', get(ax3, 'Position'), ...
           'XAxisLocation', 'top', 'YAxisLocation', 'right',...
           'Color', 'none', 'YTick', []);
ax3_top.XLim = ax3.XLim;
ax3_top.XTick = ax3.XTick;
top_labels = mod(ax3_top.XTick + 10, 24);
ax3_top.XTickLabel = top_labels;
xlabel(ax3_top, 'Sydney Local Time, h');
% --- Reduce font size ---
ax3_top.FontSize = 10; % Was 12

% -------------------------------------------------------------------------
% --- Panel 4 (Bottom-Right): QF11 ----------------------------------------
% -------------------------------------------------------------------------
fprintf('Generating Panel 4: QF11\n');
% --- Adjust subplot position ---
ax4 = axes('Position', [0.55, 0.07, 0.38, 0.38]);
hold(ax4, 'on');

% Load Processed Data
if ~exist('processed_timelines_QF11.mat', 'file')
    error('processed_timelines_QF11.mat not found. Please run run_all_binary_assignments.m first.');
end
load('processed_timelines_QF11.mat');

% --- Data Aggregation (QF11) ---
all_phases = {preFlightTimelines, duringFlightTimelines, postFlightTimelines};
all_phase_colors = {preFlightColor, duringFlightColor, postFlightColor};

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

total_daily_counts = all_daily_counts{1} + all_daily_counts{2} + all_daily_counts{3};
max_sleep_count = max(total_daily_counts(:));
if max_sleep_count == 0, max_sleep_count = 1; end

% --- Reduce vertical gap further ---
vertical_gap = max_sleep_count * 0.4; % Was 0.6
time_hours = (0:MINUTES_PER_DAY-1) / 60;
y_tick_positions = [];
y_tick_labels = {};
scale = max_sleep_count + vertical_gap;

% --- Plotting Logic (QF11) ---
y_bottom_day7 = (max_days - 7) * scale;
y_top_day7 = y_bottom_day7 + max_sleep_count;

% Home Time Zone (Sydney, UTC+10) Shading: 10:00 UTC to 22:00 UTC
if max_days >= 6
    y_top_home = (max_days - 1) * scale + max_sleep_count;
    y_bottom_home = (max_days - 6) * scale;
    y_patch_coords_home = [y_bottom_home, y_bottom_home, y_top_home, y_top_home];
    patch(ax4, [10, 22, 22, 10], y_patch_coords_home, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Destination Time Zone (Los Angeles, UTC-8) Shading: 04:00 UTC to 16:00 UTC
if max_days >= 8 % Apply shading from Day 8 onwards
    y_top_dest = (max_days - 8) * scale + max_sleep_count;
    y_bottom_dest = 0; % Apply from Day 8 to the last day
    y_patch_coords_dest = [y_bottom_dest, y_bottom_dest, y_top_dest, y_top_dest];
    patch(ax4, [4, 16, 16, 4], y_patch_coords_dest, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Flight from 18:45 Day 7 SYD to 08:30 Day 8 SYD
% Convert to UTC: Dep: 8.75h UTC | Arr: 22.5h UTC (relative to Day 7 start)
patch(ax4, [8.75, 22.5, 22.5, 8.75], [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
    'w', 'FaceAlpha', 0, 'EdgeColor', flightColor, 'LineStyle', flightStyle, 'LineWidth', flightLineWidth);

% Plot the sleep data
x_coords = [time_hours, fliplr(time_hours)];
for d = 1:max_days
    y_baseline_row = (max_days - d) * (max_sleep_count + vertical_gap);
    y_baseline_stack = zeros(1, MINUTES_PER_DAY);
    for phase = 1:length(all_phases)
        phase_data = all_daily_counts{phase}(d, :);
        y_coords = y_baseline_row + [y_baseline_stack, fliplr(y_baseline_stack + phase_data)];
        patch(ax4, x_coords, y_coords, all_phase_colors{phase}, 'EdgeColor', 'none');
        y_baseline_stack = y_baseline_stack + phase_data;
    end
    y_tick_positions(end+1) = y_baseline_row;
    y_tick_labels{end+1} = sprintf('%d', d);
end

% --- Finalize Axes (QF11) ---
% --- NEW: Add panel label ---
text(ax4, -0.1, 1.15, 'd', 'Units', 'normalized', 'FontSize', 14, 'FontWeight', 'bold');

xlabel(ax4, 'Los Angeles Local Time, h');
ylabel(ax4, 'Study Day');
xlim(ax4, [0 24]);

[sorted_y_ticks, sort_idx] = sort(y_tick_positions);
sorted_y_labels = y_tick_labels(sort_idx);

ylim(ax4, [min(y_tick_positions) - vertical_gap, max(y_tick_positions) + max_sleep_count + vertical_gap]);
set(ax4, 'YTick', sorted_y_ticks + max_sleep_count/2);
set(ax4, 'YTickLabel', sorted_y_labels);
set(ax4, 'YColor', 'k');
ax4.TickDir = 'out';
ax4.Layer = 'top';
% --- Reduce font size ---
ax4.FontSize = 10; % Was 12
ax4.XGrid = 'on';
ax4.GridLineStyle = ':';
ax4.GridAlpha = 0.5;
ax4.XTick = 0:2:24;
bottom_lines = sorted_y_ticks;
top_lines = sorted_y_ticks + max_sleep_count;
all_grid_lines = unique([bottom_lines, top_lines]);
yline(ax4, all_grid_lines, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5, 'Alpha', 0.7);

% LA Time is UTC-8
la_labels = mod(ax4.XTick - 8, 24);
set(ax4, 'XTickLabel', la_labels); 
ax4.XColor = [0 0 0];
ax4.YColor = [0 0 0]; 
ax4.ZColor = [0 0 0]; 

% Top x-axis setup (Sydney/UTC+10)
ax4_top = axes('Position', get(ax4, 'Position'), ...
           'XAxisLocation', 'top', 'YAxisLocation', 'right',...
           'Color', 'none', 'YTick', []);
ax4_top.XLim = ax4.XLim;

% --- FIX THE TYPO ---
ax4_top.XTick = ax4.XTick; % Was axCheck
top_labels = mod(ax4_top.XTick + 10, 24); 
ax4_top.XTickLabel = top_labels;
xlabel(ax4_top, 'Sydney Local Time, h');
% --- Reduce font size ---
ax4_top.FontSize = 10; % Was 12

fprintf('All panels generated. Combined plot is complete.\n');