function ui = CoursePresentationPanel(parent,dataDir,outputDir,showWorkspace)
% One renderer serves the MATLAB presentation view and the offline HTML export.
if nargin<4, showWorkspace=@() []; end
layout=uigridlayout(parent,[1 1]); layout.Padding=[0 0 0 0];
html=uihtml(layout); previewFile=fullfile(outputDir,'preview','index.html');
comparison=[]; report=[]; running=false; fredDataDir=dataDir;
settings=courseComparisonSettings;
if ~isfile(fullfile(dataDir,'us_treasury_yields.csv'))
    settings=courseComparisonSettings(struct('Source','GSW'));
end
run(settings);
html.HTMLSource=previewFile;
publish('',false);
html.DataChangedFcn=@receive;
ui=struct('HTML',html,'ModelHost',parent,'Apply',@run,'Save',@saveRun, ...
    'Export',@exportHTML,'Open',@openRun,'Report',@getReport,'Comparison',@getComparison, ...
    'RefreshFRED',@refreshFRED,'PreviewFile',previewFile);

    function value=getReport(), value=report; end
    function value=getComparison(), value=comparison; end

    function run(overrides)
        if running, return; end
        running=true; finished=onCleanup(@() clearBusy());
        candidate=courseComparisonSettings(overrides);
        directory=activeDataDir(candidate.Source);
        nextComparison=buildCourseComparison(directory,candidate);
        nextReport=coursePresentationData(nextComparison,directory);
        writeCoursePresentation(nextReport,previewFile);
        comparison=nextComparison; report=nextReport; settings=candidate;
        parent.UserData=comparison;
        publish('Results updated. All three models use the same pricing observations.',false);
    end

    function clearBusy(), running=false; end

    function directory=activeDataDir(source)
        directory=dataDir;
        if strcmp(source,'FRED daily'), directory=fredDataDir; end
    end

    function folder=saveRun()
        assert(~isempty(comparison),'Estimate a comparison before saving.');
        folder=saveCourseComparison(comparison,fullfile(outputDir,'runs'));
        writeCoursePresentation(report,fullfile(folder,'index.html'));
        setappdata(parent,'LastSavedRun',folder);
        publish('Saved a new run with numerical results, source fingerprints and offline HTML.',false);
    end

    function file=exportHTML(file)
        if nargin<1, file=previewFile; end
        file=writeCoursePresentation(report,file);
        setappdata(parent,'LastHTMLExport',file);
    end

    function openRun(folder)
        [nextComparison,nextReport]=openCourseComparison(folder);
        writeCoursePresentation(nextReport,previewFile);
        comparison=nextComparison; report=nextReport; settings=comparison.Settings;
        parent.UserData=comparison;
        publish('Opened the saved run with its original data, settings and results.',false);
    end

    function folder=refreshFRED()
        folder=refreshCourseFREDData(dataDir);
        fredDataDir=folder;
        candidate=settings; candidate.Source='FRED daily';
        run(candidate);
        publish('A fresh FRED snapshot is connected. The requested date range stays unchanged; use Sample & method to extend it.',false);
    end

    function receive(~,~)
        request=html.Data;
        if ~isstruct(request) || ~isfield(request,'action'), return; end
        try
            switch char(request.action)
                case 'run'
                    incoming=request.settings;
                    candidate=struct('Source',char(incoming.source), ...
                        'StartDate',datetime(incoming.from,'InputFormat','yyyy-MM-dd'), ...
                        'EndDate',datetime(incoming.to,'InputFormat','yyyy-MM-dd'), ...
                        'RateEstimator',char(incoming.estimator),'RiskSelection',char(incoming.riskSelection), ...
                        'RollingLambda',logical(incoming.rolling),'WindowWeeks',incoming.windowWeeks);
                    if isfield(incoming,'riskPriceModel'), candidate.RiskPriceModel=char(incoming.riskPriceModel); end
                    validateattributes(candidate.RollingLambda,{'logical'},{'scalar'});
                    validateattributes(candidate.WindowWeeks,{'numeric'},{'scalar','integer','>=',10});
                    run(candidate);
                case 'save'
                    saveRun();
                case 'openSaved'
                    savedRoot=fullfile(outputDir,'runs');
                    if ~isfolder(savedRoot)
                        publish('No presentation runs have been saved here yet. Use Save run first.',false);
                        return;
                    end
                    folder=uigetdir(savedRoot,'Open a saved presentation run');
                    if ~isequal(folder,0), openRun(folder); else, publish('',false); end
                case 'openHTML'
                    file=exportHTML(); web(file,'-browser'); publish('Opened the current results as a standalone browser report.',false);
                case 'workspace'
                    showWorkspace(); publish('',false);
                case 'refreshFRED'
                    refreshFRED();
                otherwise
                    publish('This presentation action is not available.',true);
            end
        catch err
            publish(['Results were not changed: ',err.message],true);
        end
    end

    function publish(message,isError)
        html.Data=struct('report',report,'notice',message,'error',isError);
    end
end
