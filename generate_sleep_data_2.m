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
output_excel_filename = 'sleep_flight_analysis_QF' + string(file_choice) + '.xlsx';

script_folder = fileparts(mfilename('fullpath'));
new_folder = fullfile(script_folder, 'QF' + string(file_choice));
processed_data_filename = fullfile(new_folder, processed_data_filename);
output_excel_filename = fullfile(new_folder, output_excel_filename);

% Load the processed data.
try
    load(processed_data_filename);
catch ME
    error('Could not load the processed data file. Run process_sleep_data_1.m first. Original error: %s', ME.message);
end

% Check that the required variables exist (including 'during_flight_sleep')
required_vars = {'num_participants', 'pre_flight_sleep', 'post_flight_sleep', 'during_flight_sleep', ...
                 'all_pre_sleeps_durations', 'all_pre_sleep_midpoints_seconds', ...
                 'all_post_sleeps_durations', 'all_post_sleep_midpoints_seconds', ...
                 'all_during_sleeps_durations', 'all_during_sleep_midpoints_seconds'};

for i = 1:length(required_vars)
    if ~exist(required_vars{i}, 'var')
        error('The loaded .mat file is missing the required variable: ''%s''.', required_vars{i});
    end
end

avg_pre_sleep_dur = mean(all_pre_sleeps_durations, 'omitnan');
avg_pre_midpoint_sec = mean(all_pre_sleep_midpoints_seconds, 'omitnan');
avg_post_sleep_dur = mean(all_post_sleeps_durations, 'omitnan');
avg_post_midpoint_sec = mean(all_post_sleep_midpoints_seconds, 'omitnan');
avg_during_sleep_dur = mean(all_during_sleeps_durations, 'omitnan'); % ADDED
avg_during_midpoint_sec = mean(all_during_sleep_midpoints_seconds, 'omitnan'); % ADDED

% Create a cell array for the summary data
summary_headers = {'Metric', 'Value'};
summary_values = cell(7, 2); % Adjusted size to 7 rows

summary_values{1, 1} = 'Number of Participants';
summary_values{1, 2} = num2str(num_participants);

summary_values{2, 1} = 'Average Pre-Flight Sleep Duration';
if isempty(avg_pre_sleep_dur) || isnan(avg_pre_sleep_dur); summary_values{2, 2} = 'N/A'; else; summary_values{2, 2} = sprintf('%.2f mins', avg_pre_sleep_dur); end

summary_values{3, 1} = 'Average Pre-Flight Midpoint';
if isempty(avg_pre_midpoint_sec) || isnan(avg_pre_midpoint_sec); summary_values{3, 2} = 'N/A'; else; summary_values{3, 2} = datestr(seconds(avg_pre_midpoint_sec), 'HH:MM:SS'); end

summary_values{4, 1} = 'Average During-Flight Sleep Duration'; 
if isempty(avg_during_sleep_dur) || isnan(avg_during_sleep_dur); summary_values{4, 2} = 'N/A'; else; summary_values{4, 2} = sprintf('%.2f mins', avg_during_sleep_dur); end

summary_values{5, 1} = 'Average During-Flight Midpoint';
if isempty(avg_during_midpoint_sec) || isnan(avg_during_midpoint_sec); summary_values{5, 2} = 'N/A'; else; summary_values{5, 2} = datestr(seconds(avg_during_midpoint_sec), 'HH:MM:SS'); end

summary_values{6, 1} = 'Average Post-Flight Sleep Duration';
if isempty(avg_post_sleep_dur) || isnan(avg_post_sleep_dur); summary_values{6, 2} = 'N/A'; else; summary_values{6, 2} = sprintf('%.2f mins', avg_post_sleep_dur); end

summary_values{7, 1} = 'Average Post-Flight Midpoint';
if isempty(avg_post_midpoint_sec) || isnan(avg_post_midpoint_sec); summary_values{7, 2} = 'N/A'; else; summary_values{7, 2} = datestr(seconds(avg_post_midpoint_sec), 'HH:MM:SS'); end

summary_table = cell2table(summary_values, 'VariableNames', summary_headers);

% Prepare data for wide format sheets
max_bouts_pre = max(cellfun(@length, pre_flight_sleep));
max_bouts_post = max(cellfun(@length, post_flight_sleep));
max_bouts_during = max(cellfun(@length, during_flight_sleep)); 

% Extracting header names
pre_headers = {'ParticipantID'};
for j = 1:max_bouts_pre
    pre_headers = [pre_headers, {sprintf('Start_Time_%d', j), sprintf('End_Time_%d', j), sprintf('Duration_min_%d', j), sprintf('Midpoint_hms_%d', j)}];
end

post_headers = {'ParticipantID'};
for j = 1:max_bouts_post
    post_headers = [post_headers, {sprintf('Start_Time_%d', j), sprintf('End_Time_%d', j), sprintf('Duration_min_%d', j), sprintf('Midpoint_hms_%d', j)}];
end

during_headers = {'ParticipantID'};
for j = 1:max_bouts_during
    during_headers = [during_headers, {sprintf('Start_Time_%d', j), sprintf('End_Time_%d', j), sprintf('Duration_min_%d', j), sprintf('Midpoint_hms_%d', j)}];
end

pre_wide_data = cell(num_participants, max_bouts_pre * 4 + 1);
post_wide_data = cell(num_participants, max_bouts_post * 4 + 1);
during_wide_data = cell(num_participants, max_bouts_during * 4 + 1); 

% Extracting data from Excel
for i = 1:num_participants
    pre_wide_data{i, 1} = i;
    if ~isempty(pre_flight_sleep{i})
        for j = 1:length(pre_flight_sleep{i})
            bout = pre_flight_sleep{i}(j);
            pre_wide_data{i, (j-1)*4 + 2} = bout.start_time;
            pre_wide_data{i, (j-1)*4 + 3} = bout.end_time;
            pre_wide_data{i, (j-1)*4 + 4} = bout.duration;
            pre_wide_data{i, (j-1)*4 + 5} = datestr(bout.midpoint, 'HH:MM:SS');
        end
    end

    post_wide_data{i, 1} = i;
    if ~isempty(post_flight_sleep{i})
        for j = 1:length(post_flight_sleep{i})
            bout = post_flight_sleep{i}(j);
            post_wide_data{i, (j-1)*4 + 2} = bout.start_time;
            post_wide_data{i, (j-1)*4 + 3} = bout.end_time;
            post_wide_data{i, (j-1)*4 + 4} = bout.duration;
            post_wide_data{i, (j-1)*4 + 5} = datestr(bout.midpoint, 'HH:MM:SS');
        end
    end
    
    during_wide_data{i, 1} = i; 
    if ~isempty(during_flight_sleep{i})
        for j = 1:length(during_flight_sleep{i})
            bout = during_flight_sleep{i}(j);
            during_wide_data{i, (j-1)*4 + 2} = bout.start_time;
            during_wide_data{i, (j-1)*4 + 3} = bout.end_time;
            during_wide_data{i, (j-1)*4 + 4} = bout.duration;
            during_wide_data{i, (j-1)*4 + 5} = datestr(bout.midpoint, 'HH:MM:SS');
        end
    end
end

% Combining extracted data with header names
pre_wide_table = cell2table(pre_wide_data, 'VariableNames', pre_headers);
post_wide_table = cell2table(post_wide_data, 'VariableNames', post_headers);
during_wide_table = cell2table(during_wide_data, 'VariableNames', during_headers);

% Write tables to Excel
try
    writetable(summary_table, output_excel_filename, 'Sheet', 'Summary');
    writetable(pre_wide_table, output_excel_filename, 'Sheet', 'Pre-Flight');
    writetable(during_wide_table, output_excel_filename, 'Sheet', 'During-Flight');
    writetable(post_wide_table, output_excel_filename, 'Sheet', 'Post-Flight');
    fprintf('Analysis complete. Summary and detailed sleep data saved to ''%s''.\n', output_excel_filename);
catch ME
    error('Could not write to the Excel file. Original error: %s', ME.message);
end