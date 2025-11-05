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

% --- NEW: Define timezones using fixed Standard Time offsets ---
% This removes all Daylight Saving Time ambiguity.
switch flightNum
    case 1 % London (GMT = UTC+0)
        originTZ = 'UTC+10:00';      % AEST (Sydney Standard Time)
        destinationTZ = 'UTC+00:00';  % GMT (London Standard Time)
    case 3 % New York (EST = UTC-5)
        originTZ = 'UTC+10:00';      % AEST
        destinationTZ = 'UTC-05:00';  % EST (New York Standard Time)
    case 11 % Los Angeles (PST = UTC-8)
        originTZ = 'UTC+10:00';      % AEST
        destinationTZ = 'UTC-08:00';  % PST (Los Angeles Standard Time)
    case 63 % Johannesburg (SAST = UTC+2, no DST)
        originTZ = 'UTC+10:00';      % AEST
        destinationTZ = 'UTC+02:00';  % SAST (Johannesburg Standard Time)
    otherwise
        error('Invalid flight number. This should not be reached.');
end
fprintf('Using Origin Fixed Offset: %s and Destination Fixed Offset: %s\n', originTZ, destinationTZ);

folderName = sprintf('QF%d', flightNum);
sourceFileName = sprintf('raw_sleep_data_processed_ALIGNED_WIDE_QF%d.xlsx', flightNum); 
sheetName = 'Aligned_LongestDailyBouts'; 

filePath = fullfile(pwd, folderName, sourceFileName);

if ~isfile(filePath)
    error('The file "%s" was not found in the folder "%s".', sourceFileName, folderName);
end

fprintf('Starting midpoint data extraction for QF%d...\n\n', flightNum);


% Define required columns
fprintf('Defining required columns...\n');
daysToExtract = [2, 3, 4, 7, 8, 9, 14, 15, 16];
requiredCols = {'ParticipantID'};
timeCols = {};
for d = daysToExtract
    startCol = sprintf('Day%d_Start', d);
    endCol = sprintf('Day%d_End', d);
    requiredCols{end+1} = startCol;
    requiredCols{end+1} = endCol;
    timeCols{end+1} = startCol; 
    timeCols{end+1} = endCol;
end


% Data Loading
try
    opts = detectImportOptions(filePath, 'Sheet', sheetName);
    
    missingCols = setdiff(requiredCols, opts.VariableNames);
    if ~isempty(missingCols)
        error('The following required columns are missing from the file: %s', strjoin(missingCols, ', '));
    end
    
    for i = 1:numel(timeCols)
        colName = timeCols{i};
        if ismember(colName, opts.VariableNames)
             opts = setvartype(opts, colName, 'datetime');
        end
    end
    opts.SelectedVariableNames = requiredCols;
    
    tempData = readtable(filePath, opts);
    
    fprintf('Verifying data types after import...\n'); 
    % --- Assume loaded timestamps are UTC ---
    fprintf('  Assuming loaded Excel timestamps are in UTC. Setting TimeZone to UTC...\n');
    for i = 1:numel(timeCols)
        colName = timeCols{i};
        if isa(tempData.(colName), 'double')
            fprintf('  WARNING: Column %s loaded as number (double). Converting from Excel serial date...\n', colName);
            tempData.(colName) = datetime(tempData.(colName), 'ConvertFrom', 'excel');
        elseif ~isa(tempData.(colName), 'datetime')
             error('Column %s loaded as %s, not datetime. Please check for text in your Excel file.', colName, class(tempData.(colName)));
        end
        
        % Set timezone to UTC, assuming raw data is in UTC
        if isa(tempData.(colName), 'datetime')
            tempData.(colName).TimeZone = 'UTC';
        end
    end
    fprintf('Data type verification complete.\n');

    fprintf('Successfully loaded data from sheet "%s" in source file.\n', sheetName);
    fprintf('Found all required columns. Proceeding with %d participants.\n\n', height(tempData));

catch ME
    error('Could not read the Excel file. Details: %s', ME.message);
end


% Calculate midpoints
fprintf('Calculating midpoints and converting to hours since midnight in fixed-offset local time...\n');

midpointData = table(tempData.ParticipantID, 'VariableNames', {'ParticipantID'});

try
    for d = daysToExtract
        startCol = sprintf('Day%d_Start', d);
        endCol = sprintf('Day%d_End', d);
        outputCol = sprintf('Day%d_Midpoint_Hours', d);
        
        % --- Determine target timezone offset for this day ---
        if ismember(d, [2, 3, 4, 14, 15, 16]) % Baseline and Post-Return
            targetTZ = originTZ;
        else % Post-Arrival (Days 7, 8, 9)
            targetTZ = destinationTZ;
        end
        
        % Verify the types before calculation
        if ~isa(tempData.(startCol), 'datetime')
            error('CRITICAL ERROR: Column %s is %s, not datetime, just before calculation.', startCol, class(tempData.(startCol)));
        end
        if ~isa(tempData.(endCol), 'datetime')
            error('CRITICAL ERROR: Column %s is %s, not datetime, just before calculation.', endCol, class(tempData.(endCol)));
        end

        startTime = tempData.(startCol);
        endTime = tempData.(endCol);
        
        % Midpoint is calculated in UTC (since start/end are UTC)
        midpoint_dt_utc = startTime + (endTime - startTime) / 2;
        
        % --- Convert midpoint to the target fixed-offset timezone ---
        % By using 'UTC+10:00' or 'UTC-05:00', MATLAB applies *only* that offset
        midpoint_dt_local = midpoint_dt_utc;
        midpoint_dt_local.TimeZone = targetTZ;
        
        % --- Get hours since midnight *in that fixed-offset timezone* ---
        midpoint_hours = hours(timeofday(midpoint_dt_local));
        
        midpointData.(outputCol) = midpoint_hours;
    end
    fprintf('Midpoint calculation complete.\n\n');
catch ME
    error('Failed during midpoint calculation. Details: %s', ME.message);
end


% Filtering, Summary Statistics, and Export
fprintf('Filtering out participants with any missing data for the required days...\n');

initialParticipantCount = height(midpointData);
outputData = rmmissing(midpointData);
finalParticipantCount = height(outputData);
participantsRemoved = initialParticipantCount - finalParticipantCount;

fprintf('%d participants were removed due to incomplete data.\n', participantsRemoved);
fprintf('%d participants have complete data and will be saved.\n\n', finalParticipantCount);

if finalParticipantCount == 0
    warning('No participants had complete data for all required days. The output file will be empty.');
else
    % --- Add Daily Average and Summary Stats Rows ---
    fprintf('Calculating summary statistics (Average, SD)...\n');
    
    % Get column names for midpoint data (e.g., 'Day2_Midpoint_Hours', ...)
    midpointCols = outputData.Properties.VariableNames(2:end);
    
    % --- Add Daily Average Row ---
    
    % Calculate column-wise means
    colMeans = mean(outputData{:, midpointCols}, 1, 'omitnan');
    
    % Convert ParticipantID to cellstr to allow text labels
    if isnumeric(outputData.ParticipantID)
        outputData.ParticipantID = cellstr(num2str(outputData.ParticipantID));
    elseif ~iscellstr(outputData.ParticipantID)
        outputData.ParticipantID = cellstr(outputData.ParticipantID);
    end
    
    % Create the average row
    avgRow = table({'Average'}, 'VariableNames', {'ParticipantID'});
    avgRow = [avgRow, array2table(colMeans, 'VariableNames', midpointCols)];
    
    % --- Add Summary Stats Rows ---
    
    % colMeans indices: 1-3 (Days 2,3,4), 4-6 (Days 7,8,9), 7-9 (Days 14,15,16)
    avg_baseline = mean(colMeans(1:3));
    sd_baseline = std(colMeans(1:3));
    avg_postarr = mean(colMeans(4:6));
    sd_postarr = std(colMeans(4:6));
    avg_postret = mean(colMeans(7:9));
    sd_postret = std(colMeans(7:9));
    
    % Create labels and values for the new summary rows
    summaryLabels = {
        'Baseline Avg (Days 2-4)';
        'Baseline SD (Days 2-4)';
        'Post-Arrival Avg (Days 7-9)';
        'Post-Arrival SD (Days 7-9)';
        'Post-Return Avg (Days 14-16)';
        'Post-Return SD (Days 14-16)'
    };

    % Place stats in the first data column, pad the rest with NaN
    summaryValues = [
        avg_baseline; sd_baseline; avg_postarr; sd_postarr; avg_postret; sd_postret
    ];
    
    % Create padding for the remaining 8 columns
    padding = nan(6, numel(midpointCols) - 1);
    
    % Combine into a table
    summaryTable = table(summaryLabels, 'VariableNames', {'ParticipantID'});
    summaryTable = [summaryTable, array2table([summaryValues, padding], 'VariableNames', midpointCols)];
    
    % --- Combine all tables ---
    outputData = [outputData; avgRow; summaryTable];
    fprintf('Summary statistics added to the output table.\n\n');
end


outputFileName = sprintf('clean_sleep_midpoints_QF%d.xlsx', flightNum);
try
    writetable(outputData, outputFileName, 'Sheet', 'Clean_Midpoints');
    fprintf('SUCCESS: Clean data has been saved to the file:\n  --> %s\n\n', outputFileName);
catch ME
    error('Could not write to the new Excel file. Check permissions or close the file if it is open.\nDetails: %s', ME.message);
end

fprintf('--- Preview of Final, Clean Midpoint Data (in Hours) ---\n');
disp(outputData);