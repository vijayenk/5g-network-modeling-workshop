function app = runISACTutorial(windowSize)
    %runISACTutorial - Open the interactive ISAC tutorial
    %   APP = runISACTutorial opens the overview and scenario lesson.
    %   Retain APP to inspect the view and close it with DELETE(APP).
    %   APP = runISACTutorial([WIDTH HEIGHT]) sets the initial window size
    %   in pixels. The default is [1100 600], suitable for MATLAB Online.

    arguments
        windowSize (1,2) double {mustBeFinite,mustBePositive} = [1100 600]
    end

    model = isacTutorial.Models.ScenarioModel();
    vm = isacTutorial.ViewModels.ScenarioViewModel(model);
    try
        app = isacTutorial.Views.TutorialView(vm,windowSize);
    catch exception
        delete(vm);
        rethrow(exception);
    end
end
