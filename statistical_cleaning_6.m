clear;
clc;
close all;

% User input and file setup
validFlights = [1, 3, 11, 63];
flightNumStr = input('Enter the flight number (1, 3, 11, or 63): ', 's');
flightNum = str2double(flightNumStr);

if isempty(flightNum) || ~ismember(flightNum, validFlights)
    error('Invalid input. Please run the script again and enter 1, 3, 11, or 63.');
end

% Define the path to the raw data file
basePath = '/Users/georgehonours/Documents/GitHub/insync-data-analysis/data/student-data/george';
matFileName = sprintf('flight_group_data_QF%d.mat', flightNum);
filePath = fullfile(basePath, matFileName);

if ~isfile(filePath)
    error('The file "%s" was not found at the specified path.', matFileName);
end

fprintf('Starting data extraction for QF%d...\n\n', flightNum);

% Loading the data
try
    load(filePath);
    fprintf('Successfully loaded data from: %s\n\n', matFileName);
catch ME
    error('Could not load the .mat file. Details: %s', ME.message);
end

if ~exist('george_flight_group_data', 'var')
    error('The loaded .mat file does not contain the expected variable ''george_flight_group_data''.');
end
data = george_flight_group_data;
clear george_flight_group_data;

% Filtering participants
fprintf('Filtering participants based on study start date...\n');
numParticipants = numel(data.participant_id);
isValidParticipant = true(numParticipants, 1);
cutoffDate = datetime('06-Apr-2025 00:00:00', 'TimeZone', 'UTC');

for i = 1:numParticipants
    if isempty(data.sleep(i).start_time)
        isValidParticipant(i) = false;
        continue;
    end
    
    firstSleepStart = min(data.sleep(i).start_time);
    
    if firstSleepStart < cutoffDate
        isValidParticipant(i) = false;
    end
end

validIndices = find(isValidParticipant);
fprintf('%d participants meet the date criteria and have sleep data.\n\n', numel(validIndices));

% Data extraction and alignment
allLongestBouts = table();

for i = 1:numel(validIndices)
    pIndex = validIndices(i);
    pID = data.participant_id{pIndex};
    
    start_times = data.sleep(pIndex).start_time;
    end_times = data.sleep(pIndex).end_time;
    if isempty(start_times), continue; end
    
    % Get flight times
    flightIntervals = data.flight_intervals_corrected{pIndex};
    flight_start = NaT('TimeZone','UTC');
    flight_end = NaT('TimeZone','UTC');
    for k = 1:length(flightIntervals)
        if isfield(flightIntervals(k), 'label') && strcmp(flightIntervals(k).label, 'flight-actual')
            flight_start = flightIntervals(k).start_time(1);
            flight_end = flightIntervals(k).end_time(1);
            break;
        end
    end
    
    if isnat(flight_end)
        fprintf('Skipping participant %s: Cannot find flight-actual end time.\n', pID);
        continue; % Skip participant if we can't find the flight end
    end
    
    % Define study-start noon (Noon before first-ever bout)
    studyStartNoon = dateshift(min(start_times), 'start', 'day') + hours(12);
    
    % Find all bouts that started after the flight ended
    postFlightBoutStarts = start_times(start_times >= flight_end);
    if isempty(postFlightBoutStarts)
        fprintf('Skipping participant %s: No post-flight sleep data found.\n', pID);
        continue; % Skip participant if they have no post-flight data
    end
    
    % Find the start time of the very first post-flight bout
    firstPostFlightStartTime = min(postFlightBoutStarts);
    
    % Find the study day index for that first post-flight bout
    firstPostFlightDayIndex = floor(days(firstPostFlightStartTime - studyStartNoon)) + 1;
    
    % Process bouts relative to flught end
    dayIndices = floor(days(start_times - studyStartNoon)) + 1;
    uniqueDays = unique(dayIndices);
    
    for day = uniqueDays'
        boutsOnThisDay_idx = (dayIndices == day);
        startsOnDay = start_times(boutsOnThisDay_idx);
        endsOnDay = end_times(boutsOnThisDay_idx);
        
        durations = endsOnDay - startsOnDay;
        [~, maxIdx] = max(durations);
        
        longestBoutStart = startsOnDay(maxIdx);
        longestBoutEnd = endsOnDay(maxIdx);
        longestBoutDuration = minutes(longestBoutEnd - longestBoutStart);
        
        % Calculating day numbers
        relativeDay = day - firstPostFlightDayIndex + 1;

        newRow = table({pID}, relativeDay, longestBoutStart, longestBoutEnd, longestBoutDuration, ...
            'VariableNames', {'ParticipantID', 'RelativeDay', 'StartTime_UTC', 'EndTime_UTC', 'Duration_min'});
        allLongestBouts = [allLongestBouts; newRow];
    end
end

fprintf('Data processing complete. Long-format table created.\n\n');

% Re-ordering data
fprintf('Unstacking and re-ordering data to wide format...\n');

if isempty(allLongestBouts)
    error('No sleep data was found for any participant after filtering. Cannot proceed.');
end

try
    % Get all unique relative days and sort them numerically
    uniqueDays = unique(allLongestBouts.RelativeDay);
    sortedDays = sort(uniqueDays);
    
    % Create string labels (e.g., 'RelDay_Neg1', 'RelDay_0', 'RelDay_1')
    dayLabels_cell = cell(length(sortedDays), 1);
    for i = 1:length(sortedDays)
        if sortedDays(i) < 0
            dayLabels_cell{i} = ['RelDay_Neg' num2str(abs(sortedDays(i)))];
        else
            dayLabels_cell{i} = ['RelDay_' num2str(sortedDays(i))];
        end
    end
    
    % Convert the RelativeDay column to an ordered categorical variable
    allLongestBouts.RelativeDay = categorical(allLongestBouts.RelativeDay, sortedDays, dayLabels_cell, 'Ordinal', true);

    % Unstack
    dataVarsToUnstack = {'StartTime_UTC', 'EndTime_UTC', 'Duration_min'};
    
    % This creates the table with columns grouped by variable
    tempWideBouts = unstack(allLongestBouts, dataVarsToUnstack, 'RelativeDay');
                           
    % Re-order and re-name
    fprintf('Re-ordering columns to be day-centric...\n');
    
    desiredColumnOrder = {'ParticipantID'};
    newColumnNames = {'ParticipantID'};
    
    % Loop through each sorted day label (e.g., 'RelDay_Neg1', 'RelDay_0')
    for d = 1:length(dayLabels_cell)
        currentDayLabel = dayLabels_cell{d}; % e.g., 'RelDay_Neg1'
        
        % Loop through each data type (e.g., 'StartTime_UTC')
        for v = 1:length(dataVarsToUnstack)
            dataVarName = dataVarsToUnstack{v}; % e.g., 'StartTime_UTC'
            
            % 1. Construct the name 'unstack' created (e.g., 'StartTime_UTC_RelDay_Neg1')
            oldColName = [dataVarName, '_', currentDayLabel];
            
            % 2. Construct the name (e.g., 'RelDay_Neg1_StartTime_UTC')
            newColName = [currentDayLabel, '_', dataVarName];
            
            % 3. Check if this column exists
            if ismember(oldColName, tempWideBouts.Properties.VariableNames)
                desiredColumnOrder{end+1} = oldColName; % Add old name to our ordered list
                newColumnNames{end+1} = newColName;   % Add new name to our renaming list
            end
        end
    end
    
    % 4. Re-order the final table
    allWideBouts = tempWideBouts(:, desiredColumnOrder);
    
    % 5. Rename the columns
    allWideBouts.Properties.VariableNames = newColumnNames;
    
catch ME
    if strcmp(ME.identifier, 'MATLAB:UndefinedFunction')
        error([ME.message, '\n\nCould not unstack data. The `unstack` function is not available. ',...
            'This function was introduced in MATLAB R2020b. Please use a newer version of MATLAB.']);
    elseif contains(ME.identifier, 'MATLAB:unstack:')
        error('Error during unstack operation. Check data for issues. Details: %s', ME.message);
    else
        rethrow(ME);
    end
end

% Define the output filename
outputFileName = sprintf('raw_sleep_data_processed_ALIGNED_WIDE_QF%d.xlsx', flightNum);

try
    writetable(allWideBouts, outputFileName, 'Sheet', 'Aligned_LongestDailyBouts');
    fprintf('SUCCESS: Aligned wide-format data has been saved to the file:\n  --> %s\n\n', outputFileName);
catch ME
    error('Could not write to the new Excel file. Check permissions or close it if it is open.\nDetails: %s', ME.message);
end

fprintf('--- Preview of Aligned Wide Data (first 5 rows, first 6 columns) ---\n');
disp(allWideBouts(1:min(5, height(allWideBouts)), 1:min(6, width(allWideBouts))));