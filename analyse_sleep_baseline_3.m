clear;
clc;

% Ask the user which data set to analyze
valid_choices = [1, 3, 11, 63];
file_choice = input(sprintf('Please enter the data set number to analyze (%s): ', strjoin(string(valid_choices), ', ')));

% Validate the user's input
if ~ismember(file_choice, valid_choices)
    error('Invalid choice. Please enter one of the following: %s', strjoin(string(valid_choices), ', '));
end

% Construct filenames
processed_data_filename = 'sleep_bouts_categorized_QF' + string(file_choice) + '.mat';
flight_data_filename = 'flight_intervals_corrected_QF' + string(file_choice) + '.mat';
output_excel_filename = 'sleep_baseline_analysis_QF' + string(file_choice) + '.xlsx';

script_folder = fileparts(mfilename('fullpath'));
new_folder = fullfile(script_folder, 'QF' + string(file_choice));
processed_data_filename = fullfile(new_folder, processed_data_filename);
flight_data_filename = fullfile(new_folder, flight_data_filename);
output_excel_filename = fullfile(new_folder, output_excel_filename);

% Load data
try
    load(processed_data_filename);
    load(flight_data_filename);
catch ME
    error('Could not load files. Run process scripts first. Original error: %s', ME.message);
end

% Check for required variables
required_vars = {'num_participants', 'pre_flight_sleep', 'post_flight_sleep', 'processed_flight_intervals'};
for i = 1:length(required_vars)
    if ~exist(required_vars{i}, 'var')
        error('The loaded .mat file is missing the required variable ''%s''.', required_vars{i});
    end
end

% Pre-allocate cell arrays
pre_sleep_stats_cell = cell(num_participants, 4);
post_sleep_stats_cell = cell(num_participants, 7);
required_consecutive_days = 3;

% Loop through each participant
for i = 1:num_participants
    
    % Pre-flight analysis
    pre_sleep_data = pre_flight_sleep{i};
    pre_sleeps = [];
    pre_midpoints = [];
    if ~isempty(pre_sleep_data)
        pre_sleeps = [pre_sleep_data.duration];
        pre_midpoints = [pre_sleep_data.midpoint];
    end
    pre_sleep_stats_cell{i, 1} = i;
    pre_sleep_stats_cell{i, 2} = mean(pre_sleeps, 'omitnan');
    pre_sleep_stats_cell{i, 3} = std(pre_sleeps, 'omitnan');
    if ~isempty(pre_midpoints)
        % Convert to epoch time, average, then convert back to seconds of day
        pre_midpoints_posix = posixtime(pre_midpoints);
        avg_midpoint_posix = mean(pre_midpoints_posix, 'omitnan');
        avg_midpoint_datetime = datetime(avg_midpoint_posix, 'ConvertFrom', 'posixtime', 'TimeZone', 'UTC');
        pre_sleep_stats_cell{i, 4} = seconds(timeofday(avg_midpoint_datetime));
    else
        pre_sleep_stats_cell{i, 4} = NaN;
    end
    
    % Post-flight analysis
    post_sleep_data = post_flight_sleep{i};
    post_sleeps = [];
    post_midpoints = [];
    if ~isempty(post_sleep_data)
        post_sleeps = [post_sleep_data.duration];
        post_midpoints = [post_sleep_data.midpoint];
    end
    post_sleep_stats_cell{i, 1} = i;
    post_sleep_stats_cell{i, 2} = mean(post_sleeps, 'omitnan');
    post_sleep_stats_cell{i, 3} = std(post_sleeps, 'omitnan');
    if ~isempty(post_midpoints)
        % Convert to epoch time (posixtime) to correctly average across days
        post_midpoints_posix = posixtime(post_midpoints);
        avg_midpoint_posix = mean(post_midpoints_posix, 'omitnan');
        % Convert the average epoch time back to a datetime object
        avg_midpoint_datetime = datetime(avg_midpoint_posix, 'ConvertFrom', 'posixtime', 'TimeZone', 'UTC');
        % Get the seconds from the start of that day
        post_sleep_stats_cell{i, 4} = seconds(timeofday(avg_midpoint_datetime));
    else
        post_sleep_stats_cell{i, 4} = NaN;
    end
    
    % Post-flight return to baseline analysis
    baseline_duration = pre_sleep_stats_cell{i, 2};
    baseline_midpoint = pre_sleep_stats_cell{i, 4};
    if isnan(baseline_duration) || isempty(post_sleep_data)
        returned_to_baseline = 'N/A'; days_to_baseline = NaN; stabilised_midpoint = 'N/A';
    else
        returned_to_baseline = 'NO'; days_to_baseline = NaN;
        for j = 1:(length(post_sleeps) - required_consecutive_days + 1)
            current_group = post_sleeps(j:(j + required_consecutive_days - 1));
            if all(abs(current_group - baseline_duration) <= 0.15 * baseline_duration)
                returned_to_baseline = 'YES'; days_to_baseline = j; break;
            end
        end
        stabilised_midpoint = 'NO'; midpoint_tolerance = 1;
        baseline_midpoint_serial = baseline_midpoint / (24*60*60);
        post_midpoints_seconds = seconds(timeofday(post_midpoints));
        post_midpoints_serial = post_midpoints_seconds / (24*60*60);
        for j = 1:(length(post_midpoints_serial) - required_consecutive_days + 1)
            current_midpoint_group = post_midpoints_serial(j:(j + required_consecutive_days - 1));
            if all(abs(current_midpoint_group - baseline_midpoint_serial) * 24 <= midpoint_tolerance)
                stabilised_midpoint = 'YES'; break;
            end
        end
    end
    post_sleep_stats_cell{i, 5} = returned_to_baseline;
    post_sleep_stats_cell{i, 6} = days_to_baseline;
    post_sleep_stats_cell{i, 7} = stabilised_midpoint;
end

% Define headers
pre_headers = {'ParticipantID', 'MeanSleepDuration_mins', 'StdSleepDuration_mins', 'MeanMidpoint_sec'};
post_headers = {'ParticipantID', 'MeanSleepDuration_mins', 'StdSleepDuration_mins', 'MeanMidpoint_sec', 'ReturnedToBaseline', 'DaysToBaseline', 'MidpointStabilised'};

% Create tables
pre_table = cell2table(pre_sleep_stats_cell, 'VariableNames', pre_headers);
post_table = cell2table(post_sleep_stats_cell, 'VariableNames', post_headers);

% Write tables to Excel
try
    writetable(pre_table, output_excel_filename, 'Sheet', 'Pre-Flight');
    writetable(post_table, output_excel_filename, 'Sheet', 'Post-Flight');
    fprintf('Analysis results saved to %s.\n', output_excel_filename);
catch ME
    error('Failed to write to Excel file. Original error: %s', ME.message);
end