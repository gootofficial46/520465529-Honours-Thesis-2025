clear
clc
close all % Closes any open figures

% 1. File and Path Settings
% Change dataFolder and fileName according to route being assigned
% Could look at inserting user input and assigning dataFolder and fileName
% variables based on input
dataFolder      = 'QF3';
fileName        = 'sleep_flight_analysis_QF3.xlsx';
preFlightSheet  = 'Pre-Flight';
duringFlightSheet = 'During-Flight';
postFlightSheet = 'Post-Flight';

% Loading Data
filePath = fullfile(pwd, dataFolder, fileName);
if ~exist(filePath, 'file'), error('Excel file not found at: %s', filePath); end

try
    preFlightTable = readtable(filePath, 'Sheet', preFlightSheet, 'PreserveVariableNames', true, 'TextType', 'string');
    duringFlightTable = readtable(filePath, 'Sheet', duringFlightSheet, 'PreserveVariableNames', true, 'TextType', 'string');
    postFlightTable = readtable(filePath, 'Sheet', postFlightSheet, 'PreserveVariableNames', true, 'TextType', 'string');
catch ME
    error('Could not read the Excel file. Details: %s', ME.message);
end

% Filtering out participants that flew during DST in SYD
filterDate = datetime('06-Apr-2025 00:00:00', 'InputFormat', 'dd-MMM-yyyy HH:mm:ss');
refDateColumn = 'Start_Time_1';
idColumn = 'ParticipantID';

% 1. Determine which participants to keep based on the Pre-Flight Table Date Check
if ismember(refDateColumn, preFlightTable.Properties.VariableNames) && ismember(idColumn, preFlightTable.Properties.VariableNames)
    
    % Create a logical index: true for rows where Start_Time_1 is on or after the filter date
    valid_participants_idx = preFlightTable.(refDateColumn) >= filterDate;
    
    % Extract the list of IDs that pass the initial date filter
    initial_valid_participant_ids = preFlightTable.(idColumn)(valid_participants_idx);
    
    fprintf('Found %d participant IDs that pass the initial date filter.\n', length(initial_valid_participant_ids));
else
    error('Filtering failed: The Pre-Flight table is missing the required columns (%s or %s).', refDateColumn, idColumn);
end

% 2. Apply the initial filtering to all tables (before duration check)
preFlightTable = preFlightTable(ismember(preFlightTable.(idColumn), initial_valid_participant_ids), :);
if ismember(idColumn, duringFlightTable.Properties.VariableNames)
    duringFlightTable = duringFlightTable(ismember(duringFlightTable.(idColumn), initial_valid_participant_ids), :);
end
if ismember(idColumn, postFlightTable.Properties.VariableNames)
    postFlightTable = postFlightTable(ismember(postFlightTable.(idColumn), initial_valid_participant_ids), :);
end

% 3. Calculate Protocol Start and Last Data Time for Duration Check
% First, we process the pre-flight data to establish the initial midnight (protocol_start).
fprintf('Processing Pre-Flight data to get protocol start times...\n');
[~, protocol_start, participantIDsPre] = getParticipantSleepTimes(preFlightTable); 

% Get the last recorded time from the Post-Flight table
fprintf('Processing Post-Flight data to get last recorded times...\n');
[participantSleepDataPost, ~, participantIDsPost] = getParticipantSleepTimes(postFlightTable); 

% Create a map of ID to Protocol Start Time for easy lookup
[protocol_start_map, ~] = getParticipantDataMap(participantIDsPre, protocol_start);

% Create a map of ID to Last Recorded Time for easy lookup
last_time = NaT(length(participantIDsPost), 1);
for i = 1:length(participantIDsPost)
    if ~isempty(participantSleepDataPost{i})
        last_time(i) = participantSleepDataPost{i}(end);
    end
end
[last_time_map, participantIDs_all] = getParticipantDataMap(participantIDsPost, last_time);

% 4. Filter participants with less than 16 days of data
MIN_DURATION_HOURS = 16 * 24; % 16 days in hours

valid_participant_ids_final = {};
fprintf('Filtering participants: Checking for a minimum duration of %g hours (%d days)...\n', MIN_DURATION_HOURS, 16);

for i = 1:length(participantIDs_all)
    currentID = participantIDs_all{i};
    
    % Check if ID exists in both maps before attempting to access
    if isfield(protocol_start_map, currentID) && isfield(last_time_map, currentID)
        % Get the corresponding start and end times from the maps
        current_protocol_start = protocol_start_map.(currentID);
        current_last_time = last_time_map.(currentID);
        
        % Check for valid data
        if ~isnat(current_protocol_start) && ~isnat(current_last_time)
            % Calculate the total duration
            duration_hours = hours(current_last_time - current_protocol_start);
            
            if duration_hours >= MIN_DURATION_HOURS
                valid_participant_ids_final{end+1} = currentID;
            end
        end
    end
end

fprintf('Found %d valid participant IDs to keep after all filtering steps.\n', length(valid_participant_ids_final));

% 5. Apply the final filtering to all tables
valid_participant_ids_final = valid_participant_ids_final'; % Convert to a column cell array

% Convert prefixed ID strings back to numeric for filtering
numeric_valid_ids = zeros(length(valid_participant_ids_final), 1);
for k = 1:length(valid_participant_ids_final)
    prefixed_id_string = valid_participant_ids_final{k};
    numeric_valid_ids(k) = str2double(prefixed_id_string(3:end)); 
end

% Filter Pre-Flight Table
preFlightTable = preFlightTable(ismember(preFlightTable.(idColumn), numeric_valid_ids), :);

% Filter During-Flight Table
if ismember(idColumn, duringFlightTable.Properties.VariableNames)
    duringFlightTable = duringFlightTable(ismember(duringFlightTable.(idColumn), numeric_valid_ids), :);
else
    warning('During-Flight Table is missing the ID column (%s). Not filtered.', idColumn);
end

% Filter Post-Flight Table
if ismember(idColumn, postFlightTable.Properties.VariableNames)
    postFlightTable = postFlightTable(ismember(postFlightTable.(idColumn), numeric_valid_ids), :);
else
    warning('Post-Flight Table is missing the ID column (%s). Not filtered.', idColumn);
end

fprintf('Filtering complete. All tables have been reduced to include only valid IDs.\n');

% 2. Process Pre-Flight Data and Establish Protocol Start Times
fprintf('Re-processing FINAL filtered Pre-Flight data...\n');
[participantSleepDataPre, protocol_start] = getParticipantSleepTimes(preFlightTable);

% Save the calculated protocol start times for consistent use
save('protocol_start_times.mat', 'protocol_start');

% Generate the sleep state timelines for the pre-flight phase
preFlightTimelines = createTimelines(participantSleepDataPre, protocol_start);

% 3. Process During-Flight and Post-Flight Data (RE-RUN with filtered data)
fprintf('Re-processing FINAL filtered During-Flight data...\n');
participantSleepDataDuring = getParticipantSleepTimes(duringFlightTable);
duringFlightTimelines = createTimelines(participantSleepDataDuring, protocol_start);

fprintf('Re-processing FINAL filtered Post-Flight data...\n');
participantSleepDataPost = getParticipantSleepTimes(postFlightTable);
postFlightTimelines = createTimelines(participantSleepDataPost, protocol_start);

% 4. Combine All Timelines and Create Final Histogram
fprintf('Combining all data for final histogram...\n');

% Combine the timelines from all three phases into one large cell array
allTimelines = [preFlightTimelines; duringFlightTimelines; postFlightTimelines];

maxLength = max(cellfun(@length, allTimelines)); % To sum the timelines, they must be the same length. We will pad shorter timelines with zeros to match the longest one.

% Pad each timeline to the max length
paddedTimelines = cellfun(@(x) [x, zeros(1, maxLength - length(x))], allTimelines, 'UniformOutput', false);

% Convert the cell array to a matrix and sum vertically to get the histogram
histogramVariable = sum(vertcat(paddedTimelines{:}));

% 5. Plot the Combined Histogram
fprintf('Plotting final histogram...\n');
figure;
plot(histogramVariable)
title('Combined Sleep Histogram (All Phases)');
xlabel('Minutes Since Start of Protocol (Day 1 Midnight)');
ylabel('Number of Participants Asleep');
grid on;

function [participantSleepData, protocol_start, participantIDs] = getParticipantSleepTimes(dataTable)
    
    participantSleepData = cell(height(dataTable), 1);
    protocol_start = NaT(height(dataTable), 1); % Initialize with Not-a-Time
    participantIDs = dataTable.ParticipantID;
    
    for i = 1 : height(dataTable)
        varNames = dataTable.Properties.VariableNames;
        startCols = varNames(startsWith(varNames, 'Start_Time_'));
        endCols = varNames(startsWith(varNames, 'End_Time_'));
        
        startNums = str2double(extractAfter(startCols, 'Start_Time_'));
        [~, startSortIdx] = sort(startNums);
        sortedStartCols = startCols(startSortIdx);
        
        endNums = str2double(extractAfter(endCols, 'End_Time_'));
        [~, endSortIdx] = sort(endNums);
        sortedEndCols = endCols(endSortIdx);
        
        interleavedCols = reshape([sortedStartCols; sortedEndCols], 1, []);
        sleepDataMatrix = dataTable{i, interleavedCols};
        
        % Remove any missing values
        participantSleepData{i} = sleepDataMatrix(~isnat(sleepDataMatrix));

        % Calculate protocol start based on the very first sleep time entry
        if ~isempty(participantSleepData{i})
            protocol_start(i) = dateshift(participantSleepData{i}(1), 'start', 'day');
        end
    end
end

function [map, keys] = getParticipantDataMap(ids, data)
% Helper function to create a struct for easy data lookup by Participant ID
    map = struct();
    keys = {};
    for i = 1:length(ids)
        
        % Check if the element exists and is not empty.
        if ~isempty(ids(i)) 
            
            % 1. Convert the element to a robust string representation.
            idString = string(ids(i));
            rawFieldName = char(idString);
            
            % 2. Remove whitespace and non-printable characters
            fieldName = strtrim(rawFieldName); % Remove leading/trailing spaces
            fieldName = fieldName(isstrprop(fieldName, 'print')); % Keep only printable characters
            
            % Check if cleanup resulted in an empty string
            if isempty(fieldName)
                warning('Participant ID at index %d was empty or invalid after cleaning and was skipped.', i);
                continue; % Skip this iteration
            end
            
            % 3.Prefix with 'P_' to guarantee a valid MATLAB struct field name
            fieldName = ['P_', fieldName];
            
            map.(fieldName) = data(i);
            keys{end+1} = fieldName;
        end
    end
    keys = unique(keys)'; % Return unique keys as a column cell array
end

function sleepStateTimelines = createTimelines(participantSleepData, protocol_start)
    % This function converts the sleep datetime data into minute-by-minute
    % binary sleep state timelines (1=Asleep, 0=Awake).

    % Calculate time since protocol start in hours
    time_since_start_dur = cell(size(participantSleepData));
    time_since_start_hours = cell(size(participantSleepData));
    for i = 1:length(participantSleepData)
        if ~isnat(protocol_start(i))
            time_since_start_dur{i} = participantSleepData{i} - protocol_start(i);
            time_since_start_hours{i} = hours(time_since_start_dur{i});
        end
    end
    
    sleepStateTimelines = cell(size(participantSleepData));
    
    for i = 1:length(time_since_start_hours)
        if isempty(time_since_start_hours{i}), continue; end

        sleepWakeTimesMinutes = time_since_start_hours{i} * 60;
        
        MINUTES_PER_DAY = 24 * 60;
        lastTimeMinutes = sleepWakeTimesMinutes(end);
        if isnan(lastTimeMinutes), continue; end
        
        numDays = ceil(lastTimeMinutes / MINUTES_PER_DAY);
        totalMinutes = numDays * MINUTES_PER_DAY;
        
        if totalMinutes <= 0, continue; end % Skip if no valid duration
        
        sleepStateTimelines{i} = zeros(1, totalMinutes);
        
        for j = 1:2:length(sleepWakeTimesMinutes)
            if j+1 > length(sleepWakeTimesMinutes), continue; end % Ensure pairs exist
            
            sleepStartMinute = round(sleepWakeTimesMinutes(j));
            wakeEndMinute = round(sleepWakeTimesMinutes(j+1));

            % Check for and skip invalid data to prevent errors
            if isnan(sleepStartMinute) || isnan(wakeEndMinute) || sleepStartMinute < 0 || wakeEndMinute <= sleepStartMinute
                continue;
            end
            
            % Ensure indices are within the timeline bounds
            endIndex = min(wakeEndMinute, totalMinutes);
            startIndex = max(sleepStartMinute + 1, 1);

            sleepStateTimelines{i}(startIndex : endIndex) = 1;
        end
    end
end

fprintf('Saving processed timelines for plotting...\n');
save('processed_timelines.mat', 'preFlightTimelines', 'duringFlightTimelines', 'postFlightTimelines');