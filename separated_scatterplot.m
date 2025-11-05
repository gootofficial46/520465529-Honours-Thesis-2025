% Clean up the MATLAB environment
clear; 
clc; 
close all;

% --- User-defined parameters ---
flightIDs = [1, 63, 3, 11]; 
baseFolderName = 'QF';
baseFileName = 'sleep_analysis_summary_per_day_QF';

% Column headers from your Excel file
lsb_mean_col = 'LSB_Mean';
lsb_std_col = 'LSB_Std';
midpoint_mean_col = 'Midpoint_Mean_Local';
midpoint_std_col = 'Midpoint_Std_h';

% --- Customizable Plot Colors ---
pre_flight_color = [0.8500, 0.3250, 0.0980]; % Default Orange 
during_flight_color = [0, 0.4470, 0.7410];       % Default Blue
post_flight_color = [0.4660, 0.6740, 0.1880];      % Default Green
line_connector_color = [0.5 0.5 0.5];        % Gray for the connecting line

% --- Data Loading and Pre-processing ---
fprintf('Reading data from Excel files...\n');

all_flights_data = struct();

for i = 1:length(flightIDs)
    flightNum = flightIDs(i);
    folderName = [baseFolderName, num2str(flightNum)];
    fileName = [baseFileName, num2str(flightNum), '.xlsx'];
    filePath = fullfile(folderName, fileName);
    
    flightName = ['QF', num2str(flightNum)];
    
    if isfile(filePath)
        try
            T = readtable(filePath);
            
            % --- NEW CODE: Clean all column headers ---
            % This removes any accidental leading/trailing spaces
            % from the column names in your Excel file.
            T.Properties.VariableNames = strtrim(T.Properties.VariableNames);
            % -------------------------------------------
            
            % Load only the required data columns
            all_flights_data.(flightName).LSB_Mean = T.(lsb_mean_col);
            all_flights_data.(flightName).LSB_Std = T.(lsb_std_col);
            all_flights_data.(flightName).Midpoint_Mean = parse_time_column(T.(midpoint_mean_col));
            all_flights_data.(flightName).Midpoint_Std = T.(midpoint_std_col);
            
            fprintf('-> Successfully loaded data for %s.\n', flightName);
        catch ME
            warning('Could not read data for %s. Error: %s', flightName, ME.message);
            fields = {'LSB_Mean','LSB_Std','Midpoint_Mean','Midpoint_Std'};
            for f_idx = 1:length(fields)
                all_flights_data.(flightName).(fields{f_idx}) = nan(16,1);
            end
        end
    else
        warning('File not found: %s', filePath);
        fields = {'LSB_Mean','LSB_Std','Midpoint_Mean','Midpoint_Std'};
        for f_idx = 1:length(fields)
            all_flights_data.(flightName).(fields{f_idx}) = nan(16,1);
        end
    end
end
fprintf('Data loading complete. Generating plots...\n\n');


% --- Data Segmentation and Plotting Loop ---

% Define data indices and x-axis for plotting
pre_flight_indices = 1:5;
during_flight_index = 6;
post_flight_indices = 7:16;

x_pre = -5:-1;
x_during = 0;
x_post = 1:10;
x_all = [x_pre, x_during, x_post]; % Combined x-axis for a continuous line

% Helper function for time-of-day plotting
convert_time_for_plot = @(t) t + (t < 12) * 24;

% Create one single figure and store its handle
fig_handle = figure('Name', 'All Flight Data', 'WindowState', 'maximized');

% Use 'normal' spacing to add space between plots
t = tiledlayout(4, 2, 'TileSpacing', 'normal', 'Padding', 'compact');

% --- MODIFICATION: Define sparse x-ticks to use ---
x_tick_values = [-5, -3, -1, 0, 2, 4, 6, 8, 10];
% -------------------------------------------------

% Loop through each flight and generate its two plots
for i = 1:length(flightIDs)
    flightName = ['QF', num2str(flightIDs(i))];
    
    % --- Plot 1: Longest Sleep Bout (LSB) ---
    nexttile;
    hold on;
    
    % Extract LSB data for all phases
    lsb_mean_pre = all_flights_data.(flightName).LSB_Mean(pre_flight_indices);
    lsb_std_pre = all_flights_data.(flightName).LSB_Std(pre_flight_indices);
    lsb_mean_during = all_flights_data.(flightName).LSB_Mean(during_flight_index);
    lsb_std_during = all_flights_data.(flightName).LSB_Std(during_flight_index);
    lsb_mean_post = all_flights_data.(flightName).LSB_Mean(post_flight_indices);
    lsb_std_post = all_flights_data.(flightName).LSB_Std(post_flight_indices);
    
    % --- CONVERT MINUTES TO HOURS ---
    lsb_mean_pre = lsb_mean_pre / 60;
    lsb_std_pre = lsb_std_pre / 60;
    lsb_mean_during = lsb_mean_during / 60;
    lsb_std_during = lsb_std_during / 60;
    lsb_mean_post = lsb_mean_post / 60;
    lsb_std_post = lsb_std_post / 60;
    % ---------------------------------
    
    % Combine all data for continuous plotting
    lsb_mean_all = [lsb_mean_pre; lsb_mean_during; lsb_mean_post];
    
    % Plot the continuous connecting line
    plot(x_all, lsb_mean_all, '-', 'Color', line_connector_color, 'LineWidth', 1);

    % Overlay error bars for each segment with specific colors (no connecting line)
    h1 = errorbar(x_pre, lsb_mean_pre, lsb_std_pre, 'o', 'Color', pre_flight_color, ...
        'LineWidth', 1.5, 'MarkerFaceColor', pre_flight_color, 'CapSize', 8);
    h2 = errorbar(x_during, lsb_mean_during, lsb_std_during, 's', 'Color', during_flight_color, ...
        'LineWidth', 1.5, 'MarkerFaceColor', during_flight_color, 'CapSize', 10, 'MarkerSize', 8);
    h3 = errorbar(x_post, lsb_mean_post, lsb_std_post, 'o', 'Color', post_flight_color, ...
        'LineWidth', 1.5, 'MarkerFaceColor', post_flight_color, 'CapSize', 8);
    
    % Formatting
    ylabel('Sleep Duration (hours)', 'FontSize', 10); 
    grid on;
    ax = gca;
    ax.FontSize = 10; 
    
    % --- MODIFICATION: Use sparse ticks ---
    ax.XAxis.TickValues = x_tick_values;
    % ------------------------------------
    
    % Explicitly rotate x-axis labels vertically
    xtickangle(ax, 90);
    
    % Only add legend to the first panel
    if i == 1
        lgd = legend([h1, h2, h3], 'Pre-Flight', 'During-Flight', 'Post-Flight', 'Location', 'best');
        lgd.FontSize = 10;
    end
    
    % Hide X-axis labels for all but the bottom row to save space
    if i < length(flightIDs)
        ax.XTickLabel = [];
    else
        xlabel('Day Relative to Flight (0 = Flight Day)', 'FontSize', 10);
    end
    
    hold off;
    
    % --- Plot 2: Sleep Midpoint ---
    nexttile;
    hold on;

    % Extract Midpoint data
    mid_mean_pre = all_flights_data.(flightName).Midpoint_Mean(pre_flight_indices);
    mid_std_pre = all_flights_data.(flightName).Midpoint_Std(pre_flight_indices);
    mid_mean_during = all_flights_data.(flightName).Midpoint_Mean(during_flight_index);
    mid_std_during = all_flights_data.(flightName).Midpoint_Std(during_flight_index);
    mid_mean_post = all_flights_data.(flightName).Midpoint_Mean(post_flight_indices);
    mid_std_post = all_flights_data.(flightName).Midpoint_Std(post_flight_indices);

    % Convert time for wrap-around plotting and combine
    mid_mean_pre_plot = convert_time_for_plot(mid_mean_pre);
    mid_mean_during_plot = convert_time_for_plot(mid_mean_during);
    mid_mean_post_plot = convert_time_for_plot(mid_mean_post);
    mid_mean_all_plot = [mid_mean_pre_plot; mid_mean_during_plot; mid_mean_post_plot];
    mid_std_all = [mid_std_pre; mid_std_during; mid_std_post];

    % Plot the continuous connecting line
    plot(x_all, mid_mean_all_plot, '-', 'Color', line_connector_color, 'LineWidth', 1);

    % Overlay error bars for each segment
    h1 = errorbar(x_pre, mid_mean_pre_plot, mid_std_pre, 'o', 'Color', pre_flight_color, ...
        'LineWidth', 1.5, 'MarkerFaceColor', pre_flight_color, 'CapSize', 8);
    h2 = errorbar(x_during, mid_mean_during_plot, mid_std_during, 's', 'Color', during_flight_color, ...
        'LineWidth', 1.5, 'MarkerFaceColor', during_flight_color, 'CapSize', 10, 'MarkerSize', 8);
    h3 = errorbar(x_post, mid_mean_post_plot, mid_std_post, 'o', 'Color', post_flight_color, ...
        'LineWidth', 1.5, 'MarkerFaceColor', post_flight_color, 'CapSize', 8);
    
    % --- DYNAMIC Y-AXIS ---
    % Calculate y-limits to include all data points and error bars
    min_val = min(mid_mean_all_plot - mid_std_all, [], 'omitnan');
    max_val = max(mid_mean_all_plot + mid_std_all, [], 'omitnan');
    
    if ~isempty(min_val) && ~isempty(max_val)
        ylim([floor(min_val - 1), ceil(max_val + 1)]);
    end
    
    ax = gca;
    ax.FontSize = 10;
    
    % Generate dynamic y-ticks and labels for the visible range
    y_lims = ylim;
    
    % Step by 2 to prevent label overlap
    y_ticks_dynamic = floor(y_lims(1)):2:ceil(y_lims(2));
    
    y_labels_dynamic = cell(size(y_ticks_dynamic));
    for k = 1:length(y_ticks_dynamic)
        t = y_ticks_dynamic(k);
        hour_24 = mod(t, 24);
        hour_12 = mod(hour_24 - 1, 12) + 1;
        if hour_24 >= 12 && hour_24 < 24
            period = ' PM';
        else
            period = ' AM';
        end
        y_labels_dynamic{k} = [num2str(hour_12), period];
    end
    set(ax, 'YTick', y_ticks_dynamic, 'YTickLabel', y_labels_dynamic, 'YDir', 'reverse');
    
    % Formatting
    ylabel('Local Time of Day (hours)', 'FontSize', 10);
    grid on;
    
    % --- MODIFICATION: Use sparse ticks ---
    ax.XAxis.TickValues = x_tick_values;
    % ------------------------------------

    % Explicitly rotate x-axis labels vertically
    xtickangle(ax, 90);
    
    % Hide X-axis labels for all but the bottom row to save space
    if i < length(flightIDs)
        ax.XTickLabel = [];
    else
         xlabel('Day Relative to Flight (0 = Flight Day)', 'FontSize', 10);
    end
    
    hold off;
end

fprintf('All plots generated.\n');

% --- Save the figure as a full A4 page ---
fprintf('Saving A4 figure...\n');

% Set paper properties for A4 portrait
set(fig_handle, 'PaperUnits', 'inches');
set(fig_handle, 'PaperOrientation', 'portrait');
paper_width = 8.27;
paper_height = 11.69;
set(fig_handle, 'PaperSize', [paper_width, paper_height]); % A4 size

% --- MODIFICATION: Adjust margins to give more space at the bottom ---
left_right_margin = 0.20;
top_margin = 0.15; % Reduced top margin
bottom_margin = 0.30; % Increased bottom margin for x-labels

print_width = paper_width - 2 * left_right_margin;
print_height = paper_height - top_margin - bottom_margin;
set(fig_handle, 'PaperPosition', [left_right_margin, bottom_margin, print_width, print_height]);
% -------------------------------------------------------------------

% Save as a 300 DPI PNG file
% --- MODIFICATION: New filename ---
print(fig_handle, 'All_Flight_Panels_A4_v3', '-dpng', '-r300');
fprintf('Figure saved as All_Flight_Panels_A4_v3.png\n');
% ---------------------------------


% --- Helper Function ---
function numeric_hours = parse_time_column(data_column)
% This function converts various time formats into a single numeric format (hours).
    if isnumeric(data_column)
        numeric_hours = data_column;
        return;
    elseif isduration(data_column)
        numeric_hours = hours(data_column);
        numeric_hours(isnat(data_column)) = NaN;
        return;
    elseif iscell(data_column)
        numeric_hours = nan(size(data_column)); 
        for k = 1:length(data_column)
            cell_content = data_column{k};
            if ischar(cell_content) && contains(cell_content, ':')
                try
                    parts = strsplit(cell_content, ':');
                    H = str2double(parts{1});
                    M = str2double(parts{2});
                    if ~isnan(H) && ~isnan(M)
                        numeric_hours(k) = H + M/60;
                    end
                catch
                end
            elseif isnumeric(cell_content)
                numeric_hours(k) = cell_content;
            end
        end
        return;
    else
        warning('Unrecognized time data format. Returning NaN.');
        numeric_hours = nan(size(data_column));
    end
end