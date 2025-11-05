clc;
clear;
close all;

% User Input: Define the valid QF numbers
validInputs = [1, 3, 11, 63];
promptMessage = sprintf('Enter the QF number (%s): ', num2str(validInputs));

% Ask the user for the QF number
qfNumber = input(promptMessage);
while isempty(qfNumber) || ~ismember(qfNumber, validInputs)
    disp('Invalid input. Please try again.');
    qfNumber = input(promptMessage);
end

% File Reading and Data Preparation

% Construct the file path and read the data
try
    currentFolder = fileparts(mfilename('fullpath')); 
    dataFolder = sprintf('QF%d', qfNumber);
    fileName = sprintf('sleep_analysis_summary_per_day_QF%d.xlsx', qfNumber);
    filePath = fullfile(currentFolder, dataFolder, fileName);
    dataTable = readtable(filePath);

catch ME
    if strcmp(ME.identifier, 'MATLAB:readtable:FileNotFound')
        errorMessage = sprintf('Error: File not found.\nPlease check that the folder ''%s'' and the file ''%s'' exist.', dataFolder, fileName);
        uiwait(msgbox(errorMessage, 'File Not Found', 'error'));
    else
        rethrow(ME);
    end
    return;
end

% Ask user for participant count
participantCount = input('Enter the participant count (n) for annotations: ');
while isempty(participantCount) || ~isnumeric(participantCount) || participantCount <= 0
    disp('Invalid input. Please enter a positive number.');
    participantCount = input('Enter the participant count (n) for annotations: ');
end
n_text = sprintf('n = %d', participantCount);

% Data Slicing and Processing

% Isolate and Slice Pre-Flight Data
preFlightTable = dataTable(strcmp(dataTable.Phase, 'Pre-Flight'), :);
numPreDays = min(5, height(preFlightTable)); 
preFlightData = preFlightTable(1:numPreDays, :);

% Isolate and Slice Post-Flight Data
postFlightTable = dataTable(strcmp(dataTable.Phase, 'Post-Flight'), :);
numPostDays = min(10, height(postFlightTable)); 
postFlightData = postFlightTable(1:numPostDays, :);

% Convert time data to numerical hours for plotting
% Onset
preFlightData.Onset_Hours = hour(preFlightData.Onset_Mean_Local) + minute(preFlightData.Onset_Mean_Local) / 60;
postFlightData.Onset_Hours = hour(postFlightData.Onset_Mean_Local) + minute(postFlightData.Onset_Mean_Local) / 60;
% Midpoint
preFlightData.Midpoint_Hours = hour(preFlightData.Midpoint_Mean_Local) + minute(preFlightData.Midpoint_Mean_Local) / 60;
postFlightData.Midpoint_Hours = hour(postFlightData.Midpoint_Mean_Local) + minute(postFlightData.Midpoint_Mean_Local) / 60;

% Combined Plotting Section

% Create combined day vectors and labels for the x-axis
x_pre = 1:numPreDays;
x_post = (numPreDays + 1):(numPreDays + numPostDays);
x_combined = [x_pre, x_post];
x_labels = [arrayfun(@(d) sprintf('%d', d), 1:numPreDays, 'UniformOutput', false), ...
            arrayfun(@(d) sprintf('%d', d), 1:numPostDays, 'UniformOutput', false)];

% Plot 1: Combined Total Sleep Time (TST)
figure('Name', 'Combined TST');
hold on;
% Plot Pre-Flight in blue, Post-Flight in red
bar(x_pre, preFlightData.TST_Mean, 'FaceColor', 'b');
bar(x_post, postFlightData.TST_Mean, 'FaceColor', 'r');
% Combine data for a single errorbar call
errorbar(x_combined, [preFlightData.TST_Mean; postFlightData.TST_Mean], ...
    [preFlightData.TST_Std; postFlightData.TST_Std], 'k.', 'LineWidth', 1.5, 'HandleVisibility', 'off');
hold off;
title(sprintf('Total Sleep Time (Pre- & Post-Flight) - QF%d', qfNumber));
ylabel('Total Sleep Time (minutes)');
xlabel('Day');
xticks(x_combined);
xticklabels(x_labels);
xtickangle(45); % Angle labels for better readability
grid on;
xlim([0.5, length(x_combined) + 0.5]);
legend('Pre-Flight', 'Post-Flight', 'Location', 'northwest');
annotation('textbox', [0.75, 0.8, 0.1, 0.1], 'String', n_text, ...
    'FitBoxToText', 'on', 'BackgroundColor', 'white', 'EdgeColor', 'black');

% Plot 2: Combined Longest Sleep Bout (LSB)
figure('Name', 'Combined LSB');
hold on;
bar(x_pre, preFlightData.LSB_Mean, 'FaceColor', 'b');
bar(x_post, postFlightData.LSB_Mean, 'FaceColor', 'r');
errorbar(x_combined, [preFlightData.LSB_Mean; postFlightData.LSB_Mean], ...
    [preFlightData.LSB_Std; postFlightData.LSB_Std], 'k.', 'LineWidth', 1.5, 'HandleVisibility', 'off');
hold off;
title(sprintf('Longest Sleep Bout (Pre- & Post-Flight) - QF%d', qfNumber));
ylabel('Longest Sleep Bout (minutes)');
xlabel('Day');
xticks(x_combined);
xticklabels(x_labels);
xtickangle(45);
grid on;
xlim([0.5, length(x_combined) + 0.5]);
legend('Pre-Flight', 'Post-Flight', 'Location', 'northwest');
annotation('textbox', [0.75, 0.8, 0.1, 0.1], 'String', n_text, ...
    'FitBoxToText', 'on', 'BackgroundColor', 'white', 'EdgeColor', 'black');

% Plot 3: Combined Sleep Onset
figure('Name', 'Combined Onset');
hold on;
bar(x_pre, preFlightData.Onset_Hours, 'FaceColor', 'b');
bar(x_post, postFlightData.Onset_Hours, 'FaceColor', 'r');
errorbar(x_combined, [preFlightData.Onset_Hours; postFlightData.Onset_Hours], ...
    [preFlightData.Onset_Std_h; postFlightData.Onset_Std_h], 'k.', 'LineWidth', 1.5, 'HandleVisibility', 'off');
hold off;
title(sprintf('Sleep Onset (Pre- & Post-Flight) - QF%d', qfNumber));
ylabel('Time of Day (24-hour format)');
xlabel('Day');
xticks(x_combined);
xticklabels(x_labels);
xtickangle(45);
grid on;
xlim([0.5, length(x_combined) + 0.5]);
ylim([20 24]); 
legend('Pre-Flight', 'Post-Flight', 'Location', 'northwest');
annotation('textbox', [0.75, 0.8, 0.1, 0.1], 'String', n_text, ...
    'FitBoxToText', 'on', 'BackgroundColor', 'white', 'EdgeColor', 'black');

% Plot 4: Combined Sleep Midpoint
figure('Name', 'Combined Midpoint');
hold on;
bar(x_pre, preFlightData.Midpoint_Hours, 'FaceColor', 'b');
bar(x_post, postFlightData.Midpoint_Hours, 'FaceColor', 'r');
errorbar(x_combined, [preFlightData.Midpoint_Hours; postFlightData.Midpoint_Hours], ...
    [preFlightData.Midpoint_Std_h; postFlightData.Midpoint_Std_h], 'k.', 'LineWidth', 1.5, 'HandleVisibility', 'off');
hold off;
title(sprintf('Sleep Midpoint (Pre- & Post-Flight) - QF%d', qfNumber));
ylabel('Time of Day (24-hour format)');
xlabel('Day');
xticks(x_combined);
xticklabels(x_labels);
xtickangle(45);
grid on;
xlim([0.5, length(x_combined) + 0.5]);
ylim([0 5]); 
legend('Pre-Flight', 'Post-Flight', 'Location', 'northwest');
annotation('textbox', [0.75, 0.8, 0.1, 0.1], 'String', n_text, ...
    'FitBoxToText', 'on', 'BackgroundColor', 'white', 'EdgeColor', 'black');