clear; 
clc; 
close all;

% User-defined parameters
flightIDs = [1, 3, 11, 63]; 
baseFolderName = 'QF';
baseFileName = 'sleep_analysis_summary_per_day_QF';

% Column headers from your Excel file
tst_mean_col = 'TST_Mean';
tst_std_col = 'TST_Std';
lsb_mean_col = 'LSB_Mean';
lsb_std_col = 'LSB_Std';
onset_mean_col = 'Onset_Mean_Local';
onset_std_col = 'Onset_Std_h';
midpoint_mean_col = 'Midpoint_Mean_Local';
midpoint_std_col = 'Midpoint_Std_h';

colors = lines(length(flightIDs)); 
legendEntries = cell(1, length(flightIDs));
all_flights_data = struct();

% Data Loading and Pre-processing
fprintf('Reading data from Excel files...\n');

for i = 1:length(flightIDs)
    flightNum = flightIDs(i);
    folderName = [baseFolderName, num2str(flightNum)];
    fileName = [baseFileName, num2str(flightNum), '.xlsx'];
    filePath = fullfile(folderName, fileName);
    
    flightName = ['QF', num2str(flightNum)];
    legendEntries{i} = flightName;
    
    if isfile(filePath)
        try
            T = readtable(filePath);
            
            all_flights_data.(flightName).TST_Mean = T.(tst_mean_col);
            all_flights_data.(flightName).TST_Std = T.(tst_std_col);
            all_flights_data.(flightName).LSB_Mean = T.(lsb_mean_col);
            all_flights_data.(flightName).LSB_Std = T.(lsb_std_col);
            
            all_flights_data.(flightName).Onset_Mean = parse_time_column(T.(onset_mean_col));
            all_flights_data.(flightName).Midpoint_Mean = parse_time_column(T.(midpoint_mean_col));
            
            all_flights_data.(flightName).Onset_Std = T.(onset_std_col);
            all_flights_data.(flightName).Midpoint_Std = T.(midpoint_std_col);
            
            fprintf('-> Successfully loaded data for %s.\n', flightName);
        catch ME
            warning('Could not read all data for %s. Error: %s', flightName, ME.message);
            fields = {'TST_Mean','TST_Std','LSB_Mean','LSB_Std','Onset_Mean','Midpoint_Mean','Onset_Std','Midpoint_Std'};
            for f_idx = 1:length(fields)
                all_flights_data.(flightName).(fields{f_idx}) = nan(16,1);
            end
        end
    else
        warning('File not found: %s', filePath);
        fields = {'TST_Mean','TST_Std','LSB_Mean','LSB_Std','Onset_Mean','Midpoint_Mean','Onset_Std','Midpoint_Std'};
        for f_idx = 1:length(fields)
            all_flights_data.(flightName).(fields{f_idx}) = nan(16,1);
        end
    end
end
fprintf('Data loading complete.\n\n');


% Data Segmentation and Plotting
pre_flight_days_xaxis = 1:5;   
pre_flight_indices = 1:5;      
post_flight_days_xaxis = 1:10; 
post_flight_indices = 7:16;    

% FIGURE 1: TST and LSB Plots
figure(1);
set(gcf, 'Name', 'Sleep Duration Metrics', 'Position', [100, 100, 1200, 800]);

% Panel 1: TST Pre-flight
subplot(2, 2, 1);
hold on;
for i = 1:length(flightIDs)
    flightName = legendEntries{i};
    errorbar(pre_flight_days_xaxis, all_flights_data.(flightName).TST_Mean(pre_flight_indices), ...
        all_flights_data.(flightName).TST_Std(pre_flight_indices), '-o', 'Color', colors(i,:), ...
        'LineWidth', 1.5, 'MarkerFaceColor', colors(i,:), 'CapSize', 8);
end
hold off;
title('Pre-flight Total Sleep Time (TST)');
xlabel('Pre-flight Day'); ylabel('Time (minutes)');
xticks(pre_flight_days_xaxis); legend(legendEntries, 'Location', 'best'); grid on;

% Panel 2: TST Post-flight
subplot(2, 2, 2);
hold on;
for i = 1:length(flightIDs)
    flightName = legendEntries{i};
    errorbar(post_flight_days_xaxis, all_flights_data.(flightName).TST_Mean(post_flight_indices), ...
        all_flights_data.(flightName).TST_Std(post_flight_indices), '-o', 'Color', colors(i,:), ...
        'LineWidth', 1.5, 'MarkerFaceColor', colors(i,:), 'CapSize', 8);
end
hold off;
title('Post-flight Total Sleep Time (TST)');
xlabel('Post-flight Day'); ylabel('Time (minutes)');
xticks(post_flight_days_xaxis); legend(legendEntries, 'Location', 'best'); grid on;

% Panel 3: LSB Pre-flight
subplot(2, 2, 3);
hold on;
for i = 1:length(flightIDs)
    flightName = legendEntries{i};
    errorbar(pre_flight_days_xaxis, all_flights_data.(flightName).LSB_Mean(pre_flight_indices), ...
        all_flights_data.(flightName).LSB_Std(pre_flight_indices), '-o', 'Color', colors(i,:), ...
        'LineWidth', 1.5, 'MarkerFaceColor', colors(i,:), 'CapSize', 8);
end
hold off;
title('Pre-flight Longest Sleep Bout (LSB)');
xlabel('Pre-flight Day'); ylabel('Time (minutes)');
xticks(pre_flight_days_xaxis); legend(legendEntries, 'Location', 'best'); grid on;

% Panel 4: LSB Post-flight
subplot(2, 2, 4);
hold on;
for i = 1:length(flightIDs)
    flightName = legendEntries{i};
    errorbar(post_flight_days_xaxis, all_flights_data.(flightName).LSB_Mean(post_flight_indices), ...
        all_flights_data.(flightName).LSB_Std(post_flight_indices), '-o', 'Color', colors(i,:), ...
        'LineWidth', 1.5, 'MarkerFaceColor', colors(i,:), 'CapSize', 8);
end
hold off;
title('Post-flight Longest Sleep Bout (LSB)');
xlabel('Post-flight Day'); ylabel('Time (minutes)');
xticks(post_flight_days_xaxis); legend(legendEntries, 'Location', 'best'); grid on;

sgtitle('Sleep Duration and Consolidation Metrics'); 


% FIGURE 2: Sleep/Wake Timing Plots
figure(2);
set(gcf, 'Name', 'Sleep Timing Metrics', 'Position', [150, 150, 1200, 600]);

% Helper function to handle time wrapping around midnight for plotting
convert_time_for_plot = @(t) t + (t < 12) * 24;

% Panel 1: Pre-flight Timing
subplot(1, 2, 1);
hold on;
h_flights = gobjects(length(flightIDs), 1); 
for i = 1:length(flightIDs)
    flightName = legendEntries{i};
    
    % Convert time for wrap-around plotting
    onset_mean = convert_time_for_plot(all_flights_data.(flightName).Onset_Mean(pre_flight_indices));
    mid_mean   = convert_time_for_plot(all_flights_data.(flightName).Midpoint_Mean(pre_flight_indices));
    
    onset_std = all_flights_data.(flightName).Onset_Std(pre_flight_indices);
    mid_std   = all_flights_data.(flightName).Midpoint_Std(pre_flight_indices);
    
    errorbar(pre_flight_days_xaxis, onset_mean, onset_std, 'v:', 'Color', colors(i,:), 'LineWidth', 1.5, 'CapSize', 6, 'MarkerFaceColor', colors(i,:));
    h_flights(i) = errorbar(pre_flight_days_xaxis, mid_mean, mid_std, 'o-', 'Color', colors(i,:), 'LineWidth', 1.5, 'CapSize', 6, 'MarkerFaceColor', colors(i,:));
end

% Custom Y-axis for Time (7 PM to 6 AM)
y_ticks = 19:1:30; 
y_labels = {'7 PM','8 PM','9 PM','10 PM','11 PM','12 AM','1 AM','2 AM','3 AM','4 AM','5 AM','6 AM'};
set(gca, 'YTick', y_ticks, 'YTickLabel', y_labels, 'YDir', 'reverse');
ylim([19 30]);
title('Pre-flight Sleep Timing');
xlabel('Pre-flight Day'); ylabel('Time of Day');
grid on;

% Custom Legend
h_markers(1) = plot(NaN,NaN,'v:k','MarkerFaceColor','k');
h_markers(2) = plot(NaN,NaN,'o-k','MarkerFaceColor','k');
legend([h_flights; h_markers'], ...
    legendEntries{:}, 'Sleep Onset', 'Midpoint', ...
    'Location', 'best', 'NumColumns', 2);
hold off;

% Panel 2: Post-flight Timing
subplot(1, 2, 2);
hold on;
for i = 1:length(flightIDs)
    flightName = legendEntries{i};
    
    % Convert time for wrap-around plotting
    onset_mean = convert_time_for_plot(all_flights_data.(flightName).Onset_Mean(post_flight_indices));
    mid_mean   = convert_time_for_plot(all_flights_data.(flightName).Midpoint_Mean(post_flight_indices));
    
    onset_std = all_flights_data.(flightName).Onset_Std(post_flight_indices);
    mid_std   = all_flights_data.(flightName).Midpoint_Std(post_flight_indices);

    errorbar(post_flight_days_xaxis, onset_mean, onset_std, 'v:', 'Color', colors(i,:), 'LineWidth', 1.5, 'CapSize', 6, 'MarkerFaceColor', colors(i,:));
    errorbar(post_flight_days_xaxis, mid_mean, mid_std, 'o-', 'Color', colors(i,:), 'LineWidth', 1.5, 'CapSize', 6, 'MarkerFaceColor', colors(i,:));
end

% Custom Y-axis for Time (7 PM to 6 AM)
set(gca, 'YTick', y_ticks, 'YTickLabel', y_labels, 'YDir', 'reverse');
ylim([19 30]);
title('Post-flight Sleep Timing');
xlabel('Post-flight Day'); ylabel('Time of Day');
xticks(post_flight_days_xaxis); grid on;
legend(legendEntries, 'Location', 'best');
hold off;

sgtitle('Sleep Phase Timing Before and After Flights');


% Pearson Correlation Analysis
fprintf('--- Pearson Correlation Analysis (Post-flight Data) ---\n');
for i = 1:length(flightIDs)
    flightName = legendEntries{i};
    tst_mean_post = all_flights_data.(flightName).TST_Mean(post_flight_indices);
    lsb_mean_post = all_flights_data.(flightName).LSB_Mean(post_flight_indices);
    
    if ~any(isnan(tst_mean_post))
        R_tst = corrcoef(post_flight_days_xaxis, tst_mean_post);
        fprintf('Correlation (r) between Post-flight Day and TST for %s: %.4f\n', flightName, R_tst(1,2));
    else
        fprintf('Correlation for TST for %s could not be calculated due to missing data.\n', flightName);
    end
    
    if ~any(isnan(lsb_mean_post))
        R_lsb = corrcoef(post_flight_days_xaxis, lsb_mean_post);
        fprintf('Correlation (r) between Post-flight Day and LSB for %s: %.4f\n', flightName, R_lsb(1,2));
    else
        fprintf('Correlation for LSB for %s could not be calculated due to missing data.\n', flightName);
    end
    fprintf('\n'); 
end


% Helper Function
function numeric_hours = parse_time_column(data_column)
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