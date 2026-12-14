function app = runISACTutorial()
    %runISACTutorial - Open the interactive ISAC tutorial
    %   APP = runISACTutorial opens the overview and scenario lesson.
    %   Retain APP to inspect the view and close it with DELETE(APP).

    model = isacTutorial.Models.ScenarioModel();
    vm = isacTutorial.ViewModels.ScenarioViewModel(model);
    try
        app = isacTutorial.Views.TutorialView(vm);
    catch exception
        delete(vm);
        rethrow(exception);
    end
end
