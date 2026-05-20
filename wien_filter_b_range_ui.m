function wien_filter_b_range_ui
%WIEN_FILTER_B_RANGE_UI Interactive UI for the inclined Wien filter B range.

fig = uifigure( ...
    'Name', 'Inclined Wien Filter B Range Solver', ...
    'Position', [100, 100, 1180, 720]);

main = uigridlayout(fig, [1, 2]);
main.ColumnWidth = {330, '1x'};
main.RowHeight = {'1x'};

left = uipanel(main, 'Title', 'Inputs');
left.Layout.Row = 1;
left.Layout.Column = 1;

inputGrid = uigridlayout(left, [16, 2]);
inputGrid.RowHeight = repmat({30}, 1, 16);
inputGrid.ColumnWidth = {145, '1x'};
inputGrid.Padding = [10, 8, 10, 8];

row = 1;
fields = struct();
fields.m = addNumericField('m (kg)', 6.64215544e-26);
fields.q = addNumericField('q (C)', 1.602176634e-19);
fields.U = addNumericField('U (V)', 20000);
fields.L = addNumericField('L (m)', 0.190);
fields.d1 = addNumericField('d1 (m)', 0.01);
fields.d2 = addNumericField('d2 (m)', 0.003);
fields.thetaDeg = addNumericField('theta (deg)', 2);
fields.E = addNumericField('E (V/m)', 1000);
fields.BMin = addNumericField('B_min (T)', 0);
fields.BMax = addNumericField('B_max (T)', 0.1);
fields.scanSamples = addNumericField('Scan samples', 2000);

solveButton = uibutton(inputGrid, ...
    'Text', 'Solve B Range', ...
    'ButtonPushedFcn', @solveCallback);
solveButton.Layout.Row = row;
solveButton.Layout.Column = [1, 2];
row = row + 1;

resultArea = uitextarea(inputGrid, ...
    'Editable', 'off', ...
    'Value', {'Set parameters, then click Solve B Range.'});
resultArea.Layout.Row = [row, 16];
resultArea.Layout.Column = [1, 2];

right = uipanel(main, 'Title', 'Y''Z'' Trajectory');
right.Layout.Row = 1;
right.Layout.Column = 2;

plotGrid = uigridlayout(right, [1, 1]);
plotGrid.Padding = [8, 8, 8, 8];
ax = uiaxes(plotGrid);
grid(ax, 'on');
xlabel(ax, 'y'' (m)');
ylabel(ax, 'z'' (m)');
title(ax, 'Trajectory in flight-tube coordinates');

    function field = addNumericField(labelText, defaultValue)
        label = uilabel(inputGrid, ...
            'Text', labelText, ...
            'HorizontalAlignment', 'right');
        label.Layout.Row = row;
        label.Layout.Column = 1;

        field = uieditfield(inputGrid, 'numeric', ...
            'Value', defaultValue);
        field.Layout.Row = row;
        field.Layout.Column = 2;

        row = row + 1;
    end

    function solveCallback(~, ~)
        p = struct();
        names = fieldnames(fields);
        for n = 1:numel(names)
            p.(names{n}) = fields.(names{n}).Value;
        end
        p.scanSamples = round(p.scanSamples);

        try
            resultArea.Value = {'Solving...'};
            drawnow;
            result = wien_filter_solve_b_range(p);
            resultArea.Value = cellstr(splitlines(string(result.summaryText)));
            plotResult(ax, result);
        catch ME
            resultArea.Value = cellstr(splitlines("Error: " + string(ME.message)));
            cla(ax);
            title(ax, 'No result');
        end
    end
end

function plotResult(ax, result)
p = result.params;
cla(ax);
hold(ax, 'on');
grid(ax, 'on');

plot(ax, [0, p.L], [p.d1 / 2, p.d1 / 2], 'k--', 'LineWidth', 1.0);
plot(ax, [0, p.L], [-p.d1 / 2, -p.d1 / 2], 'k--', 'LineWidth', 1.0);
plot(ax, [p.L, p.L], [-p.d2 / 2, p.d2 / 2], 'r-', 'LineWidth', 4.0);
plot(ax, 0, 0, 'ko', 'MarkerFaceColor', 'k', 'DisplayName', 'entrance');

colors = lines(max(1, numel(result.representatives)));
legendEntries = {'upper wall', 'lower wall', 'detector', 'entrance'};

for k = 1:numel(result.representatives)
    rep = result.representatives(k);
    plot(ax, rep.y, rep.z, ...
        'LineWidth', 1.7, ...
        'Color', colors(k, :));
    plot(ax, p.L, rep.zExit, 'o', ...
        'Color', colors(k, :), ...
        'MarkerFaceColor', colors(k, :));
    legendEntries{end + 1} = sprintf('B center %d', k); %#ok<AGROW>
end

xlabel(ax, 'y'' (m)');
ylabel(ax, 'z'' (m)');
title(ax, 'Valid trajectory representatives');
xlim(ax, [0, p.L]);

yLimit = max([p.d1 / 2, p.d2 / 2, 1e-12]) * 1.25;
for k = 1:numel(result.representatives)
    yLimit = max(yLimit, max(abs(result.representatives(k).z)) * 1.15);
end
ylim(ax, [-yLimit, yLimit]);

if isempty(result.representatives)
    text(ax, 0.5 * p.L, 0, 'No feasible B interval found', ...
        'HorizontalAlignment', 'center');
else
    legend(ax, legendEntries, 'Location', 'best');
end

hold(ax, 'off');
end
