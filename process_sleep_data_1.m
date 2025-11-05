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

% Define time zones based on the flight number
initial_tz = 'UTC+10:00';
switch file_choice
    case 1
        post_tz = 'UTC+00:00';
    case 3
        post_tz = 'UTC-05:00';
    case 11
        post_tz = 'UTC-07:00';
    case 63
        post_tz = 'UTC+02:00';
    otherwise
        post_tz = 'UTC+00:00';
end

% Hardcode the path to the input data file as requested
mat_filename = sprintf('/Users/georgehonours/Documents/GitHub/insync-data-analysis/data/student-data/george/flight_group_data_QF%d.mat', file_choice);

% Construct other filenames
flight_data_filename = sprintf('flight_intervals_corrected_QF%d.mat', file_choice);
processed_data_filename = sprintf('sleep_bouts_categorized_QF%d.mat', file_choice);

% Define output folder relative to the script's location
script_folder = fileparts(mfilename('fullpath'));
new_folder_name = sprintf('QF%d', file_choice);
new_folder = fullfile(script_folder, new_folder_name);
flight_data_filename = fullfile(new_folder, flight_data_filename);
processed_data_filename = fullfile(new_folder, processed_data_filename);

% Load data
try
    load(mat_filename);
    load(flight_data_filename);
catch ME
    error('Could not load files. Run process_flight_data_0.m first. Error: %s', ME.message);
end

if ~exist('george_flight_group_data', 'var') || ~exist('processed_flight_intervals', 'var')
    error('Required variables are missing from loaded files.');
end

num_participants = length(george_flight_group_data.sleep);
pre_flight_sleep = cell(num_participants, 1);
post_flight_sleep = cell(num_participants, 1);
during_flight_sleep = cell(num_participants, 1);

all_pre_sleeps_durations = [];
all_pre_sleep_midpoints_seconds = [];
all_post_sleeps_durations = [];
all_post_sleep_midpoints_seconds = [];
all_during_sleeps_durations = [];
all_during_sleep_midpoints_seconds = [];

% Main loop
for i = 1:num_participants
    start_times = george_flight_group_data.sleep(i).start_time;
    end_times = george_flight_group_data.sleep(i).end_time;
    
    if isempty(start_times) || isempty(end_times); continue; end
    
    if iscell(start_times); start_times = [start_times{:}]; end
    if iscell(end_times); end_times = [end_times{:}]; end
    if size(start_times, 1) > 1; start_times = start_times'; end
    if size(end_times, 1) > 1; end_times = end_times'; end
    
    % Create the structure array by field assignment
    sleep_bouts = struct('start_time', num2cell(start_times), ...
                         'end_time', num2cell(end_times));
    
    % Merge overlapping bouts
    if isempty(sleep_bouts); continue; end
    [~, sort_idx] = sort([sleep_bouts.start_time]);
    sorted_bouts = sleep_bouts(sort_idx);
    merged_bouts_temp(1) = sorted_bouts(1);
    current_bout_idx = 1;
    for j = 2:length(sorted_bouts)
        if sorted_bouts(j).start_time <= merged_bouts_temp(current_bout_idx).end_time
            merged_bouts_temp(current_bout_idx).end_time = max(merged_bouts_temp(current_bout_idx).end_time, sorted_bouts(j).end_time);
        else
            current_bout_idx = current_bout_idx + 1;
            merged_bouts_temp(current_bout_idx) = sorted_bouts(j);
        end
    end
    merged_bouts = merged_bouts_temp;
    clear merged_bouts_temp;

    % Get flight cutoff times
    if isempty(processed_flight_intervals{i}); continue; end
    flight_start_cutoff = processed_flight_intervals{i}.start_time;
    flight_end_cutoff = processed_flight_intervals{i}.end_time;

   % Categorization
    if isempty(merged_bouts)
        pre_flight_bouts = struct('start_time', {}, 'end_time', {});
        during_flight_bouts = struct('start_time', {}, 'end_time', {});
        post_flight_bouts = struct('start_time', {}, 'end_time', {});
    else
        % Robustly extract all start times and force to be a 1xN row vector.
        all_start_times = reshape([merged_bouts.start_time], 1, []);
        
        % Check that the cutoff is a scalar datetime object
        if ~isdatetime(flight_start_cutoff) || numel(flight_start_cutoff) ~= 1
            warning('Flight start cutoff is not a valid scalar datetime. Skipping participant %d.', i);
            continue;
        end
        
        % Obtaining logical index:
        logical_index = (all_start_times < flight_start_cutoff);
        
        % Ensure the logical index is a 1xN vector for indexing
        if size(logical_index, 1) > 1
             logical_index = logical_index.'; 
        end
        
        pre_flight_bouts = merged_bouts(logical_index);
        
        % Repeat for other categories
        logical_index = (all_start_times >= flight_start_cutoff & all_start_times < flight_end_cutoff);
        if size(logical_index, 1) > 1
             logical_index = logical_index.'; 
        end
        during_flight_bouts = merged_bouts(logical_index);

        logical_index = (all_start_times >= flight_end_cutoff);
        if size(logical_index, 1) > 1
             logical_index = logical_index.'; 
        end
        post_flight_bouts = merged_bouts(logical_index);
    end
    
    % Process bouts for each category
    if ~isempty(pre_flight_bouts)
        pre_flight_sleep{i} = find_longest_bout_per_day(pre_flight_bouts, initial_tz);
    end
    if ~isempty(during_flight_bouts)
        during_flight_sleep{i} = find_longest_bout_per_day(during_flight_bouts, 'UTC'); % Use UTC for during flight
    end
    if ~isempty(post_flight_bouts)
        post_flight_sleep{i} = find_longest_bout_per_day(post_flight_bouts, post_tz);
    end

    % Calculate summary stats
    if ~isempty(pre_flight_sleep{i})
        all_pre_sleeps_durations = [all_pre_sleeps_durations, [pre_flight_sleep{i}.duration]];
        midpoints = [pre_flight_sleep{i}.midpoint];
        all_pre_sleep_midpoints_seconds = [all_pre_sleep_midpoints_seconds, seconds(timeofday(midpoints))];
    end
    if ~isempty(during_flight_sleep{i})
        all_during_sleeps_durations = [all_during_sleeps_durations, [during_flight_sleep{i}.duration]];
        midpoints = [during_flight_sleep{i}.midpoint];
        all_during_sleep_midpoints_seconds = [all_during_sleep_midpoints_seconds, seconds(timeofday(midpoints))];
    end
    if ~isempty(post_flight_sleep{i})
        all_post_sleeps_durations = [all_post_sleeps_durations, [post_flight_sleep{i}.duration]];
        midpoints = [post_flight_sleep{i}.midpoint];
        all_post_sleep_midpoints_seconds = [all_post_sleep_midpoints_seconds, seconds(timeofday(midpoints))];
    end
end

% Save the processed data
save(processed_data_filename, 'num_participants', 'pre_flight_sleep', 'post_flight_sleep', 'during_flight_sleep', ...
     'all_pre_sleeps_durations', 'all_pre_sleep_midpoints_seconds', ...
     'all_post_sleeps_durations', 'all_post_sleep_midpoints_seconds', ...
     'all_during_sleeps_durations', 'all_during_sleep_midpoints_seconds');

fprintf('Processing complete. Pre, During, and Post-flight sleep bouts saved to ''%s''.\n', processed_data_filename);

% Helper Function AI Generated
% Used for identification of possible 'sleep' bout based on longest
% duration per day.
function longest_bouts = find_longest_bout_per_day(bouts, local_tz)
    if isempty(bouts)
        longest_bouts = struct('start_time', {}, 'end_time', {}, 'duration', {}, 'midpoint', {});
        return;
    end
    local_start_times = [bouts.start_time];
    local_start_times.TimeZone = local_tz;
    day_labels = dateshift(local_start_times - hours(12), 'start', 'day');
    unique_days = unique(day_labels);
    longest_bouts = repmat(struct('start_time', NaT, 'end_time', NaT, 'duration', NaN, 'midpoint', NaT), 1, length(unique_days));
    bout_counter = 0;
    for k = 1:length(unique_days)
        current_day = unique_days(k);
        idx = find(day_labels == current_day);
        if isempty(idx); continue; end
        bouts_on_day = bouts(idx);
        durations = [bouts_on_day.end_time] - [bouts_on_day.start_time];
        [~, max_idx] = max(durations);
        longest_bout = bouts_on_day(max_idx);
        bout_counter = bout_counter + 1;
        longest_bouts(bout_counter).start_time = longest_bout.start_time;
        longest_bouts(bout_counter).end_time = longest_bout.end_time;
        longest_bouts(bout_counter).duration = minutes(longest_bout.end_time - longest_bout.start_time);
        longest_bouts(bout_counter).midpoint = longest_bout.start_time + (longest_bout.end_time - longest_bout.start_time) / 2;
    end
    longest_bouts(bout_counter+1:end) = [];
end