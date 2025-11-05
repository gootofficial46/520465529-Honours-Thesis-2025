% Clear the workspace and command window for a fresh start
clear;
clc;

% Ask the user which data set to analyze
valid_choices = [1, 3, 11, 63];
file_choice = input(sprintf('Please enter the data set number to analyze (%s): ', strjoin(string(valid_choices), ', ')));

% Validate the user's input
if ~ismember(file_choice, valid_choices)
    error('Invalid choice. Please enter one of the following: %s', strjoin(string(valid_choices), ', '));
end

% Hardcode the path to the input data file as requested
mat_filename = sprintf('/Users/georgehonours/Documents/GitHub/insync-data-analysis/data/student-data/george/flight_group_data_QF%d.mat', file_choice);

% Construct the output filename
output_mat_filename = sprintf('flight_intervals_corrected_QF%d.mat', file_choice);

% Get script folder path and create output folder if it doesn't exist
script_folder = fileparts(mfilename('fullpath'));
new_folder_name = sprintf('QF%d', file_choice);
new_folder = fullfile(script_folder, new_folder_name);
if ~exist(new_folder, 'dir')
    mkdir(new_folder);
end
output_mat_filename = fullfile(new_folder, output_mat_filename);

% Load the data.
try
    load(mat_filename);
catch ME
    error('Could not load the file named ''%s''. Please ensure the file exists at that path. Original error: %s', mat_filename, ME.message);
end

% Check that the required variable exists.
if ~exist('george_flight_group_data', 'var')
    error('The loaded .mat file does not contain a variable named ''george_flight_group_data''.');
end

num_participants = length(george_flight_group_data.flight_intervals_corrected);
processed_flight_intervals = cell(num_participants, 1);

% Loop through each participant to extract the flight cutoff time
for i = 1:num_participants
    flight_data_cell = george_flight_group_data.flight_intervals_corrected{i, 1};
    
    % Use the start and end time from the 3rd interval as the cutoff
    if ~isempty(flight_data_cell) && length(flight_data_cell) >= 3
        
        start_time = min(flight_data_cell(3).start_time);
        end_time = max(flight_data_cell(3).end_time);
        
        if all(isdatetime(start_time)) && all(~isnat(start_time)) && all(isdatetime(end_time)) && all(~isnat(end_time))
            start_time.TimeZone = 'UTC';
            end_time.TimeZone = 'UTC';
            
            processed_flight_intervals{i, 1} = struct('start_time', start_time, 'end_time', end_time);
        else
            processed_flight_intervals{i, 1} = [];
        end
    else
        processed_flight_intervals{i, 1} = [];
    end
end

% Save the processed flight intervals to a new .mat file
save(output_mat_filename, 'processed_flight_intervals');

fprintf('Processing complete. Flight cutoff times saved to ''%s''.\n', output_mat_filename);