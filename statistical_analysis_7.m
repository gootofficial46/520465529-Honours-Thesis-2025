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

% Construct the path to the clean data file
fileName = sprintf('clean_sleep_durations_QF%d.xlsx', flightNum);

if ~isfile(fileName)
    error('The required data file "%s" was not found. Please run the data extraction script first.', fileName);
end

fprintf('Starting t-test analysis on: %s\n\n', fileName);

% Load data
try
    % Add 'VariableNamingRule','preserve' to keep original column names like 'Day_-4'
    opts = detectImportOptions(fileName);
    opts.VariableNamingRule = 'preserve';
    data = readtable(fileName, opts);
    
    fprintf('Successfully loaded data for %d participants.\n', height(data));
catch ME
    error('Could not read the Excel file. Details: %s', ME.message);
end

% Check if the table is empty
if isempty(data)
    error('The data file is empty. No analysis can be performed.');
end

% Data preparation
fprintf('Preparing data for analysis...\n');

% Calculate the averaged baseline for each participant (each row)
baseline_averaged = mean(data{:, {'Day2_Duration_min', 'Day3_Duration_min', 'Day4_Duration_min'}}, 2, 'omitnan');

% Isolate the data for each individual post-flight day
post_flight_days = [7, 8, 9, 14, 15, 16];
post_flight_data = data(:, arrayfun(@(d) sprintf('Day%d_Duration_min', d), post_flight_days, 'UniformOutput', false));

fprintf('Baseline and post-flight data are ready.\n\n');

% Perform and display Wilcoxon results
fprintf('==================== WILCOXON SIGNED RANK RESULTS ====================\n');
fprintf('Comparing an averaged baseline against each post-flight day.\n');

% Define output file name for the results
outputFileName = sprintf('ttest_results_QF%d.xlsx', flightNum);

% Pre-calculate the mean baseline (it's the same for all tests)
meanBaseline = mean(baseline_averaged, 'omitnan');

% Initialize a table to store the results
numTests = numel(post_flight_days);
varNames = {'Comparison', 'Mean_Baseline', 'Mean_PostFlight_Day', 'T_Statistic', 'Degrees_of_Freedom', 'P_Value', 'Significant_p_less_0_05'};
resultsTable = table('Size', [numTests, numel(varNames)], ...
                     'VariableTypes', {'string', 'double', 'double', 'double', 'double', 'double', 'string'}, ...
                     'VariableNames', varNames);

% Loop through each post-flight day and run a t-test against the baseline
for i = 1:numel(post_flight_days)
    dayNum = post_flight_days(i);
    dayColumnName = sprintf('Day%d_Duration_min', dayNum);
    current_day_data = post_flight_data.(dayColumnName);
    
    % Perform the wilcoxon
    [p, h, stats] = signrank(baseline_averaged, current_day_data);
    
    % Calculate mean for the current day
    meanCurrentDay = mean(current_day_data, 'omitnan');
    
    % Display the results in a formatted way
    fprintf('\n--- Comparison: Baseline vs. Post-Flight Day %d ---\n', dayNum);
    fprintf('Mean Baseline: %.2f min  |  Mean Day %d: %.2f min\n', ...
            meanBaseline, dayNum, meanCurrentDay); % Use pre-calculated meanBaseline
    % 'W' is a common way to denote the Wilcoxon signed-rank statistic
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
    resultsTable.Mean_Baseline(i) = meanBaseline;
    resultsTable.Mean_PostFlight_Day(i) = meanCurrentDay;
    resultsTable.T_Statistic(i) = stats.signedrank;
    resultsTable.P_Value(i) = p;
    resultsTable.Significant_p_less_0_05(i) = significanceStr;
    
end

fprintf('\n==============================================================\n');

% Export to excel
try
    writetable(resultsTable, outputFileName);
    fprintf('Successfully exported t-test results to: %s\n', outputFileName);
catch ME
    fprintf('\nWARNING: Could not export results to Excel. \nMake sure the file is not open elsewhere. \nDetails: %s\n', ME.message);
end

fprintf('Analysis complete.\n');