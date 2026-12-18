function app = runISACTutorial(windowSize,options)
    %runISACTutorial - Open the pre-6G prototyping and ISAC tutorial
    %   APP = runISACTutorial opens the overview and scenario lesson.
    %   Retain APP to inspect the view and close it with DELETE(APP).
    %   APP = runISACTutorial([WIDTH HEIGHT]) sets the initial window size
    %   in pixels. The default is [1100 600], suitable for MATLAB Online.
    %   The Pre-6G waveform profile uses the 6G Exploration Library.
    %   Select 5G NR in Step 3 for the original example comparison.

    arguments
        windowSize (1,2) double {mustBeFinite,mustBePositive} = [1100 600]
        options.ExecutionMode (1,1) string {mustBeMember(options.ExecutionMode,["auto","client","process"])} = "auto"
    end

    model = isacTutorial.Models.ScenarioModel();
    vm = isacTutorial.ViewModels.ScenarioViewModel(model);
    try
        app = isacTutorial.Views.TutorialView(vm,windowSize,options.ExecutionMode);
    catch exception
        delete(vm);
        rethrow(exception);
    end
end
