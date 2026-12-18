classdef TutorialView < handle
    %TutorialView - Overview and interactive scenario lesson

    properties (SetAccess = private)
        UIFigure
        TabGroup
        OverviewTab
        ScenarioTab
        ChannelTab
        WaveformTab
        CommunicationTab
        DMRSTab
        CSITab
        SensingTab
        DetectionTab
        TimelineTab
        ConclusionTab
        Controls struct = struct()
        ChannelControls struct = struct()
        WaveformControls struct = struct()
        CommunicationControls struct = struct()
        DMRSControls struct = struct()
        DMRSAxes
        DMRSMetricsTable
        DMRSPilotTable
        CSIControls struct = struct()
        CSIAxes
        CSITable
        SensingControls struct = struct()
        SensingAxes
        SensingSummaryTable
        SensingSliceTable
        DetectionControls struct = struct()
        DetectionAxes
        DetectionPointTable
        DetectionClusterTable
        TimelineControls struct = struct()
        TimelineAxes
        TimelineChartPanels
        TimelineFrameTable
        TimelineTrackTable
        ConclusionControls struct = struct()
        ConclusionTable
        ConclusionText
        ConclusionCards
        SceneAxes
        ChannelAxes
        ChannelSummaryTable
        WaveformAxes
        WaveformPhaseAxes
        WaveformPlotGrid
        WaveformMetricsTable
        CommunicationAxes
        CommunicationSlotTable
        ChannelTask = struct('Fcn',[],'CompleteFcn',[],'ProgressFcn',[], ...
            'Future',[],'Queue',[],'Running',false,'StopRequested',false, ...
            'Generation',0)
        WaveformTask = struct('Fcn',[],'CompleteFcn',[],'ProgressFcn',[], ...
            'Future',[],'Queue',[],'Running',false,'StopRequested',false, ...
            'Generation',0)
        CommunicationTask = struct('Fcn',[],'CompleteFcn',[],'ProgressFcn',[], ...
            'Future',[],'Queue',[],'Running',false,'StopRequested',false, ...
            'Generation',0)
        SensingTask = struct('Fcn',[],'CompleteFcn',[],'ProgressFcn',[], ...
            'Future',[],'Queue',[],'Running',false,'StopRequested',false, ...
            'Generation',0)
        DetectionTask = struct('Fcn',[],'CompleteFcn',[],'ProgressFcn',[], ...
            'Future',[],'Queue',[],'Running',false,'StopRequested',false, ...
            'Generation',0)
        TimelineTask = struct('Fcn',[],'CompleteFcn',[],'ProgressFcn',[], ...
            'Future',[],'Queue',[],'Running',false,'StopRequested',false, ...
            'Generation',0)
        TruthTable
        PathTable
        ViewModel
        ResetAllButton
        TabResetButtons
    end

    properties (Access = private)
        Listeners = event.listener.empty
        StatusLabel
        GeometryLabel
        DefaultPresetHelpText string = ""
        LessonTitles
        ChannelStatusLabel
        ChannelExplanation
        WaveformStatusLabel
        WaveformContextLabel
        WaveformExplanation
        CommunicationStatusLabel
        CommunicationDetailsLabel
        CommunicationExplanation
        CommunicationDisplayBusy logical = false
        DMRSStatusLabel
        DMRSExplanation
        CSIStatusLabel
        CSIDimensionsLabel
        CSISampleLabel
        CSIExplanation
        SensingStatusLabel
        SensingDimensionsLabel
        SensingExplanation
        DetectionStatusLabel
        DetectionDetailsLabel
        DetectionExplanation
        TimelineStatusLabel
        TimelineDetailsLabel
        TimelinePlaying logical = false
        ConclusionSourceLabel
        ConclusionConfiguration
        ConclusionTakeaways
        ProcessPool
        RootLayout
        NavigationLayout
        NavigationTitle
        NavigationIntroduction
        NavigationButtons
        NavigationSelector
        ControlsToggle
        ResponsiveGrids cell = {}
        ResponsivePanels cell = {}
        UpdatingLayout logical = false
        LastLayoutSize double = [NaN NaN]
        LastControlsVisibility double = NaN
        ExecutionMode string = "auto"
        UseClientExecution logical = false
        ClientTaskName string = ""
        ClientDispatcherRunning logical = false
        ClientTaskQueue cell = {}
        DefaultControlValues struct = struct()
        ResetEpoch double = 0
        TaskResetIndices struct = struct()
        TaskResetGenerations struct = struct()
    end

    methods
        function obj = TutorialView(vm,windowSize,executionMode)
            arguments
                vm (1,1) isacTutorial.ViewModels.ScenarioViewModel
                windowSize (1,2) double {mustBeFinite,mustBePositive} = [1100 600]
                executionMode (1,1) string {mustBeMember(executionMode,["auto","client","process"])} = "auto"
            end
            obj.ViewModel = vm;
            obj.ExecutionMode = executionMode;
            appName = getenv('MW_DDUX_APP_NAME');
            obj.UseClientExecution = executionMode=="client" || ...
                (executionMode=="auto" && strcmp(appName,'MATLAB_ONLINE'));
            screenSize = get(groot,'ScreenSize');
            % MATLAB Online's server screen can exceed the browser viewport.
            windowWidth = min(windowSize(1),max(640,screenSize(3)-80));
            windowHeight = min(windowSize(2),max(420,screenSize(4)-80));
            obj.UIFigure = uifigure('Name','Pre-6G Prototyping: Integrated Sensing and Communication', ...
                'Position',[20 20 windowWidth windowHeight],'Visible','off', ...
                'AutoResizeChildren','off', ...
                'CloseRequestFcn',@(~,~) delete(obj));
            constructionCleanup = onCleanup(@() obj.cleanupConstruction());
            root = uigridlayout(obj.UIFigure,[3 1]);
            obj.RootLayout = root;
            root.RowHeight = {76,'1x',32};
            root.Padding = [12 8 12 8];
            header = uigridlayout(root,[2 7]);
            obj.NavigationLayout = header;
            header.Layout.Row = 1;
            header.ColumnWidth = {150,95,'1x','1x','1x','1x','1x'};
            header.RowSpacing = 6;
            header.Padding = [0 0 0 0];
            label = uilabel(header,'Text','Pre-6G ISAC', ...
                'FontSize',19,'FontWeight','bold');
            label.Layout.Row = [1 2]; label.Layout.Column = 1;
            obj.NavigationTitle = label;
            button = uibutton(header,'Text','Introduction', ...
                'ButtonPushedFcn',@(~,~) obj.openOverview());
            button.Layout.Row = 1; button.Layout.Column = 2;
            obj.NavigationIntroduction = button;
            obj.ControlsToggle = uicheckbox(header,'Text','Controls', ...
                'Value',windowWidth>=1050, ...
                'Tooltip','Show or hide lesson controls to give the plots more space.', ...
                'ValueChangedFcn',@(~,~) obj.resizeLayout());
            obj.ControlsToggle.Layout.Row = 2; obj.ControlsToggle.Layout.Column = 2;
            names = {'Scenario','Channel','Waveform','Receiver','RS / DM-RS', ...
                'CSI','Sensing','CFAR','Tracks','Conclusion'};
            for k = 1:10
                button = uibutton(header,'Text',sprintf('Step %d: %s',k,names{k}), ...
                    'ButtonPushedFcn',@(~,~) obj.openLesson(k));
                button.Layout.Row = ceil(k/5); button.Layout.Column = mod(k-1,5)+3;
                if k==1, obj.NavigationButtons = button; else, obj.NavigationButtons(k) = button; end
            end
            items = cell(1,10);
            for k = 1:10, items{k} = sprintf('%02d  %s',k,names{k}); end
            obj.NavigationSelector = uidropdown(header,'Items',items,'Visible','off', ...
                'Tooltip','Open any tutorial step.', ...
                'ValueChangedFcn',@(~,~) obj.compactNavigationChanged());
            obj.NavigationSelector.Layout.Row = 1; obj.NavigationSelector.Layout.Column = [3 6];
            obj.TabGroup = uitabgroup(root);
            obj.TabGroup.Layout.Row = 2;
            obj.OverviewTab = uitab(obj.TabGroup,'Title','Introduction');
            obj.ScenarioTab = uitab(obj.TabGroup,'Title','01 Physical scenario');
            obj.ChannelTab = uitab(obj.TabGroup,'Title','02 Channel setup');
            obj.WaveformTab = uitab(obj.TabGroup,'Title','03 Pre-6G waveform');
            obj.CommunicationTab = uitab(obj.TabGroup,'Title','04 Communication first');
            obj.DMRSTab = uitab(obj.TabGroup,'Title','05 Reference signals and sensing limits');
            obj.CSITab = uitab(obj.TabGroup,'Title','06 CSI explorer');
            obj.SensingTab = uitab(obj.TabGroup,'Title','07 Sensing processing');
            obj.DetectionTab = uitab(obj.TabGroup,'Title','08 CFAR and DBSCAN');
            obj.TimelineTab = uitab(obj.TabGroup,'Title','09 Frames and tracks');
            obj.ConclusionTab = uitab(obj.TabGroup,'Title','10 Summary and conclusion');
            obj.buildOverview();
            obj.buildScenario();
            obj.buildChannel();
            obj.buildWaveform();
            obj.buildCommunication();
            obj.buildDMRS();
            obj.buildCSI();
            obj.buildSensing();
            obj.buildDetection();
            obj.buildTimeline();
            obj.buildConclusion();
            obj.addTabResetButtons();
            obj.ChannelTask.Fcn = @isacTutorial.Models.ChannelModel.generate;
            obj.ChannelTask.CompleteFcn = @obj.onChannelComplete;
            obj.ChannelTask.ProgressFcn = @obj.onChannelProgress;
            obj.WaveformTask.Fcn = @isacTutorial.Models.WaveformModel.generate;
            obj.WaveformTask.CompleteFcn = @obj.onWaveformComplete;
            obj.WaveformTask.ProgressFcn = @obj.onWaveformProgress;
            obj.CommunicationTask.Fcn = @isacTutorial.Models.CommunicationModel.receive;
            obj.CommunicationTask.CompleteFcn = @obj.onCommunicationComplete;
            obj.CommunicationTask.ProgressFcn = @obj.onCommunicationProgress;
            obj.SensingTask.Fcn = @isacTutorial.Models.SensingModel.process;
            obj.SensingTask.CompleteFcn = @obj.onSensingComplete;
            obj.SensingTask.ProgressFcn = @obj.onSensingProgress;
            obj.DetectionTask.Fcn = @isacTutorial.Models.DetectionModel.process;
            obj.DetectionTask.CompleteFcn = @obj.onDetectionComplete;
            obj.DetectionTask.ProgressFcn = @obj.onDetectionProgress;
            obj.TimelineTask.Fcn = @isacTutorial.Models.TimelineModel.advance;
            obj.TimelineTask.CompleteFcn = @obj.onTimelineComplete;
            obj.TimelineTask.ProgressFcn = @obj.onTimelineProgress;
            footer=uigridlayout(root,[1 2]); footer.Layout.Row=3;
            footer.ColumnWidth={'1x',150}; footer.Padding=[0 0 0 0];
            obj.StatusLabel = uilabel(footer,'Text','');
            obj.StatusLabel.Layout.Column=1;
            obj.ResetAllButton=uibutton(footer,'Text','Reset all settings', ...
                'Tooltip','Restore every tab to defaults and clear generated results and tracks.', ...
                'ButtonPushedFcn',@(~,~) obj.resetAllSettings());
            obj.ResetAllButton.Layout.Column=2;
            obj.Listeners(1) = addlistener(vm,'State','PostSet', ...
                @(~,~) obj.render());
            obj.Listeners(2) = addlistener(vm,'Status','PostSet', ...
                @(~,~) obj.updateStatus());
            obj.Listeners(3) = addlistener(vm,'ChannelSettings','PostSet', ...
                @(~,~) obj.renderChannel());
            obj.Listeners(4) = addlistener(vm,'ChannelPreview','PostSet', ...
                @(~,~) obj.renderChannel());
            obj.Listeners(5) = addlistener(vm,'ChannelStatus','PostSet', ...
                @(~,~) obj.renderChannel());
            obj.Listeners(6) = addlistener(vm,'ChannelBusy','PostSet', ...
                @(~,~) obj.renderChannel());
            obj.Listeners(7) = addlistener(vm,'WaveformSettings','PostSet', ...
                @(~,~) obj.renderWaveform());
            obj.Listeners(8) = addlistener(vm,'WaveformPreview','PostSet', ...
                @(~,~) obj.renderWaveform());
            obj.Listeners(9) = addlistener(vm,'WaveformGenerated','PostSet', ...
                @(~,~) obj.renderWaveform());
            obj.Listeners(10) = addlistener(vm,'WaveformStatus','PostSet', ...
                @(~,~) obj.renderWaveform());
            obj.Listeners(11) = addlistener(vm,'WaveformBusy','PostSet', ...
                @(~,~) obj.renderWaveform());
            obj.Listeners(12) = addlistener(vm,'CommunicationSettings','PostSet', ...
                @(~,~) obj.renderCommunication());
            obj.Listeners(13) = addlistener(vm,'CommunicationResult','PostSet', ...
                @(~,~) obj.renderCommunication());
            obj.Listeners(14) = addlistener(vm,'CommunicationStatus','PostSet', ...
                @(~,~) obj.renderCommunication());
            obj.Listeners(15) = addlistener(vm,'CommunicationBusy','PostSet', ...
                @(~,~) obj.renderCommunication());
            obj.Listeners(16) = addlistener(vm,'WaveformPreview','PostSet', ...
                @(~,~) obj.renderDMRS());
            obj.Listeners(17) = addlistener(vm,'WaveformStatus','PostSet', ...
                @(~,~) obj.renderDMRS());
            obj.Listeners(18) = addlistener(vm,'WaveformBusy','PostSet', ...
                @(~,~) obj.renderDMRS());
            obj.Listeners(19) = addlistener(vm,'CommunicationResult','PostSet', ...
                @(~,~) obj.renderCSI());
            obj.Listeners(20) = addlistener(vm,'CommunicationStatus','PostSet', ...
                @(~,~) obj.updateCSIStatus());
            obj.Listeners(21) = addlistener(vm,'CommunicationBusy','PostSet', ...
                @(~,~) obj.updateCSIStatus());
            obj.Listeners(22) = addlistener(vm,'WaveformGenerated','PostSet', ...
                @(~,~) obj.renderCSI());
            obj.Listeners(23) = addlistener(vm,'SensingResult','PostSet', ...
                @(~,~) obj.renderSensing());
            obj.Listeners(24) = addlistener(vm,'SensingSettings','PostSet', ...
                @(~,~) obj.renderSensing());
            obj.Listeners(25) = addlistener(vm,'SensingStatus','PostSet', ...
                @(~,~) obj.updateSensingStatus());
            obj.Listeners(26) = addlistener(vm,'SensingBusy','PostSet', ...
                @(~,~) obj.updateSensingStatus());
            obj.Listeners(27) = addlistener(vm,'CommunicationResult','PostSet', ...
                @(~,~) obj.updateSensingStatus());
            obj.Listeners(28) = addlistener(vm,'DetectionResult','PostSet', ...
                @(~,~) obj.renderDetection());
            obj.Listeners(29) = addlistener(vm,'DetectionSettings','PostSet', ...
                @(~,~) obj.renderDetection());
            obj.Listeners(30) = addlistener(vm,'DetectionStatus','PostSet', ...
                @(~,~) obj.updateDetectionStatus());
            obj.Listeners(31) = addlistener(vm,'DetectionBusy','PostSet', ...
                @(~,~) obj.updateDetectionStatus());
            obj.Listeners(32) = addlistener(vm,'SensingResult','PostSet', ...
                @(~,~) obj.updateDetectionStatus());
            obj.Listeners(33) = addlistener(vm,'TimelineFrames','PostSet', ...
                @(~,~) obj.onTimelineFramesChanged());
            obj.Listeners(34) = addlistener(vm,'TimelineSettings','PostSet', ...
                @(~,~) obj.renderTimeline());
            obj.Listeners(35) = addlistener(vm,'TimelineStatus','PostSet', ...
                @(~,~) obj.updateTimelineStatus());
            obj.Listeners(36) = addlistener(vm,'TimelineBusy','PostSet', ...
                @(~,~) obj.updateTimelineStatus());
            obj.Listeners(37) = addlistener(vm,'WaveformGenerated','PostSet', ...
                @(~,~) obj.updateTimelineStatus());
            summaryProperties = {'State','ChannelSettings','WaveformPreview','WaveformGenerated', ...
                'CommunicationResult','SensingResult','DetectionResult','TimelineFrames', ...
                'TimelineSettings','SensingSettings','DetectionSettings'};
            for k = 1:numel(summaryProperties)
                obj.Listeners(37+k) = addlistener(vm,summaryProperties{k},'PostSet', ...
                    @(~,~) obj.renderConclusion());
            end
            obj.Listeners(end+1) = addlistener(vm,'WaveformGenerated','PostSet', ...
                @(~,~) obj.renderCommunication());
            obj.render();
            obj.renderDMRS();
            obj.renderCSI();
            obj.renderSensing();
            obj.renderDetection();
            obj.renderTimeline();
            obj.renderConclusion();
            obj.updateStatus();
            obj.initializeResponsiveLayout();
            obj.UIFigure.SizeChangedFcn = @(~,~) obj.resizeLayout();
            obj.TabGroup.SelectionChangedFcn = @(~,~) obj.syncCompactNavigation();
            obj.captureControlDefaults();
            obj.resizeLayout();
            obj.TabGroup.SelectedTab = obj.OverviewTab;
            obj.UIFigure.Visible = 'on';
            clear constructionCleanup;
        end

        function openScenario(obj)
            obj.TabGroup.SelectedTab = obj.ScenarioTab;
        end

        function openOverview(obj)
            obj.TabGroup.SelectedTab = obj.OverviewTab;
        end

        function captureControlDefaults(obj)
            groups={'Controls','ChannelControls','WaveformControls','CommunicationControls', ...
                'DMRSControls','CSIControls','SensingControls','DetectionControls','TimelineControls','ConclusionControls'};
            for group=string(groups)
                controls=obj.(group);
                for name=string(fieldnames(controls)).'
                    component=controls.(name);
                    if isobject(component) && isscalar(component) && isprop(component,'Value')
                        state=struct(); state.Value=component.Value;
                        if isprop(component,'Items'), state.Items=component.Items; end
                        if isprop(component,'Limits'), state.Limits=component.Limits; end
                        obj.DefaultControlValues.(group).(name)=state;
                    end
                end
            end
        end

        function resetAllSettings(obj)
            obj.ResetEpoch=obj.ResetEpoch+1;
            obj.TimelinePlaying=false; obj.ClientTaskQueue={};
            names={'ChannelTask','WaveformTask','CommunicationTask','SensingTask','DetectionTask','TimelineTask'};
            for name=string(names)
                obj.cancelBackground(char(name));
                task=obj.(name); task.Generation=task.Generation+1;
                task.Future=[]; task.Queue=[]; task.Running=false;
                obj.(name)=task;
                obj.TaskResetIndices.(name)=0;
                obj.TaskResetGenerations.(name)=task.Generation;
            end
            enabled=[obj.Listeners.Enabled];
            for n=1:numel(obj.Listeners), obj.Listeners(n).Enabled=false; end
            cleanup=onCleanup(@() obj.restoreListenerStates(enabled));
            obj.ViewModel.resetAll();
            for group=string(fieldnames(obj.DefaultControlValues)).'
                defaults=obj.DefaultControlValues.(group); controls=obj.(group);
                for name=string(fieldnames(defaults)).'
                    state=defaults.(name); component=controls.(name);
                    if isfield(state,'Items'), component.Items=state.Items; end
                    if isfield(state,'Limits')
                        component.Limits=[min(component.Limits(1),state.Limits(1)), ...
                            max(component.Limits(2),state.Limits(2))];
                    end
                    component.Value=state.Value;
                    if isfield(state,'Limits'), component.Limits=state.Limits; end
                end
            end
            clear cleanup;
            obj.CommunicationDisplayBusy=false;
            obj.Controls.PresetHelp.Text = char(obj.DefaultPresetHelpText);
            obj.render(); obj.renderDMRS(); obj.renderCSI(); obj.renderSensing();
            obj.renderDetection(); obj.renderTimeline(); obj.renderConclusion(); obj.updateStatus();
            obj.TabGroup.SelectedTab=obj.OverviewTab;
        end

        function restoreListenerStates(obj,enabled)
            if ~isvalid(obj), return; end
            for n=1:min(numel(enabled),numel(obj.Listeners))
                if isvalid(obj.Listeners(n)), obj.Listeners(n).Enabled=enabled(n); end
            end
        end

        function resetTabSettings(obj,index)
            validateattributes(index,{'numeric'},{'scalar','integer','>=',1,'<=',10});
            groups={'Controls','ChannelControls','WaveformControls','CommunicationControls', ...
                'DMRSControls','CSIControls','SensingControls','DetectionControls','TimelineControls','ConclusionControls'};
            tasks={{'ChannelTask','WaveformTask','CommunicationTask','SensingTask','DetectionTask','TimelineTask'}, ...
                {'ChannelTask','CommunicationTask','SensingTask','DetectionTask','TimelineTask'}, ...
                {'WaveformTask','CommunicationTask','SensingTask','DetectionTask','TimelineTask'}, ...
                {'CommunicationTask','SensingTask','DetectionTask','TimelineTask'}, ...
                {'WaveformTask','CommunicationTask','SensingTask','DetectionTask','TimelineTask'}, {}, ...
                {'SensingTask','DetectionTask','TimelineTask'}, {'DetectionTask','TimelineTask'}, {'TimelineTask'}, {}};
            affected=tasks{index};
            for name=string(affected)
                obj.cancelBackground(char(name));
                task=obj.(name); task.Generation=task.Generation+1;
                task.Future=[]; task.Queue=[]; task.Running=false; obj.(name)=task;
                obj.TaskResetIndices.(name)=index;
                obj.TaskResetGenerations.(name)=task.Generation;
            end
            if ismember('TimelineTask',affected), obj.TimelinePlaying=false; end
            if index==4, obj.CommunicationDisplayBusy=false; end
            keep=true(size(obj.ClientTaskQueue));
            for n=1:numel(keep)
                entry=obj.ClientTaskQueue{n}; keep(n)=~ismember(entry{1},affected);
            end
            obj.ClientTaskQueue=obj.ClientTaskQueue(keep);
            enabled=[obj.Listeners.Enabled];
            for n=1:numel(obj.Listeners), obj.Listeners(n).Enabled=false; end
            cleanup=onCleanup(@() obj.restoreListenerStates(enabled));
            obj.ViewModel.resetTabSettings(index);
            obj.restoreControlGroup(groups{index});
            if index==1, obj.Controls.PresetHelp.Text=char(obj.DefaultPresetHelpText); end
            clear cleanup;
            obj.render(); obj.renderDMRS(); obj.renderCSI(); obj.renderSensing();
            obj.renderDetection(); obj.renderTimeline(); obj.renderConclusion(); obj.updateStatus();
            obj.openLesson(index);
        end

        function restoreControlGroup(obj,group)
            defaults=obj.DefaultControlValues.(group); controls=obj.(group);
            for name=string(fieldnames(defaults)).'
                state=defaults.(name); component=controls.(name);
                if isfield(state,'Items'), component.Items=state.Items; end
                if isfield(state,'Limits')
                    component.Limits=[min(component.Limits(1),state.Limits(1)), ...
                        max(component.Limits(2),state.Limits(2))];
                end
                component.Value=state.Value;
                if isfield(state,'Limits'), component.Limits=state.Limits; end
            end
        end

        function interrupted = resetInterruptedLaunch(obj,epoch,taskName)
            interrupted=epoch~=obj.(taskName).Generation;
            if interrupted && isfield(obj.TaskResetGenerations,taskName) ...
                    && obj.TaskResetGenerations.(taskName)==obj.(taskName).Generation
                index=obj.TaskResetIndices.(taskName);
                if index==0, obj.resetAllSettings(); else, obj.resetTabSettings(index); end
            end
        end

        function openChannel(obj)
            obj.TabGroup.SelectedTab = obj.ChannelTab;
        end

        function openWaveform(obj)
            obj.TabGroup.SelectedTab = obj.WaveformTab;
        end

        function openCommunication(obj)
            obj.TabGroup.SelectedTab = obj.CommunicationTab;
        end

        function openDMRS(obj)
            obj.TabGroup.SelectedTab = obj.DMRSTab;
        end

        function openCSI(obj)
            obj.TabGroup.SelectedTab = obj.CSITab;
        end

        function openSensing(obj)
            obj.TabGroup.SelectedTab = obj.SensingTab;
        end

        function openDetection(obj)
            obj.TabGroup.SelectedTab = obj.DetectionTab;
        end

        function openTimeline(obj)
            obj.TabGroup.SelectedTab = obj.TimelineTab;
            obj.syncCompactNavigation();
        end

        function openConclusion(obj)
            obj.TabGroup.SelectedTab = obj.ConclusionTab; obj.renderConclusion();
        end

        function openLesson(obj,index)
            tabs = [obj.ScenarioTab obj.ChannelTab obj.WaveformTab obj.CommunicationTab ...
                obj.DMRSTab obj.CSITab obj.SensingTab obj.DetectionTab obj.TimelineTab obj.ConclusionTab];
            obj.TabGroup.SelectedTab = tabs(index);
        end

        function advanceTimeline(obj)
            if obj.TimelineTask.Running, return; end
            epoch=obj.TimelineTask.Generation;
            try
                obj.ensureProcessPool();
                if obj.resetInterruptedLaunch(epoch,'TimelineTask'), return; end
                request = obj.ViewModel.beginTimeline();
                if obj.resetInterruptedLaunch(epoch,'TimelineTask'), return; end
                obj.startBackground('TimelineTask',request);
            catch exception
                obj.TimelinePlaying = false; obj.ViewModel.failTimeline(exception.message);
                uialert(obj.UIFigure,exception.message,'Frame simulation');
            end
        end

        function playTimeline(obj)
            obj.TimelinePlaying = true; obj.advanceTimeline(); obj.updateTimelineStatus();
        end

        function pauseTimeline(obj)
            obj.TimelinePlaying = false; obj.updateTimelineStatus();
        end

        function cancelTimeline(obj)
            obj.TimelinePlaying = false; obj.cancelBackground('TimelineTask');
            obj.ViewModel.failTimeline('Current frame cancelled. Completed frames are retained.');
        end

        function runDetection(obj)
            if obj.DetectionTask.Running, return; end
            epoch=obj.DetectionTask.Generation;
            try
                obj.ensureProcessPool();
                if obj.resetInterruptedLaunch(epoch,'DetectionTask'), return; end
                request = obj.ViewModel.beginDetection();
                if obj.resetInterruptedLaunch(epoch,'DetectionTask'), return; end
                obj.startBackground('DetectionTask',request.Input,request.Settings,request.Revision);
            catch exception
                obj.ViewModel.failDetection(exception.message);
                uialert(obj.UIFigure,exception.message,'CFAR and DBSCAN');
            end
        end

        function cancelDetection(obj)
            obj.cancelBackground('DetectionTask');
            obj.ViewModel.failDetection('CFAR and DBSCAN cancelled.');
        end

        function processSensing(obj)
            if obj.SensingTask.Running, return; end
            epoch=obj.SensingTask.Generation;
            try
                obj.ensureProcessPool();
                if obj.resetInterruptedLaunch(epoch,'SensingTask'), return; end
                request = obj.ViewModel.beginSensing();
                if obj.resetInterruptedLaunch(epoch,'SensingTask'), return; end
                obj.startBackground('SensingTask',request.CSI,request.Parameters, ...
                    request.Waveform,request.Settings,request.Signature,request.Revision);
            catch exception
                obj.ViewModel.failSensing(exception.message);
                uialert(obj.UIFigure,exception.message,'Sensing processing');
            end
        end

        function cancelSensing(obj)
            obj.cancelBackground('SensingTask');
            obj.ViewModel.failSensing('Sensing processing cancelled.');
        end

        function generateChannelPreview(obj)
            epoch=obj.ChannelTask.Generation;
            if obj.ChannelTask.Running
                return;
            end
            try
                obj.ensureProcessPool();
                if obj.resetInterruptedLaunch(epoch,'ChannelTask'), return; end
                request = obj.ViewModel.beginChannelGeneration();
                if obj.resetInterruptedLaunch(epoch,'ChannelTask'), return; end
                obj.startBackground('ChannelTask',request.Parameters,request.Settings);
            catch exception
                obj.ViewModel.failChannelGeneration(exception.message);
                uialert(obj.UIFigure,exception.message,'Channel generation');
            end
        end

        function cancelChannelPreview(obj)
            obj.cancelBackground('ChannelTask');
            obj.ViewModel.failChannelGeneration('Channel generation cancelled.');
        end

        function generateWaveformPreview(obj)
            epoch=obj.WaveformTask.Generation;
            if obj.WaveformTask.Running
                return;
            end
            try
                obj.ensureProcessPool();
                if obj.resetInterruptedLaunch(epoch,'WaveformTask'), return; end
                request = obj.ViewModel.beginWaveformGeneration();
                if obj.resetInterruptedLaunch(epoch,'WaveformTask'), return; end
                obj.startBackground('WaveformTask',request.Settings,request.Parameters);
            catch exception
                obj.ViewModel.failWaveformGeneration(exception.message);
                uialert(obj.UIFigure,exception.message,'Waveform generation');
            end
        end

        function cancelWaveformPreview(obj)
            obj.cancelBackground('WaveformTask');
            obj.ViewModel.failWaveformGeneration('Waveform generation cancelled.');
        end

        function runCommunication(obj)
            epoch=obj.CommunicationTask.Generation;
            if obj.CommunicationTask.Running
                return;
            end
            try
                obj.ensureProcessPool();
                if obj.resetInterruptedLaunch(epoch,'CommunicationTask'), return; end
                request = obj.ViewModel.beginCommunication();
                if obj.resetInterruptedLaunch(epoch,'CommunicationTask'), return; end
                obj.startBackground('CommunicationTask',request.Waveform, ...
                    request.Parameters,request.ChannelSettings,request.Settings,request.Capture);
            catch exception
                obj.ViewModel.failCommunication(exception.message);
                uialert(obj.UIFigure,exception.message,'Communication receiver');
            end
        end

        function cancelCommunication(obj)
            obj.cancelBackground('CommunicationTask');
            obj.ViewModel.failCommunication('Receiver run cancelled.');
        end

        function delete(obj)
            obj.cleanupBackground();
            delete(obj.Listeners);
            if ~isempty(obj.UIFigure) && isvalid(obj.UIFigure)
                obj.UIFigure.CloseRequestFcn = [];
                delete(obj.UIFigure);
            end
            if ~isempty(obj.ViewModel) && isvalid(obj.ViewModel)
                delete(obj.ViewModel);
            end
        end
    end

    methods (Access = private)
        function addTabResetButtons(obj)
            tabs=[obj.ScenarioTab obj.ChannelTab obj.WaveformTab obj.CommunicationTab ...
                obj.DMRSTab obj.CSITab obj.SensingTab obj.DetectionTab obj.TimelineTab obj.ConclusionTab];
            for index=1:numel(tabs)
                panels=findobj(tabs(index).Children(1).Children,'flat','Type','uipanel');
                side=panels(1).Children(1);
                children=side.Children;
                for n=1:numel(children), children(n).Layout.Row=children(n).Layout.Row+1; end
                side.RowHeight=[{32} side.RowHeight];
                button=uibutton(side,'Text','Reset settings', ...
                    'Tooltip','Restore this tab to defaults; dependent results are cleared.', ...
                    'Tag',sprintf('ResetTab%02d',index), ...
                    'ButtonPushedFcn',@(~,~) obj.resetTabSettings(index));
                button.Layout.Row=1;
                if isscalar(side.ColumnWidth), button.Layout.Column=1;
                else, button.Layout.Column=[1 numel(side.ColumnWidth)]; end
                if index==1, obj.TabResetButtons=button; else, obj.TabResetButtons(end+1)=button; end
            end
        end

        function initializeResponsiveLayout(obj)
            tabs = [obj.ScenarioTab obj.ChannelTab obj.WaveformTab obj.CommunicationTab ...
                obj.DMRSTab obj.CSITab obj.SensingTab obj.DetectionTab obj.TimelineTab obj.ConclusionTab];
            for n = 1:numel(tabs)
                main = tabs(n).Children(1);
                obj.ResponsiveGrids{n} = main;
                children = main.Children;
                for k = 1:numel(children)
                    if isa(children(k),'matlab.ui.container.Panel')
                        obj.ResponsivePanels{n} = children(k);
                        break;
                    end
                end
            end
            % Tighter spacing preserves numeric toolbar controls at the
            % smaller browser-friendly width without changing their values.
            grids = findall(obj.UIFigure,'Type','uigridlayout');
            for n = 1:numel(grids)
                if isscalar(grids(n).RowHeight) && numel(grids(n).ColumnWidth)>2
                    grids(n).ColumnSpacing = 6;
                end
            end
        end

        function resizeLayout(obj)
            if obj.UpdatingLayout || isempty(obj.RootLayout) || ~isvalid(obj.UIFigure), return; end
            position = obj.UIFigure.Position;
            windowDimensions = position(3:4);
            visible = double(obj.ControlsToggle.Value);
            if isequal(windowDimensions,obj.LastLayoutSize) && visible==obj.LastControlsVisibility, return; end
            obj.UpdatingLayout = true;
            cleanup = onCleanup(@() obj.finishLayoutUpdate());
            compact = position(3)<1050;
            if compact
                obj.RootLayout.RowHeight = {44,'1x',28};
                obj.NavigationLayout.RowHeight = {'1x',0};
                obj.NavigationLayout.ColumnWidth = {130,95,'1x','1x','1x','1x',95};
                obj.NavigationTitle.Layout.Row = 1;
                obj.ControlsToggle.Layout.Row = 1; obj.ControlsToggle.Layout.Column = 7;
                obj.NavigationSelector.Visible = 'on';
            else
                obj.RootLayout.RowHeight = {76,'1x',28};
                obj.NavigationLayout.RowHeight = {'1x','1x'};
                obj.NavigationLayout.ColumnWidth = {150,95,'1x','1x','1x','1x','1x'};
                obj.NavigationTitle.Layout.Row = [1 2];
                obj.ControlsToggle.Layout.Row = 2; obj.ControlsToggle.Layout.Column = 2;
                obj.NavigationSelector.Visible = 'off';
            end
            for n = 1:numel(obj.NavigationButtons)
                obj.NavigationButtons(n).Visible = obj.onOff(~compact);
            end
            sidebarWidth = max(260,min(330,round(position(3)*0.27)));
            headerHeight = 76; if compact, headerHeight = 44; end
            lessonHeight = max(560,position(4)-headerHeight-136);
            for n = 1:numel(obj.ResponsiveGrids)
                main = obj.ResponsiveGrids{n}; panel = obj.ResponsivePanels{n};
                main.Scrollable = 'on';
                main.RowHeight = {lessonHeight};
                if obj.ControlsToggle.Value
                    plotWidth = max(760,position(3)-sidebarWidth-54);
                    main.ColumnWidth = {sidebarWidth,plotWidth}; panel.Visible = 'on';
                else
                    panel.Visible = 'off';
                    main.ColumnWidth = {0,max(760,position(3)-54)};
                end
            end
            overview = obj.OverviewTab.Children(1);
            overview.Scrollable = 'on';
            overview.ColumnWidth = {max(960,position(3)-44)};
            overview.RowHeight = {56,max(740,lessonHeight-66)};
            children = overview.Children;
            for n = 1:numel(children)
                if isa(children(n),'matlab.ui.container.GridLayout')
                    children(n).Scrollable = 'off';
                end
            end
            obj.syncCompactNavigation();
            obj.LastLayoutSize = windowDimensions; obj.LastControlsVisibility = visible;
            clear cleanup;
        end

        function finishLayoutUpdate(obj)
            obj.UpdatingLayout = false;
        end

        function compactNavigationChanged(obj)
            selected = obj.NavigationSelector.Value;
            obj.openLesson(str2double(selected(1:2)));
        end

        function syncCompactNavigation(obj)
            if isempty(obj.NavigationSelector) || ~isvalid(obj.NavigationSelector), return; end
            tabs = [obj.ScenarioTab obj.ChannelTab obj.WaveformTab obj.CommunicationTab ...
                obj.DMRSTab obj.CSITab obj.SensingTab obj.DetectionTab obj.TimelineTab obj.ConclusionTab];
            selected = find(tabs==obj.TabGroup.SelectedTab,1);
            if ~isempty(selected), obj.NavigationSelector.Value = obj.NavigationSelector.Items{selected}; end
        end

        function buildOverview(obj)
            obj.LessonTitles = {'Physical scenario setup','Channel setup', ...
                'Pre-6G waveform exploration','Communication first', ...
                'Reference signals and sensing limits','CSI for sensing', ...
                'Sensing processing','CFAR and DBSCAN', ...
                'Communication and sensing updates','Summary and conclusion'};
            descriptions = {
                'Place the transmitting base station, receiving UE, and UAVs.'
                'Explore sensing modes, UMi propagation, LOS, multipath, and power.'
                'Generate an exploration waveform; compare bandwidth, grid, and spectrum with NR.'
                'Receive one frame, recover data, and compare constellations.'
                'Compare NR-derived reference patterns and their delay and Doppler limits.'
                'Inspect channel magnitude and phase using selectable 2D slices.'
                'Suppress background, scan AoD/range/AoA, and combine energies.'
                'Detect strong range-angle cells and group them into measurements.'
                'Advance frames and update constellations, maps, and UAV tracks.'
                'Review the shared workflow, assumptions, limitations, and results.'};
            layout = uigridlayout(obj.OverviewTab,[2 1]);
            layout.RowHeight = {56,'1x'};
            uilabel(layout,'Text', ...
                ['Prototype integrated sensing and communication with the 6G Exploration Library. ' ...
                 'Begin with communication, then reuse channel estimates for sensing. ' ...
                 'Compare exploratory bandwidths with the NR profile, one tab at a time.'], ...
                'WordWrap','on','FontSize',14);
            lessonList = uigridlayout(layout,[11 4]);
            lessonList.RowHeight = [{28},repmat({58},1,10)];
            lessonList.ColumnWidth = {48,250,'1x',82};
            lessonList.Scrollable = 'on';
            label = uilabel(lessonList,'Text','Tab','FontWeight','bold');
            label.Layout.Row = 1;
            label.Layout.Column = 2;
            label = uilabel(lessonList,'Text','What you will explore','FontWeight','bold');
            label.Layout.Row = 1;
            label.Layout.Column = 3;
            label = uilabel(lessonList,'Text','Status','FontWeight','bold');
            label.Layout.Row = 1;
            label.Layout.Column = 4;
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            for k = 1:numel(obj.LessonTitles)
                icon = uiimage(lessonList,'ImageSource',fullfile(projectRoot, ...
                    'assets','isacTutorial',sprintf('intro%02d.png',k)));
                icon.Layout.Row = k+1;
                icon.Layout.Column = 1;
                label = uilabel(lessonList,'Text',sprintf('%02d  %s', ...
                    k,obj.LessonTitles{k}), ...
                    'FontWeight','bold','FontSize',14,'WordWrap','on');
                label.Layout.Row = k+1;
                label.Layout.Column = 2;
                label = uilabel(lessonList,'Text',descriptions{k},'WordWrap','on');
                label.Layout.Row = k+1;
                label.Layout.Column = 3;
                button = uibutton(lessonList,'Text','Planned','Enable','off');
                button.Layout.Row = k+1;
                button.Layout.Column = 4;
                if k == 1
                    button.Text = 'Open';
                    button.Enable = 'on';
                    button.ButtonPushedFcn = @(~,~) obj.openScenario();
                elseif k == 2
                    button.Text = 'Open';
                    button.Enable = 'on';
                    button.ButtonPushedFcn = @(~,~) obj.openChannel();
                elseif k == 3
                    button.Text = 'Open';
                    button.Enable = 'on';
                    button.ButtonPushedFcn = @(~,~) obj.openWaveform();
                elseif k == 4
                    button.Text = 'Open';
                    button.Enable = 'on';
                    button.ButtonPushedFcn = @(~,~) obj.openCommunication();
                elseif k == 5
                    button.Text = 'Open';
                    button.Enable = 'on';
                    button.ButtonPushedFcn = @(~,~) obj.openDMRS();
                elseif k == 6
                    button.Text = 'Open';
                    button.Enable = 'on';
                    button.ButtonPushedFcn = @(~,~) obj.openCSI();
                elseif k == 7
                    button.Text = 'Open';
                    button.Enable = 'on';
                    button.ButtonPushedFcn = @(~,~) obj.openSensing();
                elseif k == 8
                    button.Text = 'Open';
                    button.Enable = 'on';
                    button.ButtonPushedFcn = @(~,~) obj.openDetection();
                elseif k == 9
                    button.Text = 'Open'; button.Enable = 'on';
                    button.ButtonPushedFcn = @(~,~) obj.openTimeline();
                elseif k == 10
                    button.Text = 'Open'; button.Enable = 'on';
                    button.ButtonPushedFcn = @(~,~) obj.openConclusion();
                end
            end
        end

        function buildScenario(obj)
            main = uigridlayout(obj.ScenarioTab,[1 2]);
            main.ColumnWidth = {330,'1x'};
            panel = uipanel(main,'Title','Experiment controls');
            side = uigridlayout(panel,[15 2]);
            side.ColumnWidth = {'1x','1x'};
            side.RowHeight = {28,34,94,126,28,28,44,28,28,28,28,28,32,30,200};
            side.Scrollable = 'on';
            presets = uigridlayout(side,[1 3]); presets.Padding = [0 0 0 0];
            presets.Layout.Row = 2; presets.Layout.Column = [1 2];
            presets.ColumnSpacing = 4;
            presetNames = {'Range','Angle','Combined'};
            presetLabels = {'Range test','Angle test','Combined test'};
            presetTips = {'Two static UAVs close in range, at the same angle.', ...
                'Two static UAVs close in angle, at the same excess range.', ...
                'Two static UAVs close in both range and angle.'};
            for n = 1:3
                uibutton(presets,'Text',presetLabels{n},'FontSize',11, ...
                    'Tooltip',presetTips{n}, ...
                    'ButtonPushedFcn',@(~,~) obj.applyResolutionPreset(presetNames{n}));
            end
            obj.Controls.Stations = uitable(side,'Data',[0 0 10;50 60 10], ...
                'ColumnName',{'x (m)','y (m)','z (m)'}, ...
                'ColumnWidth',{60,60,60}, ...
                'RowName',{'Tx base station','Rx UE'}, ...
                'ColumnEditable',[true true true], ...
                'CellEditCallback',@(~,~) obj.parametersChanged());
            obj.Controls.Stations.Layout.Row = 3;
            obj.Controls.Stations.Layout.Column = [1 2];
            label = uilabel(side,'Text','Number of UAV targets');
            label.Layout.Row = 1;
            label.Layout.Column = 1;
            obj.Controls.NumTargets = uidropdown(side, ...
                'Items',cellstr(string(0:3)),'Value','1', ...
                'Tooltip','0: background-only scenario. 1-3: UAV sensing targets.', ...
                'ValueChangedFcn',@(~,~) obj.targetCountChanged());
            obj.Controls.NumTargets.Layout.Row = 1;
            obj.Controls.NumTargets.Layout.Column = 2;
            obj.Controls.Waypoints = uitable(side, ...
                'Data',[25 -5 10;40 30 10], ...
                'ColumnName',{'x (m)','y (m)','z (m)'}, ...
                'ColumnWidth',{60,60,60}, ...
                'RowName',{'UAV 1 start','UAV 1 end'}, ...
                'ColumnEditable',[true true true], ...
                'CellEditCallback',@(~,~) obj.parametersChanged());
            obj.Controls.Waypoints.Layout.Row = 4;
            obj.Controls.Waypoints.Layout.Column = [1 2];
            obj.Controls.Duration = obj.numericControl(side,5, ...
                'Travel duration (s)',[1 10],4);
            obj.Controls.Time = obj.numericControl(side,6, ...
                'Observation time (s)',[0 4],0);
            obj.Controls.TimeSlider = uislider(side,'Limits',[0 4], ...
                'Value',0,'MajorTicks',0:4, ...
                'ValueChangedFcn',@(~,event) obj.timeChanged(event.Value), ...
                'ValueChangingFcn',@(~,event) obj.timeChanged(event.Value));
            obj.Controls.TimeSlider.Layout.Row = 7;
            obj.Controls.TimeSlider.Layout.Column = [1 2];
            obj.Controls.Carrier = obj.numericControl(side,8, ...
                'Carrier frequency (GHz)',[1 100],30);
            label = uilabel(side,'Text','Elements per array');
            label.Layout.Row = 9;
            label.Layout.Column = 1;
            obj.Controls.Antennas = uidropdown(side, ...
                'Items',{'2','4','8','16','32'},'Value','8', ...
                'ValueChangedFcn',@(~,~) obj.parametersChanged());
            obj.Controls.Antennas.Layout.Row = 9;
            obj.Controls.Antennas.Layout.Column = 2;
            obj.Controls.TxBearing = obj.numericControl(side,10, ...
                'Tx bearing (deg)',[0 360],0);
            obj.Controls.RxBearing = obj.numericControl(side,11, ...
                'Rx bearing (deg)',[0 360],270);
            obj.Controls.BackBaffled = uicheckbox(side, ...
                'Text','Back-baffled antenna elements','Value',true, ...
                'ValueChangedFcn',@(~,~) obj.parametersChanged());
            obj.Controls.BackBaffled.Layout.Row = 12;
            obj.Controls.BackBaffled.Layout.Column = [1 2];
            button = uibutton(side,'Text','Reset scenario', ...
                'ButtonPushedFcn',@(~,~) obj.resetScenario());
            button.Layout.Row = 13;
            button.Layout.Column = 1;
            button = uibutton(side,'Text','Export to workspace', ...
                'ButtonPushedFcn',@(~,~) obj.exportScenario());
            button.Layout.Row = 13;
            button.Layout.Column = 2;
            label = uilabel(side,'Text','Preset guidance (run manually)','FontWeight','bold');
            label.Layout.Row = 14; label.Layout.Column = [1 2];
            obj.Controls.PresetHelp = uilabel(side,'Text', ...
                ['Presets position two static UAVs relative to your current Tx/Rx and Rx bearing. ' ...
                 'They disable background suppression to retain static echoes. ' ...
                 'Choose bandwidth in Tab 3 and array size here, then regenerate, receive, and process. ' ...
                 'Multipath and DBSCAN can affect the detected count.'], 'WordWrap','on');
            obj.Controls.PresetHelp.Layout.Row = 15; obj.Controls.PresetHelp.Layout.Column = [1 2];
            obj.DefaultPresetHelpText = string(obj.Controls.PresetHelp.Text);
            content = uigridlayout(main,[6 1]);
            content.Layout.Column = 2;
            content.RowHeight = {54,32,'1x',38,0,0};
            label = uilabel(content,'Text', ...
                ['Step 1: locate Tx, Rx, and the moving UAVs. ' ...
                 'The direct and reflected routes explain bistatic excess range. ' ...
                 'These are ground-truth geometry values, not sensing estimates.'], ...
                'WordWrap','on','FontSize',14);
            label.Layout.Row = 1;
            toolbar = uigridlayout(content,[1 3]);
            toolbar.Layout.Row = 2;
            toolbar.Padding = [0 0 0 0];
            toolbar.ColumnWidth = {'1x',160,230};
            obj.Controls.ShowRoutes = uicheckbox(toolbar, ...
                'Text','Show direct and UAV-reflected routes','Value',true, ...
                'ValueChangedFcn',@(~,~) obj.renderPlot());
            obj.Controls.ShowReadouts = uicheckbox(toolbar, ...
                'Text','Detailed readouts','Value',false, ...
                'ValueChangedFcn',@(~,~) obj.toggleReadouts());
            obj.Controls.View = uidropdown(toolbar, ...
                'Items',{'3D scene','Top-down (x-y)','Antenna element response'}, ...
                'ValueChangedFcn',@(~,~) obj.renderPlot());
            obj.SceneAxes = uiaxes(content);
            obj.SceneAxes.Layout.Row = 3;
            obj.GeometryLabel = uilabel(content,'Text','','WordWrap','on');
            obj.GeometryLabel.Layout.Row = 4;
            obj.TruthTable = uitable(content,'ColumnEditable',false,'Visible','off');
            obj.TruthTable.Layout.Row = 5;
            obj.PathTable = uitable(content,'ColumnEditable',false,'Visible','off');
            obj.PathTable.Layout.Row = 6;
        end

        function field = numericControl(obj,parent,row,labelText,limits,value)
            label = uilabel(parent,'Text',labelText);
            label.Layout.Row = row;
            label.Layout.Column = 1;
            field = uieditfield(parent,'numeric','Limits',limits,'Value',value, ...
                'ValueChangedFcn',@(~,~) obj.parametersChanged());
            field.Layout.Row = row;
            field.Layout.Column = 2;
        end

        function applyResolutionPreset(obj,name)
            if obj.ViewModel.ChannelBusy || obj.ViewModel.WaveformBusy || obj.ViewModel.CommunicationBusy ...
                    || obj.ViewModel.SensingBusy || obj.ViewModel.DetectionBusy || obj.ViewModel.TimelineBusy
                uialert(obj.UIFigure,'Finish or cancel the current simulation before applying a preset.', ...
                    'Simulation in progress');
                return;
            end
            p = isacTutorial.Models.ScenarioModel.resolutionPreset(obj.ViewModel.State.Parameters,name);
            obj.ViewModel.update(p);
            settings = obj.ViewModel.SensingSettings;
            settings.SuppressBackground = false;
            obj.ViewModel.updateSensing(settings);
            switch string(name)
                case "Range"
                    instructions = 'Range: about 3 m apart at +10 degrees. Try nominal 50 then 200 MHz, with 8 elements.';
                case "Angle"
                    instructions = 'Angle: both at 20 m excess range, angles -6/+6 degrees. Try 8 then 16 elements, with 200 MHz.';
                case "Combined"
                    instructions = 'Combined: 20/23 m excess range, angles -3/+3 degrees. Try 50 MHz / 8 elements, then 200 MHz / 32 elements.';
            end
            obj.Controls.PresetHelp.Text = [instructions ...
                ' Static UAVs; background suppression OFF. Bandwidth and array size are unchanged. ' ...
                'Regenerate, receive, then inspect the sensing map. Use Pre-6G for 200 MHz. ' ...
                'Zoom to 14-30 m around the UAVs. Clutter may dominate CFAR; ' ...
                'default DBSCAN radii can merge resolved peaks.'];
        end

        function resetScenario(obj)
            obj.resetTabSettings(1);
        end

        function buildChannel(obj)
            main = uigridlayout(obj.ChannelTab,[1 2]);
            main.ColumnWidth = {330,'1x'};
            panel = uipanel(main,'Title','Channel model settings');
            side = uigridlayout(panel,[15 2]);
            side.ColumnWidth = {'1x','1x'};
            side.RowHeight = {54,28,28,28,28,28,28,28,28,28,36,36,36,100,84};
            side.Scrollable = 'on';
            label = uilabel(side,'Text', ...
                ['Choose target model, Tx/Rx roles, and propagation environment. ' ...
                 'Geometry comes from Tab 1.'], ...
                'WordWrap','on','FontWeight','bold');
            label.Layout.Row = 1;
            label.Layout.Column = [1 2];
            options = isacTutorial.Models.ChannelModel.choices();
            obj.ChannelControls.SensingMode = obj.channelDropdown(side,2, ...
                'Sensing mode',options.SensingMode,'TRP-UE Bistatic', ...
                'TRP: base station. UE: user equipment. Monostatic requires colocated Tx/Rx.');
            obj.ChannelControls.SensingScenario = obj.channelDropdown(side,3, ...
                'Sensing scenario',options.SensingScenario,'ISAC-UAV', ...
                'Selects the statistical target model; trajectories remain as configured in Tab 1.');
            obj.ChannelControls.Environment = obj.channelDropdown(side,4, ...
                'Communication scenario',options.CommunicationScenario,'UMi', ...
                'UMi/UMa: urban. RMa: rural. InH: indoor hotspot. InF: factory. AV: aerial vehicle.');
            obj.ChannelControls.LOS = obj.channelNumeric(side,5, ...
                'LOS probability',[0 1],1);
            obj.ChannelControls.TargetOffset = obj.channelNumeric(side,6, ...
                'Target power offset (dB)',[-20 40],15);
            obj.ChannelControls.BackgroundOffset = obj.channelNumeric(side,7, ...
                'Background offset (dB)',[-20 20],0);
            obj.ChannelControls.Seed = obj.channelNumeric(side,8, ...
                'Random seed',[0 999999],4);
            obj.ChannelControls.Seed.RoundFractionalValues = 'on';
            obj.ChannelControls.Threshold = obj.channelNumeric(side,9, ...
                'Target-path threshold (dB)',[-60 -5],-25);
            label = uilabel(side,'Text','Preview sample rate');
            label.Layout.Row = 10;
            obj.ChannelControls.SampleRate = uilabel(side,'Text','61.44 MHz');
            obj.ChannelControls.SampleRate.Layout.Row = 10;
            obj.ChannelControls.SampleRate.Layout.Column = 2;
            obj.ChannelControls.Generate = uibutton(side, ...
                'Text','Generate realization', ...
                'ButtonPushedFcn',@(~,~) obj.generateChannelPreview());
            obj.ChannelControls.Generate.Layout.Row = 11;
            obj.ChannelControls.Generate.Layout.Column = [1 2];
            obj.ChannelControls.Cancel = uibutton(side,'Text','Cancel generation', ...
                'Enable','off','ButtonPushedFcn',@(~,~) obj.cancelChannelPreview());
            obj.ChannelControls.Cancel.Layout.Row = 12;
            obj.ChannelControls.Cancel.Layout.Column = [1 2];
            obj.ChannelControls.Reset = uibutton(side,'Text','Reset channel', ...
                'ButtonPushedFcn',@(~,~) obj.resetTabSettings(2));
            obj.ChannelControls.Reset.Layout.Row = 13;
            obj.ChannelControls.Export = uibutton(side,'Text','Export scenario', ...
                'Tooltip','Export scenario and generated path-power data as isacTutorialScenario.', ...
                'ButtonPushedFcn',@(~,~) obj.exportScenario());
            obj.ChannelControls.Export.Layout.Row = 13;
            obj.ChannelControls.Export.Layout.Column = 2;
            label = uilabel(side,'Text', ...
                ['Try: change the seed or LOS probability, then regenerate. ' ...
                 'Change the target offset and compare Power versus delay. ' ...
                 'Lower the pruning threshold to retain weaker target contributions.'], ...
                'WordWrap','on');
            label.Layout.Row = 14;
            label.Layout.Column = [1 2];
            label = uilabel(side,'Text', ...
                ['Scenario describes the target type; mode describes the Tx/Rx roles; ' ...
                 'communication environment describes statistical propagation. ' ...
                 'Monostatic needs colocated Tx/Rx. AGV needs an InF environment. ' ...
                 'AGV/Automotive use RCS Model 2.'], ...
                'WordWrap','on');
            label.Layout.Row = 15;
            label.Layout.Column = [1 2];
            content = uigridlayout(main,[5 1]);
            content.Layout.Column = 2;
            content.RowHeight = {62,32,'1x',76,112};
            label = uilabel(content,'Text', ...
                ['Step 2: configure the TR 38.901 ISAC channel using the scene from ' ...
                 'Tab 1. Generate model delays and powers for background and target paths. ' ...
                 'These are model properties, not receiver detections or decoded data.'], ...
                'WordWrap','on','FontSize',14);
            label.Layout.Row = 1;
            toolbar = uigridlayout(content,[1 3]);
            toolbar.Layout.Row = 2;
            toolbar.ColumnWidth = {'1x',200,165};
            toolbar.Padding = [0 0 0 0];
            obj.ChannelStatusLabel = uilabel(toolbar,'Text','','WordWrap','on');
            obj.ChannelControls.View = uidropdown(toolbar, ...
                'Items',{'Model path delays','Power versus delay','Path powers','Applied power offsets'}, ...
                'ValueChangedFcn',@(~,~) obj.channelViewChanged());
            obj.ChannelControls.TableScope=uidropdown(toolbar, ...
                'Items',{'Channel summary','All paths'}, ...
                'ValueChangedFcn',@(~,~) obj.renderChannel());
            obj.ChannelAxes = uiaxes(content);
            obj.ChannelAxes.Layout.Row = 3;
            obj.ChannelExplanation = uitextarea(content,'Editable','off');
            obj.ChannelExplanation.Layout.Row = 4;
            obj.ChannelSummaryTable = uitable(content,'ColumnEditable',false, ...
                'RowName',{});
            obj.ChannelSummaryTable.Layout.Row = 5;
        end

        function field = channelNumeric(obj,parent,row,labelText,limits,value)
            label = uilabel(parent,'Text',labelText);
            label.Layout.Row = row;
            label.Layout.Column = 1;
            field = uieditfield(parent,'numeric','Limits',limits,'Value',value, ...
                'ValueChangedFcn',@(~,~) obj.channelSettingsChanged());
            field.Layout.Row = row;
            field.Layout.Column = 2;
        end

        function field = channelDropdown(obj,parent,row,labelText,items,value,tip)
            label = uilabel(parent,'Text',labelText,'WordWrap','on');
            label.Layout.Row = row;
            label.Layout.Column = 1;
            field = uidropdown(parent,'Items',items,'Value',value, ...
                'Tooltip',tip,'ValueChangedFcn',@(~,~) obj.channelSettingsChanged());
            field.Layout.Row = row;
            field.Layout.Column = 2;
        end

        function channelSettingsChanged(obj)
            settings = obj.ViewModel.ChannelSettings;
            settings.SensingMode = string(obj.ChannelControls.SensingMode.Value);
            settings.SensingScenario = string(obj.ChannelControls.SensingScenario.Value);
            settings.CommunicationScenario = string(obj.ChannelControls.Environment.Value);
            settings.LOSProbability = obj.ChannelControls.LOS.Value;
            settings.TargetPowerOffset = obj.ChannelControls.TargetOffset.Value;
            settings.BackgroundPowerOffset = obj.ChannelControls.BackgroundOffset.Value;
            settings.Seed = obj.ChannelControls.Seed.Value;
            settings.ThresholdPower = obj.ChannelControls.Threshold.Value;
            try
                obj.ViewModel.updateChannel(settings);
            catch exception
                obj.renderChannel();
                uialert(obj.UIFigure,exception.message,'Check channel settings');
            end
        end

        function channelViewChanged(obj)
            if ismember(obj.ChannelControls.View.Value,{'Power versus delay','Path powers'})
                obj.ChannelControls.TableScope.Value='All paths';
            end
            obj.renderChannel();
        end

        function renderChannel(obj)
            if isempty(obj.ChannelAxes) || ~isvalid(obj.ChannelAxes)
                return;
            end
            settings = obj.ViewModel.ChannelSettings;
            preview = obj.ViewModel.ChannelPreview;
            busy = obj.ViewModel.ChannelBusy;
            obj.ChannelControls.SensingMode.Value = char(settings.SensingMode);
            obj.ChannelControls.SensingScenario.Value = char(settings.SensingScenario);
            obj.ChannelControls.Environment.Value = char(settings.CommunicationScenario);
            obj.ChannelControls.LOS.Value = settings.LOSProbability;
            obj.ChannelControls.TargetOffset.Value = settings.TargetPowerOffset;
            obj.ChannelControls.BackgroundOffset.Value = settings.BackgroundPowerOffset;
            obj.ChannelControls.Seed.Value = settings.Seed;
            obj.ChannelControls.Threshold.Value = settings.ThresholdPower;
            obj.ChannelControls.SampleRate.Text = sprintf('%.2f MHz',settings.SampleRate/1e6);
            editable = {'SensingMode','SensingScenario','Environment','LOS','TargetOffset','BackgroundOffset', ...
                'Seed','Threshold','Generate','Reset','Export'};
            for k = 1:numel(editable)
                if busy
                    obj.ChannelControls.(editable{k}).Enable = 'off';
                else
                    obj.ChannelControls.(editable{k}).Enable = 'on';
                end
            end
            if busy
                obj.ChannelControls.Cancel.Enable = 'on';
            else
                obj.ChannelControls.Cancel.Enable = 'off';
            end
            obj.ChannelStatusLabel.Text = char(obj.ViewModel.ChannelStatus);
            targetFactor = 10^(settings.TargetPowerOffset/10);
            backgroundFactor = 10^(settings.BackgroundPowerOffset/10);
            obj.ChannelExplanation.Value = {
                sprintf('LOS probability %.2f selects link conditions; LOS does not remove scattered multipath.',settings.LOSProbability)
                sprintf('Target offset %+g dB multiplies its own modeled power by %.3g; background offset %+g dB gives %.3g.',settings.TargetPowerOffset,targetFactor,settings.BackgroundPowerOffset,backgroundFactor)
                'Offsets do not specify absolute received powers or guarantee that echoes exceed the background.'
                sprintf('The seed reproduces one statistical realization. Target contributions below %g dB relative to the strongest are pruned.',settings.ThresholdPower)};
            ax = obj.ChannelAxes;
            legend(ax,'off');
            cla(ax,'reset');
            if strcmp(obj.ChannelControls.View.Value,'Applied power offsets')
                count = obj.ViewModel.State.Parameters.NumTargets;
                offsets = [settings.BackgroundPowerOffset, ...
                    repmat(settings.TargetPowerOffset,1,count)];
                bar(ax,1:count+1,offsets);
                ax.XTick = 1:count+1;
                ax.XTickLabel = ["Background","UAV "+string(1:count)];
                ylabel(ax,'Applied offset (dB), relative to each unadjusted channel');
                title(ax,'Power adjustments: these are not received signal powers');
                ylim(ax,[min(-5,min(offsets)-5) max(5,max(offsets)+5)]);
                grid(ax,'on');
            elseif isempty(fieldnames(preview))
                text(ax,0.5,0.5,'Choose settings and Generate realization', ...
                    'HorizontalAlignment','center');
                axis(ax,[0 1 0 1]);
                ax.XTick = [];
                ax.YTick = [];
                title(ax,'No model realization generated for the current settings');
            elseif ismember(obj.ChannelControls.View.Value,{'Power versus delay','Path powers'})
                finitePower=preview.PathTable.MeanPower_dB;
                finitePower=finitePower(isfinite(finitePower));
                if isempty(finitePower)
                    text(ax,0.5,0.5,'All path gain powers are zero','Units','normalized', ...
                        'HorizontalAlignment','center');
                else
                    floorPower=min(finitePower)-8;
                    hold(ax,'on'); offset=0;
                    for k=1:numel(preview.PathPowersDB)
                        power=preview.PathPowersDB{k}; finite=isfinite(power);
                        locations=offset+(1:numel(power)).';
                        if strcmp(obj.ChannelControls.View.Value,'Power versus delay')
                            locations=preview.PathDelays{k}(:)*1e9;
                        end
                        if any(finite)
                            stem(ax,locations(finite),power(finite),'filled','BaseValue',floorPower, ...
                                'DisplayName',preview.Summary.Channel(k));
                        end
                        offset=offset+numel(power);
                    end
                    hold(ax,'off'); ylim(ax,[floorPower max(finitePower)+6]);
                    legend(ax,'show','Location','best');
                end
                if strcmp(obj.ChannelControls.View.Value,'Power versus delay')
                    xlabel(ax,'Model total propagation delay (ns)'); title(ax,'Power versus delay (0 dB = unit power gain)');
                else
                    xlabel(ax,'Path-entry index across channels (one-based)'); title(ax,'Power of each modeled path entry');
                end
                ylabel(ax,'Mean path gain power (dB)'); grid(ax,'on');
                obj.ChannelExplanation.Value=[obj.ChannelExplanation.Value; ...
                    {preview.PowerReference; ...
                    'Power = mean(|h_p|^2) over gain samples and Tx/Rx antenna pairs. The preview requests 1 ms of gain-only sampling, without transmitting a waveform.'; ...
                    'Each point is a retained path-delay entry, which may combine multiple rays. Zero-power entries are shown as 0 linear / -Inf dB in All paths; they have no finite point in the plot.'}];
            else
                hold(ax,'on');
                names = ["Background: Tx to Rx"; ...
                    "UAV "+string((1:numel(preview.PathDelays)-1).')+" channel"];
                for k = 1:numel(preview.PathDelays)
                    delays = preview.PathDelays{k}*1e9;
                    scatter(ax,delays,k*ones(size(delays)),42,'filled', ...
                        'DisplayName',names(k));
                end
                ax.YTick = 1:numel(preview.PathDelays);
                ax.YTickLabel = preview.Summary.Channel;
                ylim(ax,[0.5 numel(preview.PathDelays)+0.5]);
                xlabel(ax,'Model total propagation delay (ns)');
                ylabel(ax,'Channel contribution');
                title(ax,sprintf('%s, seed %d: %d delay entries; %d unique filter delays', ...
                    char(settings.CommunicationScenario),settings.Seed, ...
                    sum(preview.Summary.DelayEntries),preview.UniqueDelayCount));
                grid(ax,'on');
                hold(ax,'off');
            end
            if isempty(fieldnames(preview))
                obj.ChannelSummaryTable.Data = [];
            else
                if strcmp(obj.ChannelControls.TableScope.Value,'All paths')
                    displayTable=preview.PathTable;
                    displayTable.Delay_ns=round(displayTable.Delay_ns,2);
                    displayTable.MeanPowerLinear=compose("%.4g",displayTable.MeanPowerLinear);
                    displayTable.MeanPower_dB=round(displayTable.MeanPower_dB,2);
                    displayTable.RelativePower_dB=round(displayTable.RelativePower_dB,2);
                    displayTable.Properties.VariableNames={'Channel','Path entry','Delay (ns)', ...
                        'Mean gain (linear)','Mean gain (dB)','Relative peak (dB)'};
                    obj.ChannelSummaryTable.Data=displayTable;
                else
                    displayTable=obj.roundForDisplay(preview.Summary);
                    displayTable.Properties.VariableNames={'Channel','Delay entries','Min delay (ns)', ...
                        'Max delay (ns)','Sum path gain (dB)','Gain samples'};
                    obj.ChannelSummaryTable.Data=displayTable;
                end
            end
        end

        function onChannelComplete(obj,result,exception,wasCancelled)
            if wasCancelled
                obj.ViewModel.failChannelGeneration('Channel generation cancelled.');
            elseif ~isempty(exception)
                obj.ViewModel.failChannelGeneration(exception.message);
                uialert(obj.UIFigure,exception.message,'Channel generation failed');
            else
                obj.ViewModel.finishChannelGeneration(result);
            end
        end

        function onChannelProgress(obj,progress)
            obj.ViewModel.channelProgress(progress);
        end

        function buildWaveform(obj)
            main = uigridlayout(obj.WaveformTab,[1 2]);
            main.ColumnWidth = {330,'1x'};
            panel = uipanel(main,'Title','Pre-6G waveform settings');
            side = uigridlayout(panel,[15 2]);
            side.ColumnWidth = {'1x','1x'};
            side.RowHeight = {28,48,28,28,28,28,28,28,28,28,36,36,32,80,'1x'};
            side.Scrollable = 'on';
            label = uilabel(side,'Text', ...
                ['One 10 ms frame, one physical channel layer.' newline ...
                 'Reference signal controls are in Tab 5.'], ...
                'WordWrap','on','FontWeight','bold');
            label.Layout.Row = 1;
            label.Layout.Column = [1 2];
            label = uilabel(side,'Text','Channel bandwidth (MHz)');
            label.Layout.Row = 2;
            obj.WaveformControls.Bandwidth = uidropdown(side, ...
                'Items',{'5','10','15','20','25','30','40','50','60','80','100'}, ...
                'Value','50','ValueChangedFcn',@(~,~) obj.waveformSettingsChanged());
            obj.WaveformControls.Bandwidth.Layout.Row = 2;
            obj.WaveformControls.Bandwidth.Layout.Column = 2;
            obj.WaveformControls.Occupancy = obj.waveformNumeric(side,3, ...
                'Requested occupancy',[0.3 0.95],0.9,true);
            label = uilabel(side,'Text','Subcarrier spacing (kHz)');
            label.Layout.Row = 4;
            obj.WaveformControls.SCS = uidropdown(side, ...
                'Items',{'15','30','60','120'},'Value','60', ...
                'ValueChangedFcn',@(~,~) obj.waveformSettingsChanged());
            obj.WaveformControls.SCS.Layout.Row = 4;
            obj.WaveformControls.SCS.Layout.Column = 2;
            label = uilabel(side,'Text','Data modulation');
            label.Layout.Row = 5;
            obj.WaveformControls.Modulation = uidropdown(side, ...
                'Items',{'QPSK','16QAM','64QAM','256QAM'},'Value','16QAM', ...
                'ValueChangedFcn',@(~,~) obj.waveformSettingsChanged());
            obj.WaveformControls.Modulation.Layout.Row = 5;
            obj.WaveformControls.Modulation.Layout.Column = 2;
            obj.WaveformControls.Power = obj.waveformNumeric(side,6, ...
                'Example power parameter',[0 60],46,true);
            obj.WaveformControls.Power.Tooltip='Original example parameter. Value 46 uses about 6.31 W, matching its helper scaling; this is not the physical dBm conversion.';
            obj.WaveformControls.Windowing = obj.waveformNumeric(side,7, ...
                'Windowing (% of FFT length)',[0 2],0,true);
            obj.WaveformControls.Slot = obj.waveformNumeric(side,8, ...
                'View slot (zero-based)',[0 39],0,false);
            obj.WaveformControls.Slot.RoundFractionalValues = 'on';
            obj.WaveformControls.Antenna = obj.waveformNumeric(side,9, ...
                'View Tx antenna (one-based)',[1 8],1,false);
            obj.WaveformControls.Antenna.RoundFractionalValues = 'on';
            obj.WaveformControls.Generate = uibutton(side, ...
                'Text','Generate NR signal', ...
                'ButtonPushedFcn',@(~,~) obj.generateWaveformPreview());
            obj.WaveformControls.Generate.Layout.Row = 10;
            obj.WaveformControls.Generate.Layout.Column = [1 2];
            obj.WaveformControls.Cancel = uibutton(side, ...
                'Text','Cancel generation','Enable','off', ...
                'ButtonPushedFcn',@(~,~) obj.cancelWaveformPreview());
            obj.WaveformControls.Cancel.Layout.Row = 11;
            obj.WaveformControls.Cancel.Layout.Column = [1 2];
            button = uibutton(side,'Text','Reset waveform', ...
                'ButtonPushedFcn',@(~,~) obj.resetTabSettings(3));
            button.Layout.Row = 12;
            obj.WaveformControls.Reset = button;
            obj.WaveformControls.Export = uibutton(side,'Text','Export waveform', ...
                'Enable','off','ButtonPushedFcn',@(~,~) obj.exportWaveform());
            obj.WaveformControls.Export.Layout.Row = 12;
            obj.WaveformControls.Export.Layout.Column = 2;
            label = uilabel(side,'Text', ...
                ['Try: change occupancy and see whole-RB rounding. Change SCS and ' ...
                 'inspect FFT, CP, and slot counts. Generate before opening sample, ' ...
                 'spectrum, or constellation views.'], ...
                'WordWrap','on');
            label.Layout.Row = 13;
            label.Layout.Column = [1 2];
            label = uilabel(side,'Text', ...
                ['Pre-6G uses the exploration library and wider resource grids. ' ...
                 'These are research settings, not finalized 6G bands. ' ...
                 'The NR comparison profile applies NR bandwidth/SCS limits.'], ...
                'WordWrap','on');
            label.Layout.Row = 14;
            label.Layout.Column = [1 2];
            for child=side.Children.'
                child.Layout.Row=child.Layout.Row+1;
            end
            label=uilabel(side,'Text','Waveform profile'); label.Layout.Row=1; label.Layout.Column=1;
            obj.WaveformControls.Profile=uidropdown(side,'Items',{'Pre-6G','5G NR'}, ...
                'Value','Pre-6G','ValueChangedFcn',@(~,~) obj.waveformProfileChanged());
            obj.WaveformControls.Profile.Layout.Row=1; obj.WaveformControls.Profile.Layout.Column=2;
            content = uigridlayout(main,[6 1]);
            content.Layout.Column = 2;
            content.RowHeight = {54,32,'1x',54,86,0};
            obj.WaveformStatusLabel = uilabel(content,'Text','', ...
                'WordWrap','on','FontSize',14);
            obj.WaveformStatusLabel.Layout.Row = 1;
            toolbar = uigridlayout(content,[1 3]);
            toolbar.Layout.Row = 2;
            toolbar.ColumnWidth = {'1x',110,130};
            toolbar.Padding = [0 0 0 0];
            obj.WaveformControls.View = uidropdown(toolbar, ...
                'Items',{'Resource allocation','Grid magnitude and phase','CP lengths', ...
                'Transmit waveform','Spectrum','Transmit constellation'}, ...
                'ValueChangedFcn',@(~,~) obj.renderWaveform());
            obj.WaveformControls.ShowMetrics = uicheckbox(toolbar, ...
                'Text','Settings table','Value',false, ...
                'ValueChangedFcn',@(~,~) obj.toggleWaveformMetrics());
            obj.WaveformControls.GridScope = uidropdown(toolbar, ...
                'Items',{'One RB','Full grid'}, ...
                'ValueChangedFcn',@(~,~) obj.renderWaveform());
            obj.WaveformPlotGrid=uigridlayout(content,[1 2]);
            obj.WaveformPlotGrid.Layout.Row=3; obj.WaveformPlotGrid.Padding=[0 0 0 0];
            obj.WaveformPlotGrid.ColumnWidth={'1x',0}; obj.WaveformPlotGrid.ColumnSpacing=24;
            obj.WaveformAxes = uiaxes(obj.WaveformPlotGrid);
            obj.WaveformAxes.Layout.Column = 1;
            obj.WaveformPhaseAxes=uiaxes(obj.WaveformPlotGrid,'Visible','off');
            obj.WaveformPhaseAxes.Layout.Column=2;
            obj.WaveformContextLabel = uilabel(content,'Text','','WordWrap','on');
            obj.WaveformContextLabel.Layout.Row = 4;
            obj.WaveformExplanation = uitextarea(content,'Editable','off');
            obj.WaveformExplanation.Layout.Row = 5;
            obj.WaveformMetricsTable = uitable(content,'ColumnEditable',false, ...
                'ColumnName',{'Setting','Value'},'RowName',{},'Visible','off');
            obj.WaveformMetricsTable.Layout.Row = 6;
        end

        function field = waveformNumeric(obj,parent,row,labelText,limits,value,changesSettings)
            label = uilabel(parent,'Text',labelText);
            label.Layout.Row = row;
            label.Layout.Column = 1;
            if changesSettings
                callback = @(~,~) obj.waveformSettingsChanged();
            else
                callback = @(~,~) obj.renderWaveform();
            end
            field = uieditfield(parent,'numeric','Limits',limits,'Value',value, ...
                'ValueChangedFcn',callback);
            field.Layout.Row = row;
            field.Layout.Column = 2;
        end

        function waveformSettingsChanged(obj)
            settings = obj.ViewModel.WaveformSettings;
            settings.ChannelBandwidth = str2double(obj.WaveformControls.Bandwidth.Value);
            settings.Occupancy = obj.WaveformControls.Occupancy.Value;
            settings.SCS = str2double(obj.WaveformControls.SCS.Value);
            settings.Modulation = string(obj.WaveformControls.Modulation.Value);
            settings.TxPowerDBm = obj.WaveformControls.Power.Value;
            settings.WindowingPercent = obj.WaveformControls.Windowing.Value;
            obj.ViewModel.updateWaveform(settings);
        end

        function waveformProfileChanged(obj)
            settings=obj.ViewModel.WaveformSettings;
            settings.Profile=string(obj.WaveformControls.Profile.Value);
            if settings.Profile=="Pre-6G"
                if ~ismember(settings.ChannelBandwidth,[50 100 200 400]), settings.ChannelBandwidth=100; end
            else
                settings.ChannelBandwidth=50;
            end
            obj.ViewModel.updateWaveform(settings);
        end

        function toggleWaveformMetrics(obj)
            content = obj.WaveformPlotGrid.Parent;
            if obj.WaveformControls.ShowMetrics.Value
                content.RowHeight = {54,32,'1x',54,86,150};
                obj.WaveformMetricsTable.Visible = 'on';
            else
                obj.WaveformMetricsTable.Visible = 'off';
                content.RowHeight = {54,32,'1x',54,86,0};
            end
        end

        function renderWaveform(obj)
            if isempty(obj.WaveformAxes) || ~isvalid(obj.WaveformAxes)
                return;
            end
            s = obj.ViewModel.WaveformSettings;
            p = obj.ViewModel.WaveformPreview;
            result = obj.ViewModel.WaveformGenerated;
            hasResult = ~isempty(fieldnames(result)) && ...
                (~isfield(result,'IsConfigurationOnly') || ~result.IsConfigurationOnly);
            busy = obj.ViewModel.WaveformBusy;
            obj.WaveformControls.Profile.Value=char(s.Profile);
            if s.Profile=="Pre-6G"
                obj.WaveformControls.Bandwidth.Items={'50','100','200','400'};
                obj.WaveformControls.Generate.Text='Generate pre-6G signal';
            else
                obj.WaveformControls.Bandwidth.Items={'5','10','15','20','25','30','40','50','60','80','100'};
                obj.WaveformControls.Generate.Text='Generate NR signal';
            end
            obj.WaveformControls.Bandwidth.Value = num2str(s.ChannelBandwidth);
            obj.WaveformControls.Occupancy.Value = s.Occupancy;
            obj.WaveformControls.SCS.Value = num2str(s.SCS);
            obj.WaveformControls.Modulation.Value = char(s.Modulation);
            obj.WaveformControls.Power.Value = s.TxPowerDBm;
            obj.WaveformControls.Windowing.Value = s.WindowingPercent;
            names = {'Profile','Bandwidth','Occupancy','SCS','Modulation','Power','Windowing','Reset'};
            for k = 1:numel(names)
                if busy
                    obj.WaveformControls.(names{k}).Enable = 'off';
                else
                    obj.WaveformControls.(names{k}).Enable = 'on';
                end
            end
            obj.WaveformControls.Generate.Enable = obj.onOff(p.IsValid && ~busy);
            obj.WaveformControls.Cancel.Enable = obj.onOff(busy);
            obj.WaveformControls.Export.Enable = obj.onOff(~isempty(fieldnames(result)) && ~busy);
            obj.WaveformControls.Windowing.Enable = 'off';
            obj.WaveformControls.Windowing.Tooltip = 'Pre-6G uses no OFDM windowing; the NR comparison uses its original automatic windowing.';
            obj.WaveformStatusLabel.Text = char(obj.ViewModel.WaveformStatus);
            ax = obj.WaveformAxes;
            phaseAx=obj.WaveformPhaseAxes;
            linkaxes([ax phaseAx],'off');
            for chart=[ax phaseAx]
                legend(chart,'off'); colorbar(chart,'off'); cla(chart,'reset');
            end
            combined=strcmp(obj.WaveformControls.View.Value,'Grid magnitude and phase');
            if combined, obj.WaveformPlotGrid.ColumnWidth={'1x','1x'};
            else, obj.WaveformPlotGrid.ColumnWidth={'1x',0}; end
            phaseAx.Visible=obj.onOff(combined);
            if ~p.IsValid
                obj.WaveformContextLabel.Text = 'Choose a supported configuration to continue.';
                obj.WaveformExplanation.Value = {char(p.Error)};
                obj.WaveformMetricsTable.Data = [];
                text(ax,0.5,0.5,'Unsupported waveform configuration', ...
                    'HorizontalAlignment','center');
                axis(ax,[0 1 0 1]);
                ax.XTick = [];
                ax.YTick = [];
                return;
            end
            obj.WaveformControls.Slot.Value = min(obj.WaveformControls.Slot.Value,p.OFDM.SlotsPerFrame-1);
            obj.WaveformControls.Slot.Limits = [0 p.OFDM.SlotsPerFrame-1];
            antennaCount = p.Context.NumAntennas;
            obj.WaveformControls.Antenna.Value = min(obj.WaveformControls.Antenna.Value,antennaCount);
            obj.WaveformControls.Antenna.Limits = [1 antennaCount];
            slot = round(obj.WaveformControls.Slot.Value);
            antenna = round(obj.WaveformControls.Antenna.Value);
            obj.WaveformContextLabel.Text = sprintf( ...
                ['RF %.2f GHz (%s) | %d RBs | %d active subcarriers | %.2f MHz occupied | ' ...
                 '%d FFT | %.2f MHz sampling | %d slots/frame | %d symbols/frame'], ...
                p.Context.CarrierGHz,char(p.FrequencyRange),p.NumRB,p.NumSubcarriers,p.Bandwidth/1e6, ...
                p.OFDM.Nfft,p.SampleRate/1e6,p.OFDM.SlotsPerFrame,p.SymbolsPerFrame);
            obj.WaveformExplanation.Value = {
                sprintf('RBs = floor(%g MHz x %.3f / (12 x %g kHz)) = %d; actual occupancy %.2f%%.',s.ChannelBandwidth,s.Occupancy,s.SCS,p.NumRB,100*p.ActualOccupancy)
                sprintf('One data layer, %s, LDPC rate 490/1024; reference pattern type-%d, length-%d at %s, port %d (Tab 5 controls).',char(s.Modulation),s.DMRSType,s.DMRSLength,mat2str(p.DMRSSymbols),s.DMRSPort)
                sprintf('Example parameter %g: %.3f W matched active-slot power (original helper scaling).',s.TxPowerDBm,isacTutorial.Models.WaveformModel.examplePowerW(s.TxPowerDBm))
                'Generate the signal, then inspect grid magnitude and phase, waveform, spectrum, or constellation. The standalone transmit frame uses fixed equal antenna weights.'};
            if s.Profile=="Pre-6G"
                obj.WaveformExplanation.Value{3}=sprintf('Example parameter %g: %.3f W total average power shared across antennas, matching the original helper.', ...
                    s.TxPowerDBm,isacTutorial.Models.WaveformModel.examplePowerW(s.TxPowerDBm));
                obj.WaveformExplanation.Value{end+1}=sprintf( ...
                    '6G Exploration Library: %.2f MHz occupied bandwidth gives %.3f m bistatic range resolution. Wider bandwidth refines delay resolution; detection still depends on echo strength.', ...
                    p.Bandwidth/1e6,physconst('LightSpeed')/p.Bandwidth);
            end
            if hasResult && isfield(result,'IsStandaloneTransmit') && ~result.IsStandaloneTransmit
                if s.Profile=="Pre-6G"
                    obj.WaveformExplanation.Value{end}= ...
                        'Showing transmitted pre-6G samples with per-slot SVD feedback. The SVD uses projected one-port CSI, not independent physical Tx-channel measurements.';
                else
                    obj.WaveformExplanation.Value{end} = ...
                        'Showing the transmitted samples from the adaptive link simulation. Antenna weights can vary by slot.';
                end
            end
            metrics = p.Metrics;
            if hasResult
                extra = table(["Generated samples x antennas";"Generated layer grid"; ...
                    "Active-transmission average power";"Measured per-antenna power";"Applied windowing"], ...
                    [string(mat2str(size(result.Waveform))); ...
                    string(mat2str(size(result.LayerGrid))); ...
                    sprintf('%.4f W',result.AveragePowerW); ...
                    sprintf('%s W',mat2str(result.AntennaPowerW,4)); ...
                    sprintf('%d samples',result.OFDM.Windowing)], ...
                    'VariableNames',{'Setting','Value'});
                metrics = [metrics;extra];
            end
            obj.WaveformMetricsTable.Data = metrics;
            mode = obj.WaveformControls.View.Value;
            if strcmp(obj.WaveformControls.GridScope.Value,'One RB')
                rows = 1:min(12,p.NumSubcarriers);
            else
                rows = 1:p.NumSubcarriers;
            end
            if strcmp(mode,'Resource allocation')
                imagesc(ax,0:13,rows-1,p.Mask(rows,:));
                axis(ax,'xy');
                clim(ax,[0 2]);
                colormap(ax,parula(3));
                cb = colorbar(ax);
                cb.Ticks = [0 1 2];
                cb.TickLabels = {'Unused','Data','Reference signal'};
                xlabel(ax,'OFDM symbol index (zero-based)');
                ylabel(ax,'Active subcarrier index (zero-based)');
                title(ax,sprintf('Slot %d: data/reference-signal allocation',slot));
            elseif strcmp(mode,'CP lengths')
                bar(ax,0:numel(p.OFDM.CyclicPrefixLengths)-1,p.OFDM.CyclicPrefixLengths);
                xlabel(ax,'OFDM symbol index within 1 ms subframe');
                ylabel(ax,'Cyclic prefix length (samples)');
                title(ax,sprintf('Useful part: %d samples; CP: %d regular / %d long', ...
                    p.OFDM.Nfft,min(p.OFDM.CyclicPrefixLengths),max(p.OFDM.CyclicPrefixLengths)));
                grid(ax,'on');
            elseif ~hasResult
                text(ax,0.5,0.5,'Generate the signal to inspect the transmitted waveform', ...
                    'HorizontalAlignment','center');
                axis(ax,[0 1 0 1]);
                ax.XTick = [];
                ax.YTick = [];
                title(ax,mode);
                if combined
                    text(phaseAx,0.5,0.5,'Generate the signal to inspect grid phase', ...
                        'HorizontalAlignment','center');
                    axis(phaseAx,[0 1 0 1]); phaseAx.XTick=[]; phaseAx.YTick=[];
                    title(phaseAx,'Grid phase');
                end
            elseif strcmp(mode,'Grid magnitude and phase')
                symbols = slot*14+(1:14);
                gridValues=result.LayerGrid(rows,symbols);
                imagesc(ax,0:13,rows-1,abs(gridValues));
                colormap(ax,parula(256)); colorbar(ax);
                title(ax,sprintf('Slot %d: magnitude',slot));
                phases=rad2deg(angle(gridValues)); phases(gridValues==0)=NaN;
                picture=imagesc(phaseAx,0:13,rows-1,phases);
                picture.AlphaData=isfinite(phases);
                clim(phaseAx,[-180 180]); colormap(phaseAx,parula(256));
                cb=colorbar(phaseAx); cb.Ticks=-180:90:180; cb.Label.String='Phase (degrees)';
                title(phaseAx,sprintf('Slot %d: phase (degrees)',slot));
                for chart=[ax phaseAx]
                    axis(chart,'xy'); xlabel(chart,'OFDM symbol index within slot');
                    ylabel(chart,'Active subcarrier index');
                end
                linkaxes([ax phaseAx],'xy');
                phaseAx.Visible='on';
                obj.WaveformExplanation.Value=[obj.WaveformExplanation.Value; ...
                    {'Left: layer-grid magnitude before power scaling. Right: phase in degrees for exactly the same symbols/subcarriers, before antenna precoding and propagation. Blank phase cells have zero amplitude. Both plots share slot, scope and zoom.'}];
            elseif strcmp(mode,'Transmit waveform')
                symbolIndex = slot*14+1;
                firstSample = sum(result.FrameSymbolLengths(1:symbolIndex-1))+1;
                if isfield(result,'SlotSampleStarts'), firstSample=result.SlotSampleStarts(slot+1); end
                indices = firstSample+(0:result.FrameSymbolLengths(symbolIndex)-1);
                indices = indices(indices<=size(result.Waveform,1));
                stride = max(1,ceil(numel(indices)/4000));
                indices = indices(1:stride:end);
                elapsed = (indices-firstSample)/result.OFDM.SampleRate*1e6;
                signal = result.Waveform(indices,antenna);
                plot(ax,elapsed,real(signal),'DisplayName','I');
                hold(ax,'on');
                plot(ax,elapsed,imag(signal),'DisplayName','Q');
                cpIndex = mod(symbolIndex-1,numel(result.OFDM.CyclicPrefixLengths))+1;
                xline(ax,result.OFDM.CyclicPrefixLengths(cpIndex)/result.OFDM.SampleRate*1e6, ...
                    '--','CP ends','HandleVisibility','off');
                hold(ax,'off');
                xlabel(ax,'Time within first OFDM symbol (microseconds)');
                ylabel(ax,'Power-scaled baseband amplitude');
                title(ax,sprintf('Tx antenna %d, first symbol of slot %d',antenna,slot));
                legend(ax,'show');
                grid(ax,'on');
            elseif strcmp(mode,'Spectrum')
                [power,frequency] = pwelch(result.Waveform(:,antenna), ...
                    hann(2048,'periodic'),1024,4096,result.OFDM.SampleRate,'centered');
                plot(ax,frequency/1e6,10*log10(max(power,realmin)/max(power)),'LineWidth',1.2);
                xlabel(ax,'Baseband frequency (MHz)');
                ylabel(ax,'Welch PSD relative to its peak (dB)');
                title(ax,sprintf('Transmit spectrum: antenna %d',antenna));
                ylim(ax,[-80 5]);
                grid(ax,'on');
            else
                frameSymbols = slot*14+(1:14);
                txGrid = result.LayerGrid(:,frameSymbols);
                symbols = txGrid(p.Mask==1);
                symbols = symbols(1:min(numel(symbols),4096));
                scatter(ax,real(symbols),imag(symbols),12,'.');
                xlabel(ax,'In-phase');
                ylabel(ax,'Quadrature');
                title(ax,sprintf('Slot %d: transmitted %s layer symbols, before precoding',slot,char(s.Modulation)));
                axis(ax,'equal');
                grid(ax,'on');
            end
        end

        function onWaveformComplete(obj,result,exception,wasCancelled)
            if wasCancelled
                obj.ViewModel.failWaveformGeneration('Waveform generation cancelled.');
            elseif ~isempty(exception)
                obj.ViewModel.failWaveformGeneration(exception.message);
                uialert(obj.UIFigure,exception.message,'Waveform generation failed');
            else
                obj.ViewModel.finishWaveformGeneration(result);
            end
        end

        function onWaveformProgress(obj,progress)
            obj.ViewModel.waveformProgress(progress);
        end

        function exportWaveform(obj)
            try
                waveform = obj.ViewModel.exportWaveform();
                assignin('base','isacTutorialWaveform',waveform);
            catch exception
                uialert(obj.UIFigure,exception.message,'Waveform export');
            end
        end

        function ensureProcessPool(obj)
            if obj.ClientTaskName~=""
                error('isacTutorial:ClientBusy','The current task is still finishing. Wait before starting another task.');
            end
            if obj.UseClientExecution, return; end
            try
                pool = gcp('nocreate');
                if isempty(pool)
                    progress = uiprogressdlg(obj.UIFigure,'Title','Starting worker', ...
                        'Message','Checking process-worker availability...', ...
                        'Indeterminate','on');
                    progressCleanup = onCleanup(@() close(progress));
                    pool = parpool('Processes',1);
                    clear progressCleanup;
                end
                if ~isa(pool,'parallel.ProcessPool')
                    error('isacTutorial:ProcessPoolRequired','The active pool is thread-based. This channel requires process workers or MATLAB-session execution.');
                end
                obj.ProcessPool = pool;
            catch exception
                if obj.ExecutionMode=="process", rethrow(exception); end
                obj.UseClientExecution = true;
                obj.ProcessPool = [];
                obj.StatusLabel.Tooltip = "Using the main MATLAB session because process workers are unavailable: " + string(exception.message);
            end
        end

        function buildConclusion(obj)
            main = uigridlayout(obj.ConclusionTab,[1 2]); main.ColumnWidth = {330,'1x'};
            panel = uipanel(main,'Title','Review and export');
            side = uigridlayout(panel,[8 1]); side.RowHeight = {60,42,36,36,36,40,'1x',84};
            side.Scrollable = 'on';
            label = uilabel(side,'Text','One shared waveform supports data recovery and sensing. Revisit a lesson, review the current observations, or export the conclusion.', ...
                'WordWrap','on','FontWeight','bold'); label.Layout.Row = 1;
            items = cell(1,10);
            for n = 1:10, items{n} = sprintf('%02d  %s',n,obj.LessonTitles{n}); end
            obj.ConclusionControls.Lesson = uidropdown(side,'Items',items); obj.ConclusionControls.Lesson.Layout.Row = 2;
            button = uibutton(side,'Text','Revisit selected step','ButtonPushedFcn',@(~,~) obj.revisitConclusionLesson());
            button.Layout.Row = 3; obj.ConclusionControls.Revisit = button;
            button = uibutton(side,'Text','Refresh summary','ButtonPushedFcn',@(~,~) obj.renderConclusion());
            button.Layout.Row = 4; obj.ConclusionControls.Refresh = button;
            button = uibutton(side,'Text','Export conclusion','ButtonPushedFcn',@(~,~) obj.exportConclusion());
            button.Layout.Row = 5; obj.ConclusionControls.Export = button;
            obj.ConclusionControls.Source = uidropdown(side,'Items',{'Latest session frame','Static steps'}, ...
                'ValueChangedFcn',@(~,~) obj.renderConclusion()); obj.ConclusionControls.Source.Layout.Row = 6;
            obj.ConclusionConfiguration = uitextarea(side,'Editable','off'); obj.ConclusionConfiguration.Layout.Row = 7;
            label = uilabel(side,'Text','Observed counts describe this simulation. CRC success, clusters, and confirmed tracks do not establish sensing accuracy or identify UAVs.', ...
                'WordWrap','on'); label.Layout.Row = 8;
            content = uigridlayout(main,[6 1]); content.Layout.Column = 2;
            content.RowHeight = {34,32,96,32,'1x',0};
            label = uilabel(content,'Text','Step 10: connect the full workflow, review what the outputs mean, and close with the key assumptions.', ...
                'WordWrap','on','FontSize',15,'FontWeight','bold'); label.Layout.Row = 1;
            label = uilabel(content,'Text','Scenario → channel → pre-6G waveform → communication → reference signals → CSI → sensing map → CFAR / DBSCAN → tracks', ...
                'WordWrap','on','FontSize',13); label.Layout.Row = 2;
            cards = uigridlayout(content,[1 4]); cards.Layout.Row = 3; cards.Padding = [0 0 0 0];
            titles = {'Communication','Sensing','Tracking','Session'};
            for n = 1:4
                card = uipanel(cards,'Title',titles{n}); layout = uigridlayout(card,[1 1]);
                label = uilabel(layout,'Text','','WordWrap','on','FontSize',11);
                if n==1
                    obj.ConclusionCards = label;
                else
                    obj.ConclusionCards(n) = label;
                end
            end
            toolbar = uigridlayout(content,[1 2]); toolbar.Layout.Row = 4; toolbar.Padding = [0 0 0 0];
            toolbar.ColumnWidth = {230,'1x'};
            obj.ConclusionControls.Topic = uidropdown(toolbar, ...
                'Items',{'Workflow recap','Key formulas','Key takeaways','Assumptions and interpretation','Try next'}, ...
                'ValueChangedFcn',@(~,~) obj.renderConclusion());
            obj.ConclusionSourceLabel = uilabel(toolbar,'Text','','WordWrap','on');
            body = uigridlayout(content,[2 1]); body.Layout.Row = 5; body.Padding = [0 0 0 0]; body.RowHeight = {'1x',0};
            obj.ConclusionTable = uitable(body,'ColumnEditable',false,'RowName',{}); obj.ConclusionTable.Layout.Row = 1;
            obj.ConclusionText = uitextarea(body,'Editable','off','FontSize',13); obj.ConclusionText.Layout.Row = 2;
            obj.ConclusionTakeaways = uitextarea(content,'Editable','off'); obj.ConclusionTakeaways.Layout.Row = 6;
            obj.ConclusionTakeaways.Visible = 'off';
            obj.ConclusionControls.Body = body;
        end

        function renderConclusion(obj)
            if isempty(obj.ConclusionTable) || ~isvalid(obj.ConclusionTable), return; end
            r = isacTutorial.Models.ConclusionModel.summarize(obj.ViewModel,obj.ConclusionControls.Source.Value);
            obj.ConclusionSourceLabel.Text = char(r.Source);
            obj.ConclusionConfiguration.Value = splitlines(string(r.Configuration));
            obj.ConclusionCards(1).Text = char(r.Communication);
            obj.ConclusionCards(2).Text = char(r.Sensing);
            obj.ConclusionCards(3).Text = char(r.Tracking);
            obj.ConclusionCards(4).Text = char(r.Session);
            obj.ConclusionTakeaways.Value = r.Takeaways;
            body = obj.ConclusionControls.Body;
            obj.ConclusionTable.Visible = 'on'; obj.ConclusionText.Visible = 'off'; body.RowHeight = {'1x',0};
            switch obj.ConclusionControls.Topic.Value
                case 'Workflow recap'
                    obj.ConclusionTable.Data = r.Workflow;
                    obj.ConclusionTable.ColumnName = {'Step','Topic','Output'};
                    obj.ConclusionTable.ColumnWidth = {45,165,'auto'};
                case 'Key formulas'
                    obj.ConclusionTable.Data = r.Formulas;
                    obj.ConclusionTable.ColumnName = {'Quantity','Formula','Current value'};
                    obj.ConclusionTable.ColumnWidth = {175,250,'auto'};
                    body.RowHeight = {'1x',62}; obj.ConclusionText.Visible = 'on';
                    obj.ConclusionText.Value = {
                        'B is occupied bandwidth. Range values are bistatic excess-path differences; there is no monostatic factor of 1/2 in c/B.'
                        'The 100 Hz FFT spacing is illustrative for 10 ms. Pilot timing determines independent Doppler observations. Resolution and ambiguity are different limits.'};
                case 'Assumptions and interpretation'
                    obj.ConclusionTable.Visible = 'off'; obj.ConclusionText.Visible = 'on'; body.RowHeight = {0,'1x'};
                    obj.ConclusionText.Value = r.Assumptions;
                case 'Key takeaways'
                    obj.ConclusionTable.Visible = 'off'; obj.ConclusionText.Visible = 'on'; body.RowHeight = {0,'1x'};
                    obj.ConclusionText.Value = r.Takeaways;
                case 'Try next'
                    obj.ConclusionTable.Visible = 'off'; obj.ConclusionText.Visible = 'on'; body.RowHeight = {0,'1x'};
                    obj.ConclusionText.Value = r.Experiments;
            end
        end

        function revisitConclusionLesson(obj)
            selected = obj.ConclusionControls.Lesson.Value;
            obj.openLesson(str2double(selected(1:2)));
        end

        function exportConclusion(obj)
            r = isacTutorial.Models.ConclusionModel.summarize(obj.ViewModel,obj.ConclusionControls.Source.Value);
            assignin('base','isacTutorialConclusion',r);
            obj.ConclusionSourceLabel.Text = 'Exported as isacTutorialConclusion.';
        end

        function buildTimeline(obj)
            main = uigridlayout(obj.TimelineTab,[1 2]); main.ColumnWidth = {330,'1x'};
            panel = uipanel(main,'Title','Frame session controls');
            side = uigridlayout(panel,[14 2]); side.ColumnWidth = {'1x','1x'};
            side.RowHeight = {68,28,28,28,28,28,28,28,36,36,36,36,100,100}; side.Scrollable = 'on';
            label = uilabel(side,'Text','Advance one frame or play a sequence. Each update runs communication, sensing, CFAR/DBSCAN, and the bistatic tracker.', ...
                'WordWrap','on','FontWeight','bold'); label.Layout.Column = [1 2];
            duration = obj.ViewModel.State.Parameters.Duration;
            obj.TimelineControls.Start = obj.timelineNumeric(side,2,'First frame time (s)',[0 duration],0,true);
            obj.TimelineControls.End = obj.timelineNumeric(side,3,'Last frame time (s)',[0 duration],duration,true);
            obj.TimelineControls.Count = obj.timelineNumeric(side,4,'Frames in session',[2 101],21,true);
            obj.TimelineControls.Count.RoundFractionalValues = 'on';
            obj.TimelineControls.Confirmation = obj.timelineNumeric(side,5,'Confirmation probability',[0.5 0.999],0.98,true);
            obj.TimelineControls.Gate = obj.timelineNumeric(side,6,'Association gate',[1 30],10,true);
            obj.TimelineControls.Acceleration = obj.timelineNumeric(side,7,'Acceleration std (m/s^2)',[0.001 10],0.01,true);
            obj.TimelineControls.MaxClusters = obj.timelineNumeric(side,8,'Max clusters / update',[1 20],10,true);
            obj.TimelineControls.MaxClusters.RoundFractionalValues = 'on';
            actions = uigridlayout(side,[1 2]); actions.Layout.Row = 9; actions.Layout.Column = [1 2]; actions.Padding = [0 0 0 0];
            obj.TimelineControls.Next = uibutton(actions,'Text','Next frame','ButtonPushedFcn',@(~,~) obj.advanceTimeline());
            obj.TimelineControls.Play = uibutton(actions,'Text','Play','ButtonPushedFcn',@(~,~) obj.playTimeline());
            actions = uigridlayout(side,[1 2]); actions.Layout.Row = 10; actions.Layout.Column = [1 2]; actions.Padding = [0 0 0 0];
            obj.TimelineControls.Pause = uibutton(actions,'Text','Pause after frame','ButtonPushedFcn',@(~,~) obj.pauseTimeline());
            obj.TimelineControls.Cancel = uibutton(actions,'Text','Cancel current','ButtonPushedFcn',@(~,~) obj.cancelTimeline());
            actions = uigridlayout(side,[1 2]); actions.Layout.Row = 11; actions.Layout.Column = [1 2]; actions.Padding = [0 0 0 0];
            obj.TimelineControls.Reset = uibutton(actions,'Text','Reset session','ButtonPushedFcn',@(~,~) obj.resetTimeline());
            obj.TimelineControls.Export = uibutton(actions,'Text','Export session','ButtonPushedFcn',@(~,~) obj.exportTimeline());
            obj.TimelineControls.OpenWaveform = uibutton(side,'Text','Open waveform settings', ...
                'ButtonPushedFcn',@(~,~) obj.openWaveform());
            obj.TimelineControls.OpenWaveform.Layout.Row = 12; obj.TimelineControls.OpenWaveform.Layout.Column = [1 2];
            label = uilabel(side,'Text','The 2D tracker uses the configured common UAV flight height as its coordinate origin. All UAV start/end heights must match. It estimates [x; vx; y; vy], not altitude. Track IDs do not identify UAV IDs.', ...
                'WordWrap','on'); label.Layout.Row = 13; label.Layout.Column = [1 2];
            label = uilabel(side,'Text','Original channel and tracker state are retained across frame advances. Defaults are 10 frames at 0:0.4:3.6 s. Cancellation is checked between processing blocks.', ...
                'WordWrap','on'); label.Layout.Row = 14; label.Layout.Column = [1 2];
            content = uigridlayout(main,[6 1]); content.Layout.Column = 2;
            content.RowHeight = {42,36,42,'1x',82,0};
            label = uilabel(content,'Text','Step 9: compare decoded communication, range-AoA responses, cluster measurements, and Cartesian tracks as the UAVs move.', ...
                'FontSize',14,'WordWrap','on'); label.Layout.Row = 1;
            toolbar = uigridlayout(content,[1 10]); toolbar.Layout.Row = 2; toolbar.Padding = [0 0 0 0];
            toolbar.ColumnWidth = {35,140,85,65,50,60,30,55,100,'1x'};
            uilabel(toolbar,'Text','View');
            obj.TimelineControls.View = uidropdown(toolbar, ...
                'Items',{'Dashboard','Communication','Range-AoA','Cartesian tracks','Speed'}, ...
                'ValueChangedFcn',@(~,~) obj.renderTimeline());
            uilabel(toolbar,'Text','Review frame');
            obj.TimelineControls.Review = uieditfield(toolbar,'numeric','Limits',[1 101],'Value',1, ...
                'RoundFractionalValues','on','ValueChangedFcn',@(~,~) obj.timelineReviewChanged());
            uilabel(toolbar,'Text','Slot (0+)');
            obj.TimelineControls.Slot = uieditfield(toolbar,'numeric','Limits',[0 39],'Value',0, ...
                'RoundFractionalValues','on','ValueChangedFcn',@(~,~) obj.renderTimeline());
            uilabel(toolbar,'Text','Rx');
            obj.TimelineControls.Rx = uieditfield(toolbar,'numeric','Limits',[1 8],'Value',1, ...
                'RoundFractionalValues','on','ValueChangedFcn',@(~,~) obj.renderTimeline());
            obj.TimelineControls.Follow = uicheckbox(toolbar,'Text','Follow latest','Value',true, ...
                'ValueChangedFcn',@(~,~) obj.renderTimeline());
            obj.TimelineControls.Details = uicheckbox(toolbar,'Text','Tables', ...
                'ValueChangedFcn',@(~,~) obj.renderTimeline());
            obj.TimelineStatusLabel = uilabel(content,'Text','','WordWrap','on'); obj.TimelineStatusLabel.Layout.Row = 3;
            plots = uigridlayout(content,[2 2]); plots.Layout.Row = 4; plots.Padding = [0 0 0 0]; plots.ColumnSpacing = 30;
            for n = 1:4
                panel = uipanel(plots,'BorderType','none');
                panel.Layout.Row = ceil(n/2); panel.Layout.Column = mod(n-1,2)+1;
                chart = uigridlayout(panel,[1 1]); chart.Padding = [0 0 0 0];
                ax = uiaxes(chart); ax.FontSize = 10;
                if n==1
                    obj.TimelineChartPanels = panel; obj.TimelineAxes = ax;
                else
                    obj.TimelineChartPanels(n) = panel; obj.TimelineAxes(n) = ax;
                end
            end
            obj.TimelineDetailsLabel = uitextarea(content,'Editable','off'); obj.TimelineDetailsLabel.Layout.Row = 5;
            tables = uigridlayout(content,[1 2]); tables.Layout.Row = 6; tables.Padding = [0 0 0 0];
            obj.TimelineFrameTable = uitable(tables,'ColumnEditable',false,'RowName',{});
            obj.TimelineTrackTable = uitable(tables,'ColumnEditable',false,'RowName',{});
            obj.TimelineControls.Content = content; obj.TimelineControls.Tables = tables;
        end

        function field = timelineNumeric(obj,parent,row,labelText,limits,value,changesSettings)
            label = uilabel(parent,'Text',labelText,'WordWrap','on'); label.Layout.Row = row; label.Layout.Column = 1;
            callback = @(~,~) obj.renderTimeline();
            if changesSettings, callback = @(~,~) obj.timelineSettingsChanged(); end
            field = uieditfield(parent,'numeric','Limits',limits,'Value',value,'ValueChangedFcn',callback);
            field.Layout.Row = row; field.Layout.Column = 2;
        end

        function timelineSettingsChanged(obj)
            c = obj.TimelineControls; s = obj.ViewModel.TimelineSettings;
            s.StartTime = c.Start.Value; s.EndTime = c.End.Value; s.FrameCount = c.Count.Value;
            s.ConfirmationProbability = c.Confirmation.Value; s.AssociationGate = c.Gate.Value;
            s.AccelerationStd = c.Acceleration.Value; s.MaxClusters = c.MaxClusters.Value;
            try
                obj.ViewModel.updateTimeline(s);
            catch exception
                obj.ViewModel.failTimeline(exception.message); obj.renderTimeline();
            end
        end

        function timelineReviewChanged(obj)
            obj.TimelineControls.Follow.Value = false; obj.renderTimeline();
        end

        function resetTimeline(obj)
            obj.cancelTimeline(); obj.ViewModel.resetTimeline();
        end

        function updateTimelineStatus(obj)
            if isempty(obj.TimelineStatusLabel) || ~isvalid(obj.TimelineStatusLabel), return; end
            busy = obj.ViewModel.TimelineBusy; c = obj.TimelineControls;
            complete = numel(obj.ViewModel.TimelineFrames)>=obj.ViewModel.TimelineSettings.FrameCount;
            hasWaveform = ~isempty(fieldnames(obj.ViewModel.WaveformGenerated));
            obj.TimelineStatusLabel.Text = char(obj.ViewModel.TimelineStatus);
            c.Next.Enable = obj.onOff(hasWaveform && ~busy && ~complete);
            c.Play.Enable = obj.onOff(hasWaveform && ~busy && ~complete);
            c.Pause.Enable = obj.onOff(obj.TimelinePlaying);
            c.Cancel.Enable = obj.onOff(busy);
            c.Export.Enable = obj.onOff(~isempty(obj.ViewModel.TimelineFrames));
            names = {'Start','End','Count','Confirmation','Gate','Acceleration','MaxClusters'};
            for n = 1:numel(names), c.(names{n}).Enable = obj.onOff(~busy); end
            c.Acceleration.Enable='off'; c.MaxClusters.Enable='off';
        end

        function onTimelineFramesChanged(obj)
            if isempty(obj.ViewModel.TimelineFrames), obj.TimelinePlaying = false; end
            obj.renderTimeline();
        end

        function renderTimeline(obj)
            if isempty(obj.TimelineAxes) || ~all(isvalid(obj.TimelineAxes)), return; end
            obj.updateTimelineStatus(); c = obj.TimelineControls; s = obj.ViewModel.TimelineSettings;
            c.Start.Value = s.StartTime; c.End.Value = s.EndTime; c.Count.Value = s.FrameCount;
            duration = obj.ViewModel.State.Parameters.Duration;
            c.Start.Limits = [0 duration]; c.End.Limits = [0 duration];
            c.Confirmation.Value = s.ConfirmationProbability; c.Gate.Value = s.AssociationGate;
            c.Acceleration.Value = s.AccelerationStd; c.MaxClusters.Value = s.MaxClusters;
            if c.Details.Value
                c.Content.RowHeight = {42,36,42,'1x',82,140}; c.Tables.Visible = 'on';
            else
                c.Content.RowHeight = {42,36,42,'1x',82,0}; c.Tables.Visible = 'off';
            end
            for ax = obj.TimelineAxes, legend(ax,'off'); colorbar(ax,'off'); cla(ax,'reset'); end
            focus = find(strcmp(c.View.Value,c.View.Items))-1;
            for n = 1:4
                panel = obj.TimelineChartPanels(n);
                panel.Visible = obj.onOff(focus==0 || focus==n);
                if focus==n
                    panel.Layout.Row = [1 2]; panel.Layout.Column = [1 2];
                else
                    panel.Layout.Row = ceil(n/2); panel.Layout.Column = mod(n-1,2)+1;
                end
            end
            frames = obj.ViewModel.TimelineFrames;
            if isempty(frames)
                obj.TimelineFrameTable.Data = []; obj.TimelineTrackTable.Data = [];
                obj.TimelineDetailsLabel.Value = {'Generate a waveform in Step 3 or 5. Next frame computes one update; Play continues through the configured session.'
                    'Only cluster measurements drive tracking. Ground truth is displayed separately. Completed frames remain available for review after Pause or Cancel.'};
                for n = 1:4
                    if focus~=0 && focus~=n, continue; end
                    ax = obj.TimelineAxes(n);
                    text(ax,0.5,0.5,'Advance the first frame','HorizontalAlignment','center');
                    axis(ax,[0 1 0 1]); ax.XTick = []; ax.YTick = [];
                end
                return;
            end
            desired = min(c.Review.Value,numel(frames));
            if c.Follow.Value, desired = numel(frames); end
            c.Review.Value = min(c.Review.Value,numel(frames));
            c.Review.Limits = [1 max(2,numel(frames))]; c.Review.Value = desired;
            selected = min(round(c.Review.Value),numel(frames)); frame = frames(selected);
            c.Slot.Value = min(c.Slot.Value,numel(frame.Slots)-1); c.Slot.Limits = [0 numel(frame.Slots)-1];
            slot = frame.Slots(round(c.Slot.Value)+1);
            c.Rx.Value = min(c.Rx.Value,size(slot.Raw,2)); c.Rx.Limits = [1 size(slot.Raw,2)];
            if focus==0 || focus==1
                a = obj.TimelineAxes(1); raw = double(slot.Raw(:,round(c.Rx.Value)));
                raw = raw/sqrt(max(mean(abs(raw).^2),eps));
                scatter(a,real(raw),imag(raw),8,'.'); hold(a,'on');
                scatter(a,real(slot.Equalized),imag(slot.Equalized),10,'.');
                reference = unique(slot.Reference); plot(a,real(reference),imag(reference),'ko','MarkerSize',5); hold(a,'off');
                title(a,sprintf('Constellation: frame %d, slot %d',selected,round(c.Slot.Value)));
                xlabel(a,'In-phase'); ylabel(a,'Quadrature'); axis(a,'equal');
                legend(a,{'Raw (normalized)','Equalized','Tx reference'},'Location','northeast','FontSize',9);
            end
            if focus==0 || focus==2
                b = obj.TimelineAxes(2);
                obj.sensingHeatmap(b,frame.AoAGrid,frame.RangeGrid,frame.RangeAoAMap,true,max(frame.RangeAoAMap,[],'all'));
                hold(b,'on'); scatter(b,frame.ClusterCenters(:,2),frame.ClusterCenters(:,1),35,'ko');
                scatter(b,frame.TruthRangeAoA(:,2),frame.TruthRangeAoA(:,1),40,'k','^'); hold(b,'off');
                for n = 1:size(frame.TruthRangeAoA,1)
                    text(b,frame.TruthRangeAoA(n,2),frame.TruthRangeAoA(n,1),sprintf(' U%d',n));
                end
                xlabel(b,'Local AoA (degrees)'); ylabel(b,'Excess range (m)'); title(b,'Map: circles measured, triangles truth');
            end
            if focus==0 || focus==3
                obj.plotTimelineScene(obj.TimelineAxes(3),frames(1:selected),obj.ViewModel.State);
            end
            if focus==0 || focus==4
                obj.plotTimelineSpeed(obj.TimelineAxes(4),frames(1:selected));
            end
            ids = [frame.Tracks.ID].'; confirmed = [frame.Tracks.Confirmed].'; states = zeros(numel(ids),4);
            for n = 1:numel(ids), states(n,:) = frame.Tracks(n).State.'; end
            obj.TimelineTrackTable.Data = table(ids,confirmed,states(:,1),states(:,3),states(:,2),states(:,4), ...
                hypot(states(:,2),states(:,4)),'VariableNames',{'TrackID','Confirmed','X_m','Y_m','Vx_mps','Vy_mps','Speed_mps'});
            tracks = arrayfun(@(f) nnz([f.Tracks.Confirmed]),frames).';
            obj.TimelineFrameTable.Data = table([frames.Index].',[frames.Time].',[frames.PassedBlocks].', ...
                [frames.TotalBlocks].',[frames.MeanEVM].',[frames.PayloadMbps].', ...
                [frames.NumDetections].',[frames.NumClusters].',tracks, ...
                'VariableNames',{'Frame','Time_s','CRCPass','Blocks','EVM_percent','PayloadMbps','DetectedCells','Clusters','ConfirmedTracks'});
            obj.TimelineDetailsLabel.Value = {
                sprintf('Frame %d/%d at %.4f s: %d/%d CRC; EVM %.2f%%; %.2f Mbps payload. %d detected cells, %d clusters, %d supplied to tracking.', ...
                    selected,s.FrameCount,frame.Time,frame.PassedBlocks,frame.TotalBlocks,frame.MeanEVM,frame.PayloadMbps, ...
                    frame.NumDetections,frame.NumClusters,frame.NumTrackingMeasurements)
                'Track IDs are independent of UAV IDs. Tentative tracks use dashed trails; confirmed tracks use solid trails. Speed estimates come from position history, not Doppler conversion.'
                'Triangles/U1/U2 show truth; crosses show measurements; T labels show tracks. Constellation: blue raw, orange equalized, black Tx reference circles. Speed: solid truth, dashed tracks.'
                'The 2D tracker uses the configured common UAV flight height. Tx/UE coordinates are translated into that flight plane; physical channel coordinates retain their actual heights. Choose a View to enlarge its chart.'};
            for ax = obj.TimelineAxes, grid(ax,'on'); end
            if focus==0
                for n = [1 3 4], legend(obj.TimelineAxes(n),'off'); end
            end
        end

        function plotTimelineScene(~,ax,frames,state)
            frame = frames(end); hold(ax,'on');
            for n = 1:numel(state.Paths)
                path = state.Paths{n}; plot(ax,path(:,1),path(:,2),'--','HandleVisibility','off');
            end
            plot(ax,state.TxPosition(1),state.TxPosition(2),'ks','MarkerSize',7,'HandleVisibility','off');
            plot(ax,state.RxPosition(1),state.RxPosition(2),'kd','MarkerSize',7,'HandleVisibility','off');
            if ~isempty(frame.TruthPositions)
                scatter(ax,frame.TruthPositions(:,1),frame.TruthPositions(:,2),45,'k','^','DisplayName','Truth');
            end
            for n = 1:size(frame.TruthPositions,1), text(ax,frame.TruthPositions(n,1),frame.TruthPositions(n,2),sprintf(' U%d',n)); end
            scatter(ax,frame.MeasurementPositions(:,1),frame.MeasurementPositions(:,2),30,'k','x','DisplayName','Cluster measurements');
            colors = ax.ColorOrder;
            for n = 1:numel(frame.Tracks)
                track = frame.Tracks(n); xy = nan(numel(frames),2);
                for j = 1:numel(frames)
                    found = find([frames(j).Tracks.ID]==track.ID,1);
                    if ~isempty(found), xy(j,:) = frames(j).Tracks(found).State([1 3]).'; end
                end
                style = '--'; marker = 'o'; if track.Confirmed, style = '-'; marker = 's'; end
                color = colors(mod(track.ID-1,size(colors,1))+1,:);
                plot(ax,xy(:,1),xy(:,2),'LineStyle',style,'Color',color,'HandleVisibility','off');
                plot(ax,track.State(1),track.State(3),'Marker',marker,'Color',color,'HandleVisibility','off');
                text(ax,track.State(1),track.State(3),sprintf(' T%d',track.ID));
            end
            hold(ax,'off'); axis(ax,'equal'); xlabel(ax,'Global x (m)'); ylabel(ax,'Global y (m)');
            title(ax,sprintf('Tracks at %.3f s',frame.Time)); legend(ax,'show','Location','northeast','FontSize',9);
        end

        function plotTimelineSpeed(~,ax,frames)
            times = [frames.Time]; truth = zeros(numel(frames),size(frames(end).TruthVelocities,1));
            for n = 1:numel(frames), truth(n,:) = vecnorm(frames(n).TruthVelocities(:,1:2),2,2).'; end
            if ~isempty(truth)
                lines = plot(ax,times,truth,'LineWidth',1.2,'Marker','.');
                for n = 1:numel(lines), lines(n).DisplayName = sprintf('True UAV %d',n); end
            end
            hold(ax,'on');
            numericIDs = []; for n = 1:numel(frames), numericIDs = [numericIDs [frames(n).Tracks.ID]]; end %#ok<AGROW>
            for id = unique(numericIDs)
                speed = nan(size(times));
                for n = 1:numel(frames)
                    found = find([frames(n).Tracks.ID]==id,1);
                    if ~isempty(found), s = frames(n).Tracks(found).State; speed(n) = hypot(s(2),s(4)); end
                end
                plot(ax,times,speed,'--o','MarkerSize',3,'DisplayName',sprintf('Track %d',id));
            end
            hold(ax,'off'); xlabel(ax,'Scenario time (s)'); ylabel(ax,'Horizontal speed (m/s)'); title(ax,'True UAV speeds and track estimates');
            if ~isempty(truth) || ~isempty(numericIDs)
                legend(ax,'show','Location','northeast','NumColumns',2,'FontSize',9);
            else
                text(ax,0.5,0.5,'No UAV ground truth or tracks','Units','normalized', ...
                    'HorizontalAlignment','center');
            end
        end

        function onTimelineComplete(obj,frame,exception,wasCancelled)
            if wasCancelled
                obj.TimelinePlaying = false; obj.ViewModel.failTimeline('Current frame cancelled; completed frames retained.');
            elseif ~isempty(exception)
                obj.TimelinePlaying = false; obj.ViewModel.failTimeline(exception.message);
                uialert(obj.UIFigure,exception.message,'Frame simulation failed');
            else
                accepted = obj.ViewModel.finishTimeline(frame);
                if ~accepted, obj.TimelinePlaying = false; end
                if obj.TimelinePlaying && numel(obj.ViewModel.TimelineFrames)<obj.ViewModel.TimelineSettings.FrameCount
                    obj.advanceTimeline();
                else
                    obj.TimelinePlaying = false;
                end
            end
            obj.updateTimelineStatus();
        end

        function onTimelineProgress(obj,progress)
            obj.ViewModel.timelineProgress(progress);
        end

        function exportTimeline(obj)
            assert(~isempty(obj.ViewModel.TimelineFrames),'isacTutorial:NoTimeline','Complete a frame first.');
            session = struct('Settings',obj.ViewModel.TimelineSettings,'Frames',obj.ViewModel.TimelineFrames, ...
                'Note','Original single-frame helper with shared original channel/tracker state and original frame-start timestamps.');
            session.Parameters = obj.ViewModel.State.Parameters;
            session.ChannelSettings = obj.ViewModel.ChannelSettings;
            session.WaveformSettings = obj.ViewModel.WaveformSettings;
            session.CommunicationSettings = obj.ViewModel.CommunicationSettings;
            session.SensingSettings = obj.ViewModel.SensingSettings;
            session.DetectionSettings = obj.ViewModel.DetectionSettings;
            assignin('base','isacTutorialSession',session);
            obj.TimelineStatusLabel.Text = 'Exported as isacTutorialSession.';
        end

        function buildDetection(obj)
            main = uigridlayout(obj.DetectionTab,[1 2]); main.ColumnWidth = {330,'1x'};
            panel = uipanel(main,'Title','Detection and clustering controls');
            side = uigridlayout(panel,[18 2]); side.ColumnWidth = {'1x','1x'};
            side.RowHeight = {60,28,28,28,28,28,28,28,28,28,28,28,28,28,28,36,36,110};
            side.Scrollable = 'on';
            label = uilabel(side,'Text','CFAR tests map cells against a local threshold. DBSCAN groups nearby detected range/angle points.', ...
                'WordWrap','on','FontWeight','bold'); label.Layout.Column = [1 2];
            obj.DetectionControls.Method = obj.detectionDropdown(side,2,'CFAR method',{'CA','GOCA','SOCA','OS'});
            obj.DetectionControls.Mode = obj.detectionDropdown(side,3,'Threshold mode',{'Custom','Auto'});
            obj.DetectionControls.Factor = obj.detectionNumeric(side,4,'Custom threshold factor',[0.1 100],1.5,true);
            obj.DetectionControls.Pfa = obj.detectionNumeric(side,5,'Nominal false-alarm P',[1e-8 0.5],1e-3,true);
            obj.DetectionControls.AutoGuards = uicheckbox(side,'Text','Guards from resolution','Value',true, ...
                'ValueChangedFcn',@(~,~) obj.detectionSettingsChanged());
            obj.DetectionControls.AutoGuards.Layout.Row = 6; obj.DetectionControls.AutoGuards.Layout.Column = [1 2];
            obj.DetectionControls.GuardRange = obj.detectionNumeric(side,7,'Range guards / side',[0 20],5,true);
            obj.DetectionControls.GuardAngle = obj.detectionNumeric(side,8,'Angle guards / side',[0 20],6,true);
            obj.DetectionControls.TrainingRange = obj.detectionNumeric(side,9,'Range training / side',[1 20],4,true);
            obj.DetectionControls.TrainingAngle = obj.detectionNumeric(side,10,'Angle training / side',[1 20],6,true);
            obj.DetectionControls.Rank = obj.detectionNumeric(side,11,'OS rank fraction',[0.01 1],0.75,true);
            obj.DetectionControls.Nonnegative = uicheckbox(side,'Text','Exclude negative-range CUTs','Value',true, ...
                'ValueChangedFcn',@(~,~) obj.detectionSettingsChanged());
            obj.DetectionControls.Nonnegative.Layout.Row = 12; obj.DetectionControls.Nonnegative.Layout.Column = [1 2];
            obj.DetectionControls.EpsilonRange = obj.detectionNumeric(side,13,'DBSCAN radius (m)',[0.01 100],10,true);
            obj.DetectionControls.EpsilonAngle = obj.detectionNumeric(side,14,'DBSCAN radius (degrees)',[0.01 90],10,true);
            obj.DetectionControls.MinPoints = obj.detectionNumeric(side,15,'Minimum points',[1 100],3,true);
            for name = {'GuardRange','GuardAngle','TrainingRange','TrainingAngle','MinPoints'}
                obj.DetectionControls.(name{1}).RoundFractionalValues = 'on';
            end
            actions = uigridlayout(side,[1 2]); actions.Layout.Row = 16; actions.Layout.Column = [1 2]; actions.Padding = [0 0 0 0];
            obj.DetectionControls.Run = uibutton(actions,'Text','Detect and cluster','ButtonPushedFcn',@(~,~) obj.runDetection());
            obj.DetectionControls.Cancel = uibutton(actions,'Text','Cancel','ButtonPushedFcn',@(~,~) obj.cancelDetection());
            actions = uigridlayout(side,[1 2]); actions.Layout.Row = 17; actions.Layout.Column = [1 2]; actions.Padding = [0 0 0 0];
            obj.DetectionControls.Sensing = uibutton(actions,'Text','Open Step 7','ButtonPushedFcn',@(~,~) obj.openSensing());
            obj.DetectionControls.Export = uibutton(actions,'Text','Export results','ButtonPushedFcn',@(~,~) obj.exportDetection());
            label = uilabel(side,'Text', ...
                'Auto uses nominal Pfa = 0.001, matching the example. Try Custom factor 1.5 for comparison. The integrated map differs from single-pulse square-law noise. The original alternative cluster IDs are used for centers; primary labels identify noise for inspection.', ...
                'WordWrap','on'); label.Layout.Row = 18; label.Layout.Column = [1 2];
            content = uigridlayout(main,[7 1]); content.Layout.Column = 2;
            content.RowHeight = {48,36,36,44,'1x',130,0};
            label = uilabel(content,'Text', ...
                'Step 8: inspect eligible cells, compare map amplitudes with local thresholds, and group detections using density in range-angle space.', ...
                'WordWrap','on','FontSize',14); label.Layout.Row = 1;
            toolbar = uigridlayout(content,[1 3]); toolbar.Layout.Row = 2; toolbar.Padding = [0 0 0 0];
            toolbar.ColumnWidth = {'1x',150,150};
            obj.DetectionControls.View = uidropdown(toolbar, ...
                'Items',{'Detections','Threshold comparison','CFAR window','Clusters','DBSCAN neighborhood'}, ...
                'ValueChangedFcn',@(~,~) obj.renderDetection());
            obj.DetectionControls.Display = uidropdown(toolbar,'Items',{'Relative dB','Linear magnitude'}, ...
                'ValueChangedFcn',@(~,~) obj.renderDetection());
            obj.DetectionControls.Details = uicheckbox(toolbar,'Text','Detailed tables', ...
                'ValueChangedFcn',@(~,~) obj.renderDetection());
            toolbar = uigridlayout(content,[1 6]); toolbar.Layout.Row = 3; toolbar.Padding = [0 0 0 0];
            toolbar.ColumnWidth = {100,110,100,110,120,'1x'};
            uilabel(toolbar,'Text','CUT range (m)');
            obj.DetectionControls.SelectedRange = uieditfield(toolbar,'numeric','Limits',[-50 200],'Value',20, ...
                'ValueChangedFcn',@(~,~) obj.renderDetection());
            uilabel(toolbar,'Text','CUT AoA (deg)');
            obj.DetectionControls.SelectedAngle = uieditfield(toolbar,'numeric','Limits',[-90 90],'Value',-20, ...
                'ValueChangedFcn',@(~,~) obj.renderDetection());
            uilabel(toolbar,'Text','Detection index');
            obj.DetectionControls.Point = uieditfield(toolbar,'numeric','Limits',[1 5000],'Value',1, ...
                'RoundFractionalValues','on','ValueChangedFcn',@(~,~) obj.renderDetection());
            obj.DetectionStatusLabel = uilabel(content,'Text','','WordWrap','on'); obj.DetectionStatusLabel.Layout.Row = 4;
            plots = uigridlayout(content,[1 2]); plots.Layout.Row = 5; plots.Padding = [0 0 0 0]; plots.ColumnSpacing = 40;
            obj.DetectionAxes = [uiaxes(plots) uiaxes(plots)];
            explanation = uigridlayout(content,[2 1]); explanation.Layout.Row = 6;
            explanation.Padding = [0 0 0 0]; explanation.RowHeight = {42,'1x'};
            obj.DetectionDetailsLabel = uilabel(explanation,'Text','','WordWrap','on','FontWeight','bold');
            obj.DetectionExplanation = uitextarea(explanation,'Editable','off');
            tables = uigridlayout(content,[1 2]); tables.Layout.Row = 7; tables.Padding = [0 0 0 0];
            obj.DetectionPointTable = uitable(tables,'ColumnEditable',false,'RowName',{});
            obj.DetectionClusterTable = uitable(tables,'ColumnEditable',false,'RowName',{});
            obj.DetectionControls.Content = content; obj.DetectionControls.Tables = tables;
        end

        function field = detectionDropdown(obj,parent,row,labelText,items)
            label = uilabel(parent,'Text',labelText,'WordWrap','on'); label.Layout.Row = row; label.Layout.Column = 1;
            field = uidropdown(parent,'Items',items,'ValueChangedFcn',@(~,~) obj.detectionSettingsChanged());
            field.Layout.Row = row; field.Layout.Column = 2;
        end

        function field = detectionNumeric(obj,parent,row,labelText,limits,value,changesSettings)
            label = uilabel(parent,'Text',labelText,'WordWrap','on'); label.Layout.Row = row; label.Layout.Column = 1;
            callback = @(~,~) obj.renderDetection();
            if changesSettings, callback = @(~,~) obj.detectionSettingsChanged(); end
            field = uieditfield(parent,'numeric','Limits',limits,'Value',value,'ValueChangedFcn',callback);
            field.Layout.Row = row; field.Layout.Column = 2;
        end

        function detectionSettingsChanged(obj)
            c = obj.DetectionControls; s = obj.ViewModel.DetectionSettings;
            s.Method = string(c.Method.Value); s.ThresholdMode = string(c.Mode.Value);
            s.ThresholdFactor = c.Factor.Value; s.ProbabilityFalseAlarm = c.Pfa.Value;
            s.AutomaticGuards = c.AutoGuards.Value;
            s.GuardRange = c.GuardRange.Value; s.GuardAngle = c.GuardAngle.Value;
            s.TrainingRange = c.TrainingRange.Value; s.TrainingAngle = c.TrainingAngle.Value;
            s.OSRankFraction = c.Rank.Value; s.NonnegativeOnly = c.Nonnegative.Value;
            s.EpsilonRange = c.EpsilonRange.Value; s.EpsilonAngle = c.EpsilonAngle.Value;
            s.MinPoints = c.MinPoints.Value;
            obj.ViewModel.updateDetection(s);
        end

        function updateDetectionStatus(obj)
            if isempty(obj.DetectionStatusLabel) || ~isvalid(obj.DetectionStatusLabel), return; end
            busy = obj.ViewModel.DetectionBusy; s = obj.ViewModel.DetectionSettings;
            obj.DetectionStatusLabel.Text = char(obj.ViewModel.DetectionStatus);
            obj.DetectionControls.Run.Enable = obj.onOff(~isempty(fieldnames(obj.ViewModel.SensingResult)) && ~busy);
            obj.DetectionControls.Cancel.Enable = obj.onOff(busy);
            names = {'Method','Mode','Factor','Pfa','AutoGuards','GuardRange','GuardAngle','TrainingRange', ...
                'TrainingAngle','Rank','Nonnegative','EpsilonRange','EpsilonAngle','MinPoints'};
            for n = 1:numel(names), obj.DetectionControls.(names{n}).Enable = obj.onOff(~busy); end
            obj.DetectionControls.Factor.Enable = obj.onOff(~busy && s.ThresholdMode=="Custom");
            obj.DetectionControls.Pfa.Enable = obj.onOff(~busy && s.ThresholdMode=="Auto");
            obj.DetectionControls.GuardRange.Enable = obj.onOff(~busy && ~s.AutomaticGuards);
            obj.DetectionControls.GuardAngle.Enable = obj.onOff(~busy && ~s.AutomaticGuards);
            obj.DetectionControls.Rank.Enable = obj.onOff(~busy && s.Method=="OS");
        end

        function renderDetection(obj)
            if isempty(obj.DetectionAxes) || ~all(isvalid(obj.DetectionAxes)), return; end
            s = obj.ViewModel.DetectionSettings; c = obj.DetectionControls;
            c.Method.Value = char(s.Method); c.Mode.Value = char(s.ThresholdMode);
            c.Factor.Value = s.ThresholdFactor; c.Pfa.Value = s.ProbabilityFalseAlarm;
            c.AutoGuards.Value = s.AutomaticGuards; c.GuardRange.Value = s.GuardRange; c.GuardAngle.Value = s.GuardAngle;
            c.TrainingRange.Value = s.TrainingRange; c.TrainingAngle.Value = s.TrainingAngle;
            c.Rank.Value = s.OSRankFraction; c.Nonnegative.Value = s.NonnegativeOnly;
            c.EpsilonRange.Value = s.EpsilonRange; c.EpsilonAngle.Value = s.EpsilonAngle; c.MinPoints.Value = s.MinPoints;
            obj.updateDetectionStatus();
            if c.Details.Value
                c.Content.RowHeight = {48,36,36,44,'1x',130,140}; c.Tables.Visible = 'on';
            else
                c.Content.RowHeight = {48,36,36,44,'1x',130,0}; c.Tables.Visible = 'off';
            end
            for ax = obj.DetectionAxes
                legend(ax,'off'); colorbar(ax,'off'); cla(ax,'reset'); colormap(ax,parula(256));
            end
            r = obj.ViewModel.DetectionResult; hasResult = ~isempty(fieldnames(r));
            c.Export.Enable = obj.onOff(hasResult);
            c.Point.Enable = obj.onOff(hasResult && ...
                ~isempty(r.ClusterLabels) && strcmp(c.View.Value,'DBSCAN neighborhood'));
            if ~hasResult
                obj.DetectionDetailsLabel.Text = 'Use the current Step 7 map, then choose Detect and cluster.';
                obj.DetectionExplanation.Value = {
                    'The detector tests only cells whose complete guard/training window fits inside the map. Optional negative-range exclusion changes CUT selection, not the underlying map.'
                    'Custom threshold factor multiplies the local background estimate. Auto uses nominal Pfa assumptions that are not calibrated for this integrated amplitude map.'
                    'DBSCAN receives range in metres and AoA in degrees, not detection strength or array indices. The shipped example uses alternative cluster IDs; its returned groups are averaged exactly as in the original code.'};
                obj.DetectionPointTable.Data = []; obj.DetectionClusterTable.Data = [];
                for ax = obj.DetectionAxes
                    text(ax,0.5,0.5,'Run CFAR and DBSCAN to view results','HorizontalAlignment','center');
                    axis(ax,[0 1 0 1]); ax.XTick = []; ax.YTick = [];
                end
                return;
            end
            w = isacTutorial.Models.DetectionModel.window(r,c.SelectedRange.Value,c.SelectedAngle.Value);
            obj.DetectionDetailsLabel.Text = sprintf( ...
                'Guards [%d,%d] / side; training [%d,%d] / side; %d training cells. CUT: %.2f m, %.2f degrees; value %.4g, threshold %.4g, local estimate %.4g; detected %d.', ...
                r.Guards(1),r.Guards(2),r.Training(1),r.Training(2),r.NumTraining,w.Range,w.Angle,w.Value,w.Threshold,w.Noise,w.Detected);
            if s.AutomaticGuards
                c.GuardRange.Value = r.Guards(1); c.GuardAngle.Value = r.Guards(2);
            end
            a = obj.DetectionAxes(1); b = obj.DetectionAxes(2);
            x = r.Input.AoAGrid; y = r.Input.RangeGrid;
            relative = strcmp(c.Display.Value,'Relative dB'); reference = max(r.Map,[],'all');
            switch c.View.Value
                case 'Detections'
                    obj.sensingHeatmap(a,x,y,r.Map,relative,reference);
                    hold(a,'on'); scatter(a,r.DetectionValues(:,2),r.DetectionValues(:,1),12,'k','filled');
                    plot(a,w.Angle,w.Range,'ko','MarkerSize',9); hold(a,'off');
                    title(a,'Map with CFAR detections'); xlabel(a,'Local AoA (degrees)'); ylabel(a,'Bistatic excess range (m)');
                    codes = double(r.TestedMap)+double(r.DetectionMap);
                    imagesc(b,x,y,codes); axis(b,'xy'); clim(b,[0 2]); colormap(b,parula(3));
                    cb = colorbar(b); cb.Ticks = [0 1 2]; cb.TickLabels = {'Not tested','No hit','Hit'};
                    title(b,'CUT eligibility and decisions'); xlabel(b,'Local AoA (degrees)'); ylabel(b,'Bistatic excess range (m)');
                    obj.DetectionExplanation.Value = {
                        'Black points are detected cells, not confirmed UAVs. The right map distinguishes untested cells from tested cells that failed the threshold.'
                        'CUT indices specify row/column locations. The logical CUT result vector corresponds to those supplied locations; it is not a full image.'
                        'Edges are excluded because their complete training/guard windows do not fit. Negative ranges can additionally be excluded as CUTs while remaining in training neighborhoods.'};
                case 'Threshold comparison'
                    obj.sensingHeatmap(a,x,y,r.ThresholdMap,relative,reference);
                    xlabel(a,'Local AoA (degrees)'); ylabel(a,'Bistatic excess range (m)'); title(a,'Local detection threshold');
                    ri = w.Indices(1);
                    plot(b,x,[r.Map(ri,:).' r.ThresholdMap(ri,:).' r.NoiseMap(ri,:).']);
                    xline(b,w.Angle,'--'); xlabel(b,'Local AoA (degrees)'); ylabel(b,'Integrated map amplitude');
                    title(b,sprintf('Range row %.2f m',w.Range)); legend(b,{'Map','Threshold','Local estimate'},'Location','southoutside');
                    obj.DetectionExplanation.Value = {
                        sprintf('%s CFAR estimates a local background. A hit occurs when the CUT amplitude exceeds its threshold.',char(s.Method))
                        'CA uses the training mean. GOCA/SOCA select the greater/smaller of two training-region estimates. OS uses a chosen ordered training value.'
                        'Pfa means P(detection | no target), not the probability that a reported detection is wrong. Here Auto Pfa is nominal because integration and correlated cells change the noise statistics.'};
                case 'CFAR window'
                    wx = x(w.Columns); wy = y(w.Rows);
                    imagesc(a,wx,wy,w.Mask); axis(a,'xy'); clim(a,[1 3]); colormap(a,parula(3));
                    cb = colorbar(a); cb.Ticks = [1 2 3]; cb.TickLabels = {'Training','Guard','CUT'};
                    xlabel(a,'Local AoA (degrees)'); ylabel(a,'Bistatic excess range (m)'); title(a,'Selected CUT neighborhood');
                    obj.sensingHeatmap(b,wx,wy,w.Data,relative,reference);
                    hold(b,'on'); plot(b,w.Angle,w.Range,'ko','MarkerSize',9); hold(b,'off');
                    xlabel(b,'Local AoA (degrees)'); ylabel(b,'Bistatic excess range (m)'); title(b,'Actual map values in the window');
                    obj.DetectionExplanation.Value = {
                        sprintf('Window half-size = guards + training = [%d,%d] cells. The guard rectangle and CUT are excluded from the %d training cells.',r.Offset(1),r.Offset(2),r.NumTraining)
                        sprintf('Guard rule: ceil(resolution/gridStep)+1. Range resolution %.4f m; approximate broadside beamwidth %.2f degrees.',r.Input.RangeResolution,r.Beamwidth)
                        sprintf('Training arithmetic mean %.4g; detector local estimate %.4g. For CA these agree; other methods use different estimators.',w.TrainingMean,w.Noise)
                        'The selected range/angle is snapped to the nearest eligible CUT, so the complete neighborhood is always available.'};
                case 'Clusters'
                    obj.plotDetectionClusters(a,r);
                    title(a,'DBSCAN groups and mean centers'); xlabel(a,'Local AoA (degrees)'); ylabel(a,'Bistatic excess range (m)');
                    bar(b,[nnz(r.PointTypes=="Core"),nnz(r.PointTypes=="Border"),nnz(r.PointTypes=="Noise")]);
                    b.XTick = 1:3; b.XTickLabel = {'Core','Border','Noise'};
                    title(b,'Density classification'); ylabel(b,'Detected points');
                    obj.DetectionExplanation.Value = {
                        'Filled points are core points, hollow points are border points, crosses are noise, and diamonds are unweighted cluster centers.'
                        'Core neighborhoods connect into clusters; border points join a nearby core cluster but do not extend it. The point itself counts toward MinNumPoints.'
                        'The shipped example averages every returned alternative cluster ID. Primary labels still identify core, border, and noise points for inspection.'};
                case 'DBSCAN neighborhood'
                    if isempty(r.ClusterLabels)
                        text(a,0.5,0.5,'No detections to inspect','HorizontalAlignment','center');
                        text(b,0.5,0.5,'Lower the threshold or adjust CFAR bands','HorizontalAlignment','center');
                    else
                        c.Point.Value = min(c.Point.Value,numel(r.ClusterLabels));
                        c.Point.Limits = [1 max(2,numel(r.ClusterLabels))];
                        point = min(round(c.Point.Value),numel(r.ClusterLabels));
                        feature = r.DetectionValues(point,:);
                        delta = (r.DetectionValues-feature)./[s.EpsilonRange s.EpsilonAngle];
                        neighbors = sum(delta.^2,2)<=1+1e-12;
                        t = linspace(0,2*pi,181);
                        scatter(a,r.DetectionValues(:,2),r.DetectionValues(:,1),12,'.'); hold(a,'on');
                        scatter(a,r.DetectionValues(neighbors,2),r.DetectionValues(neighbors,1),28,'filled');
                        plot(a,feature(2)+s.EpsilonAngle*cos(t),feature(1)+s.EpsilonRange*sin(t),'k-');
                        plot(a,feature(2),feature(1),'kd','MarkerSize',9); hold(a,'off');
                        xlabel(a,'Local AoA (degrees)'); ylabel(a,'Bistatic excess range (m)'); title(a,'Ellipse in physical feature units');
                        scatter(b,delta(:,2),delta(:,1),12,'.'); hold(b,'on');
                        scatter(b,delta(neighbors,2),delta(neighbors,1),28,'filled'); plot(b,cos(t),sin(t),'k-'); hold(b,'off');
                        axis(b,'equal'); xlim(b,[-2 2]); ylim(b,[-2 2]);
                        xlabel(b,'Angle difference / epsilonAngle'); ylabel(b,'Range difference / epsilonRange'); title(b,'Unit-circle neighborhood after scaling');
                        obj.DetectionDetailsLabel.Text = sprintf('Detection %d: %.2f m, %.2f degrees; %d neighbors including itself; %s; cluster label %d.', ...
                            point,feature(1),feature(2),nnz(neighbors),char(r.PointTypes(point)),r.ClusterLabels(point));
                    end
                    obj.DetectionExplanation.Value = {
                        '(rangeDifference/epsilonRange)^2 + (angleDifference/epsilonAngle)^2 <= 1 defines the neighborhood.'
                        sprintf('Separate radii: %.3g metres and %.3g degrees. At least %d points, including the point itself, make a core point.',s.EpsilonRange,s.EpsilonAngle,s.MinPoints)
                        'Points can belong to one connected cluster even when they are not all in one neighborhood. A border point cannot connect two clusters by expanding its own neighborhood.'};
            end
            if s.ThresholdMode=="Custom"
                note = sprintf('Custom factor %.3g is active; nominal Pfa is not used. Tune the factor empirically for this integrated amplitude map.',s.ThresholdFactor);
            else
                note = sprintf('Auto nominal Pfa %.3g is active. Actual false-alarm performance of this integrated map has not been calibrated.',s.ProbabilityFalseAlarm);
            end
            obj.DetectionExplanation.Value = [obj.DetectionExplanation.Value;{note}];
            obj.DetectionPointTable.Data = r.DetectionTable; obj.DetectionClusterTable.Data = r.ClusterTable;
            for ax = obj.DetectionAxes, grid(ax,'on'); end
        end

        function plotDetectionClusters(~,ax,r)
            if isempty(r.DetectionValues)
                text(ax,0.5,0.5,'No detections to cluster','HorizontalAlignment','center');
                return;
            end
            hold(ax,'on'); colors = ax.ColorOrder;
            primary = r.ClusterLabels; if isfield(r,'PrimaryLabels'), primary=r.PrimaryLabels; end
            for n = 1:height(r.ClusterTable)
                id = r.ClusterTable.ClusterID(n); members = r.ClusterLabels==id;
                core = members & r.CorePoints & primary>0; border = members & ~r.CorePoints & primary>0;
                color = colors(mod(n-1,size(colors,1))+1,:);
                scatter(ax,r.DetectionValues(core,2),r.DetectionValues(core,1),24,color,'filled');
                scatter(ax,r.DetectionValues(border,2),r.DetectionValues(border,1),24,color);
                center = r.ClusterCenters(n,:); plot(ax,center(2),center(1),'kd','MarkerSize',9,'LineWidth',1.2);
                text(ax,center(2),center(1),sprintf(' C%d',id));
            end
            noise = primary<=0;
            scatter(ax,r.DetectionValues(noise,2),r.DetectionValues(noise,1),24,'k','x');
            hold(ax,'off');
        end

        function onDetectionComplete(obj,result,exception,wasCancelled)
            if wasCancelled
                obj.ViewModel.failDetection('CFAR and DBSCAN cancelled.');
            elseif ~isempty(exception)
                obj.ViewModel.failDetection(exception.message);
                uialert(obj.UIFigure,exception.message,'CFAR and DBSCAN failed');
            else
                obj.ViewModel.finishDetection(result);
            end
        end

        function onDetectionProgress(obj,progress)
            obj.ViewModel.detectionProgress(progress);
        end

        function exportDetection(obj)
            r = obj.ViewModel.DetectionResult;
            assert(~isempty(fieldnames(r)),'isacTutorial:NoDetection','Run CFAR and DBSCAN first.');
            assignin('base','isacTutorialDetections',r);
            obj.DetectionStatusLabel.Text = 'Exported as isacTutorialDetections.';
        end

        function buildSensing(obj)
            main = uigridlayout(obj.SensingTab,[1 2]); main.ColumnWidth = {330,'1x'};
            panel = uipanel(main,'Title','Sensing processing controls');
            side = uigridlayout(panel,[15 2]); side.ColumnWidth = {'1x','1x'};
            side.RowHeight = {70,28,28,28,28,28,28,28,28,28,28,28,36,36,100};
            side.Scrollable = 'on';
            label = uilabel(side,'Text', ...
                'Follow five stages from CSI to the range-AoA map. Change processing settings, then process again. Display selectors reuse the computed results.', ...
                'WordWrap','on','FontWeight','bold'); label.Layout.Column = [1 2];
            obj.SensingControls.Background = uicheckbox(side,'Text','Suppress background', ...
                'Value',true,'ValueChangedFcn',@(~,~) obj.sensingSettingsChanged());
            obj.SensingControls.Background.Layout.Row = 2; obj.SensingControls.Background.Layout.Column = [1 2];
            obj.SensingControls.AoDEnabled = uicheckbox(side,'Text','Include projected AoD scan', ...
                'Value',true,'ValueChangedFcn',@(~,~) obj.sensingSettingsChanged());
            obj.SensingControls.AoDEnabled.Layout.Row = 3; obj.SensingControls.AoDEnabled.Layout.Column = [1 2];
            obj.SensingControls.RangeMin = obj.sensingNumeric(side,4,'Minimum range (m)',[-50 0],-20,true);
            obj.SensingControls.RangeMax = obj.sensingNumeric(side,5,'Maximum range (m)',[10 200],100,true);
            obj.SensingControls.Oversampling = obj.sensingNumeric(side,6,'Range samples / resolution',[1 8],4,true);
            obj.SensingControls.Oversampling.RoundFractionalValues = 'on';
            obj.SensingControls.AoDCount = obj.sensingDropdown(side,7,'AoD candidates',{'Automatic','13','25','51','101'},true);
            obj.SensingControls.AoACount = obj.sensingDropdown(side,8,'AoA candidates',{'Automatic','13','25','51','101'},true);
            obj.SensingControls.Symbol = obj.sensingNumeric(side,9,'Frame symbol (zero-based)',[0 559],0,false);
            obj.SensingControls.Symbol.RoundFractionalValues = 'on';
            obj.SensingControls.Rx = obj.sensingNumeric(side,10,'Rx antenna (one-based)',[1 8],1,false);
            obj.SensingControls.Rx.RoundFractionalValues = 'on';
            obj.SensingControls.AoD = obj.sensingNumeric(side,11,'Selected AoD (degrees)',[-90 90],0,false);
            obj.SensingControls.AoA = obj.sensingNumeric(side,12,'Selected AoA (degrees)',[-90 90],0,false);
            actions = uigridlayout(side,[1 2]); actions.Layout.Row = 13; actions.Layout.Column = [1 2];
            actions.Padding = [0 0 0 0];
            obj.SensingControls.Process = uibutton(actions,'Text','Process CSI','ButtonPushedFcn',@(~,~) obj.processSensing());
            obj.SensingControls.Cancel = uibutton(actions,'Text','Cancel','ButtonPushedFcn',@(~,~) obj.cancelSensing());
            actions = uigridlayout(side,[1 2]); actions.Layout.Row = 14; actions.Layout.Column = [1 2];
            actions.Padding = [0 0 0 0];
            obj.SensingControls.CSI = uibutton(actions,'Text','Open CSI','ButtonPushedFcn',@(~,~) obj.openCSI());
            obj.SensingControls.Export = uibutton(actions,'Text','Export sensing','ButtonPushedFcn',@(~,~) obj.exportSensing());
            label = uilabel(side,'Text', ...
                'Angles are local to each array and assume zero elevation. AoD uses projected Tx indices, so its peaks do not independently establish UAV departure directions. CFAR comes in Step 8.', ...
                'WordWrap','on'); label.Layout.Row = 15; label.Layout.Column = [1 2];
            content = uigridlayout(main,[7 1]); content.Layout.Column = 2;
            content.RowHeight = {48,36,36,42,'1x',130,0};
            label = uilabel(content,'Text', ...
                'Step 7: suppress the constant component, scan departure patterns, compensate delay, scan arrival patterns, and integrate energy.', ...
                'WordWrap','on','FontSize',14); label.Layout.Row = 1;
            toolbar = uigridlayout(content,[1 4]); toolbar.Layout.Row = 2;
            toolbar.ColumnWidth = {'1x',130,120,140}; toolbar.Padding = [0 0 0 0];
            obj.SensingControls.Stage = uidropdown(toolbar, ...
                'Items',{'Background suppression','AoD','Range','AoA','Energy integration'}, ...
                'ValueChangedFcn',@(~,~) obj.renderSensing());
            obj.SensingControls.View = uidropdown(toolbar,'Items',{'Data slice','Steering weights'}, ...
                'ValueChangedFcn',@(~,~) obj.renderSensing());
            obj.SensingControls.Display = uidropdown(toolbar,'Items',{'Relative dB','Linear magnitude'}, ...
                'ValueChangedFcn',@(~,~) obj.renderSensing());
            obj.SensingControls.Details = uicheckbox(toolbar,'Text','Detailed tables', ...
                'ValueChangedFcn',@(~,~) obj.renderSensing());
            toolbar = uigridlayout(content,[1 4]); toolbar.Layout.Row = 3;
            toolbar.ColumnWidth = {150,130,150,'1x'}; toolbar.Padding = [0 0 0 0];
            uilabel(toolbar,'Text','Selected range (m)');
            obj.SensingControls.Range = uieditfield(toolbar,'numeric','Limits',[-50 200],'Value',0, ...
                'ValueChangedFcn',@(~,~) obj.renderSensing());
            obj.SensingControls.Scope = uidropdown(toolbar,'Items',{'Selected slot','Full frame'}, ...
                'ValueChangedFcn',@(~,~) obj.renderSensing());
            obj.SensingControls.Truth = uicheckbox(toolbar,'Text','Geometric truth on map', ...
                'ValueChangedFcn',@(~,~) obj.renderSensing());
            obj.SensingStatusLabel = uilabel(content,'Text','','WordWrap','on');
            obj.SensingStatusLabel.Layout.Row = 4;
            plots = uigridlayout(content,[1 2]); plots.Layout.Row = 5;
            plots.Padding = [0 0 0 0]; plots.ColumnSpacing = 40;
            obj.SensingAxes = [uiaxes(plots) uiaxes(plots)];
            explanation = uigridlayout(content,[2 1]); explanation.Layout.Row = 6;
            explanation.Padding = [0 0 0 0]; explanation.RowHeight = {42,'1x'};
            obj.SensingDimensionsLabel = uilabel(explanation,'Text','','WordWrap','on','FontWeight','bold');
            obj.SensingExplanation = uitextarea(explanation,'Editable','off');
            tables = uigridlayout(content,[1 2]); tables.Layout.Row = 7; tables.Padding = [0 0 0 0];
            obj.SensingSummaryTable = uitable(tables,'ColumnEditable',false,'RowName',{});
            obj.SensingSliceTable = uitable(tables,'ColumnEditable',false);
            obj.SensingControls.Content = content; obj.SensingControls.Tables = tables;
        end

        function field = sensingNumeric(obj,parent,row,labelText,limits,value,changesSettings)
            label = uilabel(parent,'Text',labelText,'WordWrap','on');
            label.Layout.Row = row; label.Layout.Column = 1;
            callback = @(~,~) obj.renderSensing();
            if changesSettings, callback = @(~,~) obj.sensingSettingsChanged(); end
            field = uieditfield(parent,'numeric','Limits',limits,'Value',value,'ValueChangedFcn',callback);
            field.Layout.Row = row; field.Layout.Column = 2;
        end

        function field = sensingDropdown(obj,parent,row,labelText,items,changesSettings)
            label = uilabel(parent,'Text',labelText,'WordWrap','on');
            label.Layout.Row = row; label.Layout.Column = 1;
            callback = @(~,~) obj.renderSensing();
            if changesSettings, callback = @(~,~) obj.sensingSettingsChanged(); end
            field = uidropdown(parent,'Items',items,'ValueChangedFcn',callback);
            field.Layout.Row = row; field.Layout.Column = 2;
        end

        function sensingSettingsChanged(obj)
            s = obj.ViewModel.SensingSettings;
            s.SuppressBackground = obj.SensingControls.Background.Value;
            s.UseAoD = obj.SensingControls.AoDEnabled.Value;
            s.MinimumRange = obj.SensingControls.RangeMin.Value;
            s.MaximumRange = obj.SensingControls.RangeMax.Value;
            s.RangeOversampling = obj.SensingControls.Oversampling.Value;
            s.NumAoD = str2double(obj.SensingControls.AoDCount.Value);
            s.NumAoA = str2double(obj.SensingControls.AoACount.Value);
            if isnan(s.NumAoD), s.NumAoD = 0; end
            if isnan(s.NumAoA), s.NumAoA = 0; end
            obj.ViewModel.updateSensing(s);
        end

        function updateSensingStatus(obj)
            if isempty(obj.SensingStatusLabel) || ~isvalid(obj.SensingStatusLabel), return; end
            busy = obj.ViewModel.SensingBusy;
            hasCSI = ~isempty(fieldnames(obj.ViewModel.CommunicationResult));
            obj.SensingStatusLabel.Text = char(obj.ViewModel.SensingStatus);
            obj.SensingControls.Process.Enable = obj.onOff(hasCSI && ~busy);
            obj.SensingControls.Cancel.Enable = obj.onOff(busy);
            settingsNames = {'Background','AoDEnabled','RangeMin','RangeMax','Oversampling','AoDCount','AoACount'};
            for n = 1:numel(settingsNames)
                obj.SensingControls.(settingsNames{n}).Enable = obj.onOff(~busy);
            end
            if obj.ViewModel.WaveformSettings.Profile=="5G NR"
                for n=1:numel(settingsNames), obj.SensingControls.(settingsNames{n}).Enable='off'; end
                obj.SensingControls.Background.Enable = obj.onOff(~busy);
            end
        end

        function renderSensing(obj)
            if isempty(obj.SensingAxes) || ~all(isvalid(obj.SensingAxes)), return; end
            obj.updateSensingStatus();
            settings = obj.ViewModel.SensingSettings;
            obj.SensingControls.Background.Value = settings.SuppressBackground;
            obj.SensingControls.AoDEnabled.Value = settings.UseAoD;
            obj.SensingControls.RangeMin.Value = settings.MinimumRange;
            obj.SensingControls.RangeMax.Value = settings.MaximumRange;
            obj.SensingControls.Oversampling.Value = settings.RangeOversampling;
            counts = {'AoDCount','AoACount'}; values = [settings.NumAoD settings.NumAoA];
            for n = 1:2
                value = 'Automatic'; if values(n)>0, value = char(string(values(n))); end
                obj.SensingControls.(counts{n}).Value = value;
            end
            if obj.SensingControls.Details.Value
                obj.SensingControls.Content.RowHeight = {48,36,36,42,'1x',130,140};
                obj.SensingControls.Tables.Visible = 'on';
            else
                obj.SensingControls.Content.RowHeight = {48,36,36,42,'1x',130,0};
                obj.SensingControls.Tables.Visible = 'off';
            end
            for ax = obj.SensingAxes
                legend(ax,'off'); colorbar(ax,'off'); cla(ax,'reset');
            end
            r = obj.ViewModel.SensingResult;
            hasResult = ~isempty(fieldnames(r));
            obj.SensingControls.Export.Enable = obj.onOff(hasResult);
            if ~hasResult
                obj.SensingDimensionsLabel.Text = 'Process the current timing-restored CSI to inspect stage outputs.';
                obj.SensingExplanation.Value = {
                    'Receive a frame in Step 4 or 6, then choose Process CSI. The zero-Doppler filter removes the constant slow-time component, not every background reflection.'
                    'AoD uses a constructed Tx dimension. Range and AoA scan delay and arrival patterns. Energy integration produces a range-AoA response map; it is not yet a CFAR detection map.'};
                obj.SensingSummaryTable.Data = []; obj.SensingSliceTable.Data = [];
                for ax = obj.SensingAxes
                    text(ax,0.5,0.5,'Process CSI to view sensing stages','HorizontalAlignment','center');
                    axis(ax,[0 1 0 1]); ax.XTick = []; ax.YTick = [];
                end
                return;
            end
            obj.SensingControls.Symbol.Value = min(obj.SensingControls.Symbol.Value,r.Dimensions(2)-1);
            obj.SensingControls.Symbol.Limits = [0 r.Dimensions(2)-1];
            obj.SensingControls.Rx.Value = min(obj.SensingControls.Rx.Value,r.Dimensions(3));
            obj.SensingControls.Rx.Limits = [1 r.Dimensions(3)];
            stage = obj.SensingControls.Stage.Value;
            weights = strcmp(obj.SensingControls.View.Value,'Steering weights');
            supportsWeights = ismember(stage,{'AoD','Range','AoA'}) && (r.Settings.UseAoD || ~strcmp(stage,'AoD'));
            obj.SensingControls.View.Enable = obj.onOff(supportsWeights);
            if ~supportsWeights, obj.SensingControls.View.Value = 'Data slice'; end
            weights = weights && supportsWeights;
            selection = struct('Stage',stage,'Weights',weights,'Symbol',obj.SensingControls.Symbol.Value, ...
                'Rx',obj.SensingControls.Rx.Value,'AoD',obj.SensingControls.AoD.Value, ...
                'AoA',obj.SensingControls.AoA.Value,'Range',obj.SensingControls.Range.Value, ...
                'FullFrame',strcmp(obj.SensingControls.Scope.Value,'Full frame'));
            s = isacTutorial.Models.SensingModel.slice(r,selection);
            obj.SensingDimensionsLabel.Text = sprintf('%s slice: %d rows x %d columns. %s. Original shipped-example matrix operations.', ...
                stage,s.Shape(1),s.Shape(2),s.Fixed);
            a = obj.SensingAxes(1); b = obj.SensingAxes(2);
            reference = max(abs(s.Matrix),[],'all');
            relative = strcmp(obj.SensingControls.Display.Value,'Relative dB');
            if strcmp(stage,'Background suppression')
                reference = max(abs(s.Before),[],'all');
                obj.sensingHeatmap(a,s.X,s.Y,s.Before,relative,reference);
                obj.sensingHeatmap(b,s.X,s.Y,s.Matrix,relative,reference);
                title(a,'Before suppression'); title(b,'After suppression');
                for ax = obj.SensingAxes, xlabel(ax,s.XLabel); ylabel(ax,s.YLabel); end
                obj.SensingExplanation.Value = {
                    'X = fft(CSI,[],2); X(:,1,:,:) = 0; x = ifft(X,[],2). Equivalently: x = CSI - mean(CSI,2).'
                    sprintf('The mean is removed separately for each subcarrier and Rx. Retained effective-CSI energy: %.2f%%. Both panels share a display reference.',100*double(r.FilteredEnergy)/max(double(r.InputEnergy),eps))
                    'This removes the constant component across the frame. Time-varying clutter can remain, and targets with little Doppler can be attenuated. It is not complete background separation.'};
            elseif strcmp(stage,'Energy integration')
                obj.sensingHeatmap(a,s.X,s.Y,s.Matrix,relative,reference);
                xlabel(a,s.XLabel); ylabel(a,s.YLabel); title(a,'Integrated range-AoA response');
                obj.sensingHeatmap(b,s.ContributionSymbols,r.AoDGrid,s.Contributions,relative,max(abs(s.Contributions),[],'all'));
                xlabel(b,'Frame symbol (zero-based)'); ylabel(b,'Candidate local AoD (degrees)');
                title(b,'Contributions to the selected map cell');
                hold(a,'on'); plot(a,s.SelectedValues(2),s.SelectedValues(3),'ko','MarkerSize',9); hold(a,'off');
                if obj.SensingControls.Truth.Value
                    state = obj.ViewModel.State;
                    hold(a,'on');
                    scatter(a,state.AoA,state.SceneTable.ExcessRange_m,60,'x','LineWidth',1.5);
                    for n = 1:numel(state.AoA)
                        text(a,state.AoA(n),state.SceneTable.ExcessRange_m(n),sprintf(' UAV %d truth',n));
                    end
                    hold(a,'off');
                end
                obj.SensingExplanation.Value = {
                    'sumRangeAoAMap = sqrt(sum(abs(x).^2,3)).''; the collapsed dimension represents AoD x symbol, not Rx antennas.'
                    sprintf('Each map cell sums squared magnitudes across %d AoDs and %d symbols, then takes the square root. This is energy integration, not an arithmetic average.',r.Dimensions(5),r.Dimensions(2))
                    'The right panel shows the selected cell before collapsing AoD and symbol. Plot scope can show one slot, while the map always integrates the full processed frame.'
                    'A peak is a candidate response, not a detected UAV. Optional truth markers show direct geometry; multipath can produce different angles/ranges. CFAR and DBSCAN follow in Step 8.'};
            else
                obj.sensingHeatmap(a,s.X,s.Y,s.Matrix,relative,reference);
                imagesc(b,s.X,s.Y,rad2deg(angle(s.Matrix))); axis(b,'xy'); clim(b,[-180 180]); colorbar(b);
                for ax = obj.SensingAxes, xlabel(ax,s.XLabel); ylabel(ax,s.YLabel); end
                title(a,[stage ': magnitude']); title(b,[stage ': phase (degrees)']);
                if weights, title(a,[stage ' steering weights: magnitude']); end
                switch stage
                    case 'AoD'
                        obj.SensingExplanation.Value = {
                            'Conceptual operation: x = permute(x,[4 1 3 2]); x = txsv'' * reshape(x,numTxAntennas,[]).'
                            'Each row tests one departure pattern; each column fixes a subcarrier, Rx, and symbol. The Tx-index sum emphasizes matching spatial phases.'
                            'Here Hproj = Heff x w^H, so AoD factors as g = txsv^H x conj(w), followed by g x Heff. Peaks follow the known projected weights, not independently recovered UAV departure angles.'
                            'AoD combining does not sum over subcarriers. Its factor is constant over frequency here, so each surviving path retains its delay-dependent phase progression.'};
                    case 'Range'
                        obj.SensingExplanation.Value = {
                            'Reorder to [subcarrier,Rx,AoD,symbol], then use rngsv.'' * reshape(x,numSubcarriers,[]). The dot-transpose does not conjugate the positive delay compensation.'
                            sprintf('Candidate total path D = excess range + %.4f m baseline. Delay = D/c; rangeFFTBins = D/(c/B). Each weight is exp(j*2*pi*k*SCS*delay)/K.',r.Baseline)
                            sprintf('Range resolution c/B = %.4f m; grid step = %.4f m. Finer grid samples do not improve physical resolution.',r.RangeResolution,r.RangeResolution/r.Settings.RangeOversampling)
                            'Negative excess-range candidates are mathematical scan points; a direct target-scattered path has nonnegative excess range. Noise, sidelobes, interpolation, and ambiguity can create responses there.'};
                    case 'AoA'
                        obj.SensingExplanation.Value = {
                            'Reorder to [Rx,range,AoD,symbol], then use rxsv'' * reshape(x,numRxAntennas,[]). Each row tests one arrival-angle pattern.'
                            'Rx combining aligns the relative phases across antennas for a candidate direction. Multipath is a sum of patterns; different directions may appear as separate peaks if angular/range resolution permits.'
                            'Angles are local to the Rx array, not global bearings. Steering assumes zero elevation, consistent with the coplanar tutorial scene. Multipath arrival angles can point to a reflector rather than the UAV.'};
                end
            end
            if weights
                obj.SensingExplanation.Value = [obj.SensingExplanation.Value; ...
                    {'Weight columns are candidate patterns. Their magnitudes/phases are predetermined corrections; they are not measured echo strengths.'}];
            end
            if ~r.Settings.SuppressBackground && strcmp(stage,'Background suppression')
                obj.SensingExplanation.Value = [{'Background suppression is disabled; both panels show the same input.'};obj.SensingExplanation.Value];
            end
            if ~r.Settings.UseAoD && strcmp(stage,'AoD')
                obj.SensingExplanation.Value = [{'AoD is bypassed: one identity factor is used, so there is no departure-angle scan.'};obj.SensingExplanation.Value];
            end
            if isfield(r,'Backend') && r.Backend=="shipped" && strcmp(stage,'AoD')
                obj.SensingExplanation.Value = {
                        'Tx-index values project the effective channel using the known transmit weights.'
                    'Original operation: permute to [Tx,subcarrier,Rx,symbol], reshape, and multiply by txsv''.'
                    'Tx-index values use the original per-slot SVD precoding; they are not independent antenna soundings.'};
            end
            obj.SensingSummaryTable.Data = r.StageSummary;
            obj.SensingSliceTable.Data = s.Table;
            obj.SensingSliceTable.RowName = s.TableRows;
            obj.SensingSliceTable.ColumnName = s.TableColumns;
            for ax = obj.SensingAxes, grid(ax,'on'); end
        end

        function sensingHeatmap(~,ax,x,y,z,relative,reference)
            magnitude = double(abs(z));
            if relative
                magnitude = 20*log10(max(magnitude,realmin('single'))/max(double(reference),realmin('single')));
            end
            imagesc(ax,x,y,magnitude); axis(ax,'xy'); colorbar(ax);
            if relative, clim(ax,[-60 0]); end
            if ~relative, clim(ax,[0 max(double(reference),eps)]); end
        end

        function onSensingComplete(obj,result,exception,wasCancelled)
            if wasCancelled
                obj.ViewModel.failSensing('Sensing processing cancelled.');
            elseif ~isempty(exception)
                obj.ViewModel.failSensing(exception.message);
                uialert(obj.UIFigure,exception.message,'Sensing processing failed');
            else
                obj.ViewModel.finishSensing(result);
            end
        end

        function onSensingProgress(obj,progress)
            obj.ViewModel.sensingProgress(progress);
        end

        function exportSensing(obj)
            r = obj.ViewModel.SensingResult;
            assert(~isempty(fieldnames(r)),'isacTutorial:NoSensing','Process CSI first.');
            assignin('base','isacTutorialSensing',r);
            obj.SensingStatusLabel.Text = 'Sensing stages exported as isacTutorialSensing.';
        end

        function buildCSI(obj)
            main = uigridlayout(obj.CSITab,[1 2]);
            main.ColumnWidth = {330,'1x'};
            panel = uipanel(main,'Title','Choose a 2D channel slice');
            side = uigridlayout(panel,[13 2]);
            side.ColumnWidth = {'1x','1x'};
            side.RowHeight = {78,48,48,28,28,28,28,36,36,36,36,100,100};
            side.Scrollable = 'on';
            label = uilabel(side,'Text', ...
                'CSI means channel state information. Fix dimensions and inspect the remaining values as a matrix. These values include the sum of propagation paths.', ...
                'WordWrap','on','FontWeight','bold');
            label.Layout.Column = [1 2];
            obj.CSIControls.Source = obj.csiDropdown(side,2,'CSI source', ...
                {'Timing restored','Receiver aligned'});
            obj.CSIControls.Source.Tooltip = 'Timing restored: EffectiveCSI for sensing. Receiver aligned: EstimatedCSI after synchronization for decoding.';
            obj.CSIControls.Representation = obj.csiDropdown(side,3,'Channel representation', ...
                {'Effective port','Projected Tx'});
            obj.CSIControls.Representation.Value='Projected Tx';
            obj.CSIControls.Representation.Tooltip = 'Effective port is measured. Projected Tx indices are a rank-one construction from the known antenna weights.';
            obj.CSIControls.Subcarrier = obj.csiNumeric(side,4,'Subcarrier (zero-based)',[0 743],0);
            obj.CSIControls.Symbol = obj.csiNumeric(side,5,'Frame symbol (zero-based)',[0 559],0);
            obj.CSIControls.Rx = obj.csiNumeric(side,6,'Rx antenna (one-based)',[1 8],1);
            obj.CSIControls.Tx = obj.csiNumeric(side,7,'Projected Tx (one-based)',[1 8],1);
            obj.CSIControls.OpenReceiver = uibutton(side,'Text','Open Communication', ...
                'ButtonPushedFcn',@(~,~) obj.openCommunication());
            obj.CSIControls.OpenReceiver.Layout.Row = 8;
            obj.CSIControls.OpenReceiver.Layout.Column = [1 2];
            obj.CSIControls.Run = uibutton(side,'Text','Receive current frame', ...
                'ButtonPushedFcn',@(~,~) obj.runCommunication());
            obj.CSIControls.Run.Layout.Row = 9;
            obj.CSIControls.Run.Layout.Column = [1 2];
            obj.CSIControls.Cancel = uibutton(side,'Text','Cancel receiver run', ...
                'ButtonPushedFcn',@(~,~) obj.cancelCommunication());
            obj.CSIControls.Cancel.Layout.Row = 10;
            obj.CSIControls.Cancel.Layout.Column = [1 2];
            obj.CSIControls.Export = uibutton(side,'Text','Export displayed slice', ...
                'ButtonPushedFcn',@(~,~) obj.exportCSISlice());
            obj.CSIControls.Export.Layout.Row = 11;
            obj.CSIControls.Export.Layout.Column = [1 2];
            label = uilabel(side,'Text', ...
                'Start with Rx by Tx indices. Fix subcarrier and symbol, then compare the effective Rx vector with the projected Tx matrix. Change only one selector at a time.', ...
                'WordWrap','on');
            label.Layout.Row = 12;
            label.Layout.Column = [1 2];
            label = uilabel(side,'Text', ...
                'One active pilot port gives one effective channel per Rx. Projecting onto known Tx weights cannot recover independent physical Tx channels or separate all paths.', ...
                'WordWrap','on');
            label.Layout.Row = 13;
            label.Layout.Column = [1 2];
            content = uigridlayout(main,[7 1]);
            content.Layout.Column = 2;
            content.RowHeight = {50,36,42,52,'1x',100,0};
            label = uilabel(content,'Text', ...
                'Step 6: explore the channel before sensing processing. Magnitude shows response strength; phase shows relative rotation across frequency, time, and antennas.', ...
                'WordWrap','on','FontSize',14);
            label.Layout.Row = 1;
            toolbar = uigridlayout(content,[1 4]);
            toolbar.Layout.Row = 2;
            toolbar.ColumnWidth = {'1x',120,130,150};
            toolbar.Padding = [0 0 0 0];
            obj.CSIControls.View = uidropdown(toolbar, ...
                'Items',{'Rx by Tx indices','Subcarrier by symbol','Subcarrier by Rx', ...
                'Rx by symbol','Frequency and time phase'}, ...
                'ValueChangedFcn',@(~,~) obj.renderCSI());
            obj.CSIControls.Scope = uidropdown(toolbar,'Items',{'Selected slot','Full frame'}, ...
                'ValueChangedFcn',@(~,~) obj.renderCSI());
            obj.CSIControls.Magnitude = uidropdown(toolbar,'Items',{'Linear magnitude','Magnitude (dB)'}, ...
                'ValueChangedFcn',@(~,~) obj.renderCSI());
            obj.CSIControls.ShowTable = uicheckbox(toolbar,'Text','Numeric preview','Value',false, ...
                'ValueChangedFcn',@(~,~) obj.renderCSI());
            obj.CSIStatusLabel = uilabel(content,'Text','','WordWrap','on');
            obj.CSIStatusLabel.Layout.Row = 3;
            obj.CSIDimensionsLabel = uilabel(content,'Text','','WordWrap','on','FontWeight','bold');
            obj.CSIDimensionsLabel.Layout.Row = 4;
            plots = uigridlayout(content,[1 2]);
            plots.Layout.Row = 5;
            plots.Padding = [0 0 0 0];
            plots.ColumnSpacing = 40;
            obj.CSIAxes = [uiaxes(plots) uiaxes(plots)];
            explanation = uigridlayout(content,[2 1]);
            explanation.Layout.Row = 6;
            explanation.Padding = [0 0 0 0];
            explanation.RowHeight = {36,'1x'};
            obj.CSISampleLabel = uilabel(explanation,'Text','','WordWrap','on');
            obj.CSIExplanation = uitextarea(explanation,'Editable','off');
            obj.CSITable = uitable(content,'ColumnEditable',false,'Visible','off');
            obj.CSITable.Layout.Row = 7;
            obj.CSIControls.Content = content;
        end

        function field = csiDropdown(obj,parent,row,labelText,items)
            label = uilabel(parent,'Text',labelText,'WordWrap','on');
            label.Layout.Row = row; label.Layout.Column = 1;
            field = uidropdown(parent,'Items',items,'ValueChangedFcn',@(~,~) obj.renderCSI());
            field.Layout.Row = row; field.Layout.Column = 2;
        end

        function field = csiNumeric(obj,parent,row,labelText,limits,value)
            label = uilabel(parent,'Text',labelText,'WordWrap','on');
            label.Layout.Row = row; label.Layout.Column = 1;
            field = uieditfield(parent,'numeric','Limits',limits,'Value',value, ...
                'RoundFractionalValues','on','ValueChangedFcn',@(~,~) obj.renderCSI());
            field.Layout.Row = row; field.Layout.Column = 2;
        end

        function updateCSIStatus(obj)
            if isempty(obj.CSIStatusLabel) || ~isvalid(obj.CSIStatusLabel)
                return;
            end
            hasWaveform = ~isempty(fieldnames(obj.ViewModel.WaveformGenerated));
            busy = obj.ViewModel.CommunicationBusy;
            obj.CSIStatusLabel.Text = char(obj.ViewModel.CommunicationStatus);
            obj.CSIControls.Run.Enable = obj.onOff(hasWaveform && ~busy);
            obj.CSIControls.Cancel.Enable = obj.onOff(busy);
        end

        function selection = csiSelection(obj)
            selection.Source = 'EffectiveCSI';
            if strcmp(obj.CSIControls.Source.Value,'Receiver aligned')
                selection.Source = 'EstimatedCSI';
            end
            selection.ProjectTx = strcmp(obj.CSIControls.Representation.Value,'Projected Tx');
            selection.Subcarrier = obj.CSIControls.Subcarrier.Value;
            selection.Symbol = obj.CSIControls.Symbol.Value;
            selection.Rx = obj.CSIControls.Rx.Value;
            selection.Tx = obj.CSIControls.Tx.Value;
            selection.View = obj.CSIControls.View.Value;
            selection.FrameScope = strcmp(obj.CSIControls.Scope.Value,'Full frame');
        end

        function renderCSI(obj)
            if isempty(obj.CSIAxes) || ~all(isvalid(obj.CSIAxes))
                return;
            end
            obj.updateCSIStatus();
            result = obj.ViewModel.CommunicationResult;
            waveform = obj.ViewModel.WaveformGenerated;
            hasResult = ~isempty(fieldnames(result)) && ~isempty(fieldnames(waveform));
            obj.CSIControls.Export.Enable = obj.onOff(hasResult);
            obj.CSIControls.Tx.Enable = obj.onOff(strcmp(obj.CSIControls.Representation.Value,'Projected Tx'));
            if obj.CSIControls.ShowTable.Value
                obj.CSIControls.Content.RowHeight = {50,36,42,52,'1x',100,140};
                obj.CSITable.Visible = 'on';
            else
                obj.CSIControls.Content.RowHeight = {50,36,42,52,'1x',100,0};
                obj.CSITable.Visible = 'off';
            end
            for ax = obj.CSIAxes
                legend(ax,'off'); colorbar(ax,'off'); cla(ax,'reset');
            end
            if ~hasResult
                obj.CSIDimensionsLabel.Text = 'Receive the current generated frame to explore its measured CSI.';
                obj.CSISampleLabel.Text = '';
                obj.CSITable.Data = [];
                obj.CSIExplanation.Value = {
                'The receiver estimates one effective channel per Rx from known reference signals, then interpolates across the resource grid.'
                    'Generate a waveform in Tab 3 or 5, then choose Receive current frame here or run Tab 4. CSI selectors only change the displayed slice.'};
                for ax = obj.CSIAxes
                    text(ax,0.5,0.5,'Receive a frame to inspect CSI','HorizontalAlignment','center');
                    axis(ax,[0 1 0 1]); ax.XTick = []; ax.YTick = [];
                end
                return;
            end
            K = size(result.EffectiveCSI,1); N = size(result.EffectiveCSI,2);
            R = size(result.EffectiveCSI,3); T = numel(waveform.PrecodingMatrix(:,1));
            names = {'Subcarrier','Symbol','Rx','Tx'};
            limits = {[0 K-1],[0 N-1],[1 R],[1 T]};
            for n = 1:numel(names)
                control = obj.CSIControls.(names{n});
                control.Value = min(max(control.Value,limits{n}(1)),limits{n}(2));
                control.Limits = limits{n};
            end
            selection = obj.csiSelection();
            s = isacTutorial.Models.CSIModel.slice(result,waveform,selection);
            dims = s.Dimensions;
            name = 'Measured effective CSI';
            note = 'one active pilot port';
            if selection.ProjectTx
                name = 'Projected Tx-index CSI';
                note = 'constructed rank-one Tx dimension';
            end
            obj.CSIDimensionsLabel.Text = sprintf( ...
                '%s: [%d subcarriers x %d symbols x %d Rx x %d %s]. Slice: %d rows x %d columns; %s.', ...
                name,dims(1),dims(2),dims(3),dims(4),note,s.Shape(1),s.Shape(2),s.Fixed);
            obj.CSISampleLabel.Text = sprintf( ...
                'Selected sample: subcarrier %d, symbol %d (slot %d, local %d), Rx %d%s: H = %+.4g %+.4gj; |H| = %.4g; phase = %.2f degrees.', ...
                selection.Subcarrier,selection.Symbol,floor(selection.Symbol/14),mod(selection.Symbol,14), ...
                selection.Rx,obj.csiTxLabel(selection),real(s.Sample),imag(s.Sample),abs(s.Sample),rad2deg(angle(s.Sample)));
            a = obj.CSIAxes(1); b = obj.CSIAxes(2);
            if strcmp(selection.View,'Frequency and time phase')
                frequency = (0:K-1)*waveform.Settings.SCS*1e3/1e6;
                freqPhase = rad2deg(unwrap(angle(double(s.FrequencyTrace))));
                timePhase = rad2deg(unwrap(angle(double(s.TimeTrace))));
                plot(a,frequency,freqPhase); hold(a,'on');
                scatter(a,frequency(s.FrequencyPilots),freqPhase(s.FrequencyPilots),22,'filled'); hold(a,'off');
                plot(b,s.Times*1e3,timePhase); hold(b,'on');
                scatter(b,s.Times(s.TimePilots)*1e3,timePhase(s.TimePilots),22,'filled'); hold(b,'off');
                xlabel(a,'Frequency from first subcarrier (MHz)'); ylabel(a,'Unwrapped phase (degrees)');
                title(a,sprintf('Frequency pattern: symbol %d, Rx %d',selection.Symbol,selection.Rx));
                xlabel(b,'Time within frame (ms)'); ylabel(b,'Unwrapped phase (degrees)');
                title(b,sprintf('Time pattern: subcarrier %d, Rx %d',selection.Subcarrier,selection.Rx));
                obj.CSIExplanation.Value = {
                    'Lines include interpolated CSI. Dots mark REs that carried DM-RS at this fixed symbol or subcarrier; some choices have no pilot dots.'
                    'For a single path, delay produces phase progression across frequency; motion can produce phase evolution over time. Here the channel contains multiple paths and estimation errors.'
                    'Unwrap joins adjacent phases using a small-jump assumption. It cannot recover missed cycles or resolve aliasing. These traces do not directly identify one UAV delay or velocity.'};
            else
                magnitude = abs(s.Matrix);
                magnitudeName = 'Magnitude |H|';
                if strcmp(obj.CSIControls.Magnitude.Value,'Magnitude (dB)')
                    magnitude = 20*log10(max(double(magnitude),realmin('single')));
                    magnitudeName = 'Magnitude: 20 log10 |H| (dB)';
                end
                imagesc(a,s.X,s.Y,magnitude);
                imagesc(b,s.X,s.Y,rad2deg(angle(s.Matrix))); clim(b,[-180 180]);
                for ax = obj.CSIAxes
                    axis(ax,'xy'); colorbar(ax);
                    xlabel(ax,s.XLabel); ylabel(ax,s.YLabel);
                end
                title(a,magnitudeName); title(b,'Wrapped phase (degrees)');
                if strcmp(selection.View,'Rx by Tx indices')
                    for ax = obj.CSIAxes
                        ax.XTick = s.X; ax.YTick = s.Y;
                    end
                end
                selectedX = selection.Symbol;
                selectedY = selection.Subcarrier;
                switch selection.View
                    case 'Rx by Tx indices'
                        selectedX = 1;
                        if selection.ProjectTx
                            selectedX = selection.Tx;
                        end
                        selectedY = selection.Rx;
                    case 'Subcarrier by Rx'
                        selectedX = selection.Rx;
                    case 'Rx by symbol'
                        selectedY = selection.Rx;
                end
                for ax = obj.CSIAxes
                    hold(ax,'on');
                    plot(ax,selectedX,selectedY,'ko','MarkerSize',9,'LineWidth',1.2);
                    hold(ax,'off');
                end
                obj.CSIExplanation.Value = {
                    sprintf('Each matrix element is one complex channel response. Rows: %s. Columns: %s. Fixed: %s.',s.YLabel,s.XLabel,s.Fixed)
                    'The circle marks the selected sample. The channel sums background and target paths. Magnitude is not received power; a strong cell does not identify an individual path or angle.'
                    'Effective CSI has one port. Original Tx-index CSI is reconstructed with the precoder actually used in each slot; it is not independent Tx sounding.'};
            end
            if strcmp(selection.Source,'EffectiveCSI')
                sourceNote = 'Timing-restored sensing CSI restores the per-subcarrier phase associated with receiver alignment. Capture-leading samples are excluded from the physical timing offset.';
            else
                sourceNote = 'Receiver-aligned CSI is estimated after timing synchronization. Alignment removes a delay-dependent phase slope; it is useful for decoding, but its delay reference differs from sensing CSI.';
            end
            obj.CSIExplanation.Value = [obj.CSIExplanation.Value;{sourceNote}];
            obj.CSITable.Data = s.Table;
            obj.CSITable.RowName = s.TableRows;
            obj.CSITable.ColumnName = s.TableColumns;
            for ax = obj.CSIAxes
                grid(ax,'on');
            end
        end

        function label = csiTxLabel(~,selection)
            label = '';
            if selection.ProjectTx
                label = sprintf(', projected Tx %d',selection.Tx);
            end
        end

        function exportCSISlice(obj)
            result = obj.ViewModel.CommunicationResult;
            assert(~isempty(fieldnames(result)),'isacTutorial:NoCSI','Receive a frame first.');
            selection = obj.csiSelection();
            s = isacTutorial.Models.CSIModel.slice(result,obj.ViewModel.WaveformGenerated,selection);
            s.Selection = selection;
            s.Note = 'Projected Tx indices, when selected, are constructed from one effective pilot channel.';
            assignin('base','isacTutorialCSISlice',s);
            obj.CSIStatusLabel.Text = 'Displayed slice exported as isacTutorialCSISlice.';
        end

        function buildDMRS(obj)
            main = uigridlayout(obj.DMRSTab,[1 2]);
            main.ColumnWidth = {330,'1x'};
            panel = uipanel(main,'Title','Pilot experiments');
            side = uigridlayout(panel,[19 2]);
            side.ColumnWidth = {'1x','1x'};
            side.RowHeight = {60,28,28,28,28,28,28,28,28,28,28,28,28,28,28,36,36,36,110};
            side.Scrollable = 'on';
            label = uilabel(side,'Text', ...
                'Known reference signals estimate the channel. Pre-6G explores NR-derived pilot patterns; the NR profile uses DM-RS.', ...
                'WordWrap','on','FontWeight','bold');
            label.Layout.Column = [1 2];
            obj.DMRSControls.Preset = obj.dmrsDropdown(side,2,'Try a pattern', ...
                {'Baseline','Sparse pilots','Double-symbol','Type 2','Mini-slot B'},'Baseline',true);
            obj.DMRSControls.Mapping = obj.dmrsDropdown(side,3,'NR-derived mapping',{'A','B'},'A',false);
            obj.DMRSControls.Start = obj.dmrsNumeric(side,4,'Data first symbol',[0 13],0,true);
            obj.DMRSControls.Count = obj.dmrsNumeric(side,5,'Data symbol count',[1 14],14,true);
            obj.DMRSControls.Type = obj.dmrsDropdown(side,6,'RS pattern type',{'1','2'},'1',false);
            obj.DMRSControls.Length = obj.dmrsDropdown(side,7,'RS symbol length',{'1','2'},'1',false);
            obj.DMRSControls.Additional = obj.dmrsDropdown(side,8,'Additional position',{'0','1','2','3'},'2',false);
            obj.DMRSControls.First = obj.dmrsDropdown(side,9,'Type-A first position',{'2','3'},'2',false);
            obj.DMRSControls.Port = obj.dmrsDropdown(side,10,'Active port (one layer)',{'0','1','2','3'},'0',false);
            obj.DMRSControls.Groups = obj.dmrsDropdown(side,11,'CDM groups without data',{'1','2'},'1',false);
            obj.DMRSControls.Doppler = obj.dmrsNumeric(side,12,'Example Doppler (Hz)',[-100000 100000],100,false);
            obj.DMRSControls.Delay = obj.dmrsNumeric(side,13,'Echo delay difference (ns)',[0 1000],22.4,false);
            obj.DMRSControls.DelayA = obj.dmrsNumeric(side,14,'Example delay A (us)',[0 10],0.3,false);
            obj.DMRSControls.DelayB = obj.dmrsNumeric(side,15,'Example delay B (us)',[0 10],0.6,false);
            obj.DMRSControls.DelayA.ValueChangedFcn = @(~,~) obj.delayPhaseChanged();
            obj.DMRSControls.DelayB.ValueChangedFcn = @(~,~) obj.delayPhaseChanged();
            obj.DMRSControls.DelayA.Tooltip = 'Illustrative path delay for the Delay and phase slope view.';
            obj.DMRSControls.DelayB.Tooltip = 'Illustrative path delay; changing it updates the phase plots only.';
            obj.DMRSControls.Generate = uibutton(side,'Text','Generate updated signal', ...
                'ButtonPushedFcn',@(~,~) obj.generateWaveformPreview());
            obj.DMRSControls.Generate.Layout.Row = 16;
            obj.DMRSControls.Generate.Layout.Column = [1 2];
            obj.DMRSControls.Cancel = uibutton(side,'Text','Cancel frame generation', ...
                'ButtonPushedFcn',@(~,~) obj.cancelWaveformPreview());
            obj.DMRSControls.Cancel.Layout.Row = 17;
            obj.DMRSControls.Cancel.Layout.Column = [1 2];
            obj.DMRSControls.Receiver = uibutton(side,'Text','Open Communication', ...
                'ButtonPushedFcn',@(~,~) obj.openCommunication());
            obj.DMRSControls.Receiver.Layout.Row = 18;
            obj.DMRSControls.Receiver.Layout.Column = [1 2];
            label = uilabel(side,'Text', ...
                ['Changes update Tab 3 and invalidate previous transmitted frames and reception. ' ...
                 'Generate again, then rerun Tab 4 to compare decoding. ' ...
                 'Port codes illustrate multiplexing; this link still sends one layer.'], ...
                'WordWrap','on');
            label.Layout.Row = 19;
            label.Layout.Column = [1 2];
            content = uigridlayout(main,[6 1]);
            content.Layout.Column = 2;
            content.RowHeight = {52,36,42,'1x',100,150};
            label = uilabel(content,'Text', ...
                'Step 5: connect communication pilots to sensing. Inspect known pilot locations, orthogonal port codes, and phase changes across frequency and time.', ...
                'WordWrap','on','FontSize',14);
            label.Layout.Row = 1;
            toolbar = uigridlayout(content,[1 4]);
            toolbar.Layout.Row = 2;
            toolbar.Padding = [0 0 0 0];
            toolbar.ColumnWidth = {'1x',115,125,150};
            obj.DMRSControls.View = uidropdown(toolbar, ...
                'Items',{'Pilot resource grid','Pilot timing and Doppler','Port codes', ...
                    'Delay and phase slope','Delay separation'}, ...
                'ValueChangedFcn',@(~,~) obj.renderDMRS());
            obj.DMRSControls.Scope = uidropdown(toolbar,'Items',{'One RB','Full grid'}, ...
                'ValueChangedFcn',@(~,~) obj.renderDMRS());
            obj.DMRSControls.DelayCurves = uidropdown(toolbar,'Items',{'Both','Delay A','Delay B'}, ...
                'Value','Both','Tooltip','Delay curves to show in both phase plots.', ...
                'ValueChangedFcn',@(~,~) obj.renderDMRS());
            obj.DMRSControls.Details = uicheckbox(toolbar,'Text','Detailed tables', ...
                'Value',false,'ValueChangedFcn',@(~,~) obj.renderDMRS());
            obj.DMRSStatusLabel = uilabel(content,'Text','','WordWrap','on');
            obj.DMRSStatusLabel.Layout.Row = 3;
            plots = uigridlayout(content,[1 2]);
            plots.Layout.Row = 4;
            plots.Padding = [0 0 0 0];
            plots.ColumnSpacing = 40;
            obj.DMRSAxes = [uiaxes(plots) uiaxes(plots)];
            obj.DMRSExplanation = uitextarea(content,'Editable','off');
            obj.DMRSExplanation.Layout.Row = 5;
            tables = uigridlayout(content,[1 2]);
            tables.Layout.Row = 6;
            tables.Padding = [0 0 0 0];
            obj.DMRSMetricsTable = uitable(tables,'ColumnEditable',false,'RowName',{});
            obj.DMRSPilotTable = uitable(tables,'ColumnEditable',false,'RowName',{});
            obj.DMRSControls.Content = content;
            obj.DMRSControls.Tables = tables;
        end

        function field = dmrsDropdown(obj,parent,row,labelText,items,value,preset)
            label = uilabel(parent,'Text',labelText,'WordWrap','on');
            label.Layout.Row = row;
            label.Layout.Column = 1;
            if preset
                callback = @(~,~) obj.dmrsPresetChanged();
            else
                callback = @(~,~) obj.dmrsSettingsChanged();
            end
            field = uidropdown(parent,'Items',items,'Value',value,'ValueChangedFcn',callback);
            field.Layout.Row = row;
            field.Layout.Column = 2;
        end

        function field = dmrsNumeric(obj,parent,row,labelText,limits,value,setting)
            label = uilabel(parent,'Text',labelText,'WordWrap','on');
            label.Layout.Row = row;
            label.Layout.Column = 1;
            if setting
                callback = @(~,~) obj.dmrsSettingsChanged();
            else
                callback = @(~,~) obj.renderDMRS();
            end
            field = uieditfield(parent,'numeric','Limits',limits,'Value',value,'ValueChangedFcn',callback);
            if setting
                field.RoundFractionalValues = 'on';
            end
            field.Layout.Row = row;
            field.Layout.Column = 2;
        end

        function delayPhaseChanged(obj)
            obj.DMRSControls.View.Value = 'Delay and phase slope';
            obj.renderDMRS();
        end

        function dmrsPresetChanged(obj)
            s = obj.ViewModel.WaveformSettings;
            d = isacTutorial.Models.WaveformModel.defaults();
            names = {'MappingType','SymbolStart','SymbolCount','DMRSType', ...
                'DMRSLength','DMRSAdditional','DMRSFirst','DMRSPort','DMRSGroups'};
            for n = 1:numel(names)
                s.(names{n}) = d.(names{n});
            end
            switch obj.DMRSControls.Preset.Value
                case 'Sparse pilots'
                    s.DMRSAdditional = 0;
                case 'Double-symbol'
                    s.DMRSLength = 2;
                    s.DMRSAdditional = 1;
                case 'Type 2'
                    s.DMRSType = 2;
                case 'Mini-slot B'
                    s.MappingType = "B";
                    s.SymbolStart = 4;
                    s.SymbolCount = 7;
                    s.DMRSAdditional = 1;
            end
            obj.ViewModel.updateWaveform(s);
        end

        function dmrsSettingsChanged(obj)
            s = obj.ViewModel.WaveformSettings;
            s.MappingType = string(obj.DMRSControls.Mapping.Value);
            s.SymbolStart = obj.DMRSControls.Start.Value;
            s.SymbolCount = min(obj.DMRSControls.Count.Value,14-s.SymbolStart);
            s.DMRSType = str2double(obj.DMRSControls.Type.Value);
            s.DMRSLength = str2double(obj.DMRSControls.Length.Value);
            s.DMRSAdditional = min(str2double(obj.DMRSControls.Additional.Value), ...
                3-2*(s.DMRSLength==2));
            s.DMRSFirst = str2double(obj.DMRSControls.First.Value);
            maxGroups = s.DMRSType+1;
            s.DMRSPort = min(str2double(obj.DMRSControls.Port.Value), ...
                2*maxGroups*s.DMRSLength-1);
            s.DMRSGroups = min(maxGroups,max(str2double(obj.DMRSControls.Groups.Value), ...
                mod(floor(s.DMRSPort/2),maxGroups)+1));
            obj.ViewModel.updateWaveform(s);
        end

        function renderDMRS(obj)
            if isempty(obj.DMRSAxes) || ~all(isvalid(obj.DMRSAxes))
                return;
            end
            p = obj.ViewModel.WaveformPreview;
            s = obj.ViewModel.WaveformSettings;
            fields = {'Mapping','Start','Count','Type','Length','Additional','First','Port','Groups'};
            settings = {'MappingType','SymbolStart','SymbolCount','DMRSType','DMRSLength', ...
                'DMRSAdditional','DMRSFirst','DMRSPort','DMRSGroups'};
            obj.DMRSControls.Additional.Items = cellstr(string(0:(3-2*(s.DMRSLength==2))));
            obj.DMRSControls.Port.Items = cellstr(string(0:(2*(s.DMRSType+1)*s.DMRSLength-1)));
            obj.DMRSControls.Groups.Items = cellstr(string(1:(s.DMRSType+1)));
            for n = 1:numel(fields)
                control = obj.DMRSControls.(fields{n});
                if ismember(fields{n},{'Start','Count'})
                    control.Value = s.(settings{n});
                else
                    control.Value = char(string(s.(settings{n})));
                end
                control.Enable = obj.onOff(~obj.ViewModel.WaveformBusy);
            end
            obj.DMRSControls.First.Enable = obj.onOff(s.MappingType=="A" && ~obj.ViewModel.WaveformBusy);
            obj.DMRSControls.Preset.Enable = obj.onOff(~obj.ViewModel.WaveformBusy);
            obj.DMRSControls.Generate.Enable = obj.onOff(p.IsValid && ~obj.ViewModel.WaveformBusy);
            obj.DMRSControls.Cancel.Enable = obj.onOff(obj.ViewModel.WaveformBusy);
            obj.DMRSControls.DelayCurves.Enable = obj.onOff(p.IsValid && ...
                strcmp(obj.DMRSControls.View.Value,'Delay and phase slope'));
            obj.DMRSControls.Scope.Enable = obj.onOff(~strcmp(obj.DMRSControls.View.Value,'Delay and phase slope'));
            obj.DMRSControls.Tables.Visible = obj.onOff(obj.DMRSControls.Details.Value);
            if obj.DMRSControls.Details.Value
                obj.DMRSControls.Content.RowHeight = {52,36,42,'1x',100,150};
            else
                obj.DMRSControls.Content.RowHeight = {52,36,42,'1x',100,0};
            end
            for ax = obj.DMRSAxes
                legend(ax,'off'); colorbar(ax,'off'); cla(ax,'reset');
            end
            obj.DMRSStatusLabel.Text = char(obj.ViewModel.WaveformStatus);
            if ~p.IsValid
                obj.DMRSExplanation.Value = {char(p.Error)};
                obj.DMRSMetricsTable.Data = [];
                obj.DMRSPilotTable.Data = [];
                text(obj.DMRSAxes(1),0.5,0.5,'Choose a valid DM-RS allocation','HorizontalAlignment','center');
                return;
            end
            r = isacTutorial.Models.DMRSModel.analyze(p);
            obj.DMRSMetricsTable.Data = r.Metrics;
            obj.DMRSPilotTable.Data = r.PilotTable;
            a = obj.DMRSAxes(1); b = obj.DMRSAxes(2);
            switch obj.DMRSControls.View.Value
                case 'Pilot resource grid'
                    rows = 1:p.NumSubcarriers;
                    if strcmp(obj.DMRSControls.Scope.Value,'One RB')
                        rows = 1:12;
                    end
                    imagesc(a,0:13,rows-1,p.Mask(rows,:)); axis(a,'xy'); clim(a,[0 2]);
                    colormap(a,parula(3)); cb = colorbar(a); cb.Ticks = [0 1 2];
                    cb.TickLabels = {'Other','Data','Reference signal'};
                    xlabel(a,'OFDM symbol (zero-based)'); ylabel(a,'Subcarrier (zero-based)');
                    title(a,sprintf('Type %d, length %d, active port %d',s.DMRSType,s.DMRSLength,s.DMRSPort));
                    bar(b,[r.DataRE r.PilotRE r.ReservedRE]);
                    b.XTick = 1:3; b.XTickLabel = {'Data','Reference signal','Reserved'};
                    ylabel(b,'RE per slot, one layer'); title(b,'Pilot and reservation overhead'); grid(b,'on');
                    obj.DMRSExplanation.Value = {
                        sprintf('Known pilots occupy symbols %s. Additional position selects a standard pattern, not an arbitrary symbol count.',mat2str(r.Symbols.'))
                        'Mapping A anchors the first pilot to slot symbol 2 or 3. Mapping B anchors it to the start of the PDSCH allocation.'
                        'A CDM group shares pilot locations using orthogonal codes. Groups without data reserve REs even when their ports are inactive.'
                        'More pilots improve channel sampling but leave fewer data REs. Change a setting, generate a frame, and compare the receiver in Tab 4.'};
                case 'Pilot timing and Doppler'
                    fd = obj.DMRSControls.Doppler.Value;
                    t = r.SymbolTimes-r.PilotTimes(1);
                    phase = 360*fd*t;
                    plot(a,t*1e6,phase,'-'); hold(a,'on');
                    scatter(a,(r.PilotTimes-r.PilotTimes(1))*1e6, ...
                        360*fd*(r.PilotTimes-r.PilotTimes(1)),42,'filled'); hold(a,'off');
                    xlabel(a,'Time from first pilot (us)'); ylabel(a,'Unwrapped phase (degrees)');
                    title(a,sprintf('Illustrative path: fd = %g Hz',fd)); grid(a,'on');
                    times = (r.PilotTimes-r.PilotTimes(1))*1e6;
                    wrapped = mod(360*fd*(r.PilotTimes-r.PilotTimes(1))+180,360)-180;
                    stem(b,times,wrapped,'filled'); ylim(b,[-180 180]);
                    xlabel(b,'Time from first pilot (us)'); ylabel(b,'Observed wrapped phase (degrees)');
                    title(b,'Pilot observations, centered display'); grid(b,'on');
                    obj.DMRSExplanation.Value = {
                        sprintf('Phase change = 360 x fd x elapsed time. At %g Hz, the last pilot is %.4f us later: phase change %.4f degrees.',fd,times(end),360*fd*times(end)*1e-6)
                        sprintf('Largest pilot-block gap T = %.4f us. Requiring |fd| < 1/(2T) gives a conservative bound of %.3f kHz.',r.MaxPilotGap*1e6,r.ConservativeDoppler/1e3)
                        'Double-symbol blocks are treated as one observation for this conservative bound. Irregular pilot timing can support more advanced estimation.'
                        'A 10 ms observation gives an illustrative FFT spacing of 100 Hz. Interpolated CSI does not add independent observations. These plots use a synthetic path, not a measured Doppler.'};
                case 'Port codes'
                    codes = isacTutorial.Models.DMRSModel.portCodes(s);
                    imagesc(a,1:size(codes.Codes,2),codes.Ports,codes.Codes); clim(a,[-1 1]);
                    colormap(a,parula(3)); cb = colorbar(a); cb.Ticks = [-1 1];
                    xlabel(a,'Code chip: frequency pair, then next symbol'); ylabel(a,'Port (zero-based)');
                    a.YTick = codes.Ports; title(a,'Actual MATLAB frequency/time weights');
                    group = mod(floor(s.DMRSPort/2),s.DMRSType+1);
                    selected = find(codes.Groups==group);
                    cross = codes.Codes(selected,:)*codes.Codes(selected,:).'/size(codes.Codes,2);
                    imagesc(b,codes.Ports(selected),codes.Ports(selected),cross); clim(b,[-1 1]);
                    b.XTick = codes.Ports(selected); b.YTick = codes.Ports(selected);
                    xlabel(b,'Port'); ylabel(b,'Port'); title(b,sprintf('Code correlation within CDM group %d',group));
                    obj.DMRSPilotTable.Data = codes.Table;
                    obj.DMRSExplanation.Value = {
                        'Each chip multiplies the known base pilot by +1 or -1. The receiver uses the same signs to separate ports sharing a CDM group.'
                        'Single-symbol DM-RS uses a two-chip frequency code. Double-symbol DM-RS also uses a two-chip time code, giving four codes per group.'
                        'Frequency chips use the configured pilot pair: type 1 can use subcarriers 0 and 2; type 2 can use adjacent subcarriers 0 and 1. Time chips use adjacent DM-RS symbols.'
                        'Correlation assumes the channel is sufficiently similar over the coded REs. Only the selected port is transmitted in this app; a port is not an independently measured physical Tx antenna.'};
                case 'Delay and phase slope'
                    obj.DMRSStatusLabel.Text = 'Illustrative single-path experiment: edit Example delay A/B. No signal regeneration is required.';
                    experiment = isacTutorial.Models.DMRSModel.delayPhase(p, ...
                        [obj.DMRSControls.DelayA.Value obj.DMRSControls.DelayB.Value]);
                    labels = {sprintf('Delay A: %g us',experiment.DelaysUs(1)), ...
                        sprintf('Delay B: %g us',experiment.DelaysUs(2))};
                    selected=1:2;
                    if strcmp(obj.DMRSControls.DelayCurves.Value,'Delay A'), selected=1; end
                    if strcmp(obj.DMRSControls.DelayCurves.Value,'Delay B'), selected=2; end
                    hold(a,'on'); hold(b,'on');
                    a.ColorOrderIndex=selected(1); b.ColorOrderIndex=selected(1);
                    plot(a,experiment.Subcarriers,experiment.PhaseDegrees(:,selected),'LineWidth',1.5);
                    hold(a,'off');
                    xlabel(a,'Subcarrier index (zero-based)'); ylabel(a,'Phase (degrees)');
                    title(a,'Full-band phase slopes'); a.YAxis.Exponent = 0; grid(a,'on');
                    legend(a,labels(selected),'Location','best');
                    first = 1:min(13,p.NumSubcarriers);
                    plot(b,experiment.Subcarriers(first),experiment.PhaseDegrees(first,selected), ...
                        '-o','LineWidth',1.5);
                    hold(b,'off');
                    xlabel(b,'Subcarrier index (zero-based)'); ylabel(b,'Phase (degrees)');
                    title(b,'First subcarrier phase steps'); grid(b,'on');
                    legend(b,labels(selected),'Location','best');
                    pilotRows = r.Subcarriers(1:min(8,numel(r.Subcarriers)))+1;
                    obj.DMRSPilotTable.Data = table(experiment.Subcarriers(pilotRows), ...
                        experiment.FrequencyMHz(pilotRows), ...
                        experiment.PhaseDegrees(pilotRows,1),experiment.PhaseDegrees(pilotRows,2), ...
                        'VariableNames',{'Subcarrier_0based','Frequency_MHz','PhaseA_deg','PhaseB_deg'});
                    obj.DMRSExplanation.Value = {
                        'Experiment: change Example delay A/B. The longer delay gives a larger downward phase slope. Both curves start at zero phase; a common starting phase is omitted.'
                        sprintf('phi(k) = -360 x (k x SCS in Hz) x delay in seconds. SCS = %g kHz; delay A/B = %g/%g us.',s.SCS,experiment.DelaysUs)
                        sprintf('Adjacent-subcarrier phase steps A/B: %.4f / %.4f degrees. Slopes A/B: %.2f / %.2f degrees per MHz.',experiment.StepDegrees,experiment.SlopeDegreesPerMHz)
                        'These are known single-path illustrations, not measured UAV CSI. Longer delay means steeper phase progression, not higher subcarrier frequency. No waveform regeneration is required.'};
                case 'Delay separation'
                    dt = obj.DMRSControls.Delay.Value*1e-9;
                    base = 300e-9;
                    candidates = linspace(base-3*r.DelayResolution, ...
                        base+dt+3*r.DelayResolution,801);
                    gain1 = obj.delayResponse(candidates-base,p.NumSubcarriers,s.SCS*1e3);
                    gain2 = obj.delayResponse(candidates-base-dt,p.NumSubcarriers,s.SCS*1e3);
                    plot(a,candidates*1e9,[gain1(:) gain2(:)]);
                    xlabel(a,'Candidate delay (ns)'); ylabel(a,'Normalized response magnitude');
                    title(a,'Ideal full-band responses shown separately');
                    legend(a,{'Echo A: 300 ns',sprintf('Echo B: %.4f ns',(base+dt)*1e9)},'Location','best'); grid(a,'on');
                    frequency = (0:p.NumSubcarriers-1)*s.SCS*1e3;
                    plot(b,frequency/1e6,-360*frequency*dt);
                    xlabel(b,'Subcarrier frequency relative to first (MHz)'); ylabel(b,'Residual phase (degrees)');
                    title(b,'Echo B after compensating echo A'); grid(b,'on');
                    obj.DMRSExplanation.Value = {
                        sprintf('Delay mismatch = %.4f ns. Phase spread ~ 360 x B x |mismatch| = %.2f degrees for B = %.2f MHz.',dt*1e9,360*p.Bandwidth*dt,p.Bandwidth/1e6)
                        sprintf('First ideal cancellation occurs at 1/B = %.4f ns; bistatic excess-range resolution ~ c/B = %.4f m. Finer candidate grids do not narrow the response.',r.DelayResolution*1e9,r.RangeResolution)
                        sprintf('Pilot phase repeats after 1/DeltaF = %.4f us. The centered half-period is +/- %.4f us, equivalent to %.2f m of total path. Excess range subtracts the Tx-Rx baseline.',r.DelayPeriod*1e6,r.CenteredMaxDelay*1e6,physconst('LightSpeed')*r.CenteredMaxDelay)
                        'These are ideal uniformly weighted full-band responses. Pilot sparsity, interpolation, noise, multipath, and windowing affect practical separation. Resolution is not a minimum detectable delay.'};
            end
        end

        function response = delayResponse(~,error,K,scs)
            numerator = sin(pi*K*scs*error);
            denominator = K*sin(pi*scs*error);
            response = abs(numerator./denominator);
            response(abs(denominator)<1e-12) = 1;
        end

        function buildCommunication(obj)
            main = uigridlayout(obj.CommunicationTab,[1 2]);
            main.ColumnWidth = {330,'1x'};
            panel = uipanel(main,'Title','Receiver experiments');
            side = uigridlayout(panel,[15 2]);
            side.ColumnWidth = {'1x','1x'};
            side.RowHeight = {52,28,28,28,28,28,28,28,28,28,28,36,36,32,'1x'};
            side.Scrollable = 'on';
            label = uilabel(side,'Text', ...
                ['Use the transmitted frame from Tab 3.' newline ...
                 'Channel and geometry come from Tabs 1 and 2.'], ...
                'WordWrap','on','FontWeight','bold');
            label.Layout.Row = 1;
            label.Layout.Column = [1 2];
            obj.CommunicationControls.Noise = uicheckbox(side, ...
                'Text','Add thermal receiver noise','Value',true, ...
                'ValueChangedFcn',@(~,~) obj.communicationSettingsChanged());
            obj.CommunicationControls.Noise.Layout.Row = 2;
            obj.CommunicationControls.Noise.Layout.Column = [1 2];
            obj.CommunicationControls.NoiseFigure = obj.communicationNumeric( ...
                side,3,'Receiver noise figure (dB)',[0 30],5,true);
            obj.CommunicationControls.NoiseSeed = obj.communicationNumeric( ...
                side,4,'Simulation RNG seed',[0 999999],103,true);
            obj.CommunicationControls.NoiseSeed.RoundFractionalValues = 'on';
            obj.CommunicationControls.CaptureOffset = obj.communicationNumeric( ...
                side,5,'Capture leading samples',[0 2048],0,true);
            obj.CommunicationControls.CaptureOffset.RoundFractionalValues = 'on';
            obj.CommunicationControls.Synchronize = uicheckbox(side, ...
                'Text','Apply DM-RS timing synchronization','Value',true, ...
                'ValueChangedFcn',@(~,~) obj.communicationSettingsChanged());
            obj.CommunicationControls.Synchronize.Layout.Row = 6;
            obj.CommunicationControls.Synchronize.Layout.Column = [1 2];
            obj.CommunicationControls.Equalize = uicheckbox(side, ...
                'Text','Apply MMSE equalization','Value',true, ...
                'ValueChangedFcn',@(~,~) obj.communicationSettingsChanged());
            obj.CommunicationControls.Equalize.Layout.Row = 7;
            obj.CommunicationControls.Equalize.Layout.Column = [1 2];
            label = uilabel(side,'Text','LDPC iterations');
            label.Layout.Row = 8;
            obj.CommunicationControls.Iterations = uidropdown(side, ...
                'Items',{'6','12','25'},'Value','12', ...
                'ValueChangedFcn',@(~,~) obj.communicationSettingsChanged());
            obj.CommunicationControls.Iterations.Layout.Row = 8;
            obj.CommunicationControls.Iterations.Layout.Column = 2;
            obj.CommunicationControls.Slot = obj.communicationNumeric( ...
                side,9,'View slot (zero-based)',[0 39],0,false);
            obj.CommunicationControls.Slot.RoundFractionalValues = 'on';
            obj.CommunicationControls.Rx = obj.communicationNumeric( ...
                side,10,'View Rx antenna (one-based)',[1 8],1,false);
            obj.CommunicationControls.Rx.RoundFractionalValues = 'on';
            obj.CommunicationControls.RB = obj.communicationNumeric( ...
                side,11,'View RB (zero-based)',[0 61],0,false);
            obj.CommunicationControls.RB.RoundFractionalValues='on';
            obj.CommunicationControls.RB.ValueChangedFcn=@(~,~) obj.communicationRBChanged();
            obj.CommunicationControls.RB.Tooltip='Select a resource block to open its 12-subcarrier grid.';
            obj.CommunicationControls.Run = uibutton(side,'Text','Transmit and decode frame', ...
                'ButtonPushedFcn',@(~,~) obj.runCommunication());
            obj.CommunicationControls.Run.Layout.Row = 12;
            obj.CommunicationControls.Run.Layout.Column = [1 2];
            obj.CommunicationControls.Cancel = uibutton(side,'Text','Cancel receiver run', ...
                'Enable','off','ButtonPushedFcn',@(~,~) obj.cancelCommunication());
            obj.CommunicationControls.Cancel.Layout.Row = 13;
            obj.CommunicationControls.Cancel.Layout.Column = [1 2];
            obj.CommunicationControls.Reset = uibutton(side,'Text','Reset receiver', ...
                'ButtonPushedFcn',@(~,~) obj.resetTabSettings(4));
            obj.CommunicationControls.Reset.Layout.Row = 14;
            obj.CommunicationControls.Export = uibutton(side,'Text','Export results', ...
                'ButtonPushedFcn',@(~,~) obj.exportCommunication());
            obj.CommunicationControls.Export.Layout.Row = 14;
            obj.CommunicationControls.Export.Layout.Column = 2;
            label = uilabel(side,'Text', ...
                ['Try: increase noise figure; compare before/after equalization. ' ...
                 'Add capture-leading samples and turn synchronization off/on. ' ...
                 'Inspect CRC and actual decoded-bit errors. ' ...
                 'Receiver-only changes can reuse the clean channel capture.'], ...
                'WordWrap','on');
            label.Layout.Row = 15;
            label.Layout.Column = [1 2];
            content = uigridlayout(main,[6 1]);
            content.Layout.Column = 2;
            content.RowHeight = {54,32,'1x',54,86,0};
            obj.CommunicationStatusLabel = uilabel(content,'Text','','WordWrap','on','FontSize',14);
            obj.CommunicationStatusLabel.Layout.Row = 1;
            toolbar = uigridlayout(content,[1 4]);
            toolbar.Layout.Row = 2;
            toolbar.ColumnWidth = {'1x',115,180,120};
            toolbar.Padding = [0 0 0 0];
            obj.CommunicationControls.View = uidropdown(toolbar, ...
                'Items',{'Constellations','Synchronization','Received grid', ...
                'Channel estimate','Decoded bits'}, ...
                'ValueChangedFcn',@(~,~) obj.renderCommunication());
            obj.CommunicationControls.Scope=uidropdown(toolbar, ...
                'Items',{'Full grid','One RB'},'Value','Full grid', ...
                'Tooltip','Display all subcarriers or one 12-subcarrier resource block.', ...
                'ValueChangedFcn',@(~,~) obj.renderCommunication());
            obj.CommunicationControls.Normalize = uicheckbox(toolbar, ...
                'Text','Normalize received display','Value',true, ...
                'Tooltip','Normalizes the received constellation display only.', ...
                'ValueChangedFcn',@(~,~) obj.renderCommunication());
            obj.CommunicationControls.ShowTable = uicheckbox(toolbar, ...
                'Text','Slot results','Value',false, ...
                'ValueChangedFcn',@(~,~) obj.toggleCommunicationTable());
            plotGrid = uigridlayout(content,[1 2]);
            plotGrid.Layout.Row = 3;
            plotGrid.ColumnWidth = {'1x','1x'};
            plotGrid.Padding = [0 0 0 0];
            obj.CommunicationAxes = [uiaxes(plotGrid),uiaxes(plotGrid)];
            obj.CommunicationAxes(1).Layout.Column = 1;
            obj.CommunicationAxes(2).Layout.Column = 2;
            obj.CommunicationDetailsLabel = uilabel(content,'Text','','WordWrap','on');
            obj.CommunicationDetailsLabel.Layout.Row = 4;
            obj.CommunicationExplanation = uitextarea(content,'Editable','off');
            obj.CommunicationExplanation.Layout.Row = 5;
            obj.CommunicationSlotTable = uitable(content,'ColumnEditable',false, ...
                'RowName',{},'Visible','off');
            obj.CommunicationSlotTable.Layout.Row = 6;
        end

        function field = communicationNumeric(obj,parent,row,labelText,limits,value,changesSettings)
            label = uilabel(parent,'Text',labelText);
            label.Layout.Row = row;
            label.Layout.Column = 1;
            if changesSettings
                callback = @(~,~) obj.communicationSettingsChanged();
            else
                callback = @(~,~) obj.renderCommunication();
            end
            field = uieditfield(parent,'numeric','Limits',limits,'Value',value, ...
                'ValueChangedFcn',callback);
            field.Layout.Row = row;
            field.Layout.Column = 2;
        end

        function communicationSettingsChanged(obj)
            settings = obj.ViewModel.CommunicationSettings;
            settings.NoiseEnabled = obj.CommunicationControls.Noise.Value;
            settings.NoiseFigure = obj.CommunicationControls.NoiseFigure.Value;
            settings.NoiseSeed = obj.CommunicationControls.NoiseSeed.Value;
            settings.CaptureOffset = obj.CommunicationControls.CaptureOffset.Value;
            settings.Synchronize = obj.CommunicationControls.Synchronize.Value;
            settings.Equalize = obj.CommunicationControls.Equalize.Value;
            settings.LDPCIterations = str2double(obj.CommunicationControls.Iterations.Value);
            obj.ViewModel.updateCommunication(settings);
        end

        function communicationRBChanged(obj)
            if ~ismember(obj.CommunicationControls.View.Value,{'Received grid','Channel estimate'})
                obj.CommunicationControls.View.Value='Received grid';
            end
            obj.CommunicationControls.Scope.Value='One RB';
            obj.renderCommunication();
        end

        function toggleCommunicationTable(obj)
            content = obj.CommunicationDetailsLabel.Parent;
            if obj.CommunicationControls.ShowTable.Value
                content.RowHeight = {54,32,'1x',54,86,150};
                obj.CommunicationSlotTable.Visible = 'on';
            else
                obj.CommunicationSlotTable.Visible = 'off';
                content.RowHeight = {54,32,'1x',54,86,0};
            end
        end

        function renderCommunication(obj)
            if isempty(obj.CommunicationAxes) || ~all(isvalid(obj.CommunicationAxes))
                return;
            end
            settings = obj.ViewModel.CommunicationSettings;
            result = obj.ViewModel.CommunicationResult;
            busy = obj.ViewModel.CommunicationBusy;
            hasResult = ~isempty(fieldnames(result));
            gridMode=ismember(obj.CommunicationControls.View.Value,{'Received grid','Channel estimate'});
            obj.CommunicationControls.Scope.Enable=obj.onOff(hasResult && gridMode && ~busy);
            obj.CommunicationControls.RB.Enable=obj.onOff(hasResult && ~busy);
            obj.CommunicationControls.Normalize.Enable=obj.onOff(strcmp(obj.CommunicationControls.View.Value,'Constellations'));
            hasWaveform = ~isempty(fieldnames(obj.ViewModel.WaveformGenerated));
            obj.CommunicationControls.Noise.Value = settings.NoiseEnabled;
            obj.CommunicationControls.NoiseFigure.Value = settings.NoiseFigure;
            obj.CommunicationControls.NoiseSeed.Value = settings.NoiseSeed;
            obj.CommunicationControls.CaptureOffset.Value = settings.CaptureOffset;
            obj.CommunicationControls.Synchronize.Value = settings.Synchronize;
            obj.CommunicationControls.Equalize.Value = settings.Equalize;
            obj.CommunicationControls.Iterations.Value = num2str(settings.LDPCIterations);
            names = {'Noise','NoiseFigure','NoiseSeed','CaptureOffset','Synchronize', ...
                'Equalize','Iterations','Reset'};
            for k = 1:numel(names)
                obj.CommunicationControls.(names{k}).Enable = obj.onOff(~busy);
            end
            obj.CommunicationControls.CaptureOffset.Enable='off';
            obj.CommunicationControls.Synchronize.Enable='off';
            obj.CommunicationControls.Equalize.Enable='off';
            obj.CommunicationControls.Run.Enable = obj.onOff(hasWaveform && ~busy);
            obj.CommunicationControls.Cancel.Enable = obj.onOff(busy);
            obj.CommunicationControls.Export.Enable = obj.onOff(hasResult && ~busy);
            obj.CommunicationStatusLabel.Text = char(obj.ViewModel.CommunicationStatus);
            if busy && obj.CommunicationDisplayBusy
                return;
            end
            obj.CommunicationDisplayBusy = busy;
            axes = obj.CommunicationAxes;
            for k = 1:2
                legend(axes(k),'off'); colorbar(axes(k),'off'); cla(axes(k),'reset');
            end
            obj.CommunicationExplanation.Value = {
                'Received samples -> timing -> OFDM demodulation -> reference-signal channel estimate -> MMSE -> symbol demodulation -> LDPC/CRC.'
                'Normalize received display changes only the left plot. Equalized symbols and their ideal reference use the transmitter constellation scale. Receiver calculations use the actual captured values.'
                'Known generated transport blocks provide the bit-error reference. The receiver uses the original HARQ and LDPC decoding workflow.'
                'Changing noise, scene, channel, or waveform settings requires a new receiver run.'};
            if obj.ViewModel.WaveformSettings.Profile=="Pre-6G"
                obj.CommunicationExplanation.Value{3}= ...
                    'Pre-6G uses native library encoding/decoding with independent RV-0 blocks and per-slot projected-channel SVD feedback.';
            end
            if ~hasResult
                obj.CommunicationDetailsLabel.Text = 'Generate in Tab 3, then transmit and decode the frame here.';
                obj.CommunicationSlotTable.Data = [];
                for k = 1:2
                    text(axes(k),0.5,0.5,'Run the receiver to view results','HorizontalAlignment','center');
                    axis(axes(k),[0 1 0 1]); axes(k).XTick = []; axes(k).YTick = [];
                end
                title(axes(1),'Received signal'); title(axes(2),'Processed signal');
                return;
            end
            obj.CommunicationControls.Slot.Value = min(obj.CommunicationControls.Slot.Value,result.TotalBlocks-1);
            obj.CommunicationControls.Slot.Limits = [0 result.TotalBlocks-1];
            rxCount = size(result.ReceivedGrid,3);
            obj.CommunicationControls.Rx.Value = min(obj.CommunicationControls.Rx.Value,rxCount);
            obj.CommunicationControls.Rx.Limits = [1 rxCount];
            numRB=size(result.ReceivedGrid,1)/12;
            obj.CommunicationControls.RB.Value=min(obj.CommunicationControls.RB.Value,numRB-1);
            obj.CommunicationControls.RB.Limits=[0 max(1,numRB-1)];
            obj.CommunicationControls.RB.Enable=obj.onOff(numRB>1 && ~busy);
            slot = round(obj.CommunicationControls.Slot.Value)+1;
            rx = round(obj.CommunicationControls.Rx.Value);
            data = result.Slots(slot);
            row = result.SlotTable(slot,:);
            if row.CRCPass
                crcLabel = 'PASS';
            else
                crcLabel = 'FAIL';
            end
            obj.CommunicationDetailsLabel.Text = sprintf( ...
                ['Slot %d: timing estimate %d samples, applied %d; CRC %s; %d bit errors; ' ...
                 'EVM %.2f%%. Noise variance per Rx sample %.3g W. Payload rate %.2f Mbps.'], ...
                slot-1,row.EstimatedOffset,row.AppliedOffset, ...
                crcLabel,row.BitErrors,row.EVM_percent,result.NoisePower,result.PayloadMbps);
            displayTable = result.SlotTable;
            displayTable.CodedBER = round(displayTable.CodedBER,5);
            displayTable.EVM_percent = round(displayTable.EVM_percent,2);
            displayTable.GridNoiseVariance = compose('%.3g',displayTable.GridNoiseVariance);
            obj.CommunicationSlotTable.Data = displayTable;
            mode = obj.CommunicationControls.View.Value;
            if strcmp(mode,'Constellations')
                raw = double(data.RawSymbols(:,rx));
                rawLabel = 'Received symbols';
                rawSubtitle = 'Before MMSE';
                if obj.CommunicationControls.Normalize.Value
                    raw = raw/sqrt(max(mean(abs(raw).^2),eps));
                    rawLabel = 'Received symbols (normalized)';
                    rawSubtitle = 'Before MMSE (normalized)';
                end
                indices = 1:min(numel(raw),4096);
                reference = unique(double(data.ReferenceSymbols));
                referenceLabel = sprintf('Ideal %s symbols',char(result.WaveformSettings.Modulation));
                scatter(axes(1),real(raw(indices)),imag(raw(indices)),10,'.', ...
                    'DisplayName',rawLabel);
                hold(axes(1),'on');
                plot(axes(1),real(reference),imag(reference),'o', ...
                    'LineStyle','none','DisplayName',referenceLabel);
                hold(axes(1),'off');
                xlabel(axes(1),'In-phase'); ylabel(axes(1),'Quadrature');
                title(axes(1),{sprintf('Received: Rx %d, slot %d',rx,slot-1),rawSubtitle});
                equalized = double(data.EqualizedSymbols(indices));
                scatter(axes(2),real(equalized),imag(equalized),10,'.','DisplayName','Equalized symbols');
                hold(axes(2),'on');
                plot(axes(2),real(reference),imag(reference),'o', ...
                    'LineStyle','none','DisplayName',referenceLabel);
                hold(axes(2),'off');
                xlabel(axes(2),'In-phase'); ylabel(axes(2),'Quadrature');
                if settings.Equalize
                    title(axes(2),{sprintf('After MMSE: slot %d',slot-1),'All Rx antennas combined'});
                else
                    title(axes(2),{sprintf('Slot %d: equalization skipped',slot-1),'Raw Rx 1 symbols'});
                end
                coordinates = [real(raw(indices));imag(raw(indices)); ...
                    real(equalized);imag(equalized);real(reference);imag(reference)];
                coordinates = coordinates(isfinite(coordinates));
                limit = max(1.2,1.05*max(abs(coordinates)));
                for k = 1:2
                    axis(axes(k),'equal');
                    xlim(axes(k),[-limit limit]); ylim(axes(k),[-limit limit]);
                    pbaspect(axes(k),[1 1 1]);
                    legend(axes(k),'show','Location','southoutside','FontSize',9,'NumColumns',1);
                end
            elseif strcmp(mode,'Synchronization')
                capture = data.CaptureMagnitude;
                plot(axes(1),(0:numel(capture)-1)/result.SampleRate*1e6,capture);
                xlabel(axes(1),'Time from nominal slot start (microseconds)');
                ylabel(axes(1),'Combined receive magnitude');
                title(axes(1),'Capture before timing correction');
                magnitude = data.TimingMagnitude;
                plot(axes(2),0:numel(magnitude)-1,magnitude);
                xline(axes(2),row.EstimatedOffset,'--','Estimated');
                xlabel(axes(2),'Correlation lag (samples)');
                ylabel(axes(2),'DM-RS timing correlation');
                title(axes(2),'Pilot-based synchronization');
                xlim(axes(2),[max(0,row.EstimatedOffset-200),row.EstimatedOffset+200]);
            elseif strcmp(mode,'Decoded bits')
                count = min(128,numel(data.TransmittedBits));
                stem(axes(1),1:count,double(data.TransmittedBits(1:count)),'.');
                stem(axes(2),1:count,double(data.DecodedBits(1:count)),'.');
                title(axes(1),'Actual transmitted payload bits');
                title(axes(2),sprintf('Decoded payload: %d total mismatches',row.BitErrors));
                for k = 1:2
                    xlabel(axes(k),'Bit index (first 128 shown)'); ylabel(axes(k),'Bit value');
                    ylim(axes(k),[-0.2 1.2]);
                end
            else
                scope=obj.CommunicationControls.Scope.Value;
                rb=round(obj.CommunicationControls.RB.Value);
                slice=isacTutorial.Models.CommunicationModel.gridSlice(result,slot,rx, ...
                    scope,rb,strcmp(mode,'Channel estimate'));
                dataGrid=slice.Data; name=slice.Label;
                if strcmp(scope,'One RB'), name=sprintf('%s: RB %d',name,rb); end
                imagesc(axes(1),0:13,slice.Subcarriers,abs(dataGrid));
                imagesc(axes(2),0:13,slice.Subcarriers,rad2deg(angle(dataGrid)));
                clim(axes(2),[-180 180]);
                for k = 1:2
                    axis(axes(k),'xy'); colorbar(axes(k));
                    xlabel(axes(k),'Symbol index within slot'); ylabel(axes(k),'Subcarrier index');
                    if strcmp(scope,'One RB')
                        axes(k).XTick=0:13; axes(k).YTick=0:11;
                        ylabel(axes(k),'Subcarrier within RB (zero-based)');
                    end
                end
                title(axes(1),[name ': magnitude']); title(axes(2),[name ': phase (degrees)']);
                if strcmp(scope,'One RB')
                    obj.CommunicationDetailsLabel.Text=sprintf( ...
                        'RB %d of %d (zero-based), global subcarriers %d-%d; slot %d, Rx %d. Actual 12 x 14 complex values: magnitude and phase.', ...
                        rb,slice.NumRB,slice.GlobalSubcarriers(1),slice.GlobalSubcarriers(end),slot-1,rx);
                    obj.CommunicationExplanation.Value=[obj.CommunicationExplanation.Value; ...
                        {'One RB contains 12 neighboring subcarriers. Columns show all 14 symbols in the selected slot. Changing RB, slot, Rx, or display scope reuses the existing capture.'}];
                end
            end
            grid(axes(1),'on'); grid(axes(2),'on');
        end

        function onCommunicationComplete(obj,result,exception,wasCancelled)
            if wasCancelled
                obj.ViewModel.failCommunication('Receiver run cancelled.');
            elseif ~isempty(exception)
                obj.ViewModel.failCommunication(exception.message);
                uialert(obj.UIFigure,exception.message,'Receiver run failed');
            else
                obj.ViewModel.finishCommunication(result);
            end
        end

        function onCommunicationProgress(obj,progress)
            obj.ViewModel.communicationProgress(progress);
        end

        function exportCommunication(obj)
            try
                reception = obj.ViewModel.exportCommunication();
                assignin('base','isacTutorialReception',reception);
            catch exception
                uialert(obj.UIFigure,exception.message,'Receiver export');
            end
        end

        function targetCountChanged(obj)
            count = str2double(obj.Controls.NumTargets.Value);
            [starts,ends] = isacTutorial.Models.ScenarioModel.defaultTargetWaypoints(count);
            previous = obj.Controls.Waypoints.Data;
            retained = min(count,size(previous,1)/2);
            starts(1:retained,:) = previous(1:2:2*retained,:);
            ends(1:retained,:) = previous(2:2:2*retained,:);
            waypoints = zeros(2*count,3);
            waypoints(1:2:end,:) = starts;
            waypoints(2:2:end,:) = ends;
            obj.Controls.Waypoints.Data = waypoints;
            obj.parametersChanged();
        end

        function parametersChanged(obj)
            p = obj.ViewModel.State.Parameters;
            stations = obj.Controls.Stations.Data;
            waypoints = obj.Controls.Waypoints.Data;
            p.TxXY = stations(1,1:2);
            p.RxXY = stations(2,1:2);
            p.TxZ = stations(1,3);
            p.RxZ = stations(2,3);
            p.NumTargets = str2double(obj.Controls.NumTargets.Value);
            p.TargetStarts = waypoints(1:2:end,:);
            p.TargetEnds = waypoints(2:2:end,:);
            p.Duration = obj.Controls.Duration.Value;
            p.Time = min(obj.Controls.Time.Value,p.Duration);
            p.CarrierGHz = obj.Controls.Carrier.Value;
            p.NumAntennas = str2double(obj.Controls.Antennas.Value);
            p.TxBearing = obj.Controls.TxBearing.Value;
            p.RxBearing = obj.Controls.RxBearing.Value;
            p.BackBaffled = obj.Controls.BackBaffled.Value;
            try
                obj.ViewModel.update(p);
            catch exception
                obj.render();
                uialert(obj.UIFigure,exception.message,'Check scenario parameters');
            end
        end

        function timeChanged(obj,value)
            obj.ViewModel.setTime(value);
        end

        function toggleReadouts(obj)
            content = obj.SceneAxes.Parent;
            if obj.Controls.ShowReadouts.Value
                content.RowHeight = {54,32,'1x',38,108,106};
                obj.TruthTable.Visible = 'on';
                obj.PathTable.Visible = 'on';
            else
                obj.TruthTable.Visible = 'off';
                obj.PathTable.Visible = 'off';
                content.RowHeight = {54,32,'1x',38,0,0};
            end
        end

        function render(obj)
            if isempty(obj.UIFigure) || ~isvalid(obj.UIFigure)
                return;
            end
            s = obj.ViewModel.State;
            p = s.Parameters;
            obj.Controls.Stations.Data = [s.TxPosition;s.RxPosition];
            obj.Controls.NumTargets.Value = char(string(p.NumTargets));
            waypoints = zeros(2*p.NumTargets,3);
            waypoints(1:2:end,:) = p.TargetStarts;
            waypoints(2:2:end,:) = p.TargetEnds;
            obj.Controls.Waypoints.Data = waypoints;
            obj.Controls.Waypoints.Enable = obj.onOff(p.NumTargets>0);
            names = strings(2*p.NumTargets,1);
            names(1:2:end) = "UAV "+string((1:p.NumTargets).')+" start";
            names(2:2:end) = "UAV "+string((1:p.NumTargets).')+" end";
            obj.Controls.Waypoints.RowName = cellstr(names);
            obj.Controls.Duration.Value = p.Duration;
            obj.Controls.Time.Value = min(obj.Controls.Time.Value,p.Duration);
            obj.Controls.Time.Limits = [0 p.Duration];
            obj.Controls.Time.Value = p.Time;
            obj.Controls.TimeSlider.Value = min( ...
                obj.Controls.TimeSlider.Value,p.Duration);
            obj.Controls.TimeSlider.Limits = [0 p.Duration];
            obj.Controls.TimeSlider.MajorTicks = linspace(0,p.Duration,5);
            obj.Controls.TimeSlider.Value = p.Time;
            obj.Controls.Carrier.Value = p.CarrierGHz;
            obj.Controls.Antennas.Value = num2str(p.NumAntennas);
            obj.Controls.TxBearing.Value = p.TxBearing;
            obj.Controls.RxBearing.Value = p.RxBearing;
            obj.Controls.BackBaffled.Value = p.BackBaffled;
            obj.TruthTable.Data = obj.roundForDisplay(s.SceneTable);
            obj.TruthTable.ColumnName = {'UAV','x (m)','y (m)','z (m)', ...
                'Speed (m/s)','Excess range (m)','AoA az (deg)','Elevation (deg)'};
            obj.TruthTable.RowName = {};
            obj.PathTable.Data = obj.roundForDisplay(s.PathTable);
            obj.PathTable.ColumnName = {'UAV','Tx leg (m)','Rx leg (m)', ...
                'Total path (m)','Delay (ns)','Path rate (m/s)','Doppler (Hz)'};
            obj.PathTable.RowName = {};
            obj.GeometryLabel.Text = sprintf( ...
                ['TRP-UE bistatic | Baseline %.2f m | Tx %.2f m, UE %.2f m | ' ...
                 'Wavelength %.2f mm | %d-element half-wave array, length %.2f cm'], ...
                s.Baseline,p.TxZ,p.RxZ,s.Wavelength*1e3,p.NumAntennas,s.ArrayLength*100);
            obj.renderPlot();
            obj.renderChannel();
            obj.renderWaveform();
            obj.renderCommunication();
        end

        function renderPlot(obj)
            if isempty(obj.SceneAxes) || ~isvalid(obj.SceneAxes)
                return;
            end
            ax = obj.SceneAxes;
            s = obj.ViewModel.State;
            p = s.Parameters;
            legend(ax,'off');
            cla(ax,'reset');
            hold(ax,'on');
            if strcmp(obj.Controls.View.Value,'Antenna element response')
                plot(ax,s.ElementAzimuth,s.ElementPower,'LineWidth',2, ...
                    'DisplayName','Element power response');
                xline(ax,-90,'--','Back / front boundary','HandleVisibility','off');
                xline(ax,90,'--','Front / back boundary','HandleVisibility','off');
                xlabel(ax,'Local azimuth (degrees), elevation = 0 degrees');
                ylabel(ax,'Normalized element power response');
                title(ax,sprintf('Isotropic element: BackBaffled = %s', ...
                    string(p.BackBaffled)));
                xlim(ax,[-180 180]);
                ylim(ax,[-0.05 1.15]);
                view(ax,2);
                ax.DataAspectRatioMode = 'auto';
                grid(ax,'on');
                hold(ax,'off');
                return;
            end
            colors = ax.ColorOrder;
            tx = s.TxPosition;
            rx = s.RxPosition;
            plot3(ax,[tx(1) tx(1)],[tx(2) tx(2)],[0 tx(3)], ...
                'LineWidth',2,'Color',colors(1,:),'HandleVisibility','off');
            plot3(ax,[rx(1) rx(1)],[rx(2) rx(2)],[0 rx(3)], ...
                'LineWidth',2,'Color',colors(2,:),'HandleVisibility','off');
            plot3(ax,tx(1),tx(2),tx(3),'d','MarkerSize',10, ...
                'MarkerFaceColor',colors(1,:),'Color',colors(1,:), ...
                'DisplayName',sprintf('Tx base station (%g m)',tx(3)));
            plot3(ax,rx(1),rx(2),rx(3),'s','MarkerSize',10, ...
                'MarkerFaceColor',colors(2,:),'Color',colors(2,:), ...
                'DisplayName',sprintf('Rx UE (%g m)',rx(3)));
            text(ax,tx(1)+2,tx(2),tx(3)+0.8,'Tx BS');
            text(ax,rx(1)+2,rx(2),rx(3)+0.8,'Rx UE');
            quiver3(ax,tx(1),tx(2),tx(3),10*cosd(p.TxBearing), ...
                10*sind(p.TxBearing),0,0,'Color',colors(1,:), ...
                'LineWidth',1.5,'HandleVisibility','off');
            quiver3(ax,rx(1),rx(2),rx(3),10*cosd(p.RxBearing), ...
                10*sind(p.RxBearing),0,0,'Color',colors(2,:), ...
                'LineWidth',1.5,'HandleVisibility','off');
            if obj.Controls.ShowRoutes.Value
                plot3(ax,[tx(1) rx(1)],[tx(2) rx(2)],[tx(3) rx(3)], ...
                    ':','LineWidth',1.5,'DisplayName','Direct baseline');
            end
            for k = 1:p.NumTargets
                path = s.Paths{k};
                pos = s.Positions(k,:);
                color = colors(mod(k+1,size(colors,1))+1,:);
                plot3(ax,path(:,1),path(:,2),path(:,3),'--', ...
                    'Color',color,'HandleVisibility','off');
                plot3(ax,pos(1),pos(2),pos(3),'^','MarkerSize',10, ...
                    'MarkerFaceColor',color,'Color',color, ...
                    'DisplayName',sprintf('UAV %d: ground truth',k));
                text(ax,pos(1)+2,pos(2),pos(3)+0.8,sprintf('UAV %d',k));
                if obj.Controls.ShowRoutes.Value
                    route = [tx;pos;rx];
                    plot3(ax,route(:,1),route(:,2),route(:,3), ...
                        'Color',color,'LineWidth',1.2,'HandleVisibility','off');
                end
            end
            xlabel(ax,'Global x (m)');
            ylabel(ax,'Global y (m)');
            zlabel(ax,'Altitude (m)');
            title(ax,sprintf('Ground-truth scene at t = %.2f s; arrows show boresight',p.Time));
            xy = [tx(1:2);rx(1:2);p.TargetStarts(:,1:2);p.TargetEnds(:,1:2)];
            lo = min(xy,[],1)-12;
            hi = max(xy,[],1)+12;
            axis(ax,'equal');
            xlim(ax,[lo(1) hi(1)]);
            ylim(ax,[lo(2) hi(2)]);
            heights = [0;tx(3);rx(3);p.TargetStarts(:,3);p.TargetEnds(:,3)];
            zlim(ax,[min(0,min(heights)-2) max(16,max(heights)+6)]);
            if strcmp(obj.Controls.View.Value,'Top-down (x-y)')
                view(ax,2);
            else
                view(ax,35,28);
            end
            grid(ax,'on');
            legend(ax,'show','Location','southoutside','NumColumns',3);
            hold(ax,'off');
        end

        function exportScenario(obj)
            try
                scenario = obj.ViewModel.exportScenario();
                assignin('base','isacTutorialScenario',scenario);
            catch exception
                uialert(obj.UIFigure,exception.message,'Scenario export failed');
            end
        end

        function updateStatus(obj)
            if ~isempty(obj.StatusLabel) && isvalid(obj.StatusLabel)
                obj.StatusLabel.Text = char(obj.ViewModel.Status);
            end
        end

        function cleanupConstruction(obj)
            if ~isempty(obj.UIFigure) && isvalid(obj.UIFigure) ...
                    && strcmp(obj.UIFigure.Visible,'off')
                delete(obj.UIFigure);
            end
        end

        function startBackground(app, taskName, varargin)
        % startBackground  Launch a background task. Pass task arguments after the name.
        %   app.startBackground('TaskName', arg1, arg2, ...)
            if app.UseClientExecution
                app.enqueueClientTask(taskName,varargin);
                return;
            end
            task = app.(taskName);
            if task.Running
                error('Background work is already running. Cancel it first.');
            end
            task.Running = true;
            task.StopRequested = false;
            task.Generation = task.Generation + 1;
            generation = task.Generation;
            nOut = max(0, nargout(task.Fcn));
            if ~isempty(task.ProgressFcn)
                task.Queue = parallel.pool.DataQueue;
                afterEach(task.Queue, @(d) app.safeProgress(taskName, d, generation));
                queue = task.Queue;
                sendProgress = @(data) send(queue, struct(Type="Progress", Data={data}));
                task.Future = parfeval(app.ProcessPool, task.Fcn, nOut, varargin{:}, sendProgress);
                afterAll(task.Future, @(~) send(queue, struct(Type="Finished")), 0, 'PassFuture', true);
            else
                task.Future = parfeval(app.ProcessPool, task.Fcn, nOut, varargin{:});
                afterAll(task.Future, @(f) app.handleBackgroundComplete(taskName, f, generation), 0, 'PassFuture', true);
            end
            app.(taskName) = task;
        end

        function enqueueClientTask(app,taskName,args)
            app.ClientTaskQueue{end+1} = {taskName,args};
            if app.ClientDispatcherRunning, return; end
            app.ClientDispatcherRunning = true;
            cleanup = onCleanup(@() app.finishClientDispatcher());
            while isvalid(app) && ~isempty(app.ClientTaskQueue)
                entry = app.ClientTaskQueue{1}; app.ClientTaskQueue(1) = [];
                taskArguments = entry{2};
                app.executeClientTask(entry{1},taskArguments{:});
            end
            clear cleanup;
        end

        function finishClientDispatcher(app)
            if isvalid(app), app.ClientDispatcherRunning = false; app.ClientTaskQueue = {}; end
        end

        function executeClientTask(app,taskName,varargin)
            task = app.(taskName);
            if task.Running, error('Background work is already running. Cancel it first.'); end
            task.Running = true; task.StopRequested = false; task.Generation = task.Generation+1;
            generation = task.Generation; app.(taskName) = task;
            app.ClientTaskName = string(taskName);
            cleanup = onCleanup(@() app.finishClientTask());
            result = []; exception = []; wasCancelled = false;
            try
                drawnow;
                app.checkClientCancellation(taskName,generation);
                inputs = varargin;
                if ~isempty(task.ProgressFcn)
                    inputs{end+1} = @(msg) app.clientProgress(taskName,generation,msg);
                end
                nOut = max(0,nargout(task.Fcn)); outputs = cell(1,nOut);
                if nOut==0
                    task.Fcn(inputs{:});
                else
                    [outputs{:}] = task.Fcn(inputs{:});
                    if nOut==1, result = outputs{1}; else, result = outputs; end
                end
                app.checkClientCancellation(taskName,generation);
            catch caught
                wasCancelled = strcmp(caught.identifier,'isacTutorial:Cancelled');
                if ~wasCancelled, exception = caught; end
            end
            clear cleanup;
            if ~isvalid(app), return; end
            current = app.(taskName);
            if current.Generation~=generation, return; end
            current.Running = false; app.(taskName) = current;
            task.CompleteFcn(result,exception,wasCancelled);
        end

        function finishClientTask(app)
            if isvalid(app), app.ClientTaskName = ""; end
        end

        function checkClientCancellation(app,taskName,generation)
            if ~isvalid(app), error('isacTutorial:Cancelled','Task cancelled.'); end
            task = app.(taskName);
            if task.StopRequested || task.Generation~=generation
                error('isacTutorial:Cancelled','Task cancelled.');
            end
        end

        function clientProgress(app,taskName,generation,msg)
            app.checkClientCancellation(taskName,generation);
            task = app.(taskName);
            if ~isempty(task.ProgressFcn), task.ProgressFcn(msg); end
            drawnow limitrate;
            app.checkClientCancellation(taskName,generation);
        end

        function cancelBackground(app, taskName)
        % cancelBackground  Cancel a running background task (no-op if idle).
            task = app.(taskName);
            hadFuture = ~isempty(task.Future);
            task.StopRequested = true;
            task.Running = false;
            app.(taskName) = task;
            if hadFuture
                cancel(task.Future);
            end
        end

        function handleBackgroundComplete(app, taskName, future, generation)
        % handleBackgroundComplete  Routes results/errors to the task's CompleteFcn.
            if ~isvalid(app); return; end
            task = app.(taskName);
            if generation ~= task.Generation; return; end
            task.Running = false;
            task.Future = [];
            task.Queue = [];
            app.(taskName) = task;
            wasCancelled = task.StopRequested || ...
                (~isempty(future.Error) && ...
                 strcmp(future.Error.identifier, "parallel:fevalqueue:ExecutionCancelled"));
            try
                if wasCancelled
                    task.CompleteFcn([], [], true);
                elseif ~isempty(future.Error)
                    task.CompleteFcn([], future.Error, false);
                else
                    nOut = max(0, nargout(task.Fcn));
                    if nOut == 0
                        task.CompleteFcn([], [], false);
                    elseif nOut == 1
                        task.CompleteFcn(fetchOutputs(future), [], false);
                    else
                        results = cell(1, nOut);
                        [results{:}] = fetchOutputs(future);
                        task.CompleteFcn(results, [], false);
                    end
                end
            catch cbErr
                fprintf(2, 'Error in CompleteFcn for task ''%s'': %s\n', taskName, cbErr.getReport());
                if isvalid(app)
                    uialert(app.UIFigure, cbErr.message, 'Background Task Error');
                end
            end
        end

        function safeProgress(app, taskName, msg, generation)
        % safeProgress  Wraps progress callbacks so errors appear in Command Window.
            if ~isvalid(app); return; end
            task = app.(taskName);
            if generation ~= task.Generation; return; end
            if msg.Type == "Progress"
                if ~task.Running; return; end
                if isempty(task.ProgressFcn); return; end
                try
                    task.ProgressFcn(msg.Data);
                catch bgErr
                    fprintf(2, 'Progress callback error (disabling): %s\n', bgErr.getReport());
                    task.ProgressFcn = [];
                    app.(taskName) = task;
                end
            else
                app.handleBackgroundComplete(taskName, task.Future, generation);
            end
        end

        function cleanupBackground(obj)
            names = {'ChannelTask','WaveformTask','CommunicationTask','SensingTask','DetectionTask','TimelineTask'};
            for n = 1:numel(names)
                task = obj.(names{n}); task.StopRequested = true; obj.(names{n}) = task;
            end
            if ~isempty(obj.ChannelTask.Future)
                cancel(obj.ChannelTask.Future);
            end
            if ~isempty(obj.WaveformTask.Future)
                cancel(obj.WaveformTask.Future);
            end
            if ~isempty(obj.CommunicationTask.Future)
                cancel(obj.CommunicationTask.Future);
            end
            if ~isempty(obj.SensingTask.Future)
                cancel(obj.SensingTask.Future);
            end
            if ~isempty(obj.DetectionTask.Future)
                cancel(obj.DetectionTask.Future);
            end
            if ~isempty(obj.TimelineTask.Future)
                cancel(obj.TimelineTask.Future);
            end
        end
    end

    methods (Static, Access = private)
        function value = onOff(flag)
            if flag
                value = 'on';
            else
                value = 'off';
            end
        end
        function displayTable = roundForDisplay(data)
            displayTable = data;
            for k = 2:width(data)
                name = data.Properties.VariableNames{k};
                displayTable.(name) = round(data.(name),3);
            end
        end
    end
end
