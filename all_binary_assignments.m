clear
clc
close all % Closes any open figures

% Define all routes to process
all_routes = {'QF1', 'QF3', 'QF11', 'QF63'};

fprintf('STARTING BATCH PROCESSING FOR ALL ROUTES...\n\n');

for r = 1:length(all_routes)
    
    current_route = all_routes{r};
    fprintf('--------------------------------------------------\n');
    fprintf('Processing Route: %s\n', current_route);
    fprintf('--------------------------------------------------\n');

    % 1. File and Path Settings
    dataFolder      = current_route;
    fileName        = sprintf('sleep_flight_analysis_%s.xlsx', current_route);
    preFlightSheet  = 'Pre-Flight';
    duringFlightSheet = 'During-Flight';
    postFlightSheet = 'Post-Flight';
    
    % Loading Data
    filePath = fullfile(pwd, dataFolder, fileName);
    if ~exist(filePath, 'file')
        warning('Excel file not found for route %s at: %s. SKIPPING.', current_route, filePath);
        continue; % Skip to the next route
    end
    
    try
        preFlightTable = readtable(filePath, 'Sheet', preFlightSheet, 'PreserveVariableNames', true, 'TextType', 'string');
        duringFlightTable = readtable(filePath, 'Sheet', duringFlightSheet, 'PreserveVariableNames', true, 'TextType', 'string');
        postFlightTable = readtable(filePath, 'Sheet', postFlightSheet, 'PreserveVariableNames', true, 'TextType', 'string');
    catch ME
        warning('Could not read Excel file for %s. Details: %s. SKIPPING.', current_route, ME.message);
        continue; % Skip to the next route
    end
    
    % Filtering out participants that flew during DST in SYD
    filterDate = datetime('06-Apr-2025 00:00:00', 'InputFormat', 'dd-MMM-yyyy HH:mm:ss');
    refDateColumn = 'Start_Time_1';
    idColumn = 'ParticipantID';
    
    % 1. Determine which participants to keep based on the Pre-Flight Table Date Check
    if ismember(refDateColumn, preFlightTable.Properties.VariableNames) && ismember(idColumn, preFlightTable.Properties.VariableNames)
        valid_participants_idx = preFlightTable.(refDateColumn) >= filterDate;
        initial_valid_participant_ids = preFlightTable.(idColumn)(valid_participants_idx);
        fprintf('Found %d participant IDs that pass the initial date filter.\n', length(initial_valid_participant_ids));
    else
        warning('Filtering failed for %s: The Pre-Flight table is missing required columns (%s or %s). SKIPPING.', current_route, refDateColumn, idColumn);
        continue;
    end
    
    % 2. Apply the initial filtering to all tables (before duration check)
    preFlightTable = preFlightTable(ismember(preFlightTable.(idColumn), initial_valid_participant_ids), :);
    if ismember(idColumn, duringFlightTable.Properties.VariableNames)
        duringFlightTable = duringFlightTable(ismember(duringFlightTable.(idColumn), initial_valid_participant_ids), :);
    end
    if ismember(idColumn, postFlightTable.Properties.VariableNames)
        postFlightTable = postFlightTable(ismember(postFlightTable.(idColumn), initial_valid_participant_ids), :);
    end

    % Check if any participants remain after initial filter
    if isempty(preFlightTable)
        warning('No participants remaining for %s after initial date filter. SKIPPING.', current_route);
        continue;
    end
    
    % 3. Calculate Protocol Start and Last Data Time for Duration Check
    fprintf('Processing Pre-Flight data to get protocol start times...\n');
    [~, protocol_start, participantIDsPre] = getParticipantSleepTimes(preFlightTable); 
    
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
        
        if isfield(protocol_start_map, currentID) && isfield(last_time_map, currentID)
            current_protocol_start = protocol_start_map.(currentID);
            current_last_time = last_time_map.(currentID);
            
            if ~isnat(current_protocol_start) && ~isnat(current_last_time)
                duration_hours = hours(current_last_time - current_protocol_start);
                if duration_hours >= MIN_DURATION_HOURS
                    valid_participant_ids_final{end+1} = currentID;
                end
            end
        end
    end
    
    fprintf('Found %d valid participant IDs to keep after all filtering steps for %s.\n', length(valid_participant_ids_final), current_route);

    if isempty(valid_participant_ids_final)
        warning('No participants remaining for %s after 16-day duration filter. SKIPPING.', current_route);
        continue;
    end

    % 5. Apply the final filtering to all tables
    valid_participant_ids_final = valid_participant_ids_final'; % Convert to a column cell array
    
    numeric_valid_ids = zeros(length(valid_participant_ids_final), 1);
    for k = 1:length(valid_participant_ids_final)
        prefixed_id_string = valid_participant_ids_final{k};
        numeric_valid_ids(k) = str2double(prefixed_id_string(3:end)); 
    end
    
    preFlightTable = preFlightTable(ismember(preFlightTable.(idColumn), numeric_valid_ids), :);
    
    if ismember(idColumn, duringFlightTable.Properties.VariableNames)
        duringFlightTable = duringFlightTable(ismember(duringFlightTable.(idColumn), numeric_valid_ids), :);
    end
    
    if ismember(idColumn, postFlightTable.Properties.VariableNames)
        postFlightTable = postFlightTable(ismember(postFlightTable.(idColumn), numeric_valid_ids), :);
    end
    
    fprintf('Filtering complete for %s.\n', current_route);
    
    % 2. Process Pre-Flight Data and Establish Protocol Start Times
    fprintf('Re-processing FINAL filtered Pre-Flight data for %s...\n', current_route);
    [participantSleepDataPre, protocol_start] = getParticipantSleepTimes(preFlightTable);
    
    % Generate the sleep state timelines for the pre-flight phase
    preFlightTimelines = createTimelines(participantSleepDataPre, protocol_start);
    
    % 3. Process During-Flight and Post-Flight Data (RE-RUN with filtered data)
    fprintf('Re-processing FINAL filtered During-Flight data for %s...\n', current_route);
    participantSleepDataDuring = getParticipantSleepTimes(duringFlightTable);
    duringFlightTimelines = createTimelines(participantSleepDataDuring, protocol_start);
    
    fprintf('Re-processing FINAL filtered Post-Flight data for %s...\n', current_route);
    participantSleepDataPost = getParticipantSleepTimes(postFlightTable);
    postFlightTimelines = createTimelines(participantSleepDataPost, protocol_start);
    
    % 4. Save the processed data to a route-specific file
    outputFileName = sprintf('processed_timelines_%s.mat', current_route);
    fprintf('Saving processed timelines to %s...\n\n', outputFileName);
    save(outputFileName, 'preFlightTimelines', 'duringFlightTimelines', 'postFlightTimelines');

end

fprintf('BATCH PROCESSING COMPLETE.\n');


% --- HELPER FUNCTIONS ---
% (These are copied directly from binary_assignment_4.m)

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