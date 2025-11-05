% Clear command window and variables
clc;
clear;

% --- 1. User File Selection ---
disp('Please select your Excel file...');
[filename, pathname] = uigetfile({'*.xlsx'; '*.xls'; '*.xlsm'}, 'Select Excel File');

% Check if the user cancelled
if isequal(filename, 0) || isequal(pathname, 0)
    disp('User cancelled file selection. Script terminated.');
    return;
end

% Construct the full file path
fullFilePath = fullfile(pathname, filename);
fprintf('Loading file: %s\n\n', fullFilePath);

% --- 2. Read Excel File ---
try
    % Use readtable to load the data
    T = readtable(fullFilePath);
catch e
    fprintf('Error reading file: %s\n', e.message);
    return;
end

% --- 3. Check for Required Columns ---
requiredCols = {'Midpoint_Mean_Local', 'Midpoint_Std_h'};
if ~all(ismember(requiredCols, T.Properties.VariableNames))
    disp('Error: The Excel sheet must contain columns named "Midpoint_Mean_Local" and "Midpoint_Std_h".');
    disp('Found columns:');
    disp(T.Properties.VariableNames);
    return;
end

% --- 4. Data Type Validation and Conversion ---

% Handle Column 10: Midpoint_Mean_Local (Timestamp or Number)
col10_data = T.Midpoint_Mean_Local;
isMeanColDatetime = false; % Flag to track data type for printing

if iscell(col10_data) || isstring(col10_data)
    disp('Midpoint_Mean_Local is text. Attempting conversion to datetime...');
    
    % Format string for 'duration' must be lowercase 'hh:mm'
    inputFormat = 'hh:mm'; 

    try
        % Add strip() to remove any leading/trailing whitespace
        col10_data_cleaned = strip(col10_data);

        % We add a 'dummy' date (like 2000-01-01) because MATLAB's 
        % datetime objects need a date component, but 'mean' will 
        % correctly average the time component.
        baseDate = datetime('2000-01-01');
        
        % Read time-only strings as durations
        timeOnly = duration(col10_data_cleaned, 'InputFormat', inputFormat);
        
        % Combine with the base date to create valid datetime objects
        col10_data = baseDate + timeOnly;
        
        isMeanColDatetime = true;
        disp('Conversion to datetime successful.');
    catch e_dt
        warning('Failed to parse time data. Error: %s', e_dt.message);
        warning('Trying numeric conversion as a fallback...');
        try
            % Try converting to number
            col10_data = str2double(col10_data_cleaned);
            if any(isnan(col10_data))
                warning('Some Midpoint_Mean_Local text values could not be converted to numbers (NaN).');
            end
            disp('Fallback conversion to numeric successful.');
        catch e_num
            fprintf('Error: Failed to convert Midpoint_Mean_Local from text. Error: %s\n', e_num.message);
            return;
        end
    end
elseif isdatetime(col10_data)
    isMeanColDatetime = true;
    disp('Midpoint_Mean_Local loaded as datetime.');
elseif isnumeric(col10_data)
    disp('Midpoint_Mean_Local loaded as numeric.');
else
    disp('Midpoint_Mean_Local is of an unrecognized type.');
    return;
end

% Handle Column 11: Midpoint_Std_h (Numeric)
col11_data = T.Midpoint_Std_h;
if ~isnumeric(col11_data)
    warning('Midpoint_Std_h is not numeric. Attempting conversion...');
    try
        col11_data = str2double(col11_data);
        if any(isnan(col11_data))
            warning('Some Midpoint_Std_h values could not be converted to numbers (NaN).');
        end
        disp('Conversion to numeric successful.');
    catch e_std
        fprintf('Error: Failed to convert Midpoint_Std_h to numeric. Error: %s\n', e_std.message);
        return;
    end
end

% --- 5. Main Calculations (Flight Phases) ---
% Note: Using 'omitnan' to safely handle any missing/unconverted data
%
% User rows 2-6 (Excel) are MATLAB indices 1-5
% User row 7 (Excel) is MATLAB index 6
% User rows 8-18 (Excel) are MATLAB indices 7-17

% Pre-flight (Excel Rows 2-6)
pre_flight_average    = mean(col10_data(1:5), 'omitnan');
pre_flight_sd         = mean(col11_data(1:5), 'omitnan'); 

% During flight (Excel Row 7)
during_flight_average = col10_data(6);
during_flight_sd      = col11_data(6); 

% Post-flight (Excel Rows 8-18)
post_flight_average   = mean(col10_data(7:17), 'omitnan');
post_flight_sd        = mean(col11_data(7:17), 'omitnan'); 


% --- 6. Display Results ---
disp('==================================================');
disp('            Flight Phase Averages');
disp('==================================================');

% Handle printing for datetime or numeric
if isMeanColDatetime
    
    % --- !! THIS IS THE FIX !! ---
    % 'HH:mm' (lowercase 'mm' for minute)
    % 'HH:MM' (uppercase 'MM' for month) <-- THIS WAS THE BUG
    
    fprintf('Pre-flight average (Mean_Local):     %s\n', datestr(pre_flight_average, 'HH:mm'));
    fprintf('During flight value (Mean_Local):    %s\n', datestr(during_flight_average, 'HH:mm'));
    fprintf('Post-flight average (Mean_Local):    %s\n', datestr(post_flight_average, 'HH:mm'));
else
    % For numbers, print with 4 decimal places
    fprintf('Pre-flight average (Mean_Local):     %.4f\n', pre_flight_average);
    fprintf('During flight value (Mean_Local):    %.4f\n', during_flight_average);
    fprintf('Post-flight average (Mean_Local):    %.4f\n', post_flight_average);
end

% The SD column is numeric, so this is simpler
fprintf('Pre-flight average (Std_h):        %.4f\n', pre_flight_sd);
fprintf('During flight value (Std_h):       %.4f\n', during_flight_sd);
fprintf('Post-flight average (Std_h):       %.4f\n', post_flight_sd);
disp(' ');

disp('--- Script finished ---');