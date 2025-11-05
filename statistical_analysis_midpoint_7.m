clear;
clc;
close all;

% User input and file setup
validFlights = [1, 3, 11, 63];
flightNumStr = input('Enter the flight number for the dataset to analyze (1, 3, 11, or 63): ', 's');
flightNum = str2double(flightNumStr);

% Validate user input
if isempty(flightNum) || ~ismember(flightNum, validFlights)
    error('Invalid input. Please run the script again and enter 1, 3, 11, or 63.');
end

% Construct the path to the clean midpoint data file
fileName = sprintf('clean_sleep_midpoints_QF%d.xlsx', flightNum);

if ~isfile(fileName)
    error('The required data file "%s" was not found. Please run the midpoint cleaning script first.', fileName);
end

fprintf('Starting circular stats analysis on: %s\n\n', fileName);

% Load UTC data
try
    opts = detectImportOptions(fileName);
    opts.VariableNamingRule = 'preserve';
    data = readtable(fileName, opts);
    
    fprintf('Successfully loaded midpoint data for %d participants.\n', height(data));
catch ME
    error('Could not read the Excel file. Details: %s', ME.message);
end

if isempty(data)
    error('The data file is empty. No analysis can be performed.');
end

% Apply timezone conversions
% Define column groups
baseline_cols = {'Day2_Midpoint_Hours', 'Day3_Midpoint_Hours', 'Day4_Midpoint_Hours'};
post_flight_cols = {'Day7_Midpoint_Hours', 'Day8_Midpoint_Hours', 'Day9_Midpoint_Hours', 'Day14_Midpoint_Hours', 'Day15_Midpoint_Hours', 'Day16_Midpoint_Hours'};

% Convert Baseline Data (Days 2, 3, 4) to UTC+10
baseline_offset = 10; % UTC+10 for home
data{:, baseline_cols} = mod(data{:, baseline_cols} + baseline_offset, 24);
fprintf('  Baseline (Days 2, 3, 4) converted to UTC%+d\n', baseline_offset);

% Determine Post-Flight Timezone Offset
switch flightNum
    case 1
        post_flight_offset = 0;   % QF1 = UTC
    case 3
        post_flight_offset = -5;  % QF3 = UTC-5
    case 11
        post_flight_offset = -7;  % QF11 = UTC-7
    case 63
        post_flight_offset = 2;   % QF63 = UTC+2
    otherwise
        error('Invalid flight number for timezone logic.');
end

% Convert Post-Flight Data to its local timezone
data{:, post_flight_cols} = mod(data{:, post_flight_cols} + post_flight_offset, 24);
fprintf('  Post-Flight (Days 7,8,9,14,15,16) converted to UTC%+d\n', post_flight_offset);

fprintf('Timezone conversions complete.\n\n');


% Prepare data for analysis
fprintf('Preparing timezone-adjusted data for circular analysis...\n');

% Get the (now converted) baseline data columns
baseline_cols_hours = data{:, baseline_cols};
% Convert hours (0-24) to radians (0-2*pi)
baseline_cols_rad = baseline_cols_hours * (2*pi/24);

% Calculate mean sine and cosine components for each participant (row-wise)
mean_cos = mean(cos(baseline_cols_rad), 2, 'omitnan');
mean_sin = mean(sin(baseline_cols_rad), 2, 'omitnan');

% Calculate the mean angle (radians) and convert back to hours (0-24)
mean_angle_rad = atan2(mean_sin, mean_cos);
baseline_averaged_hours = mod(mean_angle_rad * (24/(2*pi)), 24);

% Isolate the (now converted) data for each individual post-flight day
post_flight_data_table = data(:, post_flight_cols);

fprintf('Circular baseline and post-flight data are ready.\n\n');

% Perform and display Wilcoxon test results
fprintf('================= WILCOXON SIGNED RANK RESULTS =================\n');
fprintf('Comparing Baseline (UTC+10) against Post-Flight (UTC%+d)\n', post_flight_offset);

% Define output file name for the results
outputFileName = sprintf('midpoint_stats_results_QF%d.xlsx', flightNum);

% Calculate the overall mean baseline (circularly) for reporting
mean_baseline_rad = atan2(mean(sin(baseline_averaged_hours * (2*pi/24)), 'omitnan'), ...
                          mean(cos(baseline_averaged_hours * (2*pi/24)), 'omitnan'));
meanBaseline_report = mod(mean_baseline_rad * (24/(2*pi)), 24);

% Initialize a table to store the results
numTests = numel(post_flight_cols);
varNames = {'Comparison', 'Mean_Baseline_Hours', 'Mean_PostFlight_Hours', 'Wilcoxon_W', 'P_Value', 'Significant_p_less_0_05'};
resultsTable = table('Size', [numTests, numel(varNames)], ...
                     'VariableTypes', {'string', 'double', 'double', 'double', 'double', 'string'}, ...
                     'VariableNames', varNames);
                     
post_flight_days_num = [7, 8, 9, 14, 15, 16]; % for labeling

% Loop through each post-flight day and run a test
for i = 1:numel(post_flight_cols)
    dayColumnName = post_flight_cols{i};
    dayNum = post_flight_days_num(i); % Get day number for labels
    current_day_data_hours = post_flight_data_table.(dayColumnName);
    
    % --- CIRCULAR STATS ---
    % Calculate the difference between baseline and current day
    diff_hours = current_day_data_hours - baseline_averaged_hours;
    
    % Correct for wrap-around
    diff_hours(diff_hours > 12) = diff_hours(diff_hours > 12) - 24;
    diff_hours(diff_hours < -12) = diff_hours(diff_hours < -12) + 24;
    
    % Perform the Wilcoxon test on the differences
    [p, h, stats] = signrank(diff_hours);
    
    % Calculate the circular mean for the current day for reporting
    mean_current_rad = atan2(mean(sin(current_day_data_hours * (2*pi/24)), 'omitnan'), ...
                             mean(cos(current_day_data_hours * (2*pi/24)), 'omitnan'));
    meanCurrentDay_report = mod(mean_current_rad * (24/(2*pi)), 24);
    
    % Display the results in a formatted way
    fprintf('\n--- Comparison: Baseline vs. Post-Flight Day %d ---\n', dayNum);
    fprintf('Mean Baseline Midpoint: %.2f hours | Mean Day %d Midpoint: %.2f hours\n', ...
            meanBaseline_report, dayNum, meanCurrentDay_report);
    
    fprintf('Wilcoxon signed-rank (W) = %.4f,  P-value = %.4f\n', stats.signedrank, p);

    % Determine significance and print result
    if h
        significanceStr = "Yes";
        fprintf('Result: Statistically SIGNIFICANT difference (p < 0.05).\n');
    else
        significanceStr = "No";
        fprintf('Result: NOT statistically significant (p >= 0.05).\n');
    end
    
    % Store results in the table for export
    resultsTable.Comparison(i) = sprintf('Baseline vs. Day %d', dayNum);
    resultsTable.Mean_Baseline_Hours(i) = meanBaseline_report;
    resultsTable.Mean_PostFlight_Hours(i) = meanCurrentDay_report;
    resultsTable.Wilcoxon_W(i) = stats.signedrank;
    resultsTable.P_Value(i) = p;
    resultsTable.Significant_p_less_0_05(i) = significanceStr;
    
end

fprintf('\n==============================================================\n');

% Export results
try
    writetable(resultsTable, outputFileName);
    fprintf('Successfully exported stats results to: %s\n', outputFileName);
catch ME
    fprintf('\nWARNING: Could not export results to Excel. \nMake sure the file is not open elsewhere. \nDetails: %s\n', ME.message);
end

fprintf('Analysis complete.\n');