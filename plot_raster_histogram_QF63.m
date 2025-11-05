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

% Background shading for night hours (for Home and Destination zones)
shadingColor = [0.7, 0.8, 0.95];
shadingAlpha = 0.6;
scale = max_sleep_count + vertical_gap;

% Define Y-coordinates for Day 6 through Day 9
y_bottom_day6 = (max_days - 6) * scale;
y_top_day6 = y_bottom_day6 + max_sleep_count;

y_bottom_day7 = (max_days - 7) * scale;
y_top_day7 = y_bottom_day7 + max_sleep_count;

y_bottom_day8 = (max_days - 8) * scale;
y_top_day8 = y_bottom_day8 + max_sleep_count;

% Define Y-coordinates for Day 9
y_bottom_day9 = (max_days - 9) * scale;
y_top_day9 = y_bottom_day9 + max_sleep_count;


% Home Time Zone (Days 1-6) - Timing: 10 to 22 UTC
if max_days >= 6
    y_top_home = (max_days - 1) * scale + max_sleep_count;
    y_bottom_home = (max_days - 6) * scale;
    y_patch_coords_home = [y_bottom_home, y_bottom_home, y_top_home, y_top_home];
    patch(ax, [10, 22, 22, 10], y_patch_coords_home, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Destination Time Zone (UTC+2 / Johannesburg) Shading (18:00 to 06:00 LMT)
% Evening: 18:00 LMT to 22:00 LMT (20:00 to 24:00 JST) from Day 8 to end
if max_days >= 8
    y_top_dest_evening = (max_days - 8) * scale + max_sleep_count;
    y_bottom_dest_evening = 0; % Bottom of the last day
    y_patch_coords_dest_evening = [y_bottom_dest_evening, y_bottom_dest_evening, y_top_dest_evening, y_top_dest_evening];
    patch(ax, [18, 22, 22, 18], y_patch_coords_dest_evening, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Morning: 22:00 LMT to 06:00 LMT (0:00 to 8:00 JST) from Day 9 to end
if max_days >= 9
    % 1. Patch from 22:00 to 24:00 LMT (Day N-1)
    y_top_dest_morning_pre = (max_days - 9) * scale + max_sleep_count;
    y_bottom_dest_morning_pre = 0; % Bottom of the last day
    y_patch_coords_dest_morning_pre = [y_bottom_dest_morning_pre, y_bottom_dest_morning_pre, y_top_dest_morning_pre, y_top_dest_morning_pre];
    patch(ax, [22, 24, 24, 22], y_patch_coords_dest_morning_pre, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
    
    % 2. Patch from 0:00 to 6:00 LMT (Day N)
    y_top_dest_morning_post = (max_days - 9) * scale + max_sleep_count;
    y_bottom_dest_morning_post = 0; % Bottom of the last day
    y_patch_coords_dest_morning_post = [y_bottom_dest_morning_post, y_bottom_dest_morning_post, y_top_dest_morning_post, y_top_dest_morning_post];
    patch(ax, [0, 6, 6, 0], y_patch_coords_dest_morning_post, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% 1. Day 7 Shading: 20:00 to 24:00 JST -> 18:00 LMT to 22:00 LMT
if max_days >= 7
    % X-coordinates: [18, 22, 22, 18] LMT
    patch(ax, [18, 22, 22, 18], ...
        [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
        shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% 2. Day 8 Shading: 0:00 to 8:00 JST -> (22:00-24:00 LMT on Day 7) and (0:00-06:00 LMT on Day 8)
% 2a. Part on Day 7 (22:00 to 24:00 LMT) - Covers the 0:00 JST to 2:00 JST on Day 7 row.
if max_days >= 7
    % X-coordinates: [22, 24, 24, 22] LMT
    patch(ax, [22, 24, 24, 22], ...
        [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
        shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% 2b. Part on Day 8 (0:00 to 6:00 LMT) - Covers 2:00 JST to 8:00 JST on Day 8 row.
if max_days >= 8
    % X-coordinates: [0, 6, 6, 0] LMT
    patch(ax, [0, 6, 6, 0], ...
        [y_bottom_day8, y_bottom_day8, y_top_day8, y_top_day8], ...
        shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% 2c. Part on Day 8 (22:00 to 24:00 LMT) - Covers 0:00 JST to 2:00 JST on Day 8 row.
if max_days >= 8
    % X-coordinates: [22, 24, 24, 22] LMT
    patch(ax, [22, 24, 24, 22], ...
        [y_bottom_day8, y_bottom_day8, y_top_day8, y_top_day8], ...
        shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Gap 7-8 Shading: 18:00 LMT to 24:00 LMT (Matching Day 7 blue blocks)
if max_days >= 8
    % Y range is from top of Day 8 histogram to bottom of Day 7 histogram
    y_gap_coords_7_8 = [y_top_day8, y_top_day8, y_bottom_day7, y_bottom_day7];
    patch(ax, [18, 24, 24, 18], y_gap_coords_7_8, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Gap 8-9 Shading: 0:00 LMT to 6:00 LMT AND 18:00 LMT to 24:00 LMT 
if max_days >= 9
    % Y range is from top of Day 9 histogram to bottom of Day 8 histogram
    y_gap_coords_8_9 = [y_top_day9, y_top_day9, y_bottom_day8, y_bottom_day8];
    
    % a) 0:00 LMT to 6:00 LMT
    patch(ax, [0, 6, 6, 0], y_gap_coords_8_9, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
    
    % b) 18:00 LMT to 22:00 LMT 
    patch(ax, [18, 22, 22, 18], y_gap_coords_8_9, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
    
    % c) 22:00 LMT to 24:00 LMT (0:00 JST to 2:00 JST) 
    patch(ax, [22, 24, 24, 22], y_gap_coords_8_9, shadingColor, 'FaceAlpha', shadingAlpha, 'EdgeColor', 'none');
end

% Code for 'flight hours' rectangles
flightColor = 'r';
flightStyle = '--';
flightLineWidth = 1.5;

% Flight from 23:30 Day 6 to 16:30 Day 7 LMT
% 1a. Part on Day 6: 23:30 (23.5) to 24:00 (24)
patch(ax, [23.5, 24, 24, 23.5], ...
    [y_bottom_day6, y_bottom_day6, y_top_day6, y_top_day6], ...
    'w', 'FaceAlpha', 0, ... % 'w' with FaceAlpha 0 makes it transparent
    'EdgeColor', flightColor, ...
    'LineStyle', flightStyle, ...
    'LineWidth', flightLineWidth);

% 1b. Part on Day 7: 0:00 (0) to 16:30 (16.5)
patch(ax, [0, 16.5, 16.5, 0], ...
    [y_bottom_day7, y_bottom_day7, y_top_day7, y_top_day7], ...
    'w', 'FaceAlpha', 0, ... % 'w' with FaceAlpha 0 makes it transparent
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
% Main axes setup (Johannesburg Local Time, JST/UTC+2)
xlabel(ax, 'Johannesburg Local Time, h');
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

% Calculate and set JST XTickLabels for the bottom axis (ax)
% JST is UTC+2
jst_labels = mod(ax.XTick + 2, 24);
set(ax, 'XTickLabel', jst_labels); 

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