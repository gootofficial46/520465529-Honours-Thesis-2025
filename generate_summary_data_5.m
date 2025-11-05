%% SLEEP ANALYSIS PIPELINE SCRIPT (PER-DAY ANALYSIS - TIMEZONE CORRECTED)
% This script analyzes sleep data, filtering participants and calculating key
% sleep metrics on a day-by-day basis. The final Onset and Midpoint times
% are converted from UTC to the specified local timezones for export.

clear;
clc;
close all;

%% 1. USER INPUT & FILE SETUP
% -------------------------------------------------------------------------
validFlights = [1, 3, 11, 63];
flightNumStr = input('Enter the flight number (1, 3, 11, or 63): ', 's');
flightNum = str2double(flightNumStr);

if isempty(flightNum) || ~ismember(flightNum, validFlights)
    error('Invalid input. Please run the script again and enter 1, 3, 11, or 63.');
end

folderName = sprintf('QF%d', flightNum);
fileName = sprintf('sleep_flight_analysis_QF%d.xlsx', flightNum);
filePath = fullfile(folderName, fileName);

if ~isfile(filePath)
    error('The file "%s" was not found in the folder "%s".', fileName, folderName);
end

fprintf('Starting analysis for QF%d...\n\n', flightNum);

%% 2. IDENTIFY VALID PARTICIPANTS
% -------------------------------------------------------------------------
try
    validParticipantIndices = getValidParticipants(filePath);
    if isempty(validParticipantIndices)
        fprintf('No participants met the inclusion criteria.\n');
        return;
    end
    fprintf('Found %d participants who meet the inclusion criteria.\n\n', numel(validParticipantIndices));
catch ME
    rethrow(ME);
end

%% 3. DATA EXTRACTION & DAILY METRIC CALCULATION
% -------------------------------------------------------------------------
allDailyData = table();

fprintf('Extracting and processing daily data for all participants (in UTC)...\n');

for p_idx = 1:length(validParticipantIndices)
    participantID = validParticipantIndices(p_idx);
    
    lastPreFlightDate = findAnchorDate(filePath, participantID, 'Pre-Flight', 'last');
    firstPostFlightDate = findAnchorDate(filePath, participantID, 'Post-Flight', 'first');
    if isnat(lastPreFlightDate) || isnat(firstPostFlightDate), continue; end

    for phaseCell = {'Pre-Flight', 'Post-Flight'}
        phase = phaseCell{1};
        allBouts = getParticipantBouts(filePath, participantID, phase);
        if isempty(allBouts), continue; end
        dayIDs = dateshift([allBouts.start] - hours(12), 'start', 'day');
        uniqueDays = unique(dayIDs);
        for d = 1:length(uniqueDays)
            currentDayID = uniqueDays(d);
            relativeDay = NaN;
            if strcmp(phase, 'Pre-Flight')
                relativeDay = days(currentDayID - lastPreFlightDate) - 1;
                if relativeDay < -5, continue; end
            else
                relativeDay = days(currentDayID - firstPostFlightDate) + 1;
                if relativeDay > 10, continue; end
            end
            boutsThisDay = allBouts(dayIDs == currentDayID);
            dailyRow = calculateMetricsForDay(participantID, phase, relativeDay, boutsThisDay);
            allDailyData = [allDailyData; dailyRow];
        end
    end
    
    allBoutsDuring = getParticipantBouts(filePath, participantID, 'During-Flight');
    if ~isempty(allBoutsDuring)
        dailyRow = calculateMetricsForDay(participantID, 'During-Flight', 0, allBoutsDuring);
        allDailyData = [allDailyData; dailyRow];
    end
end
fprintf('Daily data extraction complete.\n\n');

%% 4. AGGREGATE PER-DAY RESULTS (IN UTC)
% -------------------------------------------------------------------------
if isempty(allDailyData)
    error('No valid daily data was extracted. Cannot proceed with analysis.');
end

summaryLinear = groupsummary(allDailyData, {'Phase', 'Relative_Day'}, {'mean', 'std'}, {'TST', 'LSB'});
summaryLinear.Properties.VariableNames{'GroupCount'} = 'Participant_Count';
    
groupingVars = summaryLinear(:, {'Phase', 'Relative_Day'});
numGroups = height(groupingVars);
onsetMeans = duration(NaN(numGroups, 1), 0, 0, 'Format', 'hh:mm');
onsetStds = NaN(numGroups, 1);
midpointMeans = duration(NaN(numGroups, 1), 0, 0, 'Format', 'hh:mm');
midpointStds = NaN(numGroups, 1);

for g = 1:numGroups
    currentPhase = groupingVars.Phase(g);
    currentDay = groupingVars.Relative_Day(g);
    dayData = allDailyData(allDailyData.Phase == currentPhase & allDailyData.Relative_Day == currentDay, :);
    [meanOnset, stdOnset] = circularStatistics(dayData.Onset_h);
    onsetMeans(g) = meanOnset;
    onsetStds(g) = stdOnset;
    [meanMidpoint, stdMidpoint] = circularStatistics(dayData.Midpoint_h);
    midpointMeans(g) = meanMidpoint;
    midpointStds(g) = stdMidpoint;
end

finalSummary = [summaryLinear, table(onsetMeans, onsetStds, midpointMeans, midpointStds, ...
    'VariableNames', {'Onset_Mean_UTC', 'Onset_Std_h', 'Midpoint_Mean_UTC', 'Midpoint_Std_h'})];
    
finalSummary.Properties.VariableNames{'mean_TST'} = 'TST_Mean';
finalSummary.Properties.VariableNames{'std_TST'} = 'TST_Std';
finalSummary.Properties.VariableNames{'mean_LSB'} = 'LSB_Mean';
finalSummary.Properties.VariableNames{'std_LSB'} = 'LSB_Std';
finalSummary = sortrows(finalSummary, {'Phase', 'Relative_Day'});

%% 5. TIMEZONE CONVERSION & EXPORT
% -------------------------------------------------------------------------
switch flightNum
    case 1; duringPostOffset = 0;
    case 3; duringPostOffset = -5;
    case 11; duringPostOffset = -8;
    case 63; duringPostOffset = 2;
end
preFlightOffset = 10;

finalSummary.Onset_Mean_Local = finalSummary.Onset_Mean_UTC;
finalSummary.Midpoint_Mean_Local = finalSummary.Midpoint_Mean_UTC;

fprintf('Applying timezone conversions for final report...\n');
for i = 1:height(finalSummary)
    phase = finalSummary.Phase(i);
    offset = (phase == 'Pre-Flight') * preFlightOffset + (phase ~= 'Pre-Flight') * duringPostOffset;
    
    % **FIXED**: Use isnan for duration objects, not isnat
    if ~isnan(finalSummary.Onset_Mean_Local(i))
        originalHours = hours(finalSummary.Onset_Mean_Local(i));
        adjustedHours = mod(originalHours + offset, 24);
        finalSummary.Onset_Mean_Local(i) = duration(adjustedHours, 0, 0, 'Format', 'hh:mm');
    end
    
    % **FIXED**: Use isnan for duration objects, not isnat
    if ~isnan(finalSummary.Midpoint_Mean_Local(i))
        originalHours = hours(finalSummary.Midpoint_Mean_Local(i));
        adjustedHours = mod(originalHours + offset, 24);
        finalSummary.Midpoint_Mean_Local(i) = duration(adjustedHours, 0, 0, 'Format', 'hh:mm');
    end
end

exportTable = finalSummary(:, {'Phase', 'Relative_Day', 'Participant_Count', ...
    'TST_Mean', 'TST_Std', 'LSB_Mean', 'LSB_Std', ...
    'Onset_Mean_Local', 'Onset_Std_h', 'Midpoint_Mean_Local', 'Midpoint_Std_h'});

outputFileName = sprintf('sleep_analysis_summary_per_day_QF%d.xlsx', flightNum);
writetable(exportTable, outputFileName, 'Sheet', 1);

fprintf('Results successfully exported to: %s\n', outputFileName);
fprintf('\n======================= FINAL PER-DAY RESULTS (in Local Time) =======================\n');
disp(exportTable);
fprintf('===================================================================================\n');


%% 6. LOCAL FUNCTIONS
% -------------------------------------------------------------------------

function dailyRow = calculateMetricsForDay(participantID, phase, relativeDay, boutsThisDay)
    durationsThisDay = [boutsThisDay.duration];
    TST = sum(durationsThisDay);
    [LSB, idx] = max(durationsThisDay);
    longestBout = boutsThisDay(idx);
    Midpoint_dt = longestBout.start + (longestBout.end - longestBout.start)/2;
    Onset_dt = min([boutsThisDay.start]);
    dailyRow = table(participantID, categorical({phase}), relativeDay, TST, LSB, ...
        hours(timeofday(Onset_dt)), hours(timeofday(Midpoint_dt)), ...
        'VariableNames', {'ParticipantID', 'Phase', 'Relative_Day', 'TST', 'LSB', 'Onset_h', 'Midpoint_h'});
end

function valid_indices = getValidParticipants(filePath)
    excelDatetimeFormat = 'dd:MM:yyyy HH:mm:ss';
    opts_pre = detectImportOptions(filePath, 'Sheet', 'Pre-Flight');
    timeVarNames_pre = opts_pre.VariableNames(contains(opts_pre.VariableNames, {'Time', 'Midpoint'}));
    if ~isempty(timeVarNames_pre)
        opts_pre = setvartype(opts_pre, timeVarNames_pre, 'datetime');
        opts_pre = setvaropts(opts_pre, timeVarNames_pre, 'InputFormat', excelDatetimeFormat);
    end
    preFlightData = readtable(filePath, opts_pre);
    opts_post = detectImportOptions(filePath, 'Sheet', 'Post-Flight');
    timeVarNames_post = opts_post.VariableNames(contains(opts_post.VariableNames, {'Time', 'Midpoint'}));
    if ~isempty(timeVarNames_post)
        opts_post = setvartype(opts_post, timeVarNames_post, 'datetime');
        opts_post = setvaropts(opts_post, timeVarNames_post, 'InputFormat', excelDatetimeFormat);
    end
    postFlightData = readtable(filePath, opts_post);
    numParticipants = height(preFlightData);
    valid_indices = [];
    cutoffDate = datetime('06-Apr-2025 00:00:00');
    MIN_PRE_DAYS = 5;
    MIN_POST_DAYS = 10;
    for i = 1:numParticipants
        post_end_times = postFlightData{i, contains(postFlightData.Properties.VariableNames, 'End_Time')};
        post_end_times = post_end_times(isdatetime(post_end_times) & ~isnat(post_end_times));
        if isempty(post_end_times) || max(post_end_times) < cutoffDate, continue; end
        pre_start_times = preFlightData{i, contains(preFlightData.Properties.VariableNames, 'Start_Time')};
        pre_start_times = pre_start_times(isdatetime(pre_start_times) & ~isnat(pre_start_times));
        dayIDs_pre = dateshift(pre_start_times - hours(12), 'start', 'day');
        if numel(unique(dayIDs_pre)) < MIN_PRE_DAYS, continue; end
        post_start_times = postFlightData{i, contains(postFlightData.Properties.VariableNames, 'Start_Time')};
        post_start_times = post_start_times(isdatetime(post_start_times) & ~isnat(post_start_times));
        dayIDs_post = dateshift(post_start_times - hours(12), 'start', 'day');
        if numel(unique(dayIDs_post)) < MIN_POST_DAYS, continue; end
        valid_indices = [valid_indices; i];
    end
end

function allBouts = getParticipantBouts(filePath, participantID, phase)
    excelDatetimeFormat = 'dd:MM:yyyy HH:mm:ss';
    opts = detectImportOptions(filePath, 'Sheet', phase);
    timeVarNames = opts.VariableNames(contains(opts.VariableNames, {'Time', 'Midpoint'}));
    if ~isempty(timeVarNames)
        opts = setvartype(opts, timeVarNames, 'datetime');
        opts = setvaropts(opts, timeVarNames, 'InputFormat', excelDatetimeFormat);
    end
    data = readtable(filePath, opts);
    participantRow = data(participantID, :);
    allBouts = [];
    startTimesVec = participantRow{1, contains(participantRow.Properties.VariableNames, 'Start_Time')};
    endTimesVec = participantRow{1, contains(participantRow.Properties.VariableNames, 'End_Time')};
    durationsVec = participantRow{1, contains(participantRow.Properties.VariableNames, 'Duration_min')};
    for bout_idx = 1:numel(startTimesVec)
        startTime = startTimesVec(bout_idx);
        if isnat(startTime), continue; end
        bout.start = startTime;
        bout.end = endTimesVec(bout_idx);
        bout.duration = durationsVec(bout_idx);
        allBouts = [allBouts; bout];
    end
end

function anchorDate = findAnchorDate(filePath, participantID, phase, mode)
    allBouts = getParticipantBouts(filePath, participantID, phase);
    if isempty(allBouts)
        anchorDate = NaT;
        return;
    end
    dayIDs = dateshift([allBouts.start] - hours(12), 'start', 'day');
    if strcmp(mode, 'last')
        anchorDate = max(dayIDs);
    else % 'first'
        anchorDate = min(dayIDs);
    end
end

function [meanTime, stdHours] = circularStatistics(time_in_hours)
    time_in_hours = time_in_hours(~isnan(time_in_hours));
    if isempty(time_in_hours)
        meanTime = duration(NaN,NaN,NaN, 'Format', 'hh:mm'); 
        stdHours = NaN; 
        return;
    end
    theta = (time_in_hours / 24) * 2 * pi;
    S = mean(sin(theta)); 
    C = mean(cos(theta));
    mean_theta = atan2(S, C);
    mean_hours = mod(mean_theta * (24 / (2 * pi)), 24);
    meanTime = duration(mean_hours, 0, 0, 'Format', 'hh:mm');
    R = sqrt(S^2 + C^2);
    std_rad = sqrt(-2 * log(R));
    stdHours = std_rad * (24 / (2 * pi));
end